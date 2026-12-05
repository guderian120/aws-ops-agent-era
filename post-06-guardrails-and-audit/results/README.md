# Post 6 results

> Status: no measurements yet.

## Capture list

- Config compliance dashboard before and after each violation.
- Time from violation to detection and from detection to remediation.
- CloudTrail event for the violation and for the remediation.
- Config cost for the test period.
- The remediation role and its permissions.

## Method

Create one violation at a time. Record the timestamp when the violating API call succeeds. Then record when Config shows noncompliant and when the remediation finishes. Do not mix scenarios in one time window, or the audit trail gets hard to read.

## Tables

| Scenario | Created at | Detected at | Remediated at | Detection delay | Remediation delay |
|----------|------------|-------------|---------------|-----------------|-------------------|
| Public S3 bucket | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Unencrypted resource | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Missing tags | `<fill>` | `<fill>` | n/a | `<fill>` | n/a |

| Metric | Value |
|--------|-------|
| Resources evaluated | `<fill>` |
| Rules evaluated | `<fill>` |
| Config cost for test period | `<fill>` |
| Remediation runs | `<fill>` |

A passing rule is not a compliance certification. Say that in the post.
