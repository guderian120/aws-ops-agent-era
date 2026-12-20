# The 500 reads behind one slow request: tracing and profiling an N+1 regression on AWS

## The Tuesday problem

Latency jumped after a deploy. The API still returned 200s, the error panels stayed quiet, and the dashboard showed one obvious symptom: `GET /orders` had gone from about a second to several seconds.

The p99 latency alarm is set at 5 seconds. That is close enough to the bad state that it confirms something is wrong, but it does not tell you what. A slow database call and 500 normal database calls look the same on a latency graph.

This post is a hands-on walkthrough: deploy a healthy version of an orders API, deploy a regression that reads the same data one row at a time, find the fan-out in a trace, name the guilty function with a flame graph, then restore the batch path and prove recovery with numbers.

Every version uses the same application code. One environment variable changes the read strategy.

## What you'll build

An orders API with two Lambda functions and a DynamoDB table. The list route is the one we care about:

```mermaid
flowchart LR
  client[Client] -->|GET /orders?customer=...| api[API Gateway HTTP API]
  api --> fn[API Lambda]
  fn -->|Query ids + BatchGetItem or GetItem| ddb[(DynamoDB orders)]
  fn -. OTLP traces .-> cw[CloudWatch / Transaction Search]
  fn --> logs[CloudWatch Logs]
```

You deploy three states of the same stack:

| Version | `READ_STRATEGY` | Read path with 500 orders | Expected |
|---------|-----------------|---------------------------|----------|
| v1 | `batch` | One Query for ids, then `BatchGetItem` in pages of 100: 6 DynamoDB calls | Fast baseline |
| v2 | `n_plus_one` | One Query for ids, then one `GetItem` per order: 501 DynamoDB calls | Regression |
| v3 | `batch` | Back to 1 Query + 5 `BatchGetItem` calls | Recovery |

The API response does not change. The contract stays the same; only the number of calls behind it changes.

## Prerequisites and cost

You need:

- Terraform 1.6 or newer.
- AWS CLI v2.32 or newer, with credentials for a sandbox project or account you can break.
- Python 3.12 or newer for the local scripts.
- `py-spy` for the local profile fallback.
- An email address if you want budget and alarm notifications.

For the new AWS experience, run `aws login --profile <name>` first. This walkthrough uses `eu-north-1`; confirm your selected Region in AWS Settings > View all projects > Overview > Additional Info > Region.

Install `py-spy` locally. `uv tool install py-spy` works well on machines where `pip install --user` is blocked by PEP 668:

```bash
uv tool install py-spy
# or: python3 -m pip install --user py-spy
```

CloudWatch Profiles was in preview during this run and had **no supported Lambda profiler**. This post does not use CloudWatch Profiles. It labels the local `py-spy` run as the language-native fallback.

Read [cost.md](cost.md) for the pricing model. The short version: two Lambdas, one HTTP API, one on-demand DynamoDB table, CloudWatch Logs, and Transaction Search span ingestion. Transaction Search is enabled per Region and is not scoped to this stack. Use 100% indexing while capturing traces, then turn it down or revert it.

## Step 0: safety before the deploy

From this post's directory, copy the local values and edit them:

```bash
cd post-02-find-the-regression/infra
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars
```

Set `owner`, `alarm_email`, and `aws_region`. Keep `monthly_budget_usd` small. The project is in `eu-north-1` for this example. Every resource gets `project=ops-agent-era`, `post=02`, `owner=<you>`, and `environment=sandbox` tags through the shared label module.

Terraform does not read profiles created by `aws login` (`login_session`). Export temporary credentials before any Terraform command:

```bash
eval "$(aws configure export-credentials --profile <name> --format env)"
```

Run the local checks:

```bash
terraform init -backend=false
../../shared/scripts/enable_transaction_search.sh \
  --apply --region eu-north-1 --index-percentage 100
```

Transaction Search must be on before the OTLP traces endpoint accepts spans. Confirm it is `CloudWatchLogs`:

