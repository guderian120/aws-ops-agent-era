# Session state: Operating AWS in the Agent Era

Last updated: 2026-12-05 (AWS project login, Agent Toolkit setup, Post 1 preflight)

Use this file to resume work. It records decisions, what is done, what is
verified against live AWS docs, and the exact next steps.

---

## Decisions locked in

- **IaC:** Terraform (`>= 1.6`, AWS provider `~> 5.0`, archive `~> 2.4`).
- **Runtime:** Python 3.12 Lambda.
- **API:** API Gateway HTTP API (payload v2) + two Lambdas + DynamoDB.
- **Second hop:** `enrich` Lambda invoked synchronously, with W3C trace headers forwarded.
- **AWS experience:** new AWS experience, project-based account.
- **AWS profile:** `ops-era`.
- **Selected Region:** `eu-north-1`. All Regional resources must be created there.
- **AWS account:** `924988616080`, plan `FREE`, status `ACTIVE`, about $120 in
  credits remaining, plan expiration 2027-04-20.
- **Measurements policy:** never fabricate numbers. `results/` files must be
  populated from a real run.

## Environment observed

- Working dir: `/mnt/c/Users/AndyAmponsah/CBUILDER/aws-ops-agent-era`
- Terraform 1.15.6, Python 3.14 local, AWS CLI 2.43.3, uv 0.13.13.
- `aws sts get-caller-identity --profile ops-era` works:
  `arn:aws:sts::924988616080:assumed-role/AccountFullAccessRole/...`.
- AWS CLI login credentials last 12 hours and can be renewed for 90 days
  without another browser sign-in.
- Agent Toolkit installed 28 default AWS skills to `~/.agents/skills/`.
- OpenCode MCP server `aws-mcp` is configured in
  `~/.config/opencode/opencode.json` with
  `AWS_MCP_PROXY_PROFILES=ops-era`.
- New AWS experience rules are in
  `/mnt/c/Users/AndyAmponsah/CBUILDER/AGENTS.md` with
  `help_level: MEDIUM`.
- Restart OpenCode before expecting the AWS MCP server and new skills to load.

---

## Completed

### Repo scaffold and application
- Directory tree for `shared/` and all seven post folders.
- `.gitignore` covers state, zips, `__pycache__`, local `terraform.tfvars`,
  secrets, keys, logs, and backups.
- `shared/app/`: API and enrich handlers, config, JSON/plain logging, tracing
  wrappers, DynamoDB helpers, boto3 clients, and 9 unittest cases.
- **Status:** 9/9 tests pass.

### Shared Terraform modules
- `label`, `dynamodb`, `lambda_api`, `observability`, and `budget`.

### Post 1 infra and artifacts
- Terraform root with `versions.tf`, `providers.tf`, `variables.tf`, `main.tf`,
  `outputs.tf`, and scenario tfvars.
- `log_format` toggles plain vs JSON logs.
- `enable_tracing` attaches the AWS Lambda layer for OpenTelemetry.
- `fail_mode` injects an error or slow call inside the `api.create_order` span.
- Post 1 has `app/README.md`, scripts, results templates, screenshots folder,
  `cost.md`, and the full post draft.

### Post 7 scaffold
- `README.md`, `cost.md`, `results/README.md`, `scenarios/README.md`, and
  `.gitkeep` placeholders.

### AWS setup and verification (2026-12-05)
- Installed AWS CLI 2.43.3 to `~/.local/bin/aws`.
- Installed uv 0.13.13.
- Ran `aws login --region eu-north-1 --profile ops-era` successfully.
- Ran the Agent Toolkit wizard with `--yes` and installed 28 skills.
- Added `AWS_MCP_PROXY_PROFILES=ops-era` to the OpenCode MCP config.
- Added the new AWS experience rules to `AGENTS.md` with help level MEDIUM.
- Ran the read-only Post 1 preflight against `eu-north-1`. All checks passed:
  DynamoDB, Lambda, API Gateway, SNS, CloudWatch Logs, CloudWatch alarms, IAM,
  X-Ray, Budgets, and tag resource lookup.

