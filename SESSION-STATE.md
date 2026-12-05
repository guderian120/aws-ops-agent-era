# Session state: Operating AWS in the Agent Era

Last updated: 2026-12-05 (Post 7 scaffold)

Use this file to resume work. It records decisions, what is done, what is
verified against live AWS docs, and the exact next steps.

---

## Decisions locked in

- **IaC:** Terraform (`>= 1.6`, AWS provider `~> 5.0`, archive `~> 2.4`).
- **Runtime:** Python 3.12 Lambda.
- **API:** API Gateway HTTP API (payload v2) + two Lambdas + DynamoDB.
- **Second hop:** `enrich` Lambda invoked synchronously, with W3C trace headers forwarded.
- **Deployment mode:** build offline / deploy-ready. **No AWS credentials were available** in this environment, so no resources were created and no measurements were captured.
- **Measurements policy:** never fabricate numbers. `results/` files must be populated from a real run.

## Environment observed

- Working dir: `/mnt/c/Users/AndyAmponsah/CBUILDER/aws-ops-agent-era`
- Terraform 1.15.6, Node 22, Python 3.14 local, AWS CLI 2.31, Docker available.
- `aws sts get-caller-identity` fails: no credentials configured.
- `boto3` present locally; `pytest`, `moto`, `opentelemetry` NOT present locally.
- `terraform init` works (provider downloads are slow: ~3-4 min).

---

## Completed

### Repo scaffold
- Directory tree for `shared/` and all seven post folders.
- `.gitignore` (ignores state, zips, `__pycache__`, local `terraform.tfvars`).

### Shared application (`shared/app/`)
- `api/handler.py`: routes `POST /orders`, `GET /orders/{id}`, `GET /orders?customer=`.
- `enrich/handler.py`: second-hop Lambda.
- `common/config.py`: env config, failure-injection switch.
- `common/logging_utils.py`: JSON structured logging + request id.
- `common/tracing.py`: OTel wrappers that no-op when the layer is absent; trace-context propagation.
- `common/db.py`: DynamoDB put/get/query, each wrapped in a span with `order.id`.
- `common/aws_clients.py`: lazy cached boto3 clients.
- `tests/test_handlers.py`: 9 unittest cases (stdlib only).
- `requirements.txt`: documents that boto3/OTel come from the runtime/layer.

**Status:** 9/9 tests pass.

### Shared Terraform modules (`shared/infra/modules/`)
- `label/`: standard tag set (`project`, `post`, `owner`, `environment`, `managed_by`).
- `dynamodb/`: on-demand orders table, `customer-index` GSI, PITR off by default.
- `lambda_api/`: archive, IAM, two Lambdas, HTTP API, routes, stage, log groups, OTLP env, ADOT layer toggle.
- `observability/`: SNS, 4 alarms (5xx, p99 latency, API errors, enrich errors), 4-widget dashboard.
- `budget/`: monthly COST budget with 50/80/100% actual-spend emails (created only when an email is set).

### Post 1 infra (`post-01-instrument-from-zero/infra/`)
- `versions.tf`, `providers.tf`, `variables.tf`, `main.tf`, `outputs.tf`.
- `terraform.tfvars.example`, `baseline.tfvars`, `structured.tfvars`, `tracing.tfvars`, `failure.tfvars`.
- Identity, region, and budget live in the gitignored `terraform.tfvars`. The scenario files only change logs, tracing, and failure mode.
- `log_format` toggles plain vs JSON logs, `enable_tracing` adds the ADOT layer, and `fail_mode` injects an error or slow call inside the `api.create_order` span so the trace shows the failing frame.
- Post 1 also has `app/README.md`, `scripts/` wrappers, `results/` templates and screenshots folder, `cost.md`, and the full post draft in `README.md`.

**Status:** `terraform fmt` clean; `terraform validate` succeeds; 9/9 app tests pass.

### Post 7 scaffold (`post-07-amazon-ergo/`)
- `README.md`: Amazon Ergo on Bedrock, the triage experiment, measurements, operational constraints, and definition of done.
- `cost.md`: Ergo pricing, cost-per-incident formula, safety checklist, measured table.
- `results/README.md`: fixture set, scoring rubric, latency and cost methods, comparison tables.
- `scenarios/README.md`: synthetic incident fixture format.
- `.gitkeep` placeholders for `app/triage/`, `infra/`, `scripts/`, and `results/screenshots/`.

### Verified against live AWS docs (2026-12-03)

Source pages:
- CloudWatch OTLP getting started
- ADOT collectorless export
- Transaction Search getting started

Confirmed facts:
- OTLP endpoints: `https://xray.<region>.amazonaws.com/v1/traces`, `https://monitoring.<region>.amazonaws.com/v1/metrics`, `https://logs.<region>.amazonaws.com/v1/logs`.
- Transaction Search must be enabled before using the traces OTLP endpoint.
- Transaction Search API flow:
  1. `aws logs put-resource-policy` allowing `xray.amazonaws.com` to `logs:PutLogEvents` on `aws/spans` (and `/aws/application-signals/data`).
  2. `aws xray update-trace-segment-destination --destination CloudWatchLogs`.
  3. `aws xray update-indexing-rule --name Default --rule '{"Probabilistic":{"DesiredSamplingPercentage":N}}'`.
  4. Spans can take ~10 minutes to become searchable.
