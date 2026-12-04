terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

locals {
  bucket_name = coalesce(var.bucket_name, "color-rewind-artwork-${data.aws_caller_identity.current.account_id}")
}

resource "aws_s3_bucket" "artwork" {
  bucket = local.bucket_name
}

resource "aws_s3_bucket_public_access_block" "artwork" {
  bucket = aws_s3_bucket.artwork.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "artwork" {
  bucket = aws_s3_bucket.artwork.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "artwork" {
  bucket = aws_s3_bucket.artwork.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_cors_configuration" "artwork" {
  bucket = aws_s3_bucket.artwork.id

  cors_rule {
    allowed_methods = ["GET", "HEAD"]
    allowed_origins = ["*"]
    allowed_headers = ["*"]
    expose_headers  = ["ETag"]
  }
}

resource "aws_cloudfront_origin_access_control" "artwork" {
  name                              = "color-rewind-artwork"
  description                       = "Read-only access to Color Rewind artwork packages"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "artwork" {
  enabled             = true
  comment             = "Color Rewind artwork delivery"
  default_root_object = "catalog.json"

  origin {
    domain_name              = aws_s3_bucket.artwork.bucket_regional_domain_name
    origin_id                = "s3-${aws_s3_bucket.artwork.id}"
    origin_access_control_id = aws_cloudfront_origin_access_control.artwork.id
  }

  default_cache_behavior {
    target_origin_id       = "s3-${aws_s3_bucket.artwork.id}"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = 300
    max_ttl     = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

resource "aws_s3_bucket_policy" "artwork" {
  bucket = aws_s3_bucket.artwork.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "AllowCloudFrontReadOnly"
      Effect = "Allow"
      Principal = {
        Service = "cloudfront.amazonaws.com"
      }
      Action   = "s3:GetObject"
      Resource = "${aws_s3_bucket.artwork.arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.artwork.arn
        }
      }
    }]
  })
}

resource "aws_iam_role" "github_artwork_publisher" {
  name = "ColorRewindGitHubArtworkPublisher"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = aws_iam_openid_connect_provider.github.arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          # GitHub uses different subject suffixes for branch, tag, and manual
          # workflow contexts. Keep the trust scoped to this repository while
          # allowing the daily workflow to run from its configured ref.
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repository}:*"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "github_artwork_publisher" {
  role = aws_iam_role.github_artwork_publisher.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.artwork.arn
      },
      {
        Effect = "Allow"
        Action = ["s3:DeleteObject", "s3:GetObject", "s3:PutObject"]
        Resource = "${aws_s3_bucket.artwork.arn}/*"
      }
    ]
  })
}
