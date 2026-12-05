output "budget_name" {
  description = "Budget name, or an empty string when no email was configured."
  value       = length(aws_budgets_budget.monthly) > 0 ? aws_budgets_budget.monthly[0].name : ""
}
