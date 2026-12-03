"""Build a distributable artwork package from a line-art source image."""

import json
from pathlib import Path
from typing import Union

from PIL import Image

from .segmentation import encode_region_map, segment_artwork


def write_artwork_package(line_art_path: Union[str, Path], output_dir: Union[str, Path], *, artwork_id: str, title: str, decade: str, difficulty: str = "easy", access_tier: str = "free") -> Path:
    """Create line-art, region-map, metadata, and manifest assets."""
    output = Path(output_dir)
    output.mkdir(parents=True, exist_ok=True)
    with Image.open(line_art_path) as source:
        image = source.convert("L")
        result = segment_artwork(image)
        image.save(output / "line-art.png")
        encode_region_map(result).save(output / "region-map.png", format="PNG", optimize=False)

    regions = {"schemaVersion": 1, "regions": [region.__dict__ for region in result.regions]}
    (output / "regions.json").write_text(json.dumps(regions, indent=2) + "\n", encoding="utf-8")
    manifest = {
        "schemaVersion": 1, "artworkId": artwork_id, "artworkVersion": 1, "title": title,
        "description": "A trip to the arcade, rendered as original nostalgic line art.",
        "decade": decade, "difficulty": difficulty, "regionCount": result.region_count,
        "width": result.width, "height": result.height, "accessTier": access_tier,
        "assets": {"lineArt": "line-art.png", "regionMap": "region-map.png", "regions": "regions.json"},
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return output
