# Post 5 cost

> Measured cost: `<fill after run>`. Nothing has been deployed yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| Amazon Bedrock | Input and output tokens for the summarizing call |
| Lambda, API Gateway, DynamoDB | Spike load |
| Cost Explorer | Free |
| AWS Budgets | Free |
| Cost Anomaly Detection | Per monitor. `VERIFY current pricing` |
| CloudWatch Logs | Injection and load test logs |

## Safety

Set a hard budget before the spike test. Keep the Bedrock call small and use a cheap model. The Bedrock feature is off by default in the app. Cap the spike script.

## Pricing sources

- Bedrock: https://aws.amazon.com/bedrock/pricing/
- Cost Anomaly Detection: `VERIFY on the AWS Cost Management pricing page`
- Lambda: https://aws.amazon.com/lambda/pricing/
- DynamoDB: https://aws.amazon.com/dynamodb/pricing/

## Measured cost

| Item | Value | Source |
|------|-------|--------|
| Total tagged spend | `<fill>` | Cost Explorer |
| Bedrock tokens in | `<fill>` | usage report |
| Bedrock tokens out | `<fill>` | usage report |
| Cost per request, config A | `<fill>` | calculation |
| Cost per request, config B | `<fill>` | calculation |
| Anomaly monitor cost | `<fill>` | billing |

Pull model prices from the official page on the day you run the test and cite the date.
