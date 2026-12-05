# Instrumented deployment.
# VERIFY both values in the current AWS docs before applying:
#   1) ADOT Lambda layer ARN for your region, python3.12 and architecture.
#   2) CloudWatch OTLP traces endpoint (and whether Transaction Search is enabled).
# If aws_region is not us-east-1, update the layer ARN and endpoint below.
#
# The layer ARN below is an EXAMPLE for us-east-1 / x86_64. It may be out of date.
# Region, owner, email, and budget come from terraform.tfvars.
log_format     = "json"
enable_tracing = true

adot_layer_arn       = "arn:aws:lambda:us-east-1:901920570463:layer:aws-otel-python-amd64-ver-1-32-0:1"
otlp_traces_endpoint = "https://xray.us-east-1.amazonaws.com/v1/traces"

# Verified endpoints if you later want them (collectorless ADOT):
#   metrics: https://monitoring.us-east-1.amazonaws.com/v1/metrics
#   logs:    https://logs.us-east-1.amazonaws.com/v1/logs
# Metrics are optional for this post; logs already go to CloudWatch via Lambda.
otlp_metrics_endpoint = ""
otlp_logs_endpoint    = ""

# 1.0 keeps every trace, which is fine for a low-traffic demo. Lower it to cut cost.
otel_traces_sampler_arg = "1.0"

fail_mode = "off"
