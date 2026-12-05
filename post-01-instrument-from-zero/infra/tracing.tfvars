# Instrumented deployment.
# Region, owner, email, and budget come from terraform.tfvars.
# The ADOT layer ARN and OTLP traces endpoint are derived from aws_region.
# Override them only if your region is not in the built-in map in main.tf.
log_format     = "json"
enable_tracing = true

# Optional overrides:
# adot_layer_arn       = "arn:aws:lambda:<region>:615299751070:layer:AWSOpenTelemetryDistroPython:<version>"
# otlp_traces_endpoint = "https://xray.<region>.amazonaws.com/v1/traces"

# Metrics and OTLP logs are optional. Lambda logs already go to CloudWatch.
otlp_metrics_endpoint = ""
otlp_logs_endpoint    = ""

# 1.0 keeps every trace, which is fine for a low-traffic demo. Lower it to cut cost.
otel_traces_sampler_arg = "1.0"

fail_mode = "off"
