# Baseline deployment: deliberately unstructured logs, no OpenTelemetry layer.
# Region, owner, email, and budget come from terraform.tfvars.
log_format     = "plain"
enable_tracing = false
fail_mode      = "off"
