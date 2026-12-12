# Cherry & Chrome artwork delivery

This is a separate private S3 and CloudFront delivery stack for Cherry & Chrome. It must not share an artwork bucket with the other apps because the publisher uses `sync --delete`.

After provisioning, configure the repository variables `CHERRY_CHROME_ARTWORK_BUCKET` and `CHERRY_CHROME_ARTWORK_ROLE_ARN` for the daily workflow. The workflow uses the existing `OPENAI_API_KEY` repository secret. Put the Terraform `catalog_url` output into `apps/ios/CherryChrome/Info.plist`.
