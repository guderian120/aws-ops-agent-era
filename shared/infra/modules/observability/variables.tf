variable "name_prefix" {
  description = "Prefix for alarm, topic and dashboard names."
  type        = string
}

variable "aws_region" {
  description = "Region used by dashboard widgets."
  type        = string
}

variable "tags" {
  description = "Tags applied to created resources."
  type        = map(string)
  default     = {}
}

variable "api_id" {
  description = "API Gateway HTTP API id."
  type        = string
}

variable "api_stage" {
  description = "API Gateway stage name."
  type        = string
}

variable "api_function_name" {
  description = "API Lambda function name."
  type        = string
}

variable "enrich_function_name" {
  description = "Second-hop Lambda function name."
  type        = string
}

variable "alarm_emails" {
  description = "Email addresses subscribed to the alarm topic. Empty disables the subscription."
  type        = list(string)
  default     = []
}

variable "latency_p99_ms" {
  description = "API p99 latency alarm threshold in milliseconds."
  type        = number
  default     = 1500
}

variable "error_alarm_threshold" {
  description = "Error count that triggers the Lambda error alarms."
  type        = number
  default     = 0
}
