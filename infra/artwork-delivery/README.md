# Color Rewind artwork delivery

This stack stores immutable artwork packages in a private S3 bucket and serves them through CloudFront. The iOS app downloads `catalog.json`, then downloads individual packages on demand and caches them locally for offline use.

## Provision

```sh
cd infra/artwork-delivery
terraform init
terraform apply
terraform output -raw catalog_url
```

The AWS CLI session must be authenticated before applying. The bucket remains private; CloudFront uses Origin Access Control to read objects.

## Publish the initial catalog

From the repository root:

```sh
AWS_PROFILE=your-profile ./scripts/publish-artwork.sh \
  s3://$(terraform -chdir=infra/artwork-delivery output -raw bucket_name)
```

The script uploads the catalog and versioned artwork packages with cache-friendly metadata. Update `ARTWORK_CATALOG_URL` in `apps/ios/project.yml` to the Terraform `catalog_url` output for the first production app build. After that, new artwork packages only require publishing content; they do not require an app release.

## Daily GitHub Action

`.github/workflows/daily-artwork.yml` runs once per day and can also be started manually. Configure these GitHub Actions secrets:

- `OPENAI_API_KEY` — key used only by the artwork-generation job.

The generator defaults to OpenAI's `gpt-image-2.6-sunburst` model. To pin a
different supported image model later, set `COLOR_REWIND_IMAGE_MODEL` in the
workflow environment.

AWS access uses the Terraform-created GitHub OIDC role; no long-lived AWS access key is stored in GitHub.

The action generates a new black-and-white line-art source, packages it with the deterministic factory, increments `catalogVersion`, and publishes the catalog and package to S3. The app discovers it on its next catalog refresh.
