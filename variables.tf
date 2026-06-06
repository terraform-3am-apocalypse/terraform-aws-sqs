variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

# ================================================
# GENERIC SQS QUEUE DEFINITION
# User defines their own queues
# Works for ANY project!
# ================================================

variable "sqs_queues" {
  description = "Map of SQS queues to create"
  type = map(object({
    # Queue type
    fifo_queue = optional(bool, false)
    
    # Message settings
    message_retention_seconds        = optional(number, 345600)  # 4 days default
    max_message_size                 = optional(number, 262144)  # 256 KB
    delay_seconds                    = optional(number, 0)
    receive_wait_time_seconds        = optional(number, 0)       # Long polling
    visibility_timeout_seconds       = optional(number, 30)
    
    # FIFO settings
    content_based_deduplication      = optional(bool, false)
    deduplication_scope              = optional(string, "queue")  # queue or messageGroup
    fifo_throughput_limit            = optional(string, "perQueue")  # perQueue or perMessageGroupId
    
    # Dead letter queue
    create_dlq                       = optional(bool, false)
    dlq_max_receive_count            = optional(number, 3)
    dlq_message_retention_seconds    = optional(number, 1209600)  # 14 days
    
    # Encryption
    sqs_managed_sse_enabled          = optional(bool, true)
    kms_master_key_id                = optional(string, "")
    kms_data_key_reuse_period_seconds = optional(number, 300)
    
    # Queue policy
    queue_policy = optional(string, "")
    
    # Allow specific services to send messages
    allow_sns_topics      = optional(list(string), [])
    allow_s3_buckets      = optional(list(string), [])
    allow_eventbridge     = optional(bool, false)
    allow_lambda_functions = optional(list(string), [])
    
    # Specific ARNs allowed to send/receive
    allowed_sender_arns   = optional(list(string), [])
    allowed_receiver_arns = optional(list(string), [])
    
    # Redrive policy (use existing DLQ)
    existing_dlq_arn      = optional(string, "")
    
    # Redrive allow policy (DLQ settings)
    redrive_allow_policy  = optional(string, "")
  }))
  default = {}
}

variable "tags" {
  description = "Additional tags for all resources"
  type        = map(string)
  default     = {}
}