# Post 1 results tables (template)

Replace `<fill>` with measured values. Include the method notes from
`results/README.md` next to the tables when you publish.

## Latency, 100 invocations per run, median of 3 runs

| Mode | Requests | p50 (ms) | p90 (ms) | p95 (ms) | p99 (ms) | Errors |
|------|----------|----------|----------|----------|----------|--------|
| Structured logs, no layer | 100 | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Structured logs + ADOT traces | 100 | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Overhead | - | `<fill>` | `<fill>` | `<fill>` | `<fill>` | - |

The plain-log baseline is reported separately as the "before" state, not as a
latency comparison point.

## Cold start, `Init Duration` from Lambda REPORT lines

| Mode | Cold starts sampled | p50 init (ms) | p99 init (ms) | Notes |
|------|---------------------|---------------|---------------|-------|
| Baseline (plain logs) | `<fill>` | `<fill>` | `<fill>` | Nonce-forced new environments |
| Structured (JSON logs) | `<fill>` | `<fill>` | `<fill>` | Nonce-forced new environments |
| Traced (JSON + ADOT) | `<fill>` | `<fill>` | `<fill>` | Includes ADOT layer init |

## Trace evidence

| Check | Result | Evidence |
|-------|--------|----------|
| Trace has at least 3 spans | `<yes/no>` | `<screenshot path>` |
| Trace spans 2 services (api + enrich) | `<yes/no>` | `<screenshot path>` |
| DynamoDB span carries `order.id` | `<yes/no>` | `<screenshot path>` |
| Logs correlate to the trace via request id | `<yes/no>` | `<screenshot path>` |

## Failure investigation

| Run | Start point | Time to root cause | Failing span | Correct? |
|-----|-------------|--------------------|--------------|----------|
| 1 | Alarm notification | `<fill>` | `<fill>` | `<yes/no>` |
| 2 | Alarm notification | `<fill>` | `<fill>` | `<yes/no>` |
| 3 | Alarm notification | `<fill>` | `<fill>` | `<yes/no>` |
| Median | - | `<fill>` | - | - |

## Cost

| Item | Value |
|------|-------|
| Total spend for the post | `<fill from cost.md>` |
| Budget cap | `<fill>` |
| Resources left behind | `<none / list>` |
