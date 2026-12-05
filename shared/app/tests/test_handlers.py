"""Unit tests for the shared app. Run with:

    PYTHONPATH=shared/app python3 -m unittest discover -s shared/app/tests -v
"""

import json
import os
import unittest
from unittest.mock import patch

import api.handler as api_handler
import enrich.handler as enrich_handler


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