```bash
../../shared/scripts/enable_transaction_search.sh --status --region eu-north-1
```

Spans can take about ten minutes to become searchable. You can keep going while they arrive.

## Step 1: deploy v1 and establish the baseline

Deploy the batch read path:

```bash
terraform apply -var-file=v1.tfvars
terraform output -raw read_strategy
```

The second command should print `batch`. Capture the API URL and seed 500 orders for the load-test customer:

```bash
export API_URL="$(terraform output -raw api_url)"
../scripts/seed.sh "$API_URL"
```

Seed writes are sequential, so this takes a little time. Then run the list route three times:

```bash
for r in 1 2 3; do
  LABEL="v1-r$r" REQUESTS=100 CONCURRENCY=2 \
    ../scripts/load-test.sh "$API_URL"
done
```

Each run takes about a minute on a normal connection. Open CloudWatch > Dashboards > `ops-era-post02-observability` during the v1 window and capture the dashboard as `results/screenshots/v1-dashboard.png`.

What to look for:

- Every request returns HTTP 200.
- The latency panel stays around a second.
- The API log lines show `route: "GET /orders"` and `status_code: 200`.

Our v1 runs had p50s of `1181.9`, `1315.6`, and `1348.1 ms`. The last run picked up a network-induced tail, which is why the post reports medians and keeps the CSVs rather than hiding the noisy run.

If a run has timeouts or hostname errors, discard it and rerun. A clean baseline matters more than saving a minute.

## Step 2: deploy v2 and reproduce the regression

Switch the read strategy:

```bash
terraform apply -var-file=v2.tfvars
terraform output -raw read_strategy
```

It should print `n_plus_one`. Run the same load:

```bash
for r in 1 2; do
  LABEL="v2-r$r" REQUESTS=100 CONCURRENCY=2 \
    ../scripts/load-test.sh "$API_URL"
done
LABEL=v2-r3 REQUESTS=50 CONCURRENCY=2 \
  ../scripts/load-test.sh "$API_URL"
```

v2 is slow by design: each list request does one Query and then 500 sequential `GetItem` calls. A 100-request run took about six minutes in our session, so the last run was shortened to 50 requests. If you have time, run all three at 100; the shape of the result is the same.

Capture the v2 dashboard and the API log view:

- `results/screenshots/v2-dashboard.png`
- `results/screenshots/v2-logs-200s.png`

For the log view, open CloudWatch > Log groups > `/aws/lambda/ops-era-post02-api` > Logs Insights:

```
fields @timestamp, status_code, duration_ms, route
| filter route = "GET /orders"
| sort @timestamp desc
| limit 50
```

What to look for:

- Still HTTP 200 everywhere. This is a latency regression, not an error regression.
- p50 jumps from about `1.3 s` to about `7 s`.
- The p50 is consistent across runs, even when p99 has occasional client-side outliers.

Our three v2 p50s were `6707.2`, `6961.3`, and `7081.2 ms`. The median is **5.3x** the v1 median.

## Step 3: follow the trace to the 500 reads

Wait for Transaction Search spans to become searchable, then open CloudWatch > X-Ray traces > Traces in `eu-north-1`.

Filter by service `ops-era-post02-api`, pick the v2 time window, and open a `GET /orders` trace. The summary view shows the difference immediately:

| Version | Trace ID | Start (UTC) | Total segments | DynamoDB segments |
|---------|----------|-------------|----------------|-------------------|
| v1 | `1-6b21ccc0-240b3aa124b1fdf30ad84540` | 2026-12-15 23:26:56 | 9 | 6 |
| v2 | `1-6b21d281-544e543e583bda5d78415918` | 2026-12-15 23:51:29 | 504 | 501 |
| v3 | `1-6b21de3f-134304bb512ce70604f63f12` | 2026-12-16 00:41:35 | 9 | 6 |

