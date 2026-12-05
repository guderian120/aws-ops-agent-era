# Step 2: structured JSON logs with a request id. Tracing is still off.
# Region, owner, email, and budget come from terraform.tfvars.
log_format     = "json"
enable_tracing = false
fail_mode      = "off"
