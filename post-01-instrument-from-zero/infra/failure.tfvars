# Same as tracing.tfvars, but injects a deterministic 500 on POST /orders.
# Use this for the "break it and find it" section.
# Region, owner, email, and budget come from terraform.tfvars.
#
# Both values below are for us-east-1. If your region differs, update them.
# VERIFY the ADOT layer ARN for your region, python3.12, and architecture.
log_format     = "json"
enable_tracing = true

adot_layer_arn       = "arn:aws:lambda:us-east-1:901920570463:layer:aws-otel-python-amd64-ver-1-32-0:1"
otlp_traces_endpoint = "https://xray.us-east-1.amazonaws.com/v1/traces"

fail_mode = "error"
