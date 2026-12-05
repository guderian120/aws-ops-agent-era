# Post 7 results

> Status: no measurements yet.

## Capture list

- Latency and time to first token for every incident.
- Input, output, cache read, and cache write tokens from the response usage.
- Cost per incident, calculated from the run-date prices.
- Correctness score against the expected cause.
- Schema validity result.
- Throttle and error responses.
- The inference profile ID and source region used.
- Whether prompt caching was on or off.

## Fixture set

Use 20 to 30 incidents. Cover at least these categories:

| Category | Example alarm |
|----------|---------------|
| Bad deploy | API 5xx spike after a version change |
| IAM deny | Lambda cannot read the table |
| DynamoDB throttle | Read capacity or on-demand burst limit |
| Cold start | Init duration spike after a config change |
| Timeout | Downstream call exceeds the function timeout |
| Bad configuration | Missing environment variable or wrong table name |

Each fixture needs an alarm payload, a short log excerpt, and a hand-written expected cause. Keep the expected cause out of the prompt.

## Scoring

| Score | Meaning |
|-------|---------|
| Correct | Names the same root cause as the expected answer |
| Partial | Points at the right area but misses the specific cause |
| Wrong | Names a different cause or invents evidence |

Report the counts and the percentage. Include at least one wrong answer in the post. Do not tune the prompt after scoring without re-running the whole set.

## Latency method

Use streaming to capture time to first token and total time. Report p50 and p99 over the fixture set. State the source region and the inference profile, because cross-region routing changes both. Run the set three times and report the median run, not the best one.

## Cost method

Calculate cost from the returned usage and the prices on the run date. Show the formula in the post. Do not estimate tokens with a local tokenizer unless you label it as an estimate.

## Comparison tables

| Run | Profile | Caching | p50 total (ms) | p99 total (ms) | p50 TTFT (ms) | Median cost | Correct | Partial | Wrong |
|-----|---------|---------|----------------|----------------|---------------|-------------|---------|---------|-------|
| 1 | `global.amazon.ergo-1.0` | off | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| 2 | `us.amazon.ergo-1.0` | off | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |
| 3 | `global.amazon.ergo-1.0` | on | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` | `<fill>` |

| Schema check | Result |
|--------------|--------|
| Valid JSON | `<fill>` |
| All required fields present | `<fill>` |
| Confidence value allowed | `<fill>` |

## Screenshots

- A successful structured triage response.
- The Bedrock usage fields for one call.
- A throttled or failed call, if one occurs.
- The cost report after the run.
