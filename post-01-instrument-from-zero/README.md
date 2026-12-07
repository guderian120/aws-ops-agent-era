# From blind to observable: tracing a serverless API on AWS with OpenTelemetry and CloudWatch

*Part 1 of 7. Draft status: the infrastructure in this folder is ready to deploy. The measured tables and screenshots are filled in after the first real run, and I will update this post when they are.*

## The 2 a.m. problem

The alarm fired at 2:07 a.m. The API was returning 500s. I opened CloudWatch Logs and found a page of lines that said `request completed`. No request id, no route, no duration, no clue which function failed.

I spent the next forty minutes guessing.

This post is about replacing that guesswork with a request you can follow from the edge to the database and back. We start with an API that only has plain logs, add structured logs, then add OpenTelemetry traces through the CloudWatch OTLP endpoint. Every step is a Terraform variable, so the before and after use the same application code.

## What you'll build

An orders API with two Lambda functions and a DynamoDB table:

```mermaid
flowchart LR
  client[Client] -->|POST /orders| api[API Gateway HTTP API]
  api --> fn[API Lambda]
  fn -->|PutItem / GetItem / Query| ddb[(DynamoDB orders)]
  fn -->|Invoke with trace context| enrich[Enrich Lambda]
  fn --> logs[CloudWatch Logs]
  enrich --> logs
  fn -. OTLP traces .-> cw[CloudWatch Transaction Search]
  enrich -. OTLP traces .-> cw
```

The `enrich` call is the second hop. Without it, the trace would only have one service in it, and the service map would prove nothing about context propagation.

You deploy the same code in three states:

| State | Logs | Traces | What it answers |
|-------|------|--------|-----------------|
| Baseline | Plain text | No | Can I tell what happened at all? |
| Structured | JSON with request id | No | Can I count failures and find a request? |
| Traced | JSON with request id | OTLP to CloudWatch | Can I follow one request and find the slow span? |

## Prerequisites and cost

You need Terraform 1.6 or newer, AWS CLI v2, Python 3.12 or newer for the local scripts, and an AWS project or sandbox account you can break.

For the new AWS experience, use AWS CLI 2.32 or newer and run `aws login --profile <name>`. The CLI stores temporary credentials and refreshes them automatically. The credentials last 12 hours, and the refresh token lasts 90 days. New projects are assigned one Region. This draft uses `eu-north-1`. Confirm your project Region in AWS Settings > View all projects > Overview > Additional Info > Region.

Some Skill Builder labs use a restricted sandbox that does not allow the IAM role and API Gateway resources this post creates. If `scripts/preflight.sh` fails, use a normal project or sandbox account.

Set a budget before the first apply. The stack creates a monthly budget when you set `alarm_email`, but the email subscription only works after you confirm it. The default cap is 25 USD.

Read [cost.md](cost.md) for the pricing model. The short version: two Lambdas, one HTTP API, one on-demand DynamoDB table, CloudWatch Logs, and Transaction Search span ingestion. Transaction Search is enabled per Region and is not scoped to this stack, so read the pricing page before you enable it.

There are no cost numbers in this draft yet. They go in `cost.md` and the results table after the run.

> The ADOT layer ARN is derived from `aws_region` in `main.tf` for `us-east-1`, `us-east-2`, `us-west-2`, `eu-north-1`, and `ap-southeast-2`. Override it in `tracing.tfvars` only if your Region is not in that map. The default assumes `x86_64`; if you switch the Lambda architecture to `arm64`, set the matching `arm64` layer ARN.

## Step 0: safety before telemetry

Run these checks once.

1. Confirm you are in the right project: `aws sts get-caller-identity --profile <name>`.
2. Run the read-only preflight: `./scripts/preflight.sh --profile <name> --region eu-north-1`.
3. From `infra/`, create the local identity file: `cp terraform.tfvars.example terraform.tfvars`, then set `owner`, `alarm_email`, and `aws_region`. `terraform.tfvars` is gitignored.
4. Keep `monthly_budget_usd` small in `terraform.tfvars`. The example uses 25.
5. Confirm the teardown path works before you create anything: `../scripts/teardown.sh --tfvars baseline.tfvars`. It asks for confirmation, so you can answer no.

