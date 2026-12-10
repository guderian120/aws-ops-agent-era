# Post 2 cost

> Measured cost: `$0.00` tagged and `$0.00` whole account for 2026-12-01 to
> 2026-12-09. A short smoke run was deployed and destroyed; local network errors
> invalidated the latency samples, so no performance numbers are published yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| Lambda | Invocations and GB-seconds for v1, v2, v3 load tests |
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

| Item | Value | Source |
|------|-------|--------|
| Period | 2026-12-01 to 2026-12-09 | Cost Explorer |
| Tagged spend | `$0.00` | `shared/scripts/cost_report.py` |
| Profiling cost | `local py-spy; no AWS charge` | local run |
| Total | `$0.00` | `cost_report.py --no-tag-filter` |

A tagged `$0.00` result is not proof the run was free. Credits, free tier, and
Cost Explorer lag can all hide a small charge. The smoke run was destroyed
before the report, and the account total still showed `$0.00` for the period.

Record the number of invocations per version, because v2's N+1 reads change both
DynamoDB and Lambda cost.
