"""DynamoDB access for orders.

Each call is wrapped in a span so Post 1 can show a DynamoDB child span with
an `order.id` attribute. `list_orders` is deliberately a Query (not a scan).
"""

from . import config, tracing

_TABLE = None


def _table():
    global _TABLE
    if _TABLE is None:
        from .aws_clients import dynamodb_resource

        _TABLE = dynamodb_resource().Table(config.orders_table_name())
    return _TABLE


def put_order(order):
    with tracing.span(
        "dynamodb.put_item",
        {
            "db.system": "dynamodb",
            "db.operation": "put_item",
            "order.id": order.get("id", ""),
        },
    ):
        _table().put_item(Item=order)
    return order


def get_order(order_id):
    with tracing.span(
        "dynamodb.get_item",
        {
            "db.system": "dynamodb",
            "db.operation": "get_item",
            "order.id": order_id,
        },
    ):
        response = _table().get_item(Key={"id": order_id})
    return response.get("Item")


def list_orders(customer, limit=None):
    limit = limit or config.max_page_size()
    strategy = config.read_strategy()
    if strategy == "n_plus_one":
        return _list_orders_n_plus_one(customer, limit)
    if strategy == "batch":
        return _list_orders_batch(customer, limit)
    return _list_orders_query(customer, limit)


def _list_orders_query(customer, limit):
    with tracing.span(
        "dynamodb.query",
        {
            "db.system": "dynamodb",
            "db.operation": "query",
            "customer.id": customer,
        },
    ):
        response = _table().query(
            IndexName="customer-index",
            KeyConditionExpression="customer = :customer",
            ExpressionAttributeValues={":customer": customer},
            Limit=limit,
        )
    return response.get("Items", [])


def _query_order_ids(customer, limit):
    with tracing.span(
        "dynamodb.query",
        {
            "db.system": "dynamodb",
            "db.operation": "query",
            "customer.id": customer,
            "db.projection": "id",
        },
    ):
        response = _table().query(
            IndexName="customer-index",
            KeyConditionExpression="customer = :customer",
            ExpressionAttributeValues={":customer": customer},
            ProjectionExpression="id",
            Limit=limit,
        )
    return [item["id"] for item in response.get("Items", []) if item.get("id")]


def _list_orders_n_plus_one(customer, limit):
    ids = _query_order_ids(customer, limit)
    items = []
    for order_id in ids:
        item = get_order(order_id)
        if item is not None:
            items.append(item)
    return items


def _list_orders_batch(customer, limit):
    ids = _query_order_ids(customer, limit)
    if not ids:
        return []

    table_name = config.orders_table_name()
    found = {}
    keys = [{"id": order_id} for order_id in ids]

    for offset in range(0, len(keys), 100):
        pending = {table_name: {"Keys": keys[offset:offset + 100]}}
        while pending:
            with tracing.span(
                "dynamodb.batch_get_item",
                {
                    "db.system": "dynamodb",
                    "db.operation": "batch_get_item",
                    "customer.id": customer,
                    "db.request_count": len(pending.get(table_name, {}).get("Keys", [])),
                },
            ):
                response = _table().meta.client.batch_get_item(RequestItems=pending)
            for item in response.get("Responses", {}).get(table_name, []):
                if item.get("id"):
                    found[item["id"]] = item
            pending = response.get("UnprocessedKeys") or {}

    return [found[order_id] for order_id in ids if order_id in found]
