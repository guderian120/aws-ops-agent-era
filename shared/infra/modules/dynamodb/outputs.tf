output "name" {
  value = aws_dynamodb_table.orders.name
}

output "arn" {
  value = aws_dynamodb_table.orders.arn
}

output "index_names" {
  value = [for index in aws_dynamodb_table.orders.global_secondary_index : index.name]
}
