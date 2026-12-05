# Post 5 results

> Status: no measurements yet. Cost Explorer lags by about 24 hours, so plan a wait.

## Capture list

- Cost Explorer before and after tagging.
- Spend by service and by team tag.
- Alert email or notification and how long it took to arrive.
- Cost per AI request for at least two configurations.
- Actual total spend for the post.

## Cost per request

```
cost_per_request = (input_tokens * input_price + output_tokens * output_price) / request_count
```

Pull input and output token counts from the model response or the usage logs. Pull prices from the official page on the run date and cite it.

## Tables

| Team tag | Spend | Notes |
|----------|-------|-------|
| team-a | `<fill>` | `<fill>` |
| team-b | `<fill>` | `<fill>` |
| unattributed | `<fill>` | explain why |

| Configuration | Input tokens/request | Output tokens/request | Cost/request | Notes |
|---------------|----------------------|-----------------------|--------------|-------|
| Model A, short prompt | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| Model B or longer prompt | `<fill>` | `<fill>` | `<fill>` | `<fill>` |

| Alert | Expected | Actual delay | Notes |
|-------|----------|--------------|-------|
| Budget 80% | `<fill>` | `<fill>` | `<fill>` |
| Anomaly monitor | `<fill>` | `<fill>` | `<fill>` |
