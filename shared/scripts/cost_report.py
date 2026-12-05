#!/usr/bin/env python3
"""Cost Explorer report filtered by a cost-allocation tag.

Cost allocation tags must be activated in Billing before tag filters return
data, and Cost Explorer data lags by roughly 24 hours.

Examples:
    python3 shared/scripts/cost_report.py
    python3 shared/scripts/cost_report.py --start 2026-12-01 --end 2026-12-08 --output csv
    python3 shared/scripts/cost_report.py --no-tag-filter
"""

import argparse
import csv
import json
import sys
from datetime import date, timedelta

import boto3
from botocore.exceptions import BotoCoreError, ClientError


def parse_args():
    parser = argparse.ArgumentParser(description="Report AWS spend, optionally filtered by a tag.")
    parser.add_argument("--start", default=date.today().replace(day=1).isoformat(), help="Start date (inclusive), YYYY-MM-DD")
    parser.add_argument("--end", default=(date.today() + timedelta(days=1)).isoformat(), help="End date (exclusive), YYYY-MM-DD")
    parser.add_argument("--granularity", default="DAILY", choices=["DAILY", "MONTHLY"], help="Cost Explorer granularity")
    parser.add_argument("--group-by", default="SERVICE", help="Dimension to group by (default: SERVICE)")
    parser.add_argument("--tag-key", default="project", help="Cost allocation tag key (default: project)")
    parser.add_argument("--tag-value", default="ops-agent-era", help="Cost allocation tag value")
    parser.add_argument("--no-tag-filter", action="store_true", help="Report the whole account instead of one tag")
    parser.add_argument("--output", default="table", choices=["table", "json", "csv"], help="Output format")
    return parser.parse_args()


def build_filter(args):
    if args.no_tag_filter:
        return None
    return {
        "Tags": {
            "Key": args.tag_key,
            "Values": [args.tag_value],
            "MatchOptions": ["EQUALS"],
        }
    }


def fetch_rows(args):
    client = boto3.client("ce", region_name="us-east-1")
    request = {
        "TimePeriod": {"Start": args.start, "End": args.end},
        "Granularity": args.granularity,
        "Metrics": ["UnblendedCost"],
        "GroupBy": [{"Type": "DIMENSION", "Key": args.group_by}],
    }
    cost_filter = build_filter(args)
    if cost_filter:
        request["Filter"] = cost_filter

    rows = []
    pages = 0
    next_token = None
    while True:
        if next_token:
            request["NextPageToken"] = next_token
        page = client.get_cost_and_usage(**request)
        pages += 1
        for result in page.get("ResultsByTime", []):
            period = result["TimePeriod"]["Start"]
            for group in result.get("Groups", []):
                amount = float(group["Metrics"]["UnblendedCost"]["Amount"])
                rows.append({
                    "period": period,
                    "group": group["Keys"][0],
                    "unblended_cost_usd": amount,
                })
        next_token = page.get("NextPageToken")
        if not next_token:
            break
    return rows, pages


def emit(rows, args):
    total = sum(row["unblended_cost_usd"] for row in rows)
    if args.output == "json":
        print(json.dumps({"total_usd": round(total, 4), "rows": rows}, indent=2))
        return
    if args.output == "csv":
        writer = csv.writer(sys.stdout)
        writer.writerow(["period", "group", "unblended_cost_usd"])
        for row in rows:
            writer.writerow([row["period"], row["group"], "{:.4f}".format(row["unblended_cost_usd"])])
        writer.writerow(["TOTAL", "", "{:.4f}".format(total)])
        return

    print("period      {:40s} USD".format("group"))
    for row in rows:
        print("{:11s} {:40s} {:0.4f}".format(row["period"], row["group"][:40], row["unblended_cost_usd"]))
    print("{:11s} {:40s} {:0.4f}".format("TOTAL", "", total))


def main():
    args = parse_args()
    try:
        rows, pages = fetch_rows(args)
    except (BotoCoreError, ClientError) as exc:
        message = str(exc)
        print("Cost Explorer request failed: {}".format(message), file=sys.stderr)
        if "tag" in message.lower() or "allocation" in message.lower():
            print(
                "Hint: activate the cost allocation tag in Billing first, or use --no-tag-filter. "
                "Cost data also lags by about 24 hours.",
                file=sys.stderr,
            )
        return 1

    print(
        "filter: {}".format(
            "whole account" if args.no_tag_filter else "{}={}".format(args.tag_key, args.tag_value)
        ),
        file=sys.stderr,
    )
    print("pages: {}".format(pages), file=sys.stderr)
    emit(rows, args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
