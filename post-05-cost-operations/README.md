# Where did this bill come from? Attributing and capping cloud spend

*Part 5 of 7. Status: scaffolded. Core cost tools are GA; Bedrock Gateway is a gated preview and belongs in a "what is coming" section.*

## The question

The bill doubled and nobody knows why.

## What this post will measure

- Cost Explorer before and after cost-allocation tags are active.
- Spend attributed by service and by simulated team.
- Budget alert and anomaly alert delay.
- Cost per AI request for at least two configurations (model choice or prompt length).
- Total spend for the post.

## Plan

1. Tag every resource and use a different tag value per simulated team.
2. Activate cost-allocation tags and note the delay before data appears.
3. Break spend down by service and team.
4. Create a budget with 50/80/100% alerts and a Cost Anomaly Detection monitor.
5. Trigger an anomaly on purpose with a small, capped load script.
6. Add a small Bedrock call to the app, disabled by default, and calculate tokens and cost per request.
7. Put Bedrock Gateway limits and smart routing in a clearly labelled preview section.

## Preview risk and `VERIFY`

Verify cost-allocation tag activation steps, Cost Anomaly Detection setup, how to attribute Bedrock usage with application inference profiles and tags, and the current Bedrock Gateway status. Pull model prices from the official pricing pages and cite them. Do not quote prices from memory.

## Cost safety

Set a hard budget before the spike test. Keep the load small. Watch for untagged or shared resources you cannot attribute, and explain how you handled them.

## Planned layout

```
post-05-cost-operations/
  README.md
  infra/            # tags, budgets, anomaly monitor, optional Bedrock
  scripts/spike-load.sh
  results/          # cost tables, alert timings
  cost.md
```

## Definition of done

- [ ] Spend attributed by team or tag.
- [ ] Alert fired and timed.
- [ ] Cost per AI request for at least two configurations.
- [ ] Actual spend recorded.
- [ ] Preview features labelled.
- [ ] Resources destroyed.

Next: [I broke my service on purpose](../post-03-ops-agent-vs-you/README.md).
