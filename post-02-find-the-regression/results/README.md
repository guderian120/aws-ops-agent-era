# Post 2 results

> Status: no measurements yet.

## Capture list

- Latency CSV for v1, v2, and v3, at least 3 runs each.
- Flame graph before and after, with the offending frame highlighted.
- Time-range comparison view, if CloudWatch profiles is available.
- Profiling overhead measurement.
- Time to root cause with traces only, then with traces plus profiles.

## Method

Use the same load script, concurrency, payload, and request count for every version. The v2 regression must be at least 2x. Run each version three times and report the median. Do not compare a quiet baseline with a busy "after" run.

If profiles are unavailable, run `py-spy` under the same load and label the output as a language-native fallback.

## Tables

| Version | p50 (ms) | p99 (ms) | CPU (%) | Notes |
|---------|----------|----------|---------|-------|
| v1 | `<fill>` | `<fill>` | `<fill>` | baseline |
| v2 | `<fill>` | `<fill>` | `<fill>` | regression |
| v3 | `<fill>` | `<fill>` | `<fill>` | fixed |

| Investigation | Time to root cause | Correct? |
|---------------|--------------------|----------|
| Traces only | `<fill>` | `<fill>` |
| Traces plus profiles | `<fill>` | `<fill>` |
