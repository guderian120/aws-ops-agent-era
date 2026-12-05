"""Small structured (JSON) logging helper.

The point of Post 1 is to move from unstructured text logs to queryable JSON
logs with a request id, so this module is intentionally dependency free.
"""

import json
import logging
import os
import sys
from datetime import datetime, timezone

_CONFIGURED = False

_EXTRA_FIELDS = (
    "request_id",
    "route",
    "method",
    "status_code",
    "order_id",
    "duration_ms",
    "error_type",
    "function_name",
    "trace_id",
)


class JsonFormatter(logging.Formatter):
    def format(self, record):
        payload = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "level": record.levelname,
            "message": record.getMessage(),
            "logger": record.name,
        }
        for key in _EXTRA_FIELDS:
            value = getattr(record, key, None)
            if value is not None:
                payload[key] = value
        if record.exc_info:
            payload["exception"] = self.formatException(record.exc_info)
        return json.dumps(payload, default=str)


def _formatter():
    if (os.environ.get("LOG_FORMAT") or "json").strip().lower() == "plain":
        # Deliberately minimal: this is the "before" state for Post 1.
        return logging.Formatter("%(asctime)s %(levelname)s %(message)s")
    return JsonFormatter()


def configure(level=logging.INFO):
    """Idempotently install a single handler on the root logger."""
    global _CONFIGURED
    root = logging.getLogger()
    if _CONFIGURED:
        root.setLevel(level)
        return root

    for handler in list(root.handlers):
        root.removeHandler(handler)

    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(_formatter())
    root.addHandler(handler)
    root.setLevel(level)
    _CONFIGURED = True
    return root


def get_logger(name="ops-agent-era"):
    configure()
    return logging.getLogger(name)


def request_id_from_event(event):
    """Best-effort extraction of the API Gateway request id."""
    try:
        return event["requestContext"]["requestId"]
    except (KeyError, TypeError):
        return None
