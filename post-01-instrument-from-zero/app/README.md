# Post 1 application notes

Post 1 reuses the shared application in `shared/app/`. There is no separate
copy, so the baseline, structured, and traced deployments run identical business
logic. The only difference is configuration applied by Terraform.

## Files and tracing points

| File | Why it matters in this post | 
|------|-----------------------------|
| `shared/app/api/handler.py` | Request routing, JSON logs, `api.create_order` parent span, `lambda.invoke.enrich` child span, failure injection. |
| `shared/app/enrich/handler.py` | Second service hop; attaches remote trace context and creates `enrich.order`. |
| `shared/app/common/db.py` | DynamoDB calls wrapped in spans (`dynamodb.put_item`, `dynamodb.get_item`, `dynamodb.query`) with `order.id`. |
| `shared/app/common/logging_utils.py` | JSON log formatter with `request_id`, `route`, `status_code`, `duration_ms`, `order_id`. |
| `shared/app/common/tracing.py` | No-op wrappers when OTel is absent; real spans when the ADOT layer is attached. |
| `shared/app/common/config.py` | `FAIL_MODE` (`off`, `error`, `slow`) used for the failure test. |

## Modes and switches

All three modes deploy the same ZIP. Terraform changes:

- `log_format = "plain"`: plain text logs, the "before" state.
- `log_format = "json"`: JSON logs with request id, route, status, and duration.
- `enable_tracing = true`: AWS Lambda layer for OpenTelemetry attached, `AWS_LAMBDA_EXEC_WRAPPER=/opt/otel-instrument`, OTLP traces exported, custom spans become visible. Post 1 combines this with JSON logs.

Because the application code is identical, the latency difference you measure is
the telemetry overhead (layer init + export), not a different implementation.

## Custom span example

```python
with tracing.span("api.create_order", {"order.id": order["id"], "customer.id": customer}):
    db.put_order(order)
    enrichment = _invoke_enrich(order)
```

When tracing is off, this block still runs; the context manager yields a no-op
span. When tracing is on, the span appears as a child of the Lambda invocation
and the DynamoDB span appears beneath it.

## Why the second hop exists

A single Lambda produces a short trace. The `enrich` invocation gives the trace
more than one service span, so the service map and timeline demonstrate context
propagation (W3C `traceparent`/`tracestate` forwarded in the invoke payload).

## Local tests

```bash
PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v
```

The tests mock DynamoDB and the second-hop invoke; they do not need AWS
credentials or the OpenTelemetry packages.
