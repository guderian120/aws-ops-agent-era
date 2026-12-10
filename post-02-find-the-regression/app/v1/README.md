# v1: fast baseline

No code fork. This version runs the shared app in `shared/app` with:

```text
READ_STRATEGY=batch
service_version=1.0.0
```

The list route queries the `customer-index` for order ids, then hydrates them
with one `BatchGetItem` call. Terraform scenario: `infra/v1.tfvars`.
