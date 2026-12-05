locals {
  orders_table_name = var.orders_table_name != "" ? var.orders_table_name : "${var.name_prefix}-orders"
  alarm_emails      = var.alarm_email != "" ? [var.alarm_email] : []
}

module "label" {
  source = "../../shared/infra/modules/label"

  project     = var.project
  post        = var.post
  owner       = var.owner
  environment = var.environment
  extra       = var.tags_extra
}

module "orders_table" {
  source = "../../shared/infra/modules/dynamodb"

  name = local.orders_table_name
  tags = module.label.tags

  # Keep the demo cheap; flip on if you need point-in-time recovery.
  enable_point_in_time_recovery = false
}

module "app" {
  source = "../../shared/infra/modules/lambda_api"

  aws_region      = var.aws_region
  name_prefix     = var.name_prefix
  service_name    = var.service_name
  environment     = var.environment
  service_version = var.service_version
  tags            = module.label.tags

  source_dir = "${path.module}/../../shared/app"

  table_name = module.orders_table.name
  table_arn  = module.orders_table.arn

  enable_tracing          = var.enable_tracing
  adot_layer_arn          = var.adot_layer_arn
  otlp_traces_endpoint    = var.otlp_traces_endpoint
  otlp_metrics_endpoint   = var.otlp_metrics_endpoint
  otlp_logs_endpoint      = var.otlp_logs_endpoint
  otel_log_group          = var.otel_log_group
  otel_log_stream         = var.otel_log_stream
  otel_traces_sampler_arg = var.otel_traces_sampler_arg

  log_format        = var.log_format
  fail_mode         = var.fail_mode
  fail_slow_seconds = var.fail_slow_seconds
  max_page_size     = var.max_page_size

  log_retention_days   = var.log_retention_days
  throttle_burst_limit = var.throttle_burst_limit
  throttle_rate_limit  = var.throttle_rate_limit
}

module "observability" {
  source = "../../shared/infra/modules/observability"

  aws_region  = var.aws_region
  name_prefix = var.name_prefix
  tags        = module.label.tags

  api_id               = module.app.api_id
  api_stage            = module.app.api_stage
  api_function_name    = module.app.api_function_name
  enrich_function_name = module.app.enrich_function_name

  alarm_emails   = local.alarm_emails
  latency_p99_ms = var.alarm_latency_p99_ms
}

module "budget" {
  source = "../../shared/infra/modules/budget"

  name      = "${var.name_prefix}-monthly"
  limit_usd = var.monthly_budget_usd
  emails    = local.alarm_emails
}