The v1 and v3 counts are six DynamoDB spans: one Query plus five `BatchGetItem` pages. The v2 trace has 501: one Query plus 500 `GetItem` calls.

Capture the zoomed v2 view showing the repeated `GetItem` spans as `results/screenshots/v2-trace-getitem-zoom.png`. This is the key frame:

![v2 trace with repeated GetItem spans](results/screenshots/v2-trace-getitem-zoom.png)

The trace tells you **what** the request is doing. It does not name the Python function. For that, you need a profile.

## Step 4: profile the function

CloudWatch Profiles cannot profile Lambda here: it is preview-only and has no supported Lambda profiler. Do not capture a fake "CloudWatch Profiles" screenshot for this stack.

Instead, run `py-spy` locally against the same shared application code while it calls the deployed table. Set `AWS_PROFILE` to a profile with access to the stack, or export credentials first and point the script at the matching profile.

Record the healthy batch path:

```bash
AWS_PROFILE=<name> READ_STRATEGY=batch \
  OUTPUT="$PWD/../results/screenshots/flamegraph-batch.svg" \
  ../scripts/profile-local.sh
```

Then record the N+1 path. One 500-order iteration is enough to see the frame; use `PROFILE_ITERATIONS=1` to keep it quick:

```bash
AWS_PROFILE=<name> READ_STRATEGY=n_plus_one PROFILE_ITERATIONS=1 \
  OUTPUT="$PWD/../results/screenshots/flamegraph-n_plus_one.svg" \
  ../scripts/profile-local.sh
```

Open both SVGs in a browser:

- [flamegraph-batch.svg](results/screenshots/flamegraph-batch.svg)
- [flamegraph-n_plus_one.svg](results/screenshots/flamegraph-n_plus_one.svg)

The batch flame graph spends its time in `BatchGetItem`. The N+1 flame graph shows the wide `_list_orders_n_plus_one` / `get_order` frame.

The code is `shared/app/common/db.py`:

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

That loop is the regression: one request, one `get_order` call per id. The trace gave the shape; the profile gave the function name.

Local `py-spy` runs outside the request path and was not enabled inside Lambda. It is a fallback for identifying the function, not a production overhead measurement.

## Step 5: deploy v3 and confirm recovery

Switch back to batch hydration:

```bash
terraform apply -var-file=v3.tfvars
terraform output -raw read_strategy
```

It should print `batch`. Run the same three load tests:

```bash
for r in 1 2 3; do
  LABEL="v3-r$r" REQUESTS=100 CONCURRENCY=2 \
    ../scripts/load-test.sh "$API_URL"
done
```

Capture the recovered dashboard as `results/screenshots/v3-dashboard-recovery.png` and a `GET /orders` trace as `results/screenshots/v3-trace-batch-restored.png`.

What to look for:

- p50 returns to about `1.3 s`.
- The trace returns to one Query plus five `BatchGetItem` pages.
- Every request is still HTTP 200.

The fix is `_list_orders_batch` in the same file: it takes the same ids, chunks them into groups of 100, calls `BatchGetItem`, and follows `UnprocessedKeys`. No API contract change, no new table, no client changes.

## Results

![Latency by version](results/screenshots/latency-v1-v2-v3.png)

Median across three runs:

| Version | Median p50 (ms) | Median p99 (ms) | Read shape |
|---------|-----------------|-----------------|------------|
| v1 | 1315.6 | 5900.5 | Query + 5 BatchGetItem |
| v2 | 6961.3 | 8988.1 | Query + 500 GetItem |
| v3 | 1271.2 | 3847.7 | Query + 5 BatchGetItem |

The v2 median p50 is **5.3x** the v1 median p50. v3 is within **3.4%** of the v1 median p50. Full per-run numbers, trace IDs, and caveats are in [results/README.md](results/README.md).

## What went wrong in the investigation

The dashboard was not useless; it was only a symptom view. It showed the latency jump and later confirmed recovery. It could not distinguish one slow database call from hundreds of normal ones.

