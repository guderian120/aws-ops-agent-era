# Post 2 results

> Status: no publishable measurements yet. The stack and scripts are ready; fill
> this file from a stable run before publishing.

## Run log

- 2026-12-08: deployed v1 and v2, seeded 500 orders, and started load tests.
- Local network dropped requests and returned SSL/hostname errors, so the CSVs
  were mixed and are not publishable.
- The stack was destroyed and Transaction Search was reverted to X-Ray.
- Rerun on a stable connection, or use an in-AWS load generator, before filling
  the tables.

## What to capture

- Latency CSV for v1, v2, and v3, at least 3 runs each.
- A v1 and v2 trace timeline showing the extra DynamoDB calls.
- `py-spy` flame graphs for v1 and v2, with the offending frame highlighted.
- Profiling overhead measurement, if you can measure it honestly.
- Time to root cause with traces only, then with traces plus the profile.

CloudWatch Profiles is preview and has no supported Lambda profiler. Do not
capture a "CloudWatch Profiles" screenshot for this Lambda stack. Use `py-spy`
as the language-native fallback and label it.

## Method

Use the same load script, concurrency, payload, and request count for every
version. The v2 regression must be at least 2x. Run each version three times and
report the median. Do not compare a quiet baseline with a busy "after" run.

Recommended shape:

```bash
# v1
LABEL=v1-r1 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
LABEL=v1-r2 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
LABEL=v1-r3 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"

# v2
LABEL=v2-r1 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
LABEL=v2-r2 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
LABEL=v2-r3 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"

# v3
LABEL=v3-r1 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
LABEL=v3-r2 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
LABEL=v3-r3 REQUESTS=100 CONCURRENCY=2 scripts/load-test.sh "$API_URL"
```

## Tables

| Version | p50 (ms) | p99 (ms) | CPU (%) | Notes |
|---------|----------|----------|---------|-------|
| v1 | `<fill>` | `<fill>` | `<fill>` | batch baseline |
| v2 | `<fill>` | `<fill>` | `<fill>` | N+1 regression |
| v3 | `<fill>` | `<fill>` | `<fill>` | batch restored |

| Investigation | Time to root cause | Correct? |
|---------------|--------------------|----------|
| Traces only | `<fill>` | `<fill>` |
| Traces plus py-spy profile | `<fill>` | `<fill>` |

## Trace checklist

- [ ] v2 trace has a `GET /orders` span with many `dynamodb.get_item` children.
- [ ] v1/v3 trace replaces them with one `dynamodb.batch_get_item`.
- [ ] Screenshot shows the request, not just a service map.
- [ ] Trace IDs and timestamps are recorded in the post.
