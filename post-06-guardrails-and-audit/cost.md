# Post 6 cost

> Measured cost: `<fill after run>`. Nothing has been deployed yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| AWS Config | Configuration items recorded, rule evaluations, conformance pack evaluations |
| Systems Manager Automation | Remediation runs |
| CloudTrail | Trail and event storage. Data events add cost. |
| S3 | Test buckets and delivery bucket |
| SNS | Notifications |

Config pricing grows with the number of resource types recorded and rules evaluated. Scope the recorder to the resources in this post instead of recording everything.

## Safety

Keep the remediation role least privilege. Test in the sandbox. Do not auto-remediate anything in a production account. Destroy the stack and check for the Config delivery bucket.

## Pricing sources

- AWS Config: https://aws.amazon.com/config/pricing/
- Systems Manager: https://aws.amazon.com/systems-manager/pricing/
- CloudTrail: https://aws.amazon.com/cloudtrail/pricing/
- S3: https://aws.amazon.com/s3/pricing/

## Measured cost

| Scenario | Detection time | Remediation time | Config cost | Notes |
|----------|----------------|------------------|-------------|-------|
| Public S3 bucket | `<fill>` | `<fill>` | `<fill>` | auto-remediated |
| Unencrypted resource | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Missing tags | `<fill>` | n/a | `<fill>` | notify only |
| Total for test period | - | - | `<fill>` | `<fill>` |