- Collectorless ADOT Python env: `OTEL_PYTHON_DISTRO=aws_distro`, `OTEL_PYTHON_CONFIGURATOR=aws_configurator`; logs also need `OTEL_PYTHON_LOGGING_AUTO_INSTRUMENTATION_ENABLED=true`.
- Collectorless ADOT samples 100% by default; use `OTEL_TRACES_SAMPLER=parentbased_traceidratio` + arg to control cost. Application Signals should stay disabled to avoid duplicate ingestion cost.
- Logs IAM needs `logs:PutLogEvents`, `logs:DescribeLogGroups`, `logs:DescribeLogStreams`.
- Collectorless ADOT supports metrics and traces, not "logs summaries"; Lambda Omni delivers segments/logs itself.

These facts are already reflected in `shared/infra/modules/lambda_api/main.tf`.

### Verified Amazon Ergo facts (2026-12-05)

Source pages:
- Bedrock model card, Amazon Ergo-1.0
- Amazon Ergo pricing page
- AgentCore harness support announcement

Confirmed facts:
- Ergo-1.0 is GA on Bedrock. It is a 1.1T parameter MoE with 55B active, 1M context, 128K max output, and a May 2026 knowledge cutoff.
- Model IDs: `amazon.ergo-1.0`, `us.amazon.ergo-1.0`, `global.amazon.ergo-1.0`. In-region inference is not supported.
- Global CRIS: $1.00 input, $3.00 output, $0.03 cache read, $1.25 cache write per million tokens. US CRIS: $1.10, $3.30, $0.033, $1.375.
- Standard, Flex, and Batch share the same rates. Turbo mode is a limited preview with pricing TBA.
- Supported: streaming, prompt caching, structured outputs, client-side tool use, web search, Guardrails, invocation logs, Batch, and application inference profiles.
- Not supported: Knowledge Bases, prompt routing, CountTokens, and watermarking.
- On Bedrock it runs with ZDR and ZOA. Open weights are on Hugging Face under the Amazon Ergo Open-Weights License.
- AgentCore harness supports Ergo via the Converse API and the US Geo or Global inference profile.

---

## Remaining work (in order)

1. **Run the Post 1 test in a sandbox account**
   - Follow `post-01-instrument-from-zero/README.md` steps 0 to 6.
   - Confirm the ADOT layer ARN and the Transaction Search behavior.
   - Fill `results/results-table-template.md`, `results/screenshots/`, and `cost.md`.
   - Update the post's "What went wrong" and "Results" sections with real data.

2. **Implement Post 2**
   - `app/v1`, `app/v2` (N+1), `app/v3`; load script; py-spy fallback; optional module or explainer for CloudWatch profiles (preview).

3. **Implement Post 4**
   - Five IAM scenario modules and scripts, timing harness, least-privilege fixes.

4. **Implement Post 5**
   - Tags, budget, anomaly monitor, optional Bedrock call, spike script, cost-per-request calculator.

5. **Implement Post 3**
   - Three incident scenarios, inject/revert scripts, scoring harness, Ops Agent setup docs.

6. **Implement Post 6**
   - Config recorder, rules or conformance pack, remediation, CloudTrail, scenarios.

7. **Implement Post 7**
   - Triage Lambda, Bedrock Converse call, inference profile config, IAM, structured output, fixture set, eval script, prompt caching, cost calculator.

8. **Final verification and publish checklist**
   - `make verify`, relative link check, no secrets or real emails, preview labels, cost and teardown steps.

9. **Optional**
   - `git init` (not done; no commits made).
   - `terraform plan` and `apply` require AWS credentials and were NOT run.

---

## Known risks / things to verify before publishing

- The ADOT layer ARN in `tracing.tfvars` / `failure.tfvars` is an **example** (`...aws-otel-python-amd64-ver-1-32-0:1`). Confirm the current ARN in the ADOT docs for your region/architecture.
- Preview features for Posts 2, 3, 5, 6 (CloudWatch profiles, Ops Agent, Bedrock Gateway, managed conformance packs, IAM Access Troubleshooter) are **not implemented yet** and may be gated. Isolate them behind optional modules and label them preview.
- Post 7 uses Ergo 1.0, which is GA, but in-region inference is not supported and quotas are account-specific. Verify model access, the inference profile, cross-region IAM, and Service Quotas before building. Turbo mode is a limited preview and must stay out of measured claims.
- Budget tag filtering is intentionally not used, because cost-allocation tags must be activated first; the budget covers the whole account.
- Terraform root modules share `shared/app`; the archive is rebuilt per `name_prefix`.

## Resume commands

```bash
cd /mnt/c/Users/AndyAmponsah/CBUILDER/aws-ops-agent-era

# App tests
PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v

# Terraform (already initialized + lock file present)
cd post-01-instrument-from-zero/infra
terraform validate
# terraform plan  -var-file=baseline.tfvars   # needs AWS credentials
# terraform apply -var-file=baseline.tfvars
```

## Next immediate step

Run Post 1 in a sandbox account and fill the measured tables. The post draft is
in `post-01-instrument-from-zero/README.md`; after the run, replace the `<fill>`
placeholders and the screenshot table, then rewrite "What went wrong" with the
real surprise from the run.
