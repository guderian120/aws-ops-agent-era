# Post 7 cost

> Measured cost: `<fill after run>`. Nothing has been deployed yet.

## What can charge

| Service | Cost driver |
|---------|-------------|
| Amazon Bedrock (Ergo) | Input, output, cache read, and cache write tokens |
| AWS Lambda | Triage function invocations and GB-seconds |
| CloudWatch Logs | Function logs and invocation logs, if enabled |
| Amazon Bedrock Guardrails | Text units evaluated, if enabled |
| Amazon S3 | Invocation log delivery, if enabled |
| Data transfer | Outbound responses and log delivery |

## Ergo on-demand prices

Per million tokens, verified on 2026-12-05:

| Inference option | Input | Output | Cache read | Cache write (30 min) |
|------------------|-------|--------|------------|----------------------|
| Global cross-region | $1.00 | $3.00 | $0.03 | $1.25 |
| US cross-region | $1.10 | $3.30 | $0.033 | $1.375 |

Standard, Flex, and Batch tiers use the same rates. Turbo mode is a limited preview and its pricing is not announced, so do not include it in the measured table.

## Cost per incident

```
cost_per_incident =
  input_tokens / 1e6 * input_price
  + output_tokens / 1e6 * output_price
  + cache_read_tokens / 1e6 * cache_read_price
  + cache_write_tokens / 1e6 * cache_write_price
```

Use the usage returned by the model response. `CountTokens` is not supported for this model.

## Pricing sources

- Ergo pricing: https://aws.amazon.com/products/ergo/pricing/
- Bedrock pricing: https://aws.amazon.com/bedrock/pricing/
- Lambda: https://aws.amazon.com/lambda/pricing/
- CloudWatch: https://aws.amazon.com/cloudwatch/pricing/
- Guardrails: `VERIFY current Bedrock Guardrails pricing`
- S3: https://aws.amazon.com/s3/pricing/

## Cost safety checklist

- [ ] Budget from Post 1 applied before the first model call.
- [ ] Request count capped at the fixture set size.
- [ ] `maxTokens` set low enough for a short triage answer.
- [ ] Prompt caching used for the repeated system prompt and runbook.
- [ ] Invocation logging off unless the post needs it, and no sensitive data if it is on.
- [ ] Cost per incident calculated from returned usage, not estimated.
- [ ] Stack destroyed and model usage checked in Cost Explorer after the lag.

## Measured cost table

| Item | Value | Source |
|------|-------|--------|
| Incidents run | `<fill>` | eval script |
| Input tokens, total | `<fill>` | response usage |
| Output tokens, total | `<fill>` | response usage |
| Cache read tokens, total | `<fill>` | response usage |
| Cache write tokens, total | `<fill>` | response usage |
| Median cost per incident | `<fill>` | calculation |
| Total Bedrock spend | `<fill>` | Cost Explorer |
| Total post spend | `<fill>` | Cost Explorer |