### Post 1 instrumentation corrections
- Replaced the legacy ADOT layer example with the current AWS Lambda layer for
  OpenTelemetry. `eu-north-1` uses:
  `arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30`.
- The layer ARN is now derived from `aws_region` for `us-east-1`, `us-east-2`,
  `us-west-2`, `eu-north-1`, and `ap-southeast-2`. A scenario tfvars override
  is still supported.
- Fixed the Python wrapper path from `/opt/otel-handler` to
  `/opt/otel-instrument`.
- Added a tracing precondition so `enable_tracing = true` fails fast when no
  layer ARN is available.
- Added the AWS managed
  `CloudWatchLambdaApplicationSignalsExecutionRolePolicy` attachment when
  tracing is enabled.
- The OTLP traces endpoint is now derived from the Region.

### Local checks and CI
- Added `post-01-instrument-from-zero/scripts/preflight.sh`.
- Added the `make preflight` target.
- Added `.github/workflows/verify.yml` for Terraform fmt, init, validate, and
  the shared app unit tests.
- Git history exists on `main` and `post-01-instrumentation`.

---

## Verified against live AWS docs

### CloudWatch OTLP and Transaction Search
- OTLP endpoints:
  `https://xray.<region>.amazonaws.com/v1/traces`,
  `https://monitoring.<region>.amazonaws.com/v1/metrics`,
  `https://logs.<region>.amazonaws.com/v1/logs`.
- Transaction Search must be enabled before the traces OTLP endpoint accepts
  spans.
- Transaction Search API flow:
  1. `aws logs put-resource-policy` allowing `xray.amazonaws.com` to
     `logs:PutLogEvents` on `aws/spans` and `/aws/application-signals/data`.
  2. `aws xray update-trace-segment-destination --destination CloudWatchLogs`.
  3. `aws xray update-indexing-rule --name Default --rule
     '{"Probabilistic":{"DesiredSamplingPercentage":N}}'`.
  4. Spans can take about ten minutes to become searchable.
- Collectorless ADOT Python env:
  `OTEL_PYTHON_DISTRO=aws_distro`,
  `OTEL_PYTHON_CONFIGURATOR=aws_configurator`.
- Use `OTEL_TRACES_SAMPLER=parentbased_traceidratio` plus the sampler arg to
  control ingestion cost. Application Signals stays disabled to avoid duplicate
  ingestion.

### ADOT Lambda layer
- The current recommended layer is `AWSOpenTelemetryDistroPython`.
- The Python wrapper is `/opt/otel-instrument`.
- `eu-north-1` layer ARN as of 2026-12-05:
  `arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30`.
- Layer versions differ by Region. The built-in map in `main.tf` covers the
  three new-experience Regions plus `us-east-1` and `us-west-2`.

### Amazon Ergo facts (2026-12-05)
- Ergo-1.0 is GA on Bedrock. It is a 1.1T parameter MoE with 55B active, 1M
  context, 128K max output, and a May 2026 knowledge cutoff.
- Model IDs: `amazon.ergo-1.0`, `us.amazon.ergo-1.0`,
  `global.amazon.ergo-1.0`. In-region inference is not supported.
- Global cross-Region pricing per million tokens: $1.00 input, $3.00 output,
  $0.03 cache read, $1.25 cache write. US cross-Region: $1.10, $3.30, $0.033,
  $1.375.
- Standard, Flex, and Batch share the same rates. Turbo mode is a limited
  preview with pricing TBA.
- Supported: streaming, prompt caching, structured outputs, client-side tool
  use, web search, Guardrails, invocation logs, Batch, and application inference
  profiles.
- Not supported: Knowledge Bases, prompt routing, CountTokens, and watermarking.
- On Bedrock it runs with ZDR and ZOA. Open weights are on Hugging Face under
  the Amazon Ergo Open-Weights License.
- AgentCore harness supports Ergo via the Converse API and the US Geo or Global
  inference profile.

---

## Remaining work (in order)

