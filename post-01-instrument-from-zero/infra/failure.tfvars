# Same as tracing.tfvars, but injects a deterministic 500 on POST /orders.
# Use this for the "break it and find it" section.
# Region, owner, email, and budget come from terraform.tfvars.
# The ADOT layer ARN and OTLP traces endpoint are derived from aws_region.
# For eu-north-1 the default layer ARN is:
#   arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30
# Override only if your Region is not in the map, you need a different layer
# version, or you switched the Lambda architecture to arm64.
# adot_layer_arn = "arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30"

log_format     = "json"
enable_tracing = true

fail_mode = "error"
