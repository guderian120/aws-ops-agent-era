variable "aws_region" {
  description = "AWS region for the demo."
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
  default     = "02"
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
  default     = "ops-era-post02"
}

variable "service_name" {
  description = "Logical service name used in logs and traces."
  type        = string
  default     = "ops-era-post02-api"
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
  description = "Attach the ADOT layer and export OTLP traces."
  type        = bool
  default     = false
}

variable "adot_layer_arn" {
  description = "Optional override for the ADOT Lambda layer ARN. Empty uses the region map."
  type        = string
  default     = ""
}

variable "otlp_traces_endpoint" {
  description = "Optional override for the CloudWatch OTLP traces endpoint."
  type        = string
  default     = ""
}

variable "otel_traces_sampler_arg" {
  description = "Trace sample ratio (0-1)."
  type        = string
  default     = "1.0"
}

variable "log_format" {
  description = "Log format: json for the structured app."
  type        = string
  default     = "json"
}

variable "read_strategy" {
  description = "Read path: batch (fast), n_plus_one (regression), or query (single query)."
  type        = string
  default     = "batch"

  validation {
    condition     = contains(["query", "batch", "n_plus_one"], var.read_strategy)
    error_message = "read_strategy must be query, batch, or n_plus_one."
  }
}

variable "max_page_size" {
  description = "Maximum orders returned by list orders."
  type        = number
  default     = 50
}

variable "alarm_latency_p99_ms" {
  description = "API p99 latency alarm threshold. Keep it loose so the regression is not already an alarm."
  type        = number
  default     = 5000
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 7
}

variable "tags_extra" {
  description = "Extra tags merged into the standard tag set."
  type        = map(string)
  default     = {}
}
