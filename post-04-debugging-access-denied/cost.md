# Post 4 cost

> Measured cost: `<fill after run>`. Nothing has been deployed yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| IAM | Free |
| IAM Access Troubleshooter | `VERIFY cost and availability` |
| CloudTrail | Management events are cheap or free in most setups. Data events are not. |
| S3 | Test buckets and requests |
| KMS | Key storage and requests |
| AWS Organizations | Free, but requires an organization. The SCP scenario is optional. |

## Safety

Create and revert each scenario with scripts. Do not leave test roles or broad policies behind. Use a sandbox account, especially for the SCP scenario.

## Pricing sources

- CloudTrail: https://aws.amazon.com/cloudtrail/pricing/
- KMS: https://aws.amazon.com/kms/pricing/
- S3: https://aws.amazon.com/s3/pricing/
- Access Troubleshooter: `VERIFY current docs`

## Measured cost

| Scenario | Manual time | Troubleshooter time | Infra cost | Notes |
|----------|-------------|---------------------|------------|-------|
| Missing action | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| SCP deny | `<fill>` | `<fill>` | `<fill>` | optional |
| Permissions boundary | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Resource policy | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| KMS key policy | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