Make credentials available to Terraform. `--profile` on `aws` does not configure the Terraform AWS provider, and Terraform does not understand profiles created by `aws login` (`login_session`).

If your profile uses static keys or `credential_process`, export it:

```bash
export AWS_PROFILE=<name>
```

If it uses `aws login`, export temporary credentials instead:

```bash
eval "$(aws configure export-credentials --profile <name> --format env)"
```

All resources get `project=ops-agent-era`, `post=01`, `owner=<you>`, and `environment=sandbox` tags through the shared label module.

## Step 1: deploy the baseline and look at what you cannot see

From `post-01-instrument-from-zero/infra`:

```bash
terraform init -backend=false
terraform apply -var-file=baseline.tfvars
```

If Terraform reports `No valid credential sources found`, see Troubleshooting.

The baseline sets `log_format = "plain"`. That detail matters. The shared application ships with JSON logging by default, and my first draft of this post compared "structured logs" with "structured logs plus traces" while calling the first one a baseline. It was not blind at all. I added the `LOG_FORMAT` toggle so the baseline is genuinely unhelpful.

Send a few requests:

```bash
export API_URL="$(terraform output -raw api_url)"

curl -sS -X POST "$API_URL/orders" \
  -H 'content-type: application/json' \
  -d '{"customer":"cust-1","amount":42,"note":"first order"}'

curl -sS "$API_URL/orders/<order-id>"
curl -sS "$API_URL/orders?customer=cust-1"
```

Open the API log group from `terraform output api_log_group_name` and run this in Logs Insights:

```
fields @timestamp, @message
| sort @timestamp desc
| limit 20
```

You get lines like this:

```
2026-12-03 02:07:11,204 INFO request completed
```

You cannot group by route. You cannot find the request that failed. You cannot tell how long the DynamoDB call took. That is the point of the baseline.

## Step 2: structured logs

Apply the structured configuration:

```bash
terraform apply -var-file=structured.tfvars
REQUESTS=100 CONCURRENCY=2 LABEL=structured ../scripts/load-test.sh
```

The test account has a Lambda concurrency quota of 5, so these examples use `CONCURRENCY=2`. Raise the quota before using 10.

The log shape now looks like this (the values are illustrative, not measured):

```json
{"timestamp":"2026-12-03T02:14:02.118Z","level":"INFO","message":"request completed","request_id":"b1f2...","route":"POST /orders","method":"POST","status_code":201,"order_id":"5b96...","duration_ms":38.2}
```

Now the same Logs Insights question has an answer:

```
fields @timestamp, request_id, route, status_code, duration_ms, order_id
| filter ispresent(request_id)
| stats count() as requests, avg(duration_ms) as avg_ms, pct(duration_ms, 99) as p99_ms by route, status_code
| sort requests desc
```

The request id ties a log line to a specific invocation. The order id ties it to a row in DynamoDB. That is already a large improvement over `request completed`, and we have not added a single span yet.

## Step 3: enable Transaction Search and add traces

Transaction Search must be on before the OTLP traces endpoint will accept spans. It is a per-Region setting, and the indexing percentage affects cost. Run the helper in the project Region (`eu-north-1`); the project SCP blocks this action in `us-east-1`. The helper script runs the documented API flow:

```bash
../../shared/scripts/enable_transaction_search.sh --status --region eu-north-1
../../shared/scripts/enable_transaction_search.sh --apply --region eu-north-1 --index-percentage 100
```

Use 100% while capturing the single trace screenshot; at 1%, one trace may not be indexed. After the screenshot, return to 1% to control cost:

```bash
../../shared/scripts/enable_transaction_search.sh --apply --region eu-north-1 --index-percentage 1
```

It installs a CloudWatch Logs resource policy for `xray.amazonaws.com`, switches the trace segment destination to CloudWatch Logs, and sets the default indexing rule. Spans can take about ten minutes to show up.

### Layer ARN: automatic for supported Regions

`infra/main.tf` derives the ADOT layer ARN from `aws_region`. For the Regions in its built-in map, you do **not** edit `tracing.tfvars` or `failure.tfvars`:

