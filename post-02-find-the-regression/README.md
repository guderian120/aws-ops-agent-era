# The deploy that made order listing 5x slower, and the flame graph that found it

*Part 2 of 7. Status: complete. Measured on 2026-12-15/16 in `eu-north-1`;
stack destroyed and Transaction Search reverted on 2026-12-16.*

## The question

Latency jumped after Tuesday's deploy. No 5xx. No red error panels. The p99
latency alarm is set at 5 seconds, which is close enough to the bad state that
it tells you something is wrong without telling you what. Where do you start?

## What changed

The service is the same shared app as Post 1. The read path switches with one
environment variable:

| Version | `READ_STRATEGY` | Read path | Expected |
|---------|-----------------|-----------|----------|
| v1 | `batch` | One Query for ids, then `BatchGetItem` in pages of 100 | Fast baseline |
| v2 | `n_plus_one` | One Query for ids, then one `GetItem` per order | Regression |
| v3 | `batch` | Back to batch hydration | Fixed |

The response shape is unchanged. With 500 seeded orders, v2 turns one list
request into one Query plus 500 sequential `GetItem` calls. With the same 500
orders, v1 and v3 make one Query plus five `BatchGetItem` calls, because
`BatchGetItem` accepts at most 100 keys per request.

## What we measured

Three clean runs per version, 100 requests at concurrency 2, except `v2-r3`
which was shortened to 50 requests. Every recorded request returned HTTP 200.

![Latency by version](results/screenshots/latency-v1-v2-v3.png)

| Version | Median p50 (ms) | Median p99 (ms) | Read shape |
|---------|-----------------|-----------------|------------|
| v1 | 1315.6 | 5900.5 | Query + 5 BatchGetItem |
| v2 | 6961.3 | 8988.1 | Query + 500 GetItem |
| v3 | 1271.2 | 3847.7 | Query + 5 BatchGetItem |

The v2 median p50 is **5.3x** the v1 median p50. v3 is within **3.4%** of the v1
median p50.

The v1 p99 is noisy: `v1-r3` has a network-induced tail, so p50 is the cleaner
comparison. The v2 p50 is consistent across all three runs, including the
50-request run. Full per-run numbers and the run log are in
[results/README.md](results/README.md).

## What the trace showed

X-Ray made the shape obvious before any profiling:

| Trace | Version | Start (UTC) | Total segments | DynamoDB segments |
|-------|---------|-------------|----------------|-------------------|
| `1-6b21ccc0-240b3aa124b1fdf30ad84540` | v1 | 2026-12-15 23:26:56 | 9 | 6 |
| `1-6b21d281-544e543e583bda5d78415918` | v2 | 2026-12-15 23:51:29 | 504 | 501 |
| `1-6b21de3f-134304bb512ce70604f63f12` | v3 | 2026-12-16 00:41:35 | 9 | 6 |

v1 and v3 have six DynamoDB spans: one Query plus five `BatchGetItem` pages. v2
has 501: one Query plus 500 `GetItem` calls. The zoomed trace shows the repeated
`GetItem` spans directly:

![v2 trace with repeated GetItem spans](results/screenshots/v2-trace-getitem-zoom.png)

The trace says *what* is slow: a list request fanning out into 500 reads. It does
not by itself point at the Python function. That is where the profile comes in.

## What the flame graph showed

CloudWatch Profiles was in preview and had **no supported Lambda profiler** at
the time of this run. Do not claim CloudWatch Profiles was used for Lambda. This
post uses the labelled language-native fallback: `py-spy` running locally
against the same shared Python code and the deployed DynamoDB table.

- [flamegraph-batch.svg](results/screenshots/flamegraph-batch.svg): 20 iterations
  of 500 orders. Time is in `BatchGetItem`, not a per-order loop.
- [flamegraph-n_plus_one.svg](results/screenshots/flamegraph-n_plus_one.svg):
  the N+1 path shows the wide `_list_orders_n_plus_one` / `get_order` frame.

