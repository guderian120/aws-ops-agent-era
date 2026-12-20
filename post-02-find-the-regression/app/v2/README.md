# v2: the regression

No code fork. This version runs the shared app with:

```text
READ_STRATEGY=n_plus_one
service_version=2.0.0
```

The list route still queries the ids once, but then calls `GetItem` once per
order. With 500 orders, one request becomes one Query plus 500 GetItem calls.
Terraform scenario: `infra/v2.tfvars`.
