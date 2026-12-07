"""Validate every packaged page in a local artwork catalog."""

import argparse
import json
from pathlib import Path

from PIL import Image

from color_rewind_factory.segmentation import segment_artwork
from color_rewind_factory.validation import validate_closed_regions, validate_line_art


def validate_catalog(catalog_path: Path, *, allow_missing: bool = False) -> None:
    root = catalog_path.parent
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    failures: list[str] = []
    for entry in catalog.get("artworks", []):
        manifest_path = root / entry
        if not manifest_path.exists() and allow_missing:
            print(f"Skipping missing local package supplied by deployment storage: {entry}")
            continue
        try:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            line_art_path = manifest_path.parent / manifest["assets"]["lineArt"]
            with Image.open(line_art_path) as image:
                validate_line_art(image)
                result = segment_artwork(image, repair_gaps=False)
                validate_closed_regions(result)
        except Exception as error:  # noqa: BLE001 - report all bad packages together
            failures.append(f"{entry}: {error}")
    if failures:
        raise SystemExit("\n".join(failures))
    print(f"Validated {len(catalog.get('artworks', []))} artwork packages in {catalog_path}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("catalog", type=Path)
    parser.add_argument("--allow-missing", action="store_true")
    args = parser.parse_args()
    validate_catalog(args.catalog, allow_missing=args.allow_missing)
