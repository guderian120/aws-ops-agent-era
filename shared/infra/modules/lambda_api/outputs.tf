output "api_id" {
  value = aws_apigatewayv2_api.http.id
}

output "api_stage" {
  value = aws_apigatewayv2_stage.default.name
}

output "api_url" {
  description = "Base URL of the HTTP API stage."
  value       = aws_apigatewayv2_stage.default.invoke_url
}

output "api_function_name" {
  value = aws_lambda_function.api.function_name
}

output "api_function_arn" {
  value = aws_lambda_function.api.arn
}

output "enrich_function_name" {
  value = aws_lambda_function.enrich.function_name
}

output "enrich_function_arn" {
  value = aws_lambda_function.enrich.arn
}

output "api_log_group_name" {
  value = aws_cloudwatch_log_group.api.name
}

output "enrich_log_group_name" {
  value = aws_cloudwatch_log_group.enrich.name
}

output "tracing_enabled" {
  value = local.tracing_enabled
}
