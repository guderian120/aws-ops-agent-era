locals {
  orders_table_name = var.orders_table_name != "" ? var.orders_table_name : "${var.name_prefix}-orders"
  alarm_emails      = var.alarm_email != "" ? [var.alarm_email] : []

  adot_layer_arns = {
    us-east-1      = "arn:aws:lambda:us-east-1:615299751070:layer:AWSOpenTelemetryDistroPython:33"
    us-east-2      = "arn:aws:lambda:us-east-2:615299751070:layer:AWSOpenTelemetryDistroPython:30"
    us-west-2      = "arn:aws:lambda:us-west-2:615299751070:layer:AWSOpenTelemetryDistroPython:37"
    eu-north-1     = "arn:aws:lambda:eu-north-1:615299751070:layer:AWSOpenTelemetryDistroPython:30"
    ap-southeast-2 = "arn:aws:lambda:ap-southeast-2:615299751070:layer:AWSOpenTelemetryDistroPython:30"
  }

  default_adot_layer_arn = lookup(local.adot_layer_arns, var.aws_region, "")
  adot_layer_arn         = var.adot_layer_arn != "" ? var.adot_layer_arn : local.default_adot_layer_arn
  otlp_traces_endpoint   = var.otlp_traces_endpoint != "" ? var.otlp_traces_endpoint : "https://xray.${var.aws_region}.amazonaws.com/v1/traces"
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
  adot_layer_arn          = local.adot_layer_arn
  otlp_traces_endpoint    = local.otlp_traces_endpoint
  otel_traces_sampler_arg = var.otel_traces_sampler_arg

  log_format    = var.log_format
  max_page_size = var.max_page_size
  environment_variables = {
    READ_STRATEGY = var.read_strategy
  }

  log_retention_days = var.log_retention_days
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
