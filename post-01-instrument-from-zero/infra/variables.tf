variable "aws_region" {
  description = "AWS region for the demo. New AWS project accounts are assigned us-east-2 (US), eu-north-1 (Europe), or ap-southeast-2 (Asia Pacific). Project SCPs may block API Gateway, DynamoDB, Lambda, and SNS in us-east-1 and us-west-2."
  type        = string
  default     = "eu-north-1"
}

variable "project" {
  description = "Project tag."
  type        = string
  default     = "ops-agent-era"
}

variable "post" {
  description = "Post number tag."
  type        = string
  default     = "01"
}

variable "owner" {
  description = "Owner tag. Set this to your name or handle."
  type        = string
}

variable "environment" {
  description = "Environment tag."
  type        = string
  default     = "sandbox"
}

variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
  default     = "ops-era-post01"
}

variable "service_name" {
  description = "Logical service name used in logs and traces."
  type        = string
  default     = "ops-agent-era-api"
}

variable "service_version" {
  description = "Application version used as a span resource attribute."
  type        = string
  default     = "1.0.0"
}

variable "orders_table_name" {
  description = "Override the DynamoDB table name. Empty means <name_prefix>-orders."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget in USD. Set BEFORE applying."
  type        = number
  default     = 25
}

variable "alarm_email" {
  description = "Email for budget and alarm notifications. Set BEFORE applying."
  type        = string
  default     = ""
}

variable "enable_tracing" {
  description = "Attach the ADOT layer and export OTLP traces. Requires adot_layer_arn."
  type        = bool
  default     = false
}

variable "adot_layer_arn" {
  description = "Optional override for the AWS Lambda layer for OpenTelemetry ARN. Empty uses the built-in map for us-east-1, us-east-2, us-west-2, eu-north-1, and ap-southeast-2."
  type        = string
  default     = ""
}

variable "otlp_traces_endpoint" {
  description = "Optional override for the CloudWatch OTLP traces endpoint. Empty derives https://xray.<region>.amazonaws.com/v1/traces."
  type        = string
  default     = ""
}

variable "otlp_metrics_endpoint" {
  description = "CloudWatch OTLP metrics endpoint. Optional; VERIFY before enabling."
  type        = string
  default     = ""
}

variable "otlp_logs_endpoint" {
  description = "CloudWatch OTLP logs endpoint. Optional; VERIFY before enabling."
  type        = string
  default     = ""
}

variable "otel_log_group" {
  description = "Optional dedicated log group for OTLP logs."
  type        = string
  default     = ""
}

variable "otel_log_stream" {
  description = "Log stream name sent in OTLP log headers."
  type        = string
  default     = "otel"
}

variable "otel_traces_sampler_arg" {
  description = "Trace sample ratio (0-1). 1.0 keeps every trace; lower it to control ingestion cost."
  type        = string
  default     = "1.0"
}

variable "log_format" {
  description = "Log format: plain for the unstructured baseline, json once structured."
  type        = string
  default     = "json"
}

variable "fail_mode" {
  description = "Failure injection mode: off | error | slow."
  type        = string
  default     = "off"
}

variable "fail_slow_seconds" {
  description = "Seconds to sleep when fail_mode is slow."
  type        = number
  default     = 2
}

variable "max_page_size" {
  description = "Maximum orders returned by list orders."
  type        = number
  default     = 50
}

variable "alarm_latency_p99_ms" {
  description = "API p99 latency alarm threshold in milliseconds."
  type        = number
  default     = 1500
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 7
}

variable "throttle_burst_limit" {
  description = "API Gateway burst limit."
  type        = number
  default     = 50
}

variable "throttle_rate_limit" {
  description = "API Gateway steady-state rate limit."
  type        = number
  default     = 100
}

variable "tags_extra" {
  description = "Extra tags merged into the standard tag set."
  type        = map(string)
  default     = {}
}
