# Operating AWS in the Agent Era

A seven-part, hands-on series about running AWS with telemetry, profiles, agents,
cost controls and guardrails. Every post is backed by a deployable Terraform
stack plus scripts, and every number is meant to come from a real run.

> **Repository status:** foundation, Post 1, and Post 2 infrastructure are
> implemented and validated locally. Measurements and screenshots are captured
> when you deploy into your own AWS account. Preview features are labelled and
> isolated.

## The series

| # | Post | Core question | Status |
|---|------|---------------|--------|
| 1 | [Instrument from zero](post-01-instrument-from-zero/README.md) | Can I follow one request across logs, metrics and traces? | Infra + app ready |
| 2 | [Find the regression](post-02-find-the-regression/README.md) | Can I locate a slow function after a bad deploy? | Infra + app ready |
| 3 | [Ops Agent vs you](post-03-ops-agent-vs-you/README.md) | Is an AI ops agent faster or more accurate than me? | Scaffolded |
| 4 | [Debugging access denied](post-04-debugging-access-denied/README.md) | How much time does Access Troubleshooter save? | Scaffolded |
| 5 | [Cost operations](post-05-cost-operations/README.md) | Where did this bill come from? | Scaffolded |
| 6 | [Guardrails and audit](post-06-guardrails-and-audit/README.md) | Can I prove compliance and auto-fix drift? | Scaffolded |
| 7 | [Amazon Ergo on Bedrock](post-07-amazon-ergo/README.md) | Does a faster, cheaper model lower cost per task? | Scaffolded |

Recommended publishing order: 1, 2, 4, 5, 3, 6, 7.

## Architecture

```mermaid
flowchart LR
  client[Client] -->|POST /orders\nGET /orders/{id}\nGET /orders?customer=| api[API Gateway\nHTTP API]
  api --> fn[API Lambda\nPython 3.12]
  fn -->|PutItem / GetItem / Query| ddb[(DynamoDB\norders + customer-index)]
  fn -->|Invoke with trace context| enrich[Enrich Lambda\nsecond hop]
  fn --> logs[CloudWatch Logs\nlogs + request id]
  enrich --> logs
  fn -. OTLP traces .-> cw[CloudWatch / Transaction Search]
  enrich -. OTLP traces .-> cw
```

The same application code runs in three steps:

- **Baseline**: plain text logs, no OpenTelemetry layer.
- **Structured**: JSON logs with request id, no OpenTelemetry layer.
- **Traced**: ADOT Lambda layer, OTLP traces, custom spans and attributes.

The switches are Terraform configuration, not a code fork, so before and after
results are comparable.

## Repository layout

```
aws-ops-agent-era/
  shared/
    app/                  # Python 3.12 Lambda app (api, enrich, common, tests)
    infra/modules/        # label, dynamodb, lambda_api, observability, budget
    scripts/              # load test, cost report, teardown, Transaction Search
  post-01-instrument-from-zero/
    README.md             # the post draft
    infra/                # Terraform root + baseline/tracing/failure tfvars
    app/                  # notes on the shared app and tracing points
    scripts/              # load-test, fail, recover, teardown wrappers
    results/              # methodology, CSV templates, captured evidence
    cost.md               # pricing model + measured cost table
  post-02-find-the-regression/
    README.md             # the post draft
    infra/                # Terraform root + v1/v2/v3 tfvars
    app/                  # notes on the shared app and read strategies
    scripts/              # seed, load-test, py-spy profile, teardown wrappers
    results/              # methodology, CSV templates, captured evidence
    cost.md               # pricing model + measured cost table
  post-03 ... post-06/    # scaffolds, filled in phase by phase
  SESSION-STATE.md        # implementation handoff notes
```

## Prerequisites

- Terraform >= 1.6
- AWS CLI v2.32+ with `aws login` for the new AWS experience, or credentials for a **sandbox** account
- Python 3.12+ (local tests and scripts)
- An email address for budget and alarm notifications
- Budgets and CloudWatch permissions in the target project

The examples use the `eu-north-1` project Region. Confirm your selected Region in AWS Settings > View all projects > Overview > Additional Info > Region.

## Safety first

1. Create a monthly AWS Budget before applying anything (the stack creates one
   when `alarm_email` is set).
2. Every resource is tagged `project=ops-agent-era`, `post=NN`, `owner=...`.
3. Each post has a teardown path; run it when you finish.
4. Record the real cost in each `cost.md`.
5. Use a dedicated sandbox account where possible.
6. Never put secrets, personal data or employer-confidential details in code,
   screenshots or span attributes.

