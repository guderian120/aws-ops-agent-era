# Shared scripts

All scripts are dependency-light: `load_test.py` and `cost_report.py` use the
Python standard library plus `boto3` (already in the Lambda runtime and in the
local workspace); the shell scripts use `awscli` v2.

| Script | Purpose |
|--------|---------|
| `load_test.py` | Concurrency-driven load test with p50/p90/p95/p99 and optional per-request CSV. |
| `cost_report.py` | Cost Explorer report filtered by the `project` cost-allocation tag. |
| `teardown.sh` | Generic `terraform destroy` wrapper for a post folder. |
| `enable_transaction_search.sh` | Enable / inspect / revert CloudWatch Transaction Search. |

## Examples

```bash
# 100 orders, 2 at a time, write raw latencies
# Post 1 uses 2 because the project account has a Lambda concurrency quota of 5.
python3 shared/scripts/load_test.py \
  --url "$API_URL" \
  --requests 100 --concurrency 2 \
  --output post-01-instrument-from-zero/results/baseline.csv \
  --label baseline

# What did the tagged demo cost this month?
python3 shared/scripts/cost_report.py --start 2026-12-01 --end 2026-12-08

# Turn on Transaction Search (one-time per Region)
shared/scripts/enable_transaction_search.sh --apply --region eu-north-1

# Show current status
shared/scripts/enable_transaction_search.sh --status --region eu-north-1
```

## Notes

- Cost Explorer tag filters only work after the cost-allocation tag is
  activated, and data lags by about 24 hours. Use `--no-tag-filter` while
  waiting.
- Transaction Search is enabled per Region. Enabling it changes span ingestion
  and billing for that Region; read the pricing page before you apply it.
- `teardown.sh` prompts unless you pass `--yes`. Always run it when a post is
  finished.
