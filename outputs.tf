# ========== MAIN QUEUE OUTPUTS ==========
output "queue_ids" {
  description = "Map of SQS queue IDs (URLs)"
  value = {
    for name, queue in aws_sqs_queue.this :
    name => queue.id
  }
}

output "queue_arns" {
  description = "Map of SQS queue ARNs"
  value = {
    for name, queue in aws_sqs_queue.this :
    name => queue.arn
  }
}

output "queue_names" {
  description = "Map of SQS queue names"
  value = {
    for name, queue in aws_sqs_queue.this :
    name => queue.name
  }
}

output "queue_urls" {
  description = "Map of SQS queue URLs"
  value = {
    for name, queue in aws_sqs_queue.this :
    name => queue.url
  }
}

# ========== DLQ OUTPUTS ==========
output "dlq_ids" {
  description = "Map of Dead Letter Queue IDs (URLs)"
  value = {
    for name, queue in aws_sqs_queue.dlq :
    name => queue.id
  }
}

output "dlq_arns" {
  description = "Map of Dead Letter Queue ARNs"
  value = {
    for name, queue in aws_sqs_queue.dlq :
    name => queue.arn
  }
}

output "dlq_names" {
  description = "Map of Dead Letter Queue names"
  value = {
    for name, queue in aws_sqs_queue.dlq :
    name => queue.name
  }
}