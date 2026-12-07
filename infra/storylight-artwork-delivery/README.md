# Storylight artwork delivery

Storylight uses a separate bucket and CloudFront distribution from Color Rewind. Do not point the existing Color Rewind workflow at this bucket, and do not reuse the Color Rewind bucket for Storylight because both publishers use `sync --delete`.

Provision a Storylight delivery stack using the same private S3 plus CloudFront pattern as `infra/artwork-delivery`, with these distinct values:

- Bucket: `storylight-artwork-<account-id>`
- GitHub OIDC role: `StorylightGitHubArtworkPublisher`
- Source directory: `content-bible`

After provisioning, configure these repository variables for `.github/workflows/daily-storylight-artwork.yml`:

- `STORYLIGHT_ARTWORK_BUCKET`
- `STORYLIGHT_ARTWORK_ROLE_ARN`

The workflow also requires the existing `OPENAI_API_KEY` repository secret. The Storylight app’s `ARTWORK_CATALOG_URL` should be updated to the new CloudFront catalog URL when the distribution exists.
