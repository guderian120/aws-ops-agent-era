output "api_url" {
  description = "Base URL of the HTTP API (no trailing slash)."
  value       = module.app.api_url
}

output "api_function_name" {
  value = module.app.api_function_name
}

output "enrich_function_name" {
  value = module.app.enrich_function_name
}

output "orders_table_name" {
  value = module.orders_table.name
}

output "api_log_group_name" {
  value = module.app.api_log_group_name
}

output "enrich_log_group_name" {
  value = module.app.enrich_log_group_name
}

output "dashboard_name" {
  value = module.observability.dashboard_name
}

output "alarm_names" {
  value = module.observability.alarm_names
}

output "sns_topic_arn" {
  value = module.observability.sns_topic_arn
}

output "budget_name" {
  value = module.budget.budget_name
}

output "tracing_enabled" {
  value = module.app.tracing_enabled
}

output "read_strategy" {
  value = var.read_strategy
}
