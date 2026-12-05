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
    from boto3.dynamodb.conditions import Key

    limit = limit or config.max_page_size()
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
            KeyConditionExpression=Key("customer").eq(customer),
            Limit=limit,
        )
    return response.get("Items", [])
