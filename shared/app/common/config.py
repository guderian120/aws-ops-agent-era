"""Environment-backed configuration for the demo application.

Everything is read lazily so that unit tests can patch the environment
without importing (or needing) any AWS SDK at import time.
"""

import os

DEFAULT_SERVICE_NAME = "ops-agent-era-api"
DEFAULT_TABLE_NAME = "orders"


def service_name():
    return os.environ.get("SERVICE_NAME", DEFAULT_SERVICE_NAME)


def orders_table_name():
    return os.environ.get("ORDERS_TABLE_NAME", DEFAULT_TABLE_NAME)


def enrich_function_name():
    return os.environ.get("ENRICH_FUNCTION_NAME", "")


def deployment_environment():
    return os.environ.get("DEPLOYMENT_ENVIRONMENT", "sandbox")


def log_format():
    """Log format: json (structured) or plain (deliberately unstructured)."""
    return (os.environ.get("LOG_FORMAT") or "json").strip().lower()


def fail_mode():
    """Failure injection mode: off | error | slow."""
    return (os.environ.get("FAIL_MODE") or "off").strip().lower()


def fail_slow_seconds():
    try:
        return float(os.environ.get("FAIL_SLOW_SECONDS", "2"))
    except ValueError:
        return 2.0


def max_page_size():
    try:
        return int(os.environ.get("MAX_PAGE_SIZE", "50"))
    except ValueError:
        return 50


def read_strategy():
    """Read path: query | batch | n_plus_one."""
    return (os.environ.get("READ_STRATEGY") or "query").strip().lower()
