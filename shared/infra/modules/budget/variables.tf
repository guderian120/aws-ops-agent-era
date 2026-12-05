variable "name" {
  description = "Budget name."
  type        = string
}

variable "limit_usd" {
  description = "Monthly cost budget in USD."
  type        = number
}

variable "emails" {
  description = "Email addresses notified at each threshold. Empty disables the budget."
  type        = list(string)
  default     = []
}

variable "thresholds" {
  description = "Actual-spend percentages that trigger notifications."
  type        = list(number)
  default     = [50, 80, 100]
}
