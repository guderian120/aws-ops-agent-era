# v3: fixed

No code fork. This version restores the batch hydration path:

```text
READ_STRATEGY=batch
service_version=3.0.0
```

The response shape is unchanged. Only the number of DynamoDB calls changes.
Terraform scenario: `infra/v3.tfvars`.
