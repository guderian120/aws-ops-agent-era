variable "name" {
  description = "DynamoDB table name."
  type        = string
}

variable "tags" {
  description = "Tags applied to the table."
  type        = map(string)
  default     = {}
}

variable "enable_point_in_time_recovery" {
  description = "Enable PITR. Off by default to keep the demo cheap."
  type        = bool
  default     = false
}
