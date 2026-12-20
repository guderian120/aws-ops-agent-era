# Post 1 results: capture guide

> **Status: latency captured from three 100-request runs; cold starts were not measured, and `dynamodb-span.png` was not captured.**
> Replace remaining `<fill>` values with data from your own run, and state how
> you produced it.
>
> Troubleshooting: see [the Post 1 README](../README.md#troubleshooting).

## What to capture

1. Default (baseline) log lines and a Logs Insights query result.
2. Structured JSON log lines and the same query result.
3. A trace timeline or service map with at least three spans across two services: `results/screenshots/trace-timeline.png`.
4. A custom DynamoDB span with `order.id`: `results/screenshots/dynamodb-span.png`.
5. An alarm firing on the injected failure: `results/screenshots/alarm-firing.png`.
6. Latency table: plain vs structured vs traced, at least 100 invocations each.
7. Cold-start numbers for all three modes.
8. Time from alarm to root cause in the failure test.
9. Actual cost in `../cost.md`.

## Load test method

Use the same script, payload shape, concurrency and request count for every
mode. The overhead comparison that matters is **structured logs (no layer)**
versus **structured logs plus traces**, because both use the same JSON logging
path. The plain-log baseline exists to show the "before" state.

```bash
export API_URL="$(terraform -chdir=../infra output -raw api_url)"

# Repeat each at least 3 times.
LABEL=structured-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh
LABEL=structured-r2 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh
LABEL=structured-r3 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh

# After enabling Transaction Search and applying tracing.tfvars:
LABEL=tracing-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh
LABEL=tracing-r2 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh
LABEL=tracing-r3 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh
```

This project account has a Lambda concurrency quota of 5, so use `CONCURRENCY=2` unless you raise it.

Record: region, date/time, Lambda memory size (512 MB default), runtime
(`python3.12`), architecture (`x86_64`), and whether the runs were consecutive.

The script writes `results/<label>.csv` with one row per request. Report the
median of the three runs, not the best one.

## Cold-start method

Cold starts need new execution environments. Force them by changing a harmless
environment variable before each invoke, then read `Init Duration` from the
Lambda REPORT lines.

1. Pick a function (API or enrich) and note its log group.
2. For each iteration:
   - Read the current environment with
     `aws lambda get-function-configuration --function-name <fn> --query 'Environment.Variables'`.
   - Add or change `COLD_START_NONCE=<i>`.
   - Apply it with
     `aws lambda update-function-configuration --function-name <fn> --environment file://env.json`.
   - Wait with `aws lambda wait function-updated --function-name <fn>`.
   - Invoke the function once and let it finish.
3. Repeat at least 100 times per mode. This is slow; run it overnight if needed.
4. Query `Init Duration` from the log group:

```
fields @timestamp, @message
| filter @type = "REPORT"
| parse @message "Init Duration: * ms" as init_ms
| filter ispresent(init_ms)
| stats count() as cold_starts, avg(init_ms) as avg_init_ms, pct(init_ms, 50) as p50, pct(init_ms, 99) as p99
```

Do this for all three modes. State that the nonce update forces a new
environment, and that the traced measurement includes the layer init cost.

## Logs Insights queries

Before (unstructured):

```
fields @timestamp, @message
| sort @timestamp desc
| limit 50
```

After (structured JSON):

```
fields @timestamp, request_id, route, status_code, duration_ms, order_id
| filter ispresent(request_id)
| stats count() as requests, avg(duration_ms) as avg_ms, pct(duration_ms, 99) as p99_ms by route, status_code
| sort requests desc
```

Find the failures:

```
fields @timestamp, request_id, route, status_code, order_id, duration_ms, exception
| filter status_code >= 500
| sort @timestamp desc
| limit 20
```

Correlate a request id with a trace:

```
fields @timestamp, request_id, order_id, route, status_code
| filter request_id = "<request-id>"
```

## Failure test method

0. Make Terraform credentials available. If `ops-era-tf` uses `aws login`, run `eval "$(aws configure export-credentials --profile ops-era-tf --format env)"`; otherwise export `AWS_PROFILE=ops-era-tf`.
1. Apply `failure.tfvars` (or run `../scripts/fail.sh`).
2. Send enough requests to trip the 5xx alarm.
3. Start the timer when the alarm notification arrives (or when the first 5xx is
   observed, and say which).
4. Walk: alarm -> Logs Insights 5xx query -> request id -> trace -> failing span.
5. Stop the timer when you can name the failing span and explain the cause.
6. Repeat 3 times and report the median. Say whether you wrote the failure
   yourself, because that biases the timing.

## Templates

- `latency-template.csv`: per-request CSV shape.
- `results-table-template.md`: tables to fill and paste into the post.
