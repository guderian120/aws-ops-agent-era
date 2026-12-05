"""Lazily constructed boto3 clients/resources.

Clients are cached per container so warm Lambda invocations reuse connections.
boto3 is imported inside the functions so unit tests can run without it.
"""

_RESOURCE = None
_LAMBDA = None


def dynamodb_resource():
    global _RESOURCE
    if _RESOURCE is None:
        import boto3

        _RESOURCE = boto3.resource("dynamodb")
    return _RESOURCE


def lambda_client():
    global _LAMBDA
    if _LAMBDA is None:
        import boto3

        _LAMBDA = boto3.client("lambda")
    return _LAMBDA


def reset_cache():
    """Test helper to drop cached clients."""
    global _RESOURCE, _LAMBDA
    _RESOURCE = None
    _LAMBDA = None
