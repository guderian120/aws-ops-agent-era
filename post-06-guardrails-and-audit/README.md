# Prove it: detecting and auto-fixing config drift with AWS Config and CloudTrail

*Part 6 of 7. Status: scaffolded. Managed conformance packs were announced on 2026-11-17; verify what they include and how they are deployed.*

## The question

An auditor asks you to prove nothing public was exposed last month. Can you?

## Scenarios

1. A public S3 bucket. Detect it and auto-remediate by blocking public access.
2. An unencrypted resource, for example an S3 bucket or EBS volume. Detect and remediate or flag.
3. A resource missing required tags. Detect and notify.
4. Optional: an agent or role action captured in CloudTrail, shown as an audit trail.

## Plan

1. Deploy Config with a scoped recorder and delivery channel.
2. Deploy managed rules or a managed conformance pack, and compare the two if time allows.
3. Create each violation on purpose.
4. Time detection and remediation.
5. Show the CloudTrail event for the violation and for the remediation.
6. Record Config cost for the test period.

## Preview risk and `VERIFY`

Confirm Config rule types, remediation through Systems Manager Automation, conformance pack contents, regional support, and pricing. Config can get expensive when it records many resource types and evaluates many rules, so scope the recorder.

Optional agent-related audit features are preview or gated. Only include them if you have access, and label them.

## Planned layout

```
post-06-guardrails-and-audit/
  README.md
  infra/            # config, rules, remediation, notifications
  scenarios/        # create and revert scripts
  results/          # compliance screenshots, timings, CloudTrail events
  cost.md
```

## Definition of done

- [ ] At least three violations detected.
- [ ] At least one auto-remediated, with the audit trail shown.
- [ ] Config cost recorded.
- [ ] Remediation role is least privilege and its risks are explained.
- [ ] Preview features labelled.
- [ ] Resources destroyed.

Next: [Amazon Ergo on Bedrock](../post-07-amazon-ergo/README.md).
