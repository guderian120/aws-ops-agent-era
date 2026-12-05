resource "aws_budgets_budget" "monthly" {
  count = length(var.emails) > 0 ? 1 : 0

  name         = var.name
  budget_type  = "COST"
  limit_amount = tostring(var.limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = { for threshold in var.thresholds : tostring(threshold) => threshold }

    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = tostring(notification.value)
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = var.emails
    }
  }
}