| Region | Default layer ARN |
|--------|-------------------|
| `us-east-1` | `arn:aws:lambda:us-east-1:615299751070:layer:AWSOpenTelemetryDistroPython:33` |
| `us-east-2` | `arn:aws:lambda:us-east-2:615299751070:layer:AWSOpenTelemetryDistroPython:30` |
| `us-west-2` | `arn:aws:lambda:us-west-2:615299751070:layer:AWSOpenTelemetryDistroPython:37` |
| `eu-north-1` | `arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30` |
| `ap-southeast-2` | `arn:aws:lambda:ap-southeast-2:615299751070:layer:AWSOpenTelemetryDistroPython:30` |

For this post's `eu-north-1` project, Terraform uses:

```text
arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30
```

You only need to set `adot_layer_arn` yourself when:

- your Region is not in the map;
- you need a newer layer version;
- you changed the Lambda architecture to `arm64` and need the matching layer;
- you want to pin a specific version different from the default.

Set the same value in **both** `tracing.tfvars` and `failure.tfvars`, because the failure drill also needs tracing:

```hcl
adot_layer_arn = "arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30"
```

Verify the layer version exists before applying:

```bash
aws lambda get-layer-version \
  --layer-name arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython \
  --version-number 30 \
  --region eu-north-1 \
  --query 'LayerVersionArn' \
  --output text
```

Then apply tracing:

```bash
terraform apply -var-file=tracing.tfvars
```

For the failure drill, apply the same layer ARN with:

```bash
terraform apply -var-file=failure.tfvars
```

After recovery, return to `tracing.tfvars`.

Terraform attaches the AWS Lambda layer for OpenTelemetry and sets `AWS_LAMBDA_EXEC_WRAPPER=/opt/otel-instrument`. It also sets `OTEL_EXPORTER_OTLP_TRACES_ENDPOINT=https://xray.eu-north-1.amazonaws.com/v1/traces`, keeps Application Signals off to avoid duplicate ingestion, and uses `parentbased_traceidratio` with a sample ratio of 1.0. A ratio of 1.0 keeps every trace, which is fine for a few hundred demo requests. Lower it before you send real traffic.

Send one order and open the trace in CloudWatch:

```bash
curl -sS -X POST "$API_URL/orders" \
  -H 'content-type: application/json' \
  -d '{"customer":"cust-trace","amount":7,"note":"trace me"}'
```

A healthy trace has at least four spans across two services:

| Span | Service | Parent | Useful attributes |
|------|---------|--------|-------------------|
| `api.create_order` | api | Lambda invocation | `order.id`, `customer.id` |
| `dynamodb.put_item` | api | `api.create_order` | `db.system`, `db.operation`, `order.id` |
| `lambda.invoke.enrich` | api | `api.create_order` | `faas.invoked_name`, `order.id` |
| `enrich.order` | enrich | remote parent from `traceparent` | `order.id`, `enrich.strategy` |

Capture the trace detail page as `results/screenshots/trace-timeline.png`. It must show the nested spans above, not just the top-level Lambda segments. Then open `dynamodb.put_item` and save its details panel, including `order.id`, as `results/screenshots/dynamodb-span.png`.

```mermaid
sequenceDiagram
  participant C as Client
  participant A as API Lambda
  participant D as DynamoDB
  participant E as Enrich Lambda
  C->>A: POST /orders
  A->>D: PutItem with order.id
  A->>E: Invoke with traceparent
  E-->>A: summary
  A-->>C: 201
```

The custom spans come from ordinary application code:

```python
with tracing.span("api.create_order", {"order.id": order["id"], "customer.id": customer}):
    db.put_order(order)
    enrichment = _invoke_enrich(order)
```

When the layer is absent, `tracing.span` yields a no-op. When it is present, the wrapper and the SDK turn that block into a real span. The DynamoDB wrapper in `common/db.py` does the same around `put_item`, `get_item`, and `query`.

## Step 4: metrics and alarms

The stack creates four alarms and one dashboard:

- API Gateway 5xx count at or above 1 in a minute.
- API p99 latency above 1500 ms for two of three minutes.
- API Lambda errors above 0.
- Enrich Lambda errors above 0.

The dashboard name is in `terraform output dashboard_name`. Metrics take a minute or two to appear, so do not panic when the widgets are empty right after apply.

