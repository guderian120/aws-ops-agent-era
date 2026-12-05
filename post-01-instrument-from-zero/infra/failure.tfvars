# Same as tracing.tfvars, but injects a deterministic 500 on POST /orders.
# Use this for the "break it and find it" section.
# Region, owner, email, and budget come from terraform.tfvars.
# The ADOT layer ARN and OTLP traces endpoint are derived from aws_region.
log_format     = "json"
enable_tracing = true

fail_mode = "error"