The offending function is `_list_orders_n_plus_one` in
`shared/app/common/db.py`:

```python
def _list_orders_n_plus_one(customer, limit):
    ids = _query_order_ids(customer, limit)
    items = []
    for order_id in ids:
        item = get_order(order_id)
        if item is not None:
            items.append(item)
    return items
```

The fix is `_list_orders_batch`: take the same ids, chunk them into groups of
100, call `BatchGetItem`, and follow `UnprocessedKeys`. The API contract does
not change.

## Why the dashboard did not name the function

The dashboard is useful for seeing that latency moved and for confirming that
v3 recovered. It cannot tell a slow database call from 500 normal database calls.
The latency alarm threshold is 5,000 ms p99, close to the regression itself, so
it is a confirmation signal rather than a root-cause tool.

The order that worked: dashboard to spot the change, trace to see the 500
`GetItem` fan-out, profile to name `_list_orders_n_plus_one`, then a small read
change to restore batch hydration.

Profiling overhead is not a production number here: local `py-spy` runs outside
the request path and was not enabled inside Lambda.

## Reproduce it

From `post-02-find-the-regression/infra`:

```bash
# Local values; edit owner/email/budget before applying.
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars

# `aws login` profiles use login_session, which Terraform does not read.
eval "$(aws configure export-credentials --profile <name> --format env)"

terraform init -backend=false
../../shared/scripts/enable_transaction_search.sh \
  --apply --region eu-north-1 --index-percentage 100

# v1: baseline
terraform apply -var-file=v1.tfvars
export API_URL="$(terraform output -raw api_url)"
../scripts/seed.sh "$API_URL"
for r in 1 2 3; do
  LABEL="v1-r$r" REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
done

# v2: regression
terraform apply -var-file=v2.tfvars
for r in 1 2; do
  LABEL="v2-r$r" REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
done
LABEL=v2-r3 REQUESTS=50 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"

# v3: batch restored
terraform apply -var-file=v3.tfvars
for r in 1 2 3; do
  LABEL="v3-r$r" REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
done
```

Record the local profiles while v3 is still deployed:

```bash
AWS_PROFILE=<name> READ_STRATEGY=batch \
  OUTPUT="$PWD/../results/screenshots/flamegraph-batch.svg" \
  ../scripts/profile-local.sh

AWS_PROFILE=<name> READ_STRATEGY=n_plus_one \
  OUTPUT="$PWD/../results/screenshots/flamegraph-n_plus_one.svg" \
  ../scripts/profile-local.sh
```

Then clean up:

```bash
../scripts/teardown.sh --yes
../../shared/scripts/enable_transaction_search.sh \
  --revert --region eu-north-1 --yes
python3 ../../shared/scripts/cost_report.py \
  --start "$(date -u +%Y-%m-01)" --end "$(date -u +%Y-%m-%d)"
```

## Cost and cleanup

The stack is small: two Lambdas, one HTTP API, one on-demand DynamoDB table,
CloudWatch Logs, and traces. v2's N+1 reads are the cost driver to watch.

Cost Explorer reported `$0.00` tagged and `$0.00` whole-account for the reported
days (2026-12-14 to 2026-12-15; the 2026-12-16 usage was still inside the
Cost Explorer lag window at query time). A `$0.00` result is not proof the run
was free: credits, free tier, and reporting lag can hide small charges.

The final teardown destroyed 21 Terraform resources. Transaction Search was
reverted to X-Ray and the `OpsAgentEraTransactionSearch` resource policy was
removed. Full detail is in [cost.md](cost.md).

## Evidence

All screenshots, flame graphs, and CSVs are in
[results/](results/README.md). The checklist is complete, with two honest
caveats recorded there: `v2-r3` used 50 requests, and CPU percentage and
time-to-root-cause were not separately timed.