The alarms are what make the next step possible. Without them, the failure is just a log line nobody is watching.

## Step 5: break it and find it

Inject a deterministic 500 on `POST /orders`:

```bash
# If <name> uses aws login:
eval "$(aws configure export-credentials --profile <name> --format env)"
../scripts/fail.sh
REQUESTS=60 CONCURRENCY=2 LABEL=failure-r1 ../scripts/load-test.sh
```

If `fail.sh` fails, the failure is not active. Do not run the load test until it succeeds. Use `failure-r1`, `failure-r2`, and `failure-r3` for the three timed runs.

Wait for the 5xx alarm. Keep Transaction Search at 100% indexing until after you capture the failing span, then return to 1%. Start a timer when the notification arrives. Then follow the same path you would at 2 a.m.:

1. The alarm says API 5xx.
2. Logs Insights on the API log group:

```
fields @timestamp, request_id, route, status_code, order_id, duration_ms, exception
| filter status_code >= 500
| sort @timestamp desc
| limit 20
```

3. Take the `request_id` and find the trace. In the CloudWatch trace view, search by trace id or filter on the service name.
4. Open the failing span. In this case the error is raised inside `api.create_order` before the DynamoDB write, so the span and its exception tell you exactly where the request died.

Stop the timer when you can name the span and explain the cause. Record the time in `results/results-table-template.md`. Capture the alarm in `ALARM` state as `results/screenshots/alarm-firing.png` and the failing span as `results/screenshots/failing-span.png`. Repeat it three times, and say whether you wrote the failure yourself. I did, so my number is biased.

Recover:

```bash
../scripts/recover.sh
```

## Step 6: measure what the layer costs

The comparison that matters is structured logs without the layer versus structured logs with traces. Use the same load script, payload, concurrency, and request count.

If you opened a new shell, export temporary credentials first:

```bash
eval "$(aws configure export-credentials --profile <name> --format env)"
```

```bash
terraform apply -var-file=structured.tfvars
LABEL=structured-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh

terraform apply -var-file=tracing.tfvars
LABEL=tracing-r1 REQUESTS=100 CONCURRENCY=2 ../scripts/load-test.sh
```

Run each three times and report the median. Cold starts need a separate method because normal load keeps containers warm. The nonce trick and the `Init Duration` query are in [results/README.md](results/README.md).

Do not claim the layer is free. It is not. The extra weight shows up in cold-start init and in span export, and the size depends on your memory setting and sample ratio.

## Results

Fill this from your run. The template in `results/results-table-template.md` has the full tables.

Latency values are medians of three 100-request runs. The tracing p99 includes cold-start outliers because the load test had no warmup. Cold starts were not measured in this run.

| What | Baseline | Structured | Traced |
|------|----------|------------|--------|
| p50 latency (ms) | 847.9 | 737.2 | 797.4 |
| p99 latency (ms) | 1983.5 | 2655.8 | 4492.6 |
| p50 cold start (ms) | not measured | not measured | not measured |
| Trace has 3+ spans | n/a | n/a | yes |
| Time from alarm to root cause | n/a | not recorded | not recorded |

Screenshots to capture before publishing:

| Screenshot | Where to store it |
|------------|-------------------|
| Plain log lines | `results/screenshots/baseline-logs.png` |
| JSON log line and Logs Insights result | `results/screenshots/structured-logs.png` |
| Trace timeline or service map | `results/screenshots/trace-timeline.png` |
| DynamoDB span with `order.id` | `results/screenshots/dynamodb-span.png` |
| Alarm firing on the injected failure | `results/screenshots/alarm-firing.png` |
| Failing span with exception | `results/screenshots/failing-span.png` |

## What went wrong

The first version of the baseline was not a baseline. The shared app always emitted JSON logs, so "before" and "after" looked almost the same and the logging step had nothing to prove. I added `LOG_FORMAT=plain` and rebuilt the plain formatter. The baseline now looks like the line at the top of this post.

The other surprise is waiting for me in the run: the ADOT layer ARN has to match region, runtime, and architecture. If the layer is wrong, the function fails at init and the logs will not mention tracing at all. That is the first thing I will check if no spans appear.

