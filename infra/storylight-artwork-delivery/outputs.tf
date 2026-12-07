output "bucket_name" {
  value = aws_s3_bucket.artwork.bucket
}

output "cloudfront_domain_name" {
  value = aws_cloudfront_distribution.artwork.domain_name
}

output "catalog_url" {
  value = "https://${aws_cloudfront_distribution.artwork.domain_name}/catalog.json"
}

output "github_artwork_publisher_role_arn" {
  value = aws_iam_role.github_artwork_publisher.arn
}
