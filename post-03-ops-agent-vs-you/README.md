# I broke my service on purpose and raced an AI ops agent to fix it

*Part 3 of 7. Status: scaffolded. AWS Ops Agent and CloudWatch Omni are the moving parts; verify their current status before publishing.*

## The question

Who finds the root cause first, me or the agent?

## What this post will measure

Three incident scenarios, run at least twice each:

1. Bad configuration: a wrong environment variable or timeout that causes intermittent failures.
2. Resource limit: concurrency or DynamoDB throttling under load.
3. Slow dependency: a downstream call that degrades latency.

For each run, record start time, time to correct root cause, whether the cause was correct, number of steps or prompts, and cost. Time yourself too, and state the bias: you wrote the failure, so you know where to look. Better: have someone else inject it, or randomize the order.

## Preview risk and `VERIFY`

Verify pricing, setup, required permissions, supported data sources, how to trigger an investigation, and whether the agent can act or only recommend. Sources disagree on which capabilities are GA, so check the current docs and label preview features as preview.

If features are gated, narrow the post to the GA capabilities and fewer scenarios. Say so.

## Planned layout

```
post-03-ops-agent-vs-you/
  README.md
  infra/
  scenarios/        # inject and revert scripts for each incident
  results/          # scoring CSV, screenshots
  cost.md
```

## Security notes

Use the sandbox account. Grant least privilege. Document the exact role and permissions you gave the agent, and what you refused to give it.

## Definition of done

- [ ] At least three scenarios and two runs each.
- [ ] Scoring table includes correctness, not just speed.
- [ ] At least one honest failure documented.
- [ ] Permissions and cost recorded.
- [ ] Preview status labelled.

Next: [Prove it: guardrails and audit](../post-06-guardrails-and-audit/README.md).