The alarm is also not a root-cause tool. Its threshold is 5,000 ms p99, which sits close to the regression itself. A better threshold comes from the healthy baseline, not from the bad state you are trying to catch.

Two data-quality issues are recorded rather than hidden:

- `v1-r3` had a network-induced p99 tail. The comparison uses p50, which stayed stable.
- `v2-r3` used 50 requests instead of 100 because each full v2 run took about six minutes. Its p50 agreed with the full runs.

The local N+1 profile was also affected by unstable local connectivity. The saved SVG contains the `_list_orders_n_plus_one` / `get_order` frames, and the batch profile has the full 20-iteration run. If your local network drops calls to DynamoDB, use fewer profile iterations, or run the profile from a stable network or an in-AWS driver.

## Troubleshooting

**Terraform says it found no credentials.** A `login_session` profile is not read by Terraform. Run:

```bash
eval "$(aws configure export-credentials --profile <name> --format env)"
```

Then run Terraform again.

**Traces are missing.** Confirm Transaction Search status is `CloudWatchLogs`, not `XRay`. Spans may take about ten minutes to appear. Check that you are filtering the right Region and service, and use a custom time range around the load test.

**Load tests fail with DNS or TLS errors.** Discard that CSV and rerun. A clean run should have only HTTP 200 rows. Do not mix partial runs into the results.

**`py-spy` is not found or `pip install --user` is blocked.** Use `uv tool install py-spy`, then make sure `~/.local/bin` is on `PATH`.

**The N+1 profile takes too long.** It does 500 sequential reads per iteration. Set `PROFILE_ITERATIONS=1`; one request is enough to see the wide `get_order` frame.

**The list route is empty.** Seed the data first with `../scripts/seed.sh "$API_URL"`, and keep `CUSTOMER=cust-regression` consistent between seed, load test, and profile.

## Preview and `VERIFY` notes

- CloudWatch Profiles was preview-only with no supported Lambda profiler during this run. Do not claim it was used for Lambda.
- Transaction Search is per Region. Enable it before sending traces and revert it when finished unless you want to keep it for other workloads.
- The ADOT layer version is derived from the Region in Terraform. Re-check the layer version before publishing a fresh run.
- The local `py-spy` fallback measures the same Python code path, not the Lambda execution environment. Label it that way.

## Cleanup and cost

Destroy the stack and revert the account-level tracing setting:

```bash
../scripts/teardown.sh --yes
../../shared/scripts/enable_transaction_search.sh \
  --revert --region eu-north-1 --yes
```

Then check the bill against the period:

```bash
python3 ../../shared/scripts/cost_report.py \
  --start 2026-12-14 --end 2026-12-17
```

Our teardown destroyed 21 Terraform resources. Transaction Search returned to `XRay` with status `ACTIVE`, and no `ops-era-post02` Lambda, table, alarm, dashboard, or log group remained.

Cost Explorer reported `$0.00` tagged and `$0.00` whole-account for the reported days (2026-12-14 to 2026-12-15). The 2026-12-16 usage was still inside the Cost Explorer lag window at query time. A `$0.00` result is not proof the run was free: credits, free tier, and reporting lag can hide small charges. See [cost.md](cost.md).

## Takeaways

- Dashboards show the symptom. Traces show the shape. Profiles name the function.
- An N+1 regression can be invisible to error monitoring and still multiply latency and cost.
- Seed enough data to reveal the shape. With 50 orders, 50 extra reads is a small problem; with 500, it is a 5x problem.
- A one-variable deploy switch is enough to reproduce and revert a regression without a code fork.
- Set alarms from the healthy baseline, not from the latency you are trying to catch.

## Evidence

Screenshots, flame graphs, CSVs, trace IDs, and the full run log are in [results/](results/README.md). The checklist is complete; the caveats about `v2-r3`, CPU percentage, and time-to-root-cause are recorded there.