1. **Run the Post 1 test in the `eu-north-1` project**
   - Create the gitignored `post-01-instrument-from-zero/infra/terraform.tfvars`
     with `owner`, `alarm_email`, `aws_region = "eu-north-1"`, and a small
     `monthly_budget_usd`.
   - Run `make preflight PROFILE=ops-era REGION=eu-north-1`.
   - Run `terraform init -backend=false`, then
     `terraform plan -var-file=baseline.tfvars`, then apply.
   - Walk through baseline, structured, traced, and failure states.
   - Fill `results/results-table-template.md`, `results/screenshots/`, and
     `cost.md` from the real run.
   - Update the post's "What went wrong" and "Results" sections.

2. **Implement Post 2**
   - `app/v1`, `app/v2` (N+1), `app/v3`; load script; py-spy fallback; optional
     module or explainer for CloudWatch profiles (preview).

3. **Implement Post 4**
   - Five IAM scenario modules and scripts, timing harness, least-privilege fixes.

4. **Implement Post 5**
   - Tags, budget, anomaly monitor, optional Bedrock call, spike script,
     cost-per-request calculator.

5. **Implement Post 3**
   - Three incident scenarios, inject/revert scripts, scoring harness, Ops Agent
     setup docs.

6. **Implement Post 6**
   - Config recorder, rules or conformance pack, remediation, CloudTrail,
     scenarios.

7. **Implement Post 7**
   - Triage Lambda, Bedrock Converse call, inference profile config, IAM,
     structured output, fixture set, eval script, prompt caching, cost
     calculator.

8. **Final verification and publish checklist**
   - `make verify`, relative link check, no secrets or real emails, preview
     labels, cost and teardown steps.

9. **Push to GitHub**
   - The remote is `https://github.com/guderian120/aws-ops-agent-era.git`.
   - Push still needs GitHub authentication in this environment.

---

## Known risks and things to verify

- The read-only preflight passed, but it does not prove write permissions. The
  first `terraform apply` is the real test.
- The project is on the FREE plan. If a service is unavailable, run
  `aws freetier get-account-plan-state` and check the Free Tier supported
  services list.
- The old exposed IAM access key `AKIA5OXM6FWICPPJYW7X` and the old `CBUILDER`
  IAM user should be rotated or deleted. The new login uses the managed
  `AccountFullAccessRole`, not the old key.
- If resources suddenly return Access Denied, check the project spend limit in
  AWS Settings > Billing. Only project owners can change it.
- Transaction Search is account-wide, not scoped to this stack. Revert it when
  finished.
- The ADOT layer version can change. Re-check the ADOT layer table before
  publishing.
- Preview features for Posts 2, 3, 5, and 6 are not implemented yet and may be
  gated. Isolate them behind optional modules and label them preview.
- Post 7 uses Ergo 1.0, which is GA, but in-region inference is not supported
  and quotas are account-specific. Verify model access, the inference profile,
  cross-Region IAM, and Service Quotas before building.
- Budget tag filtering is intentionally not used, because cost-allocation tags
  must be activated first. The budget covers the whole project.
- Terraform root modules share `shared/app`; the archive is rebuilt per
  `name_prefix`.

## Resume commands

```bash
cd /mnt/c/Users/AndyAmponsah/CBUILDER/aws-ops-agent-era

# Refresh temporary credentials if needed
aws login --region eu-north-1 --profile ops-era

# Local checks
PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v
make fmt-check
make init-post1
make validate-post1

# Read-only AWS preflight
make preflight PROFILE=ops-era REGION=eu-north-1

# Post 1 baseline (needs terraform.tfvars)
cd post-01-instrument-from-zero/infra
terraform plan -var-file=baseline.tfvars
terraform apply -var-file=baseline.tfvars
```

## Next immediate step

Create `post-01-instrument-from-zero/infra/terraform.tfvars` with the owner,
alarm email, `aws_region = "eu-north-1"`, and a small budget. Then run the
baseline plan and apply. After the run, replace the `<fill>` placeholders in the
post and results tables with real measurements.
