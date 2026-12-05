#!/usr/bin/env python3
"""Dependency-free load tester for the orders API.

Examples:
    python3 shared/scripts/load_test.py --url https://abc.execute-api.us-east-1.amazonaws.com --requests 100 --concurrency 10
    python3 shared/scripts/load_test.py --url "$API_URL" --requests 200 --concurrency 20 --output results/run.csv --label tracing

Outputs a summary with p50/p90/p95/p99 latency and, optionally, a per-request
CSV for building the before/after tables in the posts.
"""

import argparse
import csv
import json
import statistics
import sys
import time
import urllib.error
import urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone


def parse_args():
    parser = argparse.ArgumentParser(description="Load test the orders demo API.")
    parser.add_argument("--url", required=True, help="Base URL, for example https://abc.execute-api.us-east-1.amazonaws.com")
    parser.add_argument("--path", default="/orders", help="Request path (default: /orders)")
    parser.add_argument("--method", default="POST", help="HTTP method (default: POST)")
    parser.add_argument("--requests", type=int, default=100, help="Number of requests (default: 100)")
    parser.add_argument("--concurrency", type=int, default=10, help="Parallel workers (default: 10)")
    parser.add_argument("--warmup", type=int, default=0, help="Warmup requests that are not measured")
    parser.add_argument("--customer", default="cust-load", help="Customer id used in the default payload")
    parser.add_argument("--payload", default="", help="Raw JSON body (POST/PUT/PATCH only)")
    parser.add_argument("--header", action="append", default=[], metavar="KEY:VALUE", help="Extra request header (repeatable)")
    parser.add_argument("--timeout", type=float, default=10.0, help="Per-request timeout in seconds")
    parser.add_argument("--output", default="", help="Write per-request results to this CSV path")
    parser.add_argument("--label", default="", help="Label stored in the CSV")
    parser.add_argument("--fail-on-error", action="store_true", help="Exit non-zero if any request is not 2xx")
    args = parser.parse_args()

    if args.requests < 1:
        parser.error("--requests must be >= 1")
    if args.concurrency < 1:
        parser.error("--concurrency must be >= 1")
    return args


def build_url(base, path):
    if not path.startswith("/"):
        path = "/" + path
    return base.rstrip("/") + path


def build_headers(args):
    headers = {
        "content-type": "application/json",
        "user-agent": "ops-agent-era-load-test/1.0",
    }
    for raw in args.header:
        if ":" not in raw:
            raise SystemExit("--header must be 'Key: Value', got: {}".format(raw))
        key, value = raw.split(":", 1)
        headers[key.strip()] = value.strip()
    return headers


def build_body(args):
    if args.method.upper() in ("GET", "HEAD", "DELETE"):
        return None
    if args.payload:
        try:
            json.loads(args.payload)
        except ValueError as exc:
            raise SystemExit("--payload is not valid JSON: {}".format(exc))
        return args.payload.encode("utf-8")
    payload = {"customer": args.customer, "amount": 1, "note": "load test"}
    return json.dumps(payload).encode("utf-8")


def one_request(url, method, headers, body, timeout):
    started = time.perf_counter()
    status = None
    error = ""
    request = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            status = response.getcode()
            response.read()
    except urllib.error.HTTPError as exc:
        status = exc.code
        try:
            exc.read()
        except Exception:
            pass
    except Exception as exc:  # noqa: BLE001 - count network failures without aborting the run
        error = "{}: {}".format(type(exc).__name__, exc)
    latency_ms = (time.perf_counter() - started) * 1000.0
    return latency_ms, status, error


def percentile(sorted_values, pct):
    if not sorted_values:
        return 0.0
    if len(sorted_values) == 1:
        return sorted_values[0]
    position = (len(sorted_values) - 1) * (pct / 100.0)
    lower = int(position)
    upper = min(lower + 1, len(sorted_values) - 1)
    if lower == upper:
        return sorted_values[lower]
    weight = position - lower
    return sorted_values[lower] * (1 - weight) + sorted_values[upper] * weight


def summarize(values):
    if not values:
        return {"count": 0, "min": 0.0, "mean": 0.0, "p50": 0.0, "p90": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
    ordered = sorted(values)
    return {
        "count": len(ordered),
        "min": ordered[0],
        "mean": statistics.fmean(ordered),
        "p50": percentile(ordered, 50),
        "p90": percentile(ordered, 90),
        "p95": percentile(ordered, 95),
        "p99": percentile(ordered, 99),
        "max": ordered[-1],
    }


def main():
    args = parse_args()
    url = build_url(args.url, args.path)
    headers = build_headers(args)
    body = build_body(args)
    method = args.method.upper()

    print("target: {} {}".format(method, url))
    print("requests: {}  concurrency: {}  warmup: {}".format(args.requests, args.concurrency, args.warmup))

    if args.warmup:
        for _ in range(args.warmup):
            one_request(url, method, headers, body, args.timeout)

    started = time.perf_counter()
    futures = []
    with ThreadPoolExecutor(max_workers=args.concurrency) as pool:
        for _ in range(args.requests):
            futures.append(pool.submit(one_request, url, method, headers, body, args.timeout))
        results = [future.result() for future in as_completed(futures)]
    elapsed = time.perf_counter() - started

    latencies = [result[0] for result in results]
    success = [result[0] for result in results if result[1] and 200 <= result[1] < 300]
    statuses = Counter(result[1] for result in results)
    failures = [result for result in results if result[2]]
    non_2xx = len(results) - len(success)

    all_stats = summarize(latencies)
    success_stats = summarize(success)

    print("")
    print("status: " + "  ".join(
        "{}={}".format("network-error" if code is None else code, count)
        for code, count in sorted(statuses.items(), key=lambda item: str(item[0]))
    ))
    print("duration_s: {:.2f}  throughput_rps: {:.2f}".format(elapsed, len(results) / elapsed if elapsed else 0.0))
    print("latency_ms (all):    " + format_stats(all_stats))
    print("latency_ms (2xx):    " + format_stats(success_stats))
    if failures:
        print("network errors: {}".format(len(failures)))
        for _, _, error in failures[:5]:
            print("  - {}".format(error))

    if args.output:
        write_csv(args.output, args.label, results)
        print("wrote: {}".format(args.output))

    if args.fail_on_error and (failures or non_2xx):
        return 1
    return 0


def format_stats(stats):
    return "n={count} min={min:.1f} mean={mean:.1f} p50={p50:.1f} p90={p90:.1f} p95={p95:.1f} p99={p99:.1f} max={max:.1f}".format(**stats)


def write_csv(path, label, results):
    timestamp = datetime.now(timezone.utc).isoformat()
    with open(path, "w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(["timestamp", "label", "sequence", "status", "latency_ms", "error"])
        for index, (latency_ms, status, error) in enumerate(results, start=1):
            writer.writerow([
                timestamp,
                label,
                index,
                "" if status is None else status,
                "{:.3f}".format(latency_ms),
                error,
            ])


if __name__ == "__main__":
    sys.exit(main())
