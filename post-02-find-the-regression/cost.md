# Post 2 cost

> Measured cost: `$0.00` tagged and `$0.00` whole account for the reported days
> (2026-12-14 to 2026-12-15). The final load runs happened on 2026-12-16 UTC, which
> was still inside the Cost Explorer lag window at query time. The Post 2 stack
> was destroyed and Transaction Search was reverted to X-Ray on 2026-12-16.

## What can charge

| Service | Cost driver |
|---------|-------------|
| Lambda | Invocations and GB-seconds for v1, v2, v3 load tests and seeding |
| CloudWatch Transaction Search / X-Ray | Span ingestion and indexing |
| CloudWatch Logs | Log ingestion and storage |
| DynamoDB | Reads. v2 is deliberately read-heavy |
| API Gateway | Requests during load tests |
| `py-spy` | Local process only; no AWS charge |

## Safety

Keep load tests to a few hundred requests. Apply the budget from Post 1 first.
Scope Transaction Search indexing to a low percentage. Destroy the stack when
finished.

CloudWatch Profiles is in preview and does not support Lambda. This post uses
`py-spy` locally, so there is no Profiles line item to reconcile. If you use
CloudWatch Profiles on a supported compute type, add its preview pricing and
mark it `VERIFY`.

## Pricing sources

- Lambda: https://aws.amazon.com/lambda/pricing/
- CloudWatch: https://aws.amazon.com/cloudwatch/pricing/
- X-Ray: https://aws.amazon.com/xray/pricing/
- DynamoDB: https://aws.amazon.com/dynamodb/pricing/

## Measured cost

Query run on 2026-12-16:

```bash
python3 shared/scripts/cost_report.py --start 2026-12-14 --end 2026-12-17
python3 shared/scripts/cost_report.py --start 2026-12-14 --end 2026-12-17 \
  --no-tag-filter
```

| Item | Value | Source |
|------|-------|--------|
| Period queried | 2026-12-14 to 2026-12-16 (end exclusive) | Cost Explorer |
| Tagged spend | `$0.00` | `shared/scripts/cost_report.py` |
| Whole-account spend | `$0.00` for 2026-12-14 and 2026-12-15 groups | `--no-tag-filter` |
| Profiling cost | `local py-spy; no AWS charge` | local run |
| Recorded load-test requests | 850 (300 v1, 250 v2, 300 v3) | CSVs in `results/` |
| Teardown | 21 Terraform resources destroyed | `terraform destroy` |
| Transaction Search | Reverted to X-Ray; resource policy removed | `enable_transaction_search.sh --revert` |

Cost Explorer returned no `2026-12-16` group yet. A `$0.00` result is not proof
the run was free: credits, free tier, and reporting lag can hide a small charge.
The v2 N+1 path is the main thing to watch: every list request adds roughly 500
DynamoDB reads.
