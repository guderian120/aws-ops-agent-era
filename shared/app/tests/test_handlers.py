"""Unit tests for the shared app. Run with:

    PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v
"""

import json
import os
import unittest
from unittest.mock import patch

import api.handler as api_handler
import enrich.handler as enrich_handler
from common import db


def api_event(method, path, body=None, query=None, request_id="req-test-1"):
    return {
        "requestContext": {"requestId": request_id, "http": {"method": method, "path": path}},
        "rawPath": path,
        "body": json.dumps(body) if body is not None else None,
        "isBase64Encoded": False,
        "headers": {},
        "queryStringParameters": query,
    }


class CreateOrderTests(unittest.TestCase):
    @patch("api.handler._invoke_enrich", return_value={"summary": "ok"})
    @patch("common.db.put_order", return_value=None)
    def test_create_order_returns_201(self, _put, _enrich):
        response = api_handler.lambda_handler(
            api_event("POST", "/orders", {"customer": "cust-1", "amount": 42}),
            None,
        )
        self.assertEqual(response["statusCode"], 201)
        body = json.loads(response["body"])
        self.assertEqual(body["order"]["customer"], "cust-1")
        self.assertEqual(body["order"]["enrichment"], {"summary": "ok"})
        _put.assert_called_once()

    def test_create_order_requires_customer(self):
        response = api_handler.lambda_handler(
            api_event("POST", "/orders", {"amount": 42}),
            None,
        )
        self.assertEqual(response["statusCode"], 400)

    @patch.dict(os.environ, {"FAIL_MODE": "error"}, clear=False)
    def test_fail_mode_error_returns_500(self):
        response = api_handler.lambda_handler(
            api_event("POST", "/orders", {"customer": "cust-1"}),
            None,
        )
        self.assertEqual(response["statusCode"], 500)
        self.assertEqual(json.loads(response["body"])["error"], "internal_error")


class ReadOrderTests(unittest.TestCase):
    @patch("common.db.get_order", return_value={"id": "abc", "customer": "cust-1"})
    def test_get_order_found(self, _get):
        response = api_handler.lambda_handler(api_event("GET", "/orders/abc"), None)
        self.assertEqual(response["statusCode"], 200)
        _get.assert_called_once_with("abc")

    @patch("common.db.get_order", return_value=None)
    def test_get_order_missing_returns_404(self, _get):
        response = api_handler.lambda_handler(api_event("GET", "/orders/missing"), None)
        self.assertEqual(response["statusCode"], 404)

    @patch("common.db.list_orders", return_value=[{"id": "a"}, {"id": "b"}])
    def test_list_orders(self, _list):
        response = api_handler.lambda_handler(
            api_event("GET", "/orders", query={"customer": "cust-1"}),
            None,
        )
        self.assertEqual(response["statusCode"], 200)
        self.assertEqual(json.loads(response["body"])["count"], 2)

    def test_list_orders_requires_customer(self):
        response = api_handler.lambda_handler(api_event("GET", "/orders"), None)
        self.assertEqual(response["statusCode"], 400)

    def test_unknown_route_returns_404(self):
        response = api_handler.lambda_handler(api_event("DELETE", "/orders/abc"), None)
        self.assertEqual(response["statusCode"], 404)


class _FakeMeta:
    def __init__(self, client):
        self.client = client


class _FakeClient:
    def __init__(self, items_by_id):
        self.items_by_id = items_by_id
        self.batch_calls = []

    def batch_get_item(self, RequestItems):
        self.batch_calls.append(RequestItems)
        table_name = next(iter(RequestItems))
        keys = RequestItems[table_name]["Keys"]
        return {
            "Responses": {
                table_name: [
                    self.items_by_id[key["id"]]
                    for key in keys
                    if key["id"] in self.items_by_id
                ]
            }
        }


class _FakeTable:
    def __init__(self, items):
        self.items = items
        self.query_calls = 0
        self.get_calls = []
        self.meta = _FakeMeta(_FakeClient({item["id"]: item for item in items}))

    def query(self, **kwargs):
        self.query_calls += 1
        limit = kwargs.get("Limit", len(self.items))
        return {"Items": self.items[:limit]}

    def get_item(self, Key):
        self.get_calls.append(Key)
        for item in self.items:
            if item["id"] == Key["id"]:
                return {"Item": item}
        return {}


class ReadStrategyTests(unittest.TestCase):
    items = [
        {"id": "a", "customer": "cust-1"},
        {"id": "b", "customer": "cust-1"},
    ]

    @patch.dict(os.environ, {"READ_STRATEGY": "batch"}, clear=False)
    @patch("common.db._table")
    def test_batch_read_uses_one_batch_call(self, table):
        fake = _FakeTable(self.items)
        table.return_value = fake

        result = db.list_orders("cust-1")

        self.assertEqual([item["id"] for item in result], ["a", "b"])
        self.assertEqual(len(fake.meta.client.batch_calls), 1)
        self.assertEqual(fake.get_calls, [])

    @patch.dict(os.environ, {"READ_STRATEGY": "n_plus_one"}, clear=False)
    @patch("common.db._table")
    def test_n_plus_one_read_fetches_each_order(self, table):
        fake = _FakeTable(self.items)
        table.return_value = fake

        result = db.list_orders("cust-1")

        self.assertEqual([item["id"] for item in result], ["a", "b"])
        self.assertEqual(fake.get_calls, [{"id": "a"}, {"id": "b"}])
        self.assertEqual(fake.meta.client.batch_calls, [])

    @patch.dict(os.environ, {"READ_STRATEGY": "query"}, clear=False)
    @patch("common.db._table")
    def test_query_read_returns_items_directly(self, table):
        fake = _FakeTable(self.items)
        table.return_value = fake

        result = db.list_orders("cust-1")

        self.assertEqual([item["id"] for item in result], ["a", "b"])
        self.assertEqual(fake.query_calls, 1)
        self.assertEqual(fake.get_calls, [])


class EnrichTests(unittest.TestCase):
    def test_enrich_returns_summary(self):
        result = enrich_handler.lambda_handler(
            {
                "order": {"id": "abc", "customer": "cust-1", "amount": 10, "note": "gift"},
                "trace_headers": {},
            },
            None,
        )
        self.assertEqual(result["strategy"], "summary")
        self.assertIn("cust-1", result["summary"])


if __name__ == "__main__":
    unittest.main()
