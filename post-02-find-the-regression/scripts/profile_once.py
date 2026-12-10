#!/usr/bin/env python3
"""Run the real list-order path once per iteration for py-spy."""

import os

from common import db


def main():
    customer = os.environ.get("CUSTOMER", "cust-regression")
    iterations = int(os.environ.get("PROFILE_ITERATIONS", "20"))
    for index in range(iterations):
        items = db.list_orders(customer)
        print("iteration={} orders={}".format(index + 1, len(items)))


if __name__ == "__main__":
    main()