## Troubleshooting

- **Load test throttles or returns 429/5xx:** the account Lambda concurrency quota is 5. Use `CONCURRENCY=2`, or request a quota increase before using 10.
- **`terraform init` checksum mismatch after an interrupted download:** remove the partial provider cache and retry: `rm -rf .terraform && terraform init -backend=false`.
- **Terraform says `No valid credential sources found` while `aws sts` works:** the profile likely uses `login_session` from `aws login`, which Terraform does not support. Export temporary credentials first: `eval "$(aws configure export-credentials --profile ops-era-tf --format env)"`. For a persistent fix, add a `credential_process` profile:
  ```ini
  [profile ops-era-tf-terraform]
  credential_process = aws configure export-credentials --profile ops-era-tf --format process
  region = eu-north-1
  ```
  then use `export AWS_PROFILE=ops-era-tf-terraform` for Terraform.
- **`AccessDenied` for `xray:UpdateTraceSegmentDestination` in `us-east-1`:** wrong Region. Run Transaction Search in the project Region (`eu-north-1`); the project SCP blocks this action in `us-east-1`.
- **Only Lambda segments, no `api.create_order`:** confirm Transaction Search in `eu-north-1` is `Destination: CloudWatchLogs`, wait about ten minutes, then check `tracing_enabled`, the layer ARN, and `AWS_LAMBDA_EXEC_WRAPPER`. At 1% indexing, a single trace may not appear; temporarily use 100%.
- **`POST /orders` returns 500 after the failure drill:** expected. Re-apply `tracing.tfvars` or run `../scripts/recover.sh`.

## Preview and `VERIFY` notes

These were checked against the AWS docs on 2026-12-03:

- OTLP traces endpoint: `https://xray.<region>.amazonaws.com/v1/traces`.
- OTLP metrics endpoint: `https://monitoring.<region>.amazonaws.com/v1/metrics`.
- OTLP logs endpoint: `https://logs.<region>.amazonaws.com/v1/logs`.
- Transaction Search must be enabled before traces are accepted.
- Collectorless ADOT with the Python SDK needs `OTEL_PYTHON_DISTRO=aws_distro` and `OTEL_PYTHON_CONFIGURATOR=aws_configurator`.

Still `VERIFY` before publishing:

- The layer versions in `infra/main.tf` are current. Re-check the ADOT layer table before publishing.
- The console wording for the trace search screen, which changes.
- The current Transaction Search pricing and free indexing allowance.

Collectorless ADOT supports metrics and traces. It does not provide log summaries. Logs still go to CloudWatch Logs through the normal Lambda integration in this setup. Application Signals is deliberately off to avoid duplicate ingestion cost.

Sources:

- https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-OTLPGettingStarted.html
- https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-OTLP-UsingADOT.html
- https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-Transaction-Search-getting-started.html

## Cleanup and cost

When you are finished, destroy the stack and check what is left:

```bash
../scripts/teardown.sh --tfvars tracing.tfvars
python3 ../../shared/scripts/cost_report.py --start 2026-12-01 --end 2026-12-08
```

Transaction Search stays enabled in the project Region until you revert it:

```bash
../../shared/scripts/enable_transaction_search.sh --revert --region eu-north-1
```

Record the real spend in [cost.md](cost.md), including any shared or untagged resources you could not attribute.

## Takeaways

Plain logs tell you that something happened. Structured logs tell you what and for which request. Traces tell you where the time went and which call failed. You need all three, and each one is a configuration change here, not a rewrite.

The part I keep coming back to is the request id. It is cheap to add, it survives every other tooling change, and it is the difference between a forty-minute guess and a two-minute lookup.

## Definition of done

- [ ] Trace with at least 3 spans visible.
- [ ] Trace crosses two services.
- [ ] DynamoDB span carries `order.id`.
- [ ] Alarm fires on the injected failure.
- [ ] Time from alarm to root cause recorded three times.
- [ ] Before and after latency table filled.
- [ ] Cold-start table filled with the method stated.
- [ ] Screenshots captured and linked.
- [ ] Cost recorded, Transaction Search reverted, stack destroyed.
- [ ] Preview features and `VERIFY` items labelled.
