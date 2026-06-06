# Terraform AWS SQS Module

A generic Terraform module to create SQS queues with all features.
Works for ANY project!

## Features

- Standard and FIFO queues
- Dead letter queues (automatic creation)
- Message encryption (SQS-managed or KMS)
- Long polling
- Message delay
- Visibility timeout
- Dead letter queue redrive
- Queue policies (allow SNS, S3, EventBridge, Lambda)
- Message deduplication
- Content-based deduplication

## Usage

### Simple Standard Queue
```hcl
module "sqs" {
  source  = "terraform-3am-apocalypse/sqs/aws"
  version = "1.0.0"

  project_name = "my-project"
  environment  = "prod"

  sqs_queues = {
    "tasks" = {
      message_retention_seconds = 86400  # 1 day
      visibility_timeout_seconds = 300   # 5 minutes
      receive_wait_time_seconds = 20     # Long polling
    }
  }
}