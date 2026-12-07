#!/usr/bin/env bash
set -euo pipefail

destination="${1:?usage: $0 s3://bucket-name}"
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
source_root="$repo_root/content-history"

aws s3 cp "$source_root/catalog.json" "$destination/catalog.json" \
  --cache-control "no-cache, max-age=0, must-revalidate" \
  --content-type "application/json"
aws s3 sync "$source_root/Artwork" "$destination/Artwork" \
  --delete \
  --cache-control "public, max-age=31536000, immutable"
