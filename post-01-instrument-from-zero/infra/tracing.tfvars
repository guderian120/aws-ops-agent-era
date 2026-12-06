# Instrumented deployment.
# Region, owner, email, and budget come from terraform.tfvars.
# The ADOT layer ARN and OTLP traces endpoint are derived from aws_region.
# Override only if your Region is not in the built-in map in main.tf, you need
# a different layer version, or you switched the Lambda architecture to arm64.
log_format     = "json"
enable_tracing = true

# Optional overrides. Leave these commented for supported Regions.
# For eu-north-1 the default derived in main.tf is:
#   arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30
# Set adot_layer_arn only if your Region is not in the map, you need a newer
# layer version, or you switched the Lambda architecture to arm64.
# adot_layer_arn       = "arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30"
# otlp_traces_endpoint = "https://xray.eu-north-1.amazonaws.com/v1/traces"

# Metrics and OTLP logs are optional. Lambda logs already go to CloudWatch.
otlp_metrics_endpoint = ""
otlp_logs_endpoint    = ""

# 1.0 keeps every trace, which is fine for a low-traffic demo. Lower it to cut cost.
otel_traces_sampler_arg = "1.0"

fail_mode = "off"
