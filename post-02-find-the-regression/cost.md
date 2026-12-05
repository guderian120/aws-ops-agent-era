# Post 2 cost

> Measured cost: `<fill after run>`. Nothing has been deployed yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| Lambda | Invocations and GB-seconds for v1, v2, v3 load tests |
| CloudWatch profiles (preview) | Preview pricing and limits. `VERIFY` |
| CloudWatch Transaction Search / X-Ray | Span ingestion and indexing |
| CloudWatch Logs | Log ingestion and storage |
| DynamoDB | Reads. v2 is deliberately read-heavy |
| API Gateway | Requests during load tests |

## Safety

Keep load tests to a few hundred requests. Apply the budget from Post 1 first. Scope Transaction Search indexing to a low percentage. Destroy the stack when finished.

## Pricing sources

- Lambda: https://aws.amazon.com/lambda/pricing/
- CloudWatch: https://aws.amazon.com/cloudwatch/pricing/
- X-Ray: https://aws.amazon.com/xray/pricing/
- DynamoDB: https://aws.amazon.com/dynamodb/pricing/

## Measured cost

| Item | Value | Source |
|------|-------|--------|
| Period | `<fill>` | Cost Explorer |
| Tagged spend | `<fill>` | `shared/scripts/cost_report.py` |
| Profiling cost | `<fill>` | preview billing or estimate |
| Total | `<fill>` | Cost Explorer |

Record the number of invocations per version, because v2's N+1 reads change both DynamoDB and Lambda cost.
