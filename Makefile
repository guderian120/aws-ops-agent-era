SHELL := /bin/bash
TF := terraform
POST1 := post-01-instrument-from-zero
POST2 := post-02-find-the-regression

.PHONY: help fmt fmt-check init-post1 validate-post1 init-post2 validate-post2 \
	preflight test verify \
	plan-baseline apply-baseline plan-structured apply-structured \
	plan-tracing apply-tracing plan-failure apply-failure \
	load-baseline load-structured load-tracing recover \
	destroy-post1 destroy-baseline destroy-structured destroy-tracing \
	plan-post2-v1 apply-post2-v1 plan-post2-v2 apply-post2-v2 \
	plan-post2-v3 apply-post2-v3 seed-post2 \
	load-post2-v1 load-post2-v2 load-post2-v3 profile-post2 destroy-post2 \
	txsearch-status txsearch-apply cost

help: ## Show available targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

fmt: ## Format all Terraform
	$(TF) fmt -recursive

fmt-check: ## Fail if Terraform is not formatted
	$(TF) fmt -check -recursive

init-post1: ## Initialize the Post 1 root module (no backend)
	$(TF) -chdir=$(POST1)/infra init -backend=false

validate-post1: ## Validate the Post 1 root module
	$(TF) -chdir=$(POST1)/infra validate

init-post2: ## Initialize the Post 2 root module (no backend)
	$(TF) -chdir=$(POST2)/infra init -backend=false

validate-post2: ## Validate the Post 2 root module
	$(TF) -chdir=$(POST2)/infra validate

preflight: ## Read-only AWS permission check for Post 1
	$(POST1)/scripts/preflight.sh $(if $(PROFILE),--profile $(PROFILE),) $(if $(REGION),--region $(REGION),)

test: ## Run shared app unit tests
	PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v

verify: fmt-check validate-post1 validate-post2 test ## Local checks that need no AWS credentials

plan-baseline: ## Plan the Post 1 baseline stack (plain logs)
	$(TF) -chdir=$(POST1)/infra plan -var-file=baseline.tfvars

apply-baseline: ## Apply the Post 1 baseline stack (plain logs)
	$(TF) -chdir=$(POST1)/infra apply -var-file=baseline.tfvars

plan-structured: ## Plan the Post 1 stack with JSON logs, no tracing
	$(TF) -chdir=$(POST1)/infra plan -var-file=structured.tfvars

apply-structured: ## Apply the Post 1 stack with JSON logs, no tracing
	$(TF) -chdir=$(POST1)/infra apply -var-file=structured.tfvars

plan-tracing: ## Plan the Post 1 instrumented stack
	$(TF) -chdir=$(POST1)/infra plan -var-file=tracing.tfvars

apply-tracing: ## Apply the Post 1 instrumented stack
	$(TF) -chdir=$(POST1)/infra apply -var-file=tracing.tfvars

plan-failure: ## Plan the Post 1 stack with a forced 500
	$(TF) -chdir=$(POST1)/infra plan -var-file=failure.tfvars

apply-failure: ## Apply the Post 1 stack with a forced 500
	$(TF) -chdir=$(POST1)/infra apply -var-file=failure.tfvars

load-baseline: ## Load test using API_URL (LABEL=baseline by default)
	API_URL="$${API_URL:?set API_URL from terraform output}" LABEL="$${LABEL:-baseline}" \
		$(POST1)/scripts/load-test.sh

load-structured: ## Load test using API_URL (LABEL=structured by default)
	API_URL="$${API_URL:?set API_URL from terraform output}" LABEL="$${LABEL:-structured}" \
		$(POST1)/scripts/load-test.sh

load-tracing: ## Load test using API_URL (LABEL=tracing by default)
	API_URL="$${API_URL:?set API_URL from terraform output}" LABEL="$${LABEL:-tracing}" \
		$(POST1)/scripts/load-test.sh

recover: ## Revert failure injection back to the instrumented stack
	$(POST1)/scripts/recover.sh

destroy-post1: ## Destroy Post 1 using tracing.tfvars (prompts)
	shared/scripts/teardown.sh $(POST1) --tfvars tracing.tfvars

destroy-baseline: ## Destroy Post 1 using baseline.tfvars (prompts)
	shared/scripts/teardown.sh $(POST1) --tfvars baseline.tfvars

destroy-structured: ## Destroy Post 1 using structured.tfvars (prompts)
	shared/scripts/teardown.sh $(POST1) --tfvars structured.tfvars

destroy-tracing: ## Destroy Post 1 using tracing.tfvars (prompts)
	shared/scripts/teardown.sh $(POST1) --tfvars tracing.tfvars

plan-post2-v1: ## Plan the Post 2 v1 baseline (batch read)
	$(TF) -chdir=$(POST2)/infra plan -var-file=v1.tfvars

apply-post2-v1: ## Apply the Post 2 v1 baseline (batch read)
	$(TF) -chdir=$(POST2)/infra apply -var-file=v1.tfvars

plan-post2-v2: ## Plan the Post 2 v2 regression (N+1 read)
	$(TF) -chdir=$(POST2)/infra plan -var-file=v2.tfvars

apply-post2-v2: ## Apply the Post 2 v2 regression (N+1 read)
	$(TF) -chdir=$(POST2)/infra apply -var-file=v2.tfvars

plan-post2-v3: ## Plan the Post 2 v3 fix (batch read)
	$(TF) -chdir=$(POST2)/infra plan -var-file=v3.tfvars

apply-post2-v3: ## Apply the Post 2 v3 fix (batch read)
	$(TF) -chdir=$(POST2)/infra apply -var-file=v3.tfvars

seed-post2: ## Seed 500 orders for the Post 2 customer
	API_URL="$${API_URL:?set API_URL from terraform output}" $(POST2)/scripts/seed.sh

load-post2-v1: ## Load test Post 2 (LABEL=v1 by default)
	API_URL="$${API_URL:?set API_URL from terraform output}" LABEL="$${LABEL:-v1}" \
		$(POST2)/scripts/load-test.sh

load-post2-v2: ## Load test Post 2 (LABEL=v2 by default)
	API_URL="$${API_URL:?set API_URL from terraform output}" LABEL="$${LABEL:-v2}" \
		$(POST2)/scripts/load-test.sh

load-post2-v3: ## Load test Post 2 (LABEL=v3 by default)
	API_URL="$${API_URL:?set API_URL from terraform output}" LABEL="$${LABEL:-v3}" \
		$(POST2)/scripts/load-test.sh

profile-post2: ## Record a local py-spy flame graph (READ_STRATEGY=n_plus_one by default)
	READ_STRATEGY="$${READ_STRATEGY:-n_plus_one}" $(POST2)/scripts/profile-local.sh

destroy-post2: ## Destroy the Post 2 stack using v3.tfvars (prompts)
	$(POST2)/scripts/teardown.sh

txsearch-status: ## Show Transaction Search destination status
	shared/scripts/enable_transaction_search.sh --status

txsearch-apply: ## Enable Transaction Search (account-wide)
	shared/scripts/enable_transaction_search.sh --apply

cost: ## Report tagged spend for this month
	python3 shared/scripts/cost_report.py
