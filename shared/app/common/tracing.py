"""Thin tracing wrappers that degrade gracefully.

When the ADOT Lambda layer is attached, the global OpenTelemetry tracer
provider is configured by the layer and these wrappers produce real spans.
When it is not attached (the Post 1 baseline), spans become no-ops so the
same application code can run in both modes.
"""

import contextlib


class _NoopSpan:
    def set_attribute(self, *_args, **_kwargs):
        return None

    def set_attributes(self, *_args, **_kwargs):
        return None

    def add_event(self, *_args, **_kwargs):
        return None

    def record_exception(self, *_args, **_kwargs):
        return None

    def set_status(self, *_args, **_kwargs):
        return None


def _tracer():
    try:
        from opentelemetry import trace

        return trace.get_tracer("ops-agent-era")
    except Exception:
        return None


@contextlib.contextmanager
def span(name, attributes=None):
    tracer = _tracer()
    if tracer is None:
        yield _NoopSpan()
        return

    with tracer.start_as_current_span(name) as current:
        for key, value in (attributes or {}).items():
            try:
                current.set_attribute(key, value)
            except Exception:
                pass
        try:
            yield current
        except Exception as exc:
            try:
                from opentelemetry.trace import Status, StatusCode

                current.record_exception(exc)
                current.set_status(Status(StatusCode.ERROR, str(exc)))
            except Exception:
                pass
            raise


@contextlib.contextmanager
def use_remote_context(carrier):
    """Attach trace context parsed from an incoming carrier, if possible."""
    token = None
    try:
        from opentelemetry import context as otel_context
        from opentelemetry.propagate import extract

        token = otel_context.attach(extract(carrier or {}))
    except Exception:
        token = None

    try:
        yield
    finally:
        if token is not None:
            try:
                from opentelemetry import context as otel_context

                otel_context.detach(token)
            except Exception:
                pass


def current_trace_headers():
    """Return W3C trace headers to forward to the second hop."""
    try:
        from opentelemetry.propagate import inject

        carrier = {}
        inject(carrier)
        return carrier
    except Exception:
        return {}


def annotate_error(exception):
    """Attach the current exception to the active span if one exists."""
    try:
        from opentelemetry import trace

        current = trace.get_current_span()
        current.record_exception(exception)
    except Exception:
        pass
