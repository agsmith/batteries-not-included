variable "aws_region" {
  type        = string
  description = "AWS region for the S3 bucket."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "Optional globally unique S3 bucket name."
  default     = null
}

variable "github_repository" {
  type        = string
  description = "GitHub owner/repository allowed to publish artwork from its main branch."
  default     = "agsmith/batteries-not-included"
}
