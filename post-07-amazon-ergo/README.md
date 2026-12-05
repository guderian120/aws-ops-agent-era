# Amazon Ergo on Bedrock: when a faster, cheaper model changes the ops math

*Part 7 of 7. Status: scaffolded. Amazon Ergo 1.0 is generally available on Amazon Bedrock as of December 1, 2026. Turbo mode is a limited preview, so it stays out of measured claims.*

## The question

A new model claims more than 400 output tokens per second and $1 per million input tokens. Does that reduce the cost of an actual task, or just the price of a token? And what do you have to operate around to use it safely?

## What Ergo is

Verified from the Bedrock model card and the Ergo pricing page on 2026-12-05:

- Amazon Ergo-1.0 is an open-weight model for agentic coding and professional work.
- It is a mixture-of-experts transformer with 1.1 trillion total parameters and 55 billion active per token.
- The context window is 1 million tokens. Maximum output is 128K tokens. Knowledge cutoff is May 2026.
- Input and output are text only. It cannot read images, screenshots, or diagrams.
- On Bedrock it runs at more than 400 output tokens per second.
- Global cross-region inference costs $1.00 per million input tokens and $3.00 per million output tokens. Cache reads are $0.03 and 30-minute cache writes are $1.25.
- US cross-region inference costs $1.10 input, $3.30 output, $0.033 cache read, and $1.375 cache write.
- Standard, Flex, and Batch tiers use the same rates.
- Model IDs are `amazon.ergo-1.0`, `us.amazon.ergo-1.0`, and `global.amazon.ergo-1.0`. In-region inference is not supported.
- On Bedrock it runs with zero data retention and zero operator access, and your data is not used to train models.
- The weights are on Hugging Face under the Amazon Ergo Open-Weights License. You can self-host with vLLM or SGLang.

## What this post will build

A triage function that turns an alarm and a short log excerpt into structured JSON:

```json
{
  "likely_cause": "string",
  "next_query": "string",
  "confidence": "low | medium | high",
  "owner": "string"
}
```

The function reuses the Post 1 stack and the same logging and tracing patterns. The model call goes through the Bedrock Converse API with a cross-region inference profile. Model access, IAM, timeouts, token caps, and schema validation are explicit parts of the build.

## What this post will measure

- Total latency and time to first token for 20 to 30 synthetic incidents.
- Input tokens, output tokens, cache reads, and cache writes per incident.
- Cost per incident using the published rates on the run date.
- Correctness against a hand-written expected cause, scored as correct, partial, or wrong.
- Schema validity rate for the structured output.
- Throttle and error rate under a small, capped load.
- The difference between `global.amazon.ergo-1.0` and `us.amazon.ergo-1.0`.
- The effect of prompt caching on a repeated system prompt and runbook.
- Standard versus Batch for offline triage, if Batch is available in the account.

## Operational constraints to verify

- In-region inference is not supported. The function must run in a source region for the chosen profile. For US Geo that means `us-east-1`, `us-east-2`, `us-west-1`, or `us-west-2`. The model card lists `us-east-2` as the destination for all four.
- Cross-region inference needs IAM permission on the inference profile and on the underlying model in the destination Regions. Confirm the exact policy before publishing.
- `CountTokens` is not supported. Get token counts from the response usage, not from an estimate.
- Knowledge Bases are not supported. Retrieval has to be client-side or handled by another service.
- Quotas are account-specific. Check Service Quotas in the console and record the values you see.
- Prompt caching is supported, both implicit and explicit. Cache writes expire after 30 minutes.
- Bedrock Guardrails, invocation logs, structured outputs, and application inference profiles are supported.
- Turbo mode runs on Trainium3SR at up to 2,200 output tokens per second. It is a limited preview with pricing to be announced. Keep it out of the measured results.
- Amazon Bedrock AgentCore harness supports Ergo. Decide whether to call Converse directly or put the model behind the harness, and explain the tradeoff.

## Cost model

```
cost_per_incident =
  input_tokens / 1e6 * input_price
  + output_tokens / 1e6 * output_price
  + cache_read_tokens / 1e6 * cache_read_price
  + cache_write_tokens / 1e6 * cache_write_price
```

Pull prices from the Ergo pricing page on the run date and cite it. Cost per task is the number that matters, not cost per token.

## Planned layout

```
post-07-amazon-ergo/
  README.md
  app/triage/          # handler, prompt, schema, fixtures
  infra/               # Lambda, IAM, Bedrock config, optional invocation logs
  scenarios/           # synthetic alarms and log excerpts
  scripts/run-eval.sh
  results/             # latency, tokens, cost, correctness tables
  cost.md
```

## Planned walkthrough

1. Enable model access and confirm the inference profile works from the chosen region.
2. Deploy the triage function with a fixture mode that makes no model call.
3. Add the Ergo call through Converse with a strict JSON schema.
4. Run the fixture set and score correctness before tuning anything.
5. Measure latency, tokens, and cost per incident.
6. Add prompt caching and measure the delta on the repeated runbook.
7. Compare Global and US profiles, and Standard and Batch where they apply.
8. Add guardrails: max output tokens, timeout, schema validation, no PII, invocation logs, budget.
9. Record cost, revert Transaction Search if it was enabled, and destroy the stack.

## Definition of done

- [ ] Model access and inference profile confirmed in the target account.
- [ ] Structured output validates against the schema.
- [ ] 20 to 30 incidents scored, including at least one wrong answer.
- [ ] Latency, tokens, and cost per incident measured.
- [ ] Global and US profiles compared with real numbers.
- [ ] Prompt caching effect measured.
- [ ] Quotas and IAM requirements recorded.
- [ ] Turbo mode and self-hosting labelled as out of scope or preview.
- [ ] Cost recorded and resources destroyed.

Back to the [series index](../README.md).
