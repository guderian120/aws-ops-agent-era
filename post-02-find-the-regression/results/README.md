# Post 2 results

> Status: complete. Measured on 2026-12-15 and 2026-12-16 UTC in
> `eu-north-1`. The stack was destroyed and Transaction Search was reverted to
> X-Ray on 2026-12-16.

## Method

- One DynamoDB table, 500 seeded orders for `cust-regression`.
- Same API, payload, and response shape across versions. Only `READ_STRATEGY`
  and `service.version` changed.
- Load: 100 requests at concurrency 2, except `v2-r3`, which used 50 requests.
- Every recorded request returned HTTP 200.
- v1 and v3 (`batch`): one Query for ids plus five `BatchGetItem` calls. 500
  orders require five batches because `BatchGetItem` accepts at most 100 keys
  per request.
- v2 (`n_plus_one`): one Query for ids plus 500 sequential `GetItem` calls.

Network instability caused retries during the session. The CSVs below are the
clean reruns; all rows are HTTP 200.

## Latency

![Latency by version](screenshots/latency-v1-v2-v3.png)

| Run | Version | Requests | p50 (ms) | p99 (ms) | Notes |
|-----|---------|----------|----------|----------|-------|
| v1-r1 | v1 batch | 100 | 1181.9 | 1760.2 | clean baseline |
| v1-r2 | v1 batch | 100 | 1315.6 | 5900.5 | clean baseline |
| v1-r3 | v1 batch | 100 | 1348.1 | 15549.0 | clean rerun; network tail in p99 |
| v2-r1 | v2 n+1 | 100 | 6707.2 | 11394.2 | regression |
| v2-r2 | v2 n+1 | 100 | 6961.3 | 8697.6 | regression |
| v2-r3 | v2 n+1 | 50 | 7081.2 | 8988.1 | shortened run |
| v3-r1 | v3 batch | 100 | 1232.9 | 3757.6 | batch restored |
| v3-r2 | v3 batch | 100 | 1271.2 | 3847.7 | batch restored |
| v3-r3 | v3 batch | 100 | 1608.5 | 2985.9 | batch restored |

Median across the three runs:

| Version | Median p50 (ms) | Median p99 (ms) |
|---------|-----------------|-----------------|
| v1 | 1315.6 | 5900.5 |
| v2 | 6961.3 | 8988.1 |
| v3 | 1271.2 | 3847.7 |

The v2 median p50 is **5.3x** the v1 median p50. v3 is within **3.4%** of the v1
median p50. The v1 p99 is noisy because `v1-r3` includes a network-induced tail;
p50 is the cleaner comparison for this run. `v2-r3` used 50 requests rather
than 100, but its p50 is consistent with the two full v2 runs.

## Trace evidence

All three traces were retrieved from X-Ray in `eu-north-1`.

| Trace | Version | Start (UTC) | Total segments | DynamoDB segments | Read shape |
|-------|---------|-------------|----------------|-------------------|------------|
| `1-6b21ccc0-240b3aa124b1fdf30ad84540` | v1 | 2026-12-15 23:26:56 | 9 | 6 | 1 Query + 5 BatchGetItem |
| `1-6b21d281-544e543e583bda5d78415918` | v2 | 2026-12-15 23:51:29 | 504 | 501 | 1 Query + 500 GetItem |
| `1-6b21de3f-134304bb512ce70604f63f12` | v3 | 2026-12-16 00:41:35 | 9 | 6 | 1 Query + 5 BatchGetItem |

The v2 request fans out from one list call into 500 sequential `GetItem` spans.
v1 and v3 stay at five batched calls.

Captured evidence in `results/screenshots/`:

- `v1-dashboard.png`, `v2-dashboard.png`, `v3-dashboard-recovery.png`
- `v2-logs-200s.png`
- `v1-trace-batch.png`
- `v2-trace-getitem-zoom.png` using the repeated `GetItem` spans
- `v3-trace-batch-restored.png`
- `flamegraph-batch.svg`
- `flamegraph-n_plus_one.svg`
- `latency-v1-v2-v3.png`

The full unzoomed v2 trace was not saved as a separate screenshot; the zoomed
view and the segment counts above are the v2 trace evidence.

## Profile evidence

CloudWatch Profiles was preview-only during this run and had no supported Lambda
profiler. These profiles are the labelled `py-spy` fallback, run locally against
the same shared Python code and the deployed DynamoDB table.

- `flamegraph-batch.svg`: 20 iterations, 500 orders each. The batch path spends
  its time in `BatchGetItem`, not in a per-order loop.
- `flamegraph-n_plus_one.svg`: 500-order iteration. The wide
  `_list_orders_n_plus_one` / `get_order` frames show the per-order loop.

The offending code is `_list_orders_n_plus_one` in `shared/app/common/db.py`:
it calls `get_order` once for each id. The fix is `_list_orders_batch`, which
chunks the ids into groups of 100 and uses `BatchGetItem`.

Profiling overhead is not a production measurement: local `py-spy` ran outside
the request path and was not enabled in Lambda.

## Not measured

- CPU percentage was not recorded separately; the comparison uses client
  latency, X-Ray segment counts, and local profiles.
- Time-to-root-cause was not timed. The trace pattern identifies the N+1 fan-out;
  the local profile confirms the function name.

## Cost and cleanup

Cost Explorer reported `$0.00` tagged and `$0.00` whole-account for the reported
days (2026-12-14 to 2026-12-15; the 2026-12-16 usage was still inside the
Cost Explorer lag window at query time). See [../cost.md](../cost.md).

The final teardown destroyed 21 Terraform resources. Transaction Search was
reverted to X-Ray and the `OpsAgentEraTransactionSearch` resource policy was
removed.

## Definition of done

- [x] Regression is reproducible with measured numbers.
- [x] The offending function is identified from code and profile, not guessed.
- [x] Preview status is labelled clearly.
- [x] Overhead is labelled: local out-of-band `py-spy`; no Lambda profiling.
- [x] Results repeated at least three times (v2-r3 used 50 requests).
- [x] Cost recorded and resources destroyed.
