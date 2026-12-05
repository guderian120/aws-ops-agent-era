# Five Access Denied errors, two ways to debug them

*Part 4 of 7. Status: scaffolded. IAM Access Troubleshooter was announced on 2026-11-17; verify its scope and availability before building.*

## The question

How much time does IAM Access Troubleshooter save compared with the manual approach?

## The five scenarios

1. A missing action in an identity-based policy.
2. An explicit deny from a service control policy. This needs AWS Organizations; mark it optional if you cannot set one up.
3. A permissions boundary that blocks an otherwise allowed action.
4. A resource-based policy mismatch, for example an S3 bucket policy or cross-account access.
5. A KMS key policy that does not allow the role.

## Method

Manual baseline: read the error, check CloudTrail, review the policies, use the IAM policy simulator, iterate. Time each scenario.

Troubleshooter: start from the same place, only the error message. Record whether it found the correct cause, how specific the suggestion was, and whether the suggested fix followed least privilege.

To reduce memory bias, reverse the order for some scenarios or wait a day between methods. Say which you did.

## Preview risk and `VERIFY`

Confirm what the troubleshooter analyzes (identity policies, SCPs, permissions boundaries, resource policies, session policies, KMS key policies), the permissions it needs, supported regions, cost, and limits.

## Planned layout

```
post-04-debugging-access-denied/
  README.md
  infra/            # one module per scenario
  scenarios/        # create and revert scripts
  results/          # timings, raw errors, final policies
  cost.md
```

## Definition of done

- [ ] Five scenarios, or a clear explanation for fewer.
- [ ] Both methods timed.
- [ ] Final policies are least privilege.
- [ ] Suggested fixes reviewed, not pasted.
- [ ] Cost recorded and resources destroyed.

Next: [Where did this bill come from?](../post-05-cost-operations/README.md).
