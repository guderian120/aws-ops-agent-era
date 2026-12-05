# The deploy that made everything 3x slower, and the flame graph that found it

*Part 2 of 7. Status: scaffolded. This post depends on CloudWatch profiles, which are in preview. The investigation is designed to run with a language-native profiler if you cannot get preview access.*

## The question

Latency doubled after Tuesday's deploy. No errors, no alarms, no red dashboards. Where do you start?

## What this post will measure

- `app/v1`: fast version, batch read.
- `app/v2`: slow version with one deliberate, realistic inefficiency.
- `app/v3`: fixed version.
- p50 and p99 latency before, during, and after the deploy.
- Time to root cause with traces only, then with traces plus profiles.
- Profiling overhead in CPU or latency, measured, not guessed.

The regression has to be large enough to see in a profile, at least 2x. Run the same load script for every comparison and repeat each run at least three times.

## Preview risk and `VERIFY`

CloudWatch profiles were announced as a preview on 2026-11-29. Before building or publishing, confirm:

- which compute types, languages, and runtimes are supported;
- how to enable profiling and how to request preview access;
- overhead and pricing;
- available regions and account eligibility.

If preview access is not available, use `py-spy` on Python and label the results as an alternative investigation, not as CloudWatch profiles. Keep a separate section explaining how you would use profiles once you have access.

## Planned layout

```
post-02-find-the-regression/
  README.md
  infra/
  app/v1/  app/v2/  app/v3/
  scripts/load-test.sh
  results/          # flamegraphs, latency CSV, comparison tables
  cost.md
```

## Planned walkthrough

1. Baseline v1 latency and CPU, with a profile of healthy traffic.
2. Ship v2 and show the symptom in metrics.
3. Hunt with traces first and show what they do and do not explain.
4. Open the flame graph and find the wide frame.
5. Compare the before and after time ranges.
6. Deploy v3 and confirm latency returns to baseline.
7. Fill the results table and note the preview status.

## Definition of done

- [ ] Regression is reproducible with measured numbers.
- [ ] The offending function is identified from the profile, not guessed.
- [ ] Preview status is labelled clearly.
- [ ] Overhead is measured.
- [ ] Results repeated at least three times.
- [ ] Cost recorded and resources destroyed.

Next: [Debugging access denied](../post-04-debugging-access-denied/README.md).
