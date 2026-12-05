"""API Lambda handler for the orders service.

Routes (API Gateway HTTP API, payload v2):
  POST /orders
  GET  /orders/{id}
  GET  /orders?customer=<id>

The handler is intentionally plain: no web framework, no external deps at
import time. Tracing is added through thin wrappers in `common.tracing`.
"""

import base64
import json
import re
import time
import uuid
from datetime import datetime, timezone

from common import aws_clients, config, db, logging_utils, tracing

logger = logging_utils.get_logger(__name__)

_ID_PATH = re.compile(r"^/orders/(?P<id>[^/]+)/?$")
_ORDERS_PATH = re.compile(r"^/orders/?$")


def lambda_handler(event, context):
    request_id = logging_utils.request_id_from_event(event)
    method = _method(event)
    path = _path(event)
    route = "{} {}".format(method, path)
    started = time.perf_counter()
    status = 500
    order_id = None

    try:
        if method == "POST" and _ORDERS_PATH.match(path):
            status, body, order_id = _create_order(event)
        elif method == "GET" and _ID_PATH.match(path):
            status, body, order_id = _get_order(event, path)
        elif method == "GET" and _ORDERS_PATH.match(path):
            status, body = _list_orders(event)
        else:
            status, body = 404, {"error": "not_found", "route": route}
    except Exception as exc:  # noqa: BLE001 - return a controlled 500
        tracing.annotate_error(exc)
        logger.exception(
            "unhandled error",
            extra={"request_id": request_id, "route": route},
        )
        status, body = 500, {"error": "internal_error", "request_id": request_id}

    duration_ms = round((time.perf_counter() - started) * 1000, 2)
    logger.info(
        "request completed",
        extra={
            "request_id": request_id,
            "route": route,
            "method": method,
            "status_code": status,
            "order_id": order_id,
            "duration_ms": duration_ms,
        },
    )
    return _response(status, body, request_id)


def _create_order(event):
    payload = _json_body(event)
    customer = payload.get("customer")
    if not customer:
        return 400, {"error": "validation_error", "detail": "customer is required"}, None

    order = {
        "id": str(uuid.uuid4()),
        "customer": customer,
        "amount": payload.get("amount", 0),
        "note": payload.get("note", ""),
        "created_at": datetime.now(timezone.utc).isoformat(),
    }

    # Failure injection lives inside the span so the trace shows the failing
    # frame, not just the outer Lambda invocation.
    with tracing.span(
        "api.create_order",
        {"order.id": order["id"], "customer.id": customer},
    ):
        mode = config.fail_mode()
        if mode == "error":
            raise RuntimeError("injected failure: FAIL_MODE=error")
        if mode == "slow":
            time.sleep(config.fail_slow_seconds())

        db.put_order(order)
        enrichment = _invoke_enrich(order)

    order["enrichment"] = enrichment
    return 201, {"order": order}, order["id"]


def _get_order(event, path):
    match = _ID_PATH.match(path)
    order_id = match.group("id")
    order = db.get_order(order_id)
    if order is None:
        return 404, {"error": "not_found", "order_id": order_id}, order_id
    return 200, {"order": order}, order_id


def _list_orders(event):
    query = event.get("queryStringParameters") or {}
    customer = query.get("customer")
    if not customer:
        return 400, {"error": "validation_error", "detail": "customer query param is required"}
    items = db.list_orders(customer)
    return 200, {"customer": customer, "count": len(items), "orders": items}


def _invoke_enrich(order):
    function_name = config.enrich_function_name()
    if not function_name:
        return {}

    payload = {"order": order, "trace_headers": tracing.current_trace_headers()}
    with tracing.span(
        "lambda.invoke.enrich",
        {"faas.invoked_name": function_name, "order.id": order.get("id", "")},
    ):
        response = aws_clients.lambda_client().invoke(
            FunctionName=function_name,
            InvocationType="RequestResponse",
            Payload=json.dumps(payload).encode("utf-8"),
        )

    if response.get("FunctionError"):
        raise RuntimeError("enrich function failed: {}".format(response["FunctionError"]))

    raw = response["Payload"].read()
    if not raw:
        return {}
    return json.loads(raw)


def _method(event):
    try:
        return event["requestContext"]["http"]["method"].upper()
    except (KeyError, TypeError):
        return (event.get("httpMethod") or "").upper()


def _path(event):
    return event.get("rawPath") or event.get("path") or "/"


def _json_body(event):
    body = event.get("body")
    if not body:
        return {}
    if event.get("isBase64Encoded"):
        body = base64.b64decode(body).decode("utf-8")
    if isinstance(body, dict):
        return body
    try:
        parsed = json.loads(body)
        return parsed if isinstance(parsed, dict) else {}
    except (TypeError, ValueError):
        return {}


def _response(status, body, request_id=None):
    headers = {"content-type": "application/json"}
    if request_id:
        headers["x-request-id"] = request_id
    return {
        "statusCode": status,
        "headers": headers,
        "body": json.dumps(body, default=str),
    }
