# Session state: Operating AWS in the Agent Era

Last updated: 2026-12-16 (Posts 1 and 2 complete; Post 2 measured, captured, and torn down)

Use this file to resume work. It records decisions, what is done, what was
verified against live AWS, and the exact next steps.

## Decisions locked in

- **IaC:** Terraform (`>= 1.6`, AWS provider `~> 5.0`, archive `~> 2.4`).
- **Runtime:** Python 3.12 Lambda.
- **API:** API Gateway HTTP API (payload v2) + two Lambdas + DynamoDB.
- **Second hop:** `enrich` Lambda invoked synchronously, W3C trace headers forwarded.
- **AWS experience:** new AWS experience, project-based account.
- **Selected Region:** `eu-north-1`.
- **AWS account:** `924988616080`, role `AccountFullAccessRole`.
- **AWS profile:** `ops-era-tf` for the AWS CLI.
- **Measurements policy:** never fabricate numbers. `results/` files must come from a real run.

## Environment observed

- Working dir: `/mnt/c/Users/AndyAmponsah/CBUILDER/aws-ops-agent-era`
- Terraform 1.15.6, Python 3.14 local, AWS CLI 2.43.3.
- `ops-era-tf` uses `login_session` in `~/.aws/config`, not `credential_process`.
  Terraform cannot read `login_session`; export temporary credentials first:
  `eval "$(aws configure export-credentials --profile ops-era-tf --format env)"`.
- The AWS login session expired on 2026-12-08. Run `aws login` before the next
  AWS or Terraform plan/apply.
- Unit tests: 12/12 pass with
  `PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v`.

## Completed

### Post 1
- Terraform root, shared modules, app, scripts, and post draft are implemented.
- Baseline, structured, traced, and failure runs completed.
- Latency medians: baseline p50 `847.9` / p99 `1983.5`; structured `737.2` /
  `2655.8`; traced `797.4` / `4492.6` ms.
- Failure drill completed: `ops-era-post01-api-5xx` reached `ALARM`,
  `FAIL_MODE=error`, and `failure-r1.csv` has 60 requests all `500`.
- Screenshots captured: `trace-timeline.png`, `alarm-firing.png`,
  `failing-span.png`, `dashboard.png`.
- Post 1 stack destroyed and verified gone: no Lambda, DynamoDB, HTTP API, or
  Lambda log groups.
- `cost.md` records tagged spend `$0.00` and whole-account `$0.00`, with the
  caveat that credits/free tier/Cost Explorer lag can hide a small charge.
- `dynamodb-span.png` is missing. It cannot be recaptured without redeploying
  Post 1; `results/README.md` records the gap.
- Cold starts were skipped by user decision; failure time-to-root-cause was not
  recorded.

### Post 2
- Terraform root: `post-02-find-the-regression/infra/` with shared modules,
  `READ_STRATEGY`, v1/v2/v3 tfvars, outputs, and budget/alarms.
- Shared app read paths:
  - `query`: one customer-index query returning full items.
  - `batch`: query ids, then `BatchGetItem` in 100-key chunks.
  - `n_plus_one`: query ids, then one `GetItem` per order.
- `shared/app/tests/test_handlers.py` covers query, batch, and N+1.
- Scripts: `seed.sh`, `load-test.sh`, `profile-local.sh` (py-spy), `profile_once.py`,
  and `teardown.sh`.
- Post 2 README, results, and cost files are final; root README marks Post 2 complete.
- CloudWatch Profiles verified as preview with **no supported Lambda profiler**.
  Post 2 uses local `py-spy` and labels it as the fallback.
- Terraform validate passes for Post 2 (run it alone; under memory pressure the
  provider can transiently fail to report its schema).
- Post 2 clean measurement runs on 2026-12-15/16 UTC:
  - 500 orders; 100 requests at concurrency 2, except `v2-r3` at 50 requests.
  - Median p50: v1 `1315.6 ms`, v2 `6961.3 ms` (5.3x), v3 `1271.2 ms`.
  - X-Ray: v1/v3 have 6 DynamoDB spans; v2 has 501 (1 Query + 500 GetItem).
  - Local `py-spy` flame graphs saved for batch and N+1; SVGs under results/screenshots/.
- Post 2 captured evidence is in `post-02-find-the-regression/results/screenshots/`.
  The full unzoomed v2 trace was not saved separately; the zoomed view and trace
  IDs/segment counts are recorded. Local profiling stalled during the N+1 rerun;
  the saved N+1 SVG contains the `_list_orders_n_plus_one` / `get_order` frames.
- Post 2 stack destroyed on 2026-12-16 (21 resources); no `ops-era-post02`
  Lambda, table, alarm, dashboard, or log group remains. Transaction Search
  reverted to `XRay` (`ACTIVE`). Cost Explorer reported `$0.00` for the reported
  days (2026-12-14 to 2026-12-15; 2026-12-16 was still inside the lag window).

### Root docs
- Root README marks Post 2 as `Complete` and includes a Post 2 quickstart.
- Makefile has `init-post2`, `validate-post2`, v1/v2/v3 plan/apply, seed, load,
  profile, and teardown targets.
- `.gitignore` allows `v1.tfvars`, `v2.tfvars`, and `v3.tfvars` while keeping the
  real `terraform.tfvars` local.

## Verified AWS behavior

- OTLP traces endpoint: `https://xray.<region>.amazonaws.com/v1/traces`.
- Transaction Search must be enabled before traces are accepted.
- Transaction Search was reverted to `XRay` on 2026-12-16; status confirmed
  `ACTIVE`.
- ADOT Lambda layer used: `AWSOpenTelemetryDistroPython:30` in `eu-north-1`.
- CloudWatch Profiles: no Lambda profiler and no AWS CLI command. Requires AWS
  MCP or console access for supported compute types.
- DynamoDB table has a `customer-index` GSI with `ALL` projection.

## Remaining work (in order)

1. **Implement Post 4**
   - Five IAM scenario modules, scripts, timing harness, least-privilege fixes.

2. **Implement Post 5**
   - Tags, budget, anomaly monitor, optional Bedrock call, spike script,
     cost-per-request calculator.

3. **Implement Post 3**
   - Three incident scenarios, inject/revert scripts, scoring harness, Ops Agent
     setup docs.

4. **Implement Post 6**
   - Config recorder, rules or conformance pack, remediation, CloudTrail.

5. **Implement Post 7**
   - Triage Lambda, Bedrock Converse call, inference profile config, IAM,
     structured output, fixture set, eval, prompt caching, cost calculator.

6. **Final verification and publish checklist**
   - `make verify`, relative link check, no secrets or real emails, preview
     labels, cost and teardown steps.

7. **Push to GitHub**
   - Remote: `https://github.com/guderian120/aws-ops-agent-era.git`.
   - Push still needs GitHub authentication in this environment.

## Known risks and things to verify

- The read-only preflight passed but does not prove write permissions.
- The project is on the FREE plan. If a service is unavailable, run
  `aws freetier get-account-plan-state` and check the supported-services list.
- If resources return Access Denied, check the project spend limit in AWS
  Settings > Billing.
- Transaction Search is account-wide, not scoped to this stack.
- The ADOT layer version can change; re-check before publishing.
- Post 1 `failure.csv` is stale (healthy-stack run). Use `failure-r1.csv`.
- Post 1 is destroyed, so trace and DynamoDB span screenshots cannot be
  recaptured without redeploying.
