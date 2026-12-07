# Austen & Ink artwork delivery

This is a separate S3 and CloudFront delivery stack for Austen & Ink. It must not share a bucket with Color Rewind or Storylight because each publisher uses `sync --delete`.

Configure the repository variables `AUSTEN_INK_ARTWORK_BUCKET` and `AUSTEN_INK_ARTWORK_ROLE_ARN` after provisioning. The workflow uses the existing `OPENAI_API_KEY` secret.
