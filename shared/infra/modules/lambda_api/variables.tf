variable "name_prefix" {
  description = "Prefix for all resource names, for example ops-era-post01."
  type        = string
}

variable "service_name" {
  description = "Logical service name used in logs and OTEL resource attributes."
  type        = string
  default     = "ops-agent-era-api"
}

variable "environment" {
  description = "Deployment environment name."
  type        = string
  default     = "sandbox"
}

variable "service_version" {
  description = "Deployed application version, used as a trace resource attribute."
  type        = string
  default     = "1.0.0"
}

variable "tags" {
  description = "Tags applied to created resources."
  type        = map(string)
  default     = {}
}

variable "source_dir" {
  description = "Directory containing the Lambda application (api/, enrich/, common/)."
  type        = string
}

variable "api_handler" {
  description = "Handler for the API Lambda."
  type        = string
  default     = "api.handler.lambda_handler"
}

variable "enrich_handler" {
  description = "Handler for the second-hop Lambda."
  type        = string
  default     = "enrich.handler.lambda_handler"
}

variable "runtime" {
  description = "Lambda runtime."
  type        = string
  default     = "python3.12"
}

variable "architecture" {
  description = "Lambda architecture: x86_64 or arm64. Must match the ADOT layer."
  type        = string
  default     = "x86_64"
}

variable "memory_size" {
  description = "Lambda memory in MB."
  type        = number
  default     = 512
}

variable "timeout" {
  description = "Lambda timeout in seconds."
  type        = number
  default     = 15
}

variable "table_name" {
  description = "DynamoDB orders table name."
  type        = string
}

variable "table_arn" {
  description = "DynamoDB orders table ARN."
  type        = string
}

variable "enable_tracing" {
  description = "Attach the ADOT layer and configure OTLP export. Requires adot_layer_arn."
  type        = bool
  default     = false
}

variable "adot_layer_arn" {
  description = "ADOT Lambda layer ARN for this region, runtime and architecture. Find it in the ADOT docs."
  type        = string
  default     = ""
}

variable "otlp_traces_endpoint" {
  description = "CloudWatch OTLP traces endpoint (SigV4). VERIFY against current docs."
  type        = string
  default     = ""
}

variable "otlp_metrics_endpoint" {
  description = "CloudWatch OTLP metrics endpoint. VERIFY against current docs."
  type        = string
  default     = ""
}

variable "otlp_logs_endpoint" {
  description = "CloudWatch OTLP logs endpoint. VERIFY against current docs."
  type        = string
  default     = ""
}

variable "otel_traces_sampler_arg" {
  description = "Trace sample ratio (0-1). 1.0 keeps every trace, which is fine for a small demo but costs more at scale."
  type        = string
  default     = "1.0"
}

variable "otel_log_group" {
  description = "Optional CloudWatch log group used by the OTLP logs exporter."
  type        = string
  default     = ""
}

variable "otel_log_stream" {
  description = "Log stream name sent in OTLP log headers."
  type        = string
  default     = "otel"
}

variable "log_format" {
  description = "Application log format: json (structured) or plain (unstructured baseline)."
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
  description = "Maximum number of orders returned by list orders."
  type        = number
  default     = 50
}

variable "environment_variables" {
  description = "Additional environment variables merged into both functions."
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for the Lambda log groups."
  type        = number
  default     = 7
}

variable "throttle_burst_limit" {
  description = "API Gateway default route burst limit."
  type        = number
  default     = 50
}

variable "throttle_rate_limit" {
  description = "API Gateway default route steady-state rate limit (requests per second)."
  type        = number
  default     = 100
}

variable "enable_xray_active_tracing" {
  description = "Enable X-Ray active tracing on the functions."
  type        = bool
  default     = true
}

variable "aws_region" {
  description = "Region used in the dashboard and IAM policy helpers."
  type        = string
}
