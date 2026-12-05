"""Second-hop Lambda.

Kept deliberately small so the request trace has a meaningful second service
span without adding another data store. In Post 2 this is where a realistic
regression can be introduced (for example repeated serialization work).
"""

import time

from common import config, logging_utils, tracing

logger = logging_utils.get_logger(__name__)


def lambda_handler(event, context):
    order = (event or {}).get("order") or {}
    carrier = (event or {}).get("trace_headers") or {}

    with tracing.use_remote_context(carrier):
        with tracing.span(
            "enrich.order",
            {
                "order.id": order.get("id", ""),
                "enrich.strategy": "summary",
                "service.name": config.service_name(),
            },
        ):
            started = time.perf_counter()
            summary = _summarize(order)
            duration_ms = round((time.perf_counter() - started) * 1000, 2)
            logger.info(
                "order enriched",
                extra={
                    "order_id": order.get("id"),
                    "duration_ms": duration_ms,
                    "function_name": getattr(context, "function_name", None),
                },
            )
            return {
                "summary": summary,
                "item_count": len(order.get("note", "")) + 1,
                "strategy": "summary",
            }


def _summarize(order):
    note = order.get("note") or ""
    customer = order.get("customer") or "unknown"
    amount = order.get("amount", 0)
    if note:
        return "Order for {} worth {}, note: {}".format(customer, amount, note[:80])
    return "Order for {} worth {}".format(customer, amount)
