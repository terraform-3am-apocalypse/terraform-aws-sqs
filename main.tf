terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 4.0"
    }
  }
}

# ================================================
# DEAD LETTER QUEUES
# Created first so main queues can reference them
# ================================================

resource "aws_sqs_queue" "dlq" {
  for_each = {
    for name, queue in var.sqs_queues :
    name => queue if queue.create_dlq
  }

  name       = each.value.fifo_queue ? "${var.project_name}-${each.key}-dlq.fifo" : "${var.project_name}-${each.key}-dlq"
  fifo_queue = each.value.fifo_queue

  message_retention_seconds = each.value.dlq_message_retention_seconds
  
  # Encryption
  sqs_managed_sse_enabled = each.value.sqs_managed_sse_enabled
  kms_master_key_id       = each.value.kms_master_key_id != "" ? each.value.kms_master_key_id : null
  kms_data_key_reuse_period_seconds = each.value.kms_master_key_id != "" ? each.value.kms_data_key_reuse_period_seconds : null

  tags = merge(
    {
      Name        = "${var.project_name}-${each.key}-dlq"
      Environment = var.environment
      Type        = "DeadLetterQueue"
      ManagedBy   = "Terraform"
    },
    var.tags
  )
}

# ================================================
# MAIN SQS QUEUES
# Generic - creates whatever user defines
# Message queuing service
# ================================================

resource "aws_sqs_queue" "this" {
  for_each = var.sqs_queues

  name       = each.value.fifo_queue ? "${var.project_name}-${each.key}.fifo" : "${var.project_name}-${each.key}"
  fifo_queue = each.value.fifo_queue

  # Message settings
  message_retention_seconds  = each.value.message_retention_seconds
  max_message_size           = each.value.max_message_size
  delay_seconds              = each.value.delay_seconds
  receive_wait_time_seconds  = each.value.receive_wait_time_seconds
  visibility_timeout_seconds = each.value.visibility_timeout_seconds

  # FIFO settings
  content_based_deduplication = each.value.content_based_deduplication
  deduplication_scope         = each.value.fifo_queue ? each.value.deduplication_scope : null
  fifo_throughput_limit       = each.value.fifo_queue ? each.value.fifo_throughput_limit : null

  # Encryption
  sqs_managed_sse_enabled           = each.value.sqs_managed_sse_enabled
  kms_master_key_id                 = each.value.kms_master_key_id != "" ? each.value.kms_master_key_id : null
  kms_data_key_reuse_period_seconds = each.value.kms_master_key_id != "" ? each.value.kms_data_key_reuse_period_seconds : null

  # Dead letter queue configuration
  redrive_policy = each.value.create_dlq ? jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq[each.key].arn
    maxReceiveCount     = each.value.dlq_max_receive_count
  }) : (each.value.existing_dlq_arn != "" ? jsonencode({
    deadLetterTargetArn = each.value.existing_dlq_arn
    maxReceiveCount     = each.value.dlq_max_receive_count
  }) : null)

  # Redrive allow policy (for DLQ)
  redrive_allow_policy = each.value.redrive_allow_policy != "" ? each.value.redrive_allow_policy : null

  tags = merge(
    {
      Name        = "${var.project_name}-${each.key}"
      Environment = var.environment
      ManagedBy   = "Terraform"
    },
    var.tags
  )
}

# ================================================
# QUEUE POLICY
# Controls who can send/receive messages
# ================================================

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_iam_policy_document" "queue_policy" {
  for_each = var.sqs_queues

  # Default: Allow queue owner full access
  statement {
    sid    = "AllowQueueOwner"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = [
      "sqs:*"
    ]

    resources = [aws_sqs_queue.this[each.key].arn]
  }

  # Allow SNS topics to send messages
  dynamic "statement" {
    for_each = length(each.value.allow_sns_topics) > 0 ? [1] : []
    content {
      sid    = "AllowSNSTopics"
      effect = "Allow"

      principals {
        type        = "Service"
        identifiers = ["sns.amazonaws.com"]
      }

      actions   = ["sqs:SendMessage"]
      resources = [aws_sqs_queue.this[each.key].arn]

      condition {
        test     = "ArnEquals"
        variable = "aws:SourceArn"
        values   = each.value.allow_sns_topics
      }
    }
  }

  # Allow S3 buckets to send messages
  dynamic "statement" {
    for_each = length(each.value.allow_s3_buckets) > 0 ? [1] : []
    content {
      sid    = "AllowS3Buckets"
      effect = "Allow"

      principals {
        type        = "Service"
        identifiers = ["s3.amazonaws.com"]
      }

      actions   = ["sqs:SendMessage"]
      resources = [aws_sqs_queue.this[each.key].arn]

      condition {
        test     = "ArnLike"
        variable = "aws:SourceArn"
        values   = each.value.allow_s3_buckets
      }
    }
  }

  # Allow EventBridge to send messages
  dynamic "statement" {
    for_each = each.value.allow_eventbridge ? [1] : []
    content {
      sid    = "AllowEventBridge"
      effect = "Allow"

      principals {
        type        = "Service"
        identifiers = ["events.amazonaws.com"]
      }

      actions   = ["sqs:SendMessage"]
      resources = [aws_sqs_queue.this[each.key].arn]
    }
  }

  # Allow Lambda functions to send messages
  dynamic "statement" {
    for_each = length(each.value.allow_lambda_functions) > 0 ? [1] : []
    content {
      sid    = "AllowLambdaFunctions"
      effect = "Allow"

      principals {
        type        = "Service"
        identifiers = ["lambda.amazonaws.com"]
      }

      actions   = ["sqs:SendMessage"]
      resources = [aws_sqs_queue.this[each.key].arn]

      condition {
        test     = "ArnEquals"
        variable = "aws:SourceArn"
        values   = each.value.allow_lambda_functions
      }
    }
  }

  # Allow specific ARNs to send messages
  dynamic "statement" {
    for_each = length(each.value.allowed_sender_arns) > 0 ? [1] : []
    content {
      sid    = "AllowSpecificSenders"
      effect = "Allow"

      principals {
        type        = "AWS"
        identifiers = each.value.allowed_sender_arns
      }

      actions   = ["sqs:SendMessage"]
      resources = [aws_sqs_queue.this[each.key].arn]
    }
  }

  # Allow specific ARNs to receive messages
  dynamic "statement" {
    for_each = length(each.value.allowed_receiver_arns) > 0 ? [1] : []
    content {
      sid    = "AllowSpecificReceivers"
      effect = "Allow"

      principals {
        type        = "AWS"
        identifiers = each.value.allowed_receiver_arns
      }

      actions = [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:GetQueueAttributes",
        "sqs:ChangeMessageVisibility"
      ]

      resources = [aws_sqs_queue.this[each.key].arn]
    }
  }
}

resource "aws_sqs_queue_policy" "this" {
  for_each = var.sqs_queues

  queue_url = aws_sqs_queue.this[each.key].id
  policy    = each.value.queue_policy != "" ? each.value.queue_policy : data.aws_iam_policy_document.queue_policy[each.key].json
}

# ================================================
# DLQ REDRIVE ALLOW POLICY
# Specifies which source queues can use this DLQ
# ================================================

resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  for_each = {
    for name, queue in var.sqs_queues :
    name => queue if queue.create_dlq
  }

  queue_url = aws_sqs_queue.dlq[each.key].id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.this[each.key].arn]
  })
}