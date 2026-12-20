# v2: the regression. Hydrate every order with its own GetItem call.
read_strategy   = "n_plus_one"
service_version = "2.0.0"
enable_tracing  = true
log_format      = "json"
max_page_size   = 500
