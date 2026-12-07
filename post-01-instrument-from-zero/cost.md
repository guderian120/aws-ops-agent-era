# Post 1 cost

> **Measured cost: $0.00 tagged spend.** `cost_report.py` returned $0.00 for
> `project=ops-agent-era` after teardown. Cost Explorer lags by about 24 hours,
> and tag filters only work after the tag is activated in Billing, so treat this
> as a tagged-spend snapshot, not a complete account total.

## What this stack can charge for

| Service | What runs | Cost driver |
|---------|-----------|-------------|
| AWS Lambda | 2 functions, 512 MB, 100-200 requests per run | Invocations + GB-seconds |
| API Gateway (HTTP API) | 3 routes, `$default` stage | Requests |
| DynamoDB | On-demand table + GSI, PITR off | Write/read request units + storage |
| CloudWatch Logs | Lambda logs, 7-day retention | Ingestion + storage |
| CloudWatch Transaction Search | Spans ingested + indexed | Span ingestion, indexing % |
| X-Ray | Trace segments | Segment storage/retrieval (if applicable) |
| SNS | Email alarm/budget notifications | Notifications |
| AWS Budgets | One monthly cost budget | Free |
| Data transfer | API responses, OTLP export | Outbound data |

## Pricing sources

- Lambda: https://aws.amazon.com/lambda/pricing/
- API Gateway: https://aws.amazon.com/api-gateway/pricing/
- DynamoDB: https://aws.amazon.com/dynamodb/pricing/
- CloudWatch (logs, metrics, Transaction Search): https://aws.amazon.com/cloudwatch/pricing/
- X-Ray: https://aws.amazon.com/xray/pricing/
- SNS: https://aws.amazon.com/sns/pricing/
- Budgets: https://aws.amazon.com/aws-cost-management/aws-budgets/pricing/

## Rough model

```
lambda_cost  = requests / 1_000_000 * request_price
             + gb_seconds * gb_second_price

api_cost     = requests / 1_000_000 * http_api_request_price

ddb_cost     = write_units * wru_price + read_units * rru_price
             + storage_gb * storage_price

logs_cost    = ingested_gb * ingestion_price + stored_gb_month * storage_price

trace_cost   = ingested_spans * span_price
             + indexed_spans * indexed_span_price
```

Fill the variables from your own run. For the traces line, note that Transaction
Search is **per-Region**, so its cost is not scoped to this stack alone.

## Cost safety checklist

- [ ] `alarm_email` set and monthly budget applied before the first deploy.
- [ ] Budget alerts at 50/80/100%.
- [ ] `monthly_budget_usd` small (default 25).
- [x] Load tests kept to a few hundred requests.
- [x] Transaction Search paused or reverted after the post if you do not need it.
- [x] `teardown.sh` run at the end.
- [x] Cost Explorer report captured for `project=ops-agent-era`.

## Measured cost table

| Item | Value | Source |
|------|-------|--------|
| Period | 2026-12-01 to 2026-12-08 | `cost_report.py` |
| Tagged spend | $0.00 | `shared/scripts/cost_report.py` (`project=ops-agent-era`) |
| Untagged/shared spend | $0.00 whole-account total | `cost_report.py --no-tag-filter` |
| Total for the post | $0.00 reported | Cost Explorer |
| Remaining resources after teardown | none detected | Lambda, DynamoDB, API Gateway, and Logs checks |

Teardown check found no Post 1 Lambda functions, DynamoDB tables, HTTP APIs, or
Lambda log groups. Transaction Search was reverted to `XRay` and was still
`PENDING` when checked; confirm it reaches `ACTIVE`.

A whole-account report for the same period also totaled $0.00. That can reflect
credits, free-tier coverage, or Cost Explorer lag; do not claim the stack was
free.

Cost Explorer data lags by about 24 hours and cost-allocation tag filters only
work after the tag is activated in Billing.
