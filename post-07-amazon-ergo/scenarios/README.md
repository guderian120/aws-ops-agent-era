# Post 7 scenarios

Each scenario is one synthetic incident used to score the triage function.

## File shape

Use one JSON file per incident:

```json
{
  "id": "bad-deploy-01",
  "category": "bad deploy",
  "alarm": {
    "name": "ops-era-post01-api-5xx",
    "state": "ALARM",
    "reason": "Threshold Crossed"
  },
  "logs": [
    "2026-12-05T02:07:11Z ERROR request completed status_code=500 route=POST /orders",
    "2026-12-05T02:07:11Z ERROR unhandled error exception=RuntimeError"
  ],
  "expected_cause": "The new version raises an exception inside api.create_order.",
  "expected_next_step": "Inspect the failing span and the version that was deployed."
}
```

## Rules

- Keep `expected_cause` out of the prompt sent to the model.
- Keep log excerpts short, 5 to 15 lines.
- Use synthetic data only. No real account IDs, emails, or customer data.
- Cover at least one scenario where the correct answer is not obvious from the alarm name.
- Record whether the model was right, partial, or wrong before changing the prompt.