## Quickstart (Post 1)

```bash
# 1. Local checks and read-only AWS preflight
make test
make init-post1
make validate-post1
make preflight PROFILE=ops-era-tf REGION=eu-north-1

# 2. Edit the gitignored terraform.tfvars (owner, email, region, budget)
cd post-01-instrument-from-zero/infra
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars

# 3. Baseline with plain logs (the "before" state)
terraform apply -var-file=baseline.tfvars

# 4. Structured JSON logs, still no tracing
terraform apply -var-file=structured.tfvars
export API_URL="$(terraform output -raw api_url)"
LABEL=structured REQUESTS=100 CONCURRENCY=10 \
  ../../post-01-instrument-from-zero/scripts/load-test.sh

# 5. The ADOT layer ARN is derived from the Region. Enable Transaction
#    Search, then add traces.
../../shared/scripts/enable_transaction_search.sh --apply --region eu-north-1 --index-percentage 1
terraform apply -var-file=tracing.tfvars
LABEL=tracing REQUESTS=100 CONCURRENCY=10 \
  ../../post-01-instrument-from-zero/scripts/load-test.sh

# 6. Break it on purpose and time the investigation
terraform apply -var-file=failure.tfvars
# follow post-01 README steps, then recover:
terraform apply -var-file=tracing.tfvars

# 7. Cost and cleanup
python3 ../../shared/scripts/cost_report.py
../../shared/scripts/teardown.sh ../../post-01-instrument-from-zero --tfvars tracing.tfvars
```

## Quickstart (Post 2)

```bash
# Terraform does not read `login_session` profiles. Export temporary creds.
eval "$(aws configure export-credentials --profile ops-era-tf --format env)"

cp post-02-find-the-regression/infra/terraform.tfvars.example \
  post-02-find-the-regression/infra/terraform.tfvars
$EDITOR post-02-find-the-regression/infra/terraform.tfvars

make init-post2
make validate-post2

# v1: fast batch read
make apply-post2-v1
export API_URL="$(terraform -chdir=post-02-find-the-regression/infra output -raw api_url)"
make seed-post2
make load-post2-v1

# v2: the N+1 regression
make apply-post2-v2
make load-post2-v2

# Profiles is preview and has no Lambda support; this is a local py-spy fallback.
pip install --user py-spy
make profile-post2

# v3: batch restored
make apply-post2-v3
make load-post2-v3

make destroy-post2
```

## Measurements policy

- Nothing in `results/` is invented. Tables ship with `<fill>` placeholders and
  the exact command that produces each number.
- Repeat load tests at least three times and report the method.
- State the number of runs behind any claim.

## Preview and `VERIFY` policy

Several capabilities referenced by later posts are preview or newly announced.
Anything marked `VERIFY` in a post must be checked against current AWS docs
before publishing, and preview features must be labelled as preview. The
GA-core path (Logs, metrics, traces, DynamoDB, Config basics, Budgets) is built
to work without preview access.

## Verified environmental facts (2026-12-03)

- OTLP traces: `https://xray.<region>.amazonaws.com/v1/traces`
- OTLP metrics: `https://monitoring.<region>.amazonaws.com/v1/metrics`
- OTLP logs: `https://logs.<region>.amazonaws.com/v1/logs`
- Transaction Search must be enabled before sending traces to the OTLP endpoint.
- The ADOT layer ARN in the example tfvars is a placeholder. Confirm the
  current version in the ADOT docs.

## Verified Amazon Ergo facts (2026-12-05)

- Ergo-1.0 is generally available on Bedrock. It is a 1.1 trillion parameter
  mixture-of-experts model with 55 billion active parameters, a 1M token
  context window, 128K max output, and a May 2026 knowledge cutoff.
- Model IDs: `amazon.ergo-1.0`, `us.amazon.ergo-1.0`, `global.amazon.ergo-1.0`.
  In-region inference is not supported.
- Global cross-region pricing per million tokens: $1.00 input, $3.00 output,
  $0.03 cache read, $1.25 cache write. US cross-region: $1.10, $3.30, $0.033,
  $1.375.
- Standard, Flex, and Batch use the same rates. Turbo mode is a limited preview
  with pricing to be announced.
- Supported: streaming, prompt caching, structured outputs, client-side tool
  use, web search, Guardrails, invocation logs, Batch, and application inference
  profiles. Not supported: Knowledge Bases, prompt routing, CountTokens, and
  watermarking.
- On Bedrock it runs with zero data retention and zero operator access. Open
  weights are on Hugging Face under the Amazon Ergo Open-Weights License.
