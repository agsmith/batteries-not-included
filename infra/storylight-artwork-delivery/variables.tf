variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "bucket_name" {
  type    = string
  default = null
}

variable "github_repository" {
  type    = string
  default = "agsmith/batteries-not-included"
}
