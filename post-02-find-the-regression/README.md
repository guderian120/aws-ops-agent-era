# The deploy that made everything 3x slower, and the flame graph that found it

*Part 2 of 7. Status: infra and app ready; measurements depend on your deploy.*

## The question

Latency doubled after Tuesday's deploy. No errors, no alarms, no red dashboards. Where do you start?

## What changed

The service is the same shared app as Post 1. The read path switches with one environment variable:

| Version | `READ_STRATEGY` | Read path | Expected |
|---------|-----------------|-----------|----------|
| v1 | `batch` | One Query for ids, then one `BatchGetItem` | Fast baseline |
| v2 | `n_plus_one` | One Query for ids, then one `GetItem` per order | Regression |
| v3 | `batch` | Back to batch hydration | Fixed |

The response shape is unchanged. With 500 seeded orders, v2 turns one list request into one Query plus 500 `GetItem` calls. That is enough to show the slow span and the wide flame-graph frame without changing the API contract.

## Preview status

CloudWatch Profiles is in preview. Before building or publishing, confirm the current supported compute types and Regions. As of 2026-12-08, CloudWatch Profiles has **no supported Lambda profiler**. This post therefore uses `py-spy` on the same shared Python code as the language-native fallback, and labels it that way. If you have a supported compute environment and preview access, use CloudWatch Profiles there and keep the same before/after measurement shape.

Do not claim CloudWatch Profiles was used for Lambda. It was not.

## Walkthrough

1. Deploy v1, seed 500 orders, and measure the healthy list route.
2. Deploy v2 and show the latency regression.
3. Open a v2 trace and find the repeated `dynamodb.get_item` spans.
4. Record a local `py-spy` flame graph before and after; point at the wide `list_orders` / `get_order` frames.
5. Deploy v3 and confirm latency returns to baseline.
6. Fill the results table and record the preview fallback.

## Run it

From `post-02-find-the-regression/infra`:

```bash
# Copy the local values and edit owner/email/budget before applying.
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars

# `aws login` profiles use login_session, which Terraform does not read.
eval "$(aws configure export-credentials --profile <name> --format env)"

terraform init -backend=false

# Transaction Search must be on before traces are accepted.
../../shared/scripts/enable_transaction_search.sh --apply --region eu-north-1 --index-percentage 100

terraform apply -var-file=v1.tfvars
export API_URL="$(terraform output -raw api_url)"
../scripts/seed.sh "$API_URL"

LABEL=v1-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
LABEL=v1-r2 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
LABEL=v1-r3 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
```

Deploy the regression and repeat:

```bash
terraform apply -var-file=v2.tfvars

LABEL=v2-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
LABEL=v2-r2 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
LABEL=v2-r3 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
```

The seed data stays in place. If you reapply `v1.tfvars` or `v3.tfvars`, the API URL and table stay the same.

Record the fallback profile:

```bash
pip install --user py-spy
AWS_PROFILE=<name> READ_STRATEGY=n_plus_one ../scripts/profile-local.sh
```

Then deploy v3 and measure the recovery:

```bash
terraform apply -var-file=v3.tfvars

LABEL=v3-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
LABEL=v3-r2 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
LABEL=v3-r3 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh "$API_URL"
```

Revert Transaction Search indexing to 1% after the trace and profile screenshots:

```bash
../../shared/scripts/enable_transaction_search.sh --apply --region eu-north-1 --index-percentage 1
```

## What to capture

- v1 and v2 trace timelines, with the repeated `dynamodb.get_item` spans visible.
- `py-spy` flame graphs for v1 and v2, with the wide frame called out.
- Latency CSV for v1, v2, and v3, three runs each.
- The v3 recovery run.
- Actual cost in `cost.md`.

Store screenshots and flame graphs under `results/screenshots/`.

## Definition of done

- [ ] Regression is reproducible with measured numbers.
- [ ] The offending function is identified from the profile, not guessed.
- [ ] Preview status is labelled clearly.
- [ ] Overhead is measured.
- [ ] Results repeated at least three times.
- [ ] Cost recorded and resources destroyed.

## Cost and cleanup

Read [cost.md](cost.md). The stack is small: two Lambdas, one HTTP API, one on-demand DynamoDB table, CloudWatch Logs, and traces. v2's N+1 reads are the cost driver to watch.

```bash
../scripts/teardown.sh --yes
../../shared/scripts/enable_transaction_search.sh --revert --region eu-north-1
python3 ../../shared/scripts/cost_report.py --start 2026-12-01 --end 2026-12-08
```

Transaction Search is per-Region and is not scoped to this stack alone.
