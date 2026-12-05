# Post 3 cost

> Measured cost: `<fill after run>`. Nothing has been deployed yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| AWS Ops Agent | Pricing model and preview status must be verified |
| Lambda, DynamoDB, API Gateway | Incident load and injected failures |
| CloudWatch Logs, metrics, traces | Investigation data |
| CloudWatch Omni | Feature availability and pricing must be verified |

## Safety

Use the sandbox account. Give the agent least privilege. Cap the incident load. Track the agent's usage cost if the console exposes it. If pricing is not published, say so and record what you can measure.

## Pricing sources

- Ops Agent: `VERIFY current pricing page`
- CloudWatch: https://aws.amazon.com/cloudwatch/pricing/
- Lambda: https://aws.amazon.com/lambda/pricing/
- DynamoDB: https://aws.amazon.com/dynamodb/pricing/

## Measured cost

| Scenario | Runs | Agent cost | Infra cost | Notes |
|----------|------|------------|------------|-------|
| Bad configuration | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Resource limit | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Slow dependency | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Total | - | `<fill>` | `<fill>` | - |
