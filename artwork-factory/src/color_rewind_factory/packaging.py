"""Build a distributable artwork package from a line-art source image."""

import json
from pathlib import Path
from typing import Union

from PIL import Image

from .segmentation import encode_region_map, reinforce_region_boundaries, repair_line_art, segment_artwork
from .validation import validate_closed_regions, validate_line_art


def write_artwork_package(line_art_path: Union[str, Path], output_dir: Union[str, Path], *, artwork_id: str, title: str, decade: str, description: str = "Original nostalgic line art.", difficulty: str = "easy", access_tier: str = "free", artwork_version: int = 1) -> Path:
    """Create line-art, region-map, metadata, and manifest assets."""
    output = Path(output_dir)
    output.mkdir(parents=True, exist_ok=True)
    with Image.open(line_art_path) as source:
        image = repair_line_art(source)
        validate_line_art(image)
        initial_result = segment_artwork(image, repair_gaps=False)
        final_line_art = reinforce_region_boundaries(image, initial_result)
        result = segment_artwork(final_line_art, repair_gaps=False)
        validate_closed_regions(result)
        final_line_art.save(output / "line-art.png")
        encode_region_map(result).save(output / "region-map.png", format="PNG", optimize=False)

    regions = {"schemaVersion": 1, "regions": [region.__dict__ for region in result.regions]}
    (output / "regions.json").write_text(json.dumps(regions, indent=2) + "\n", encoding="utf-8")
    manifest = {
        "schemaVersion": 1, "artworkId": artwork_id, "artworkVersion": artwork_version, "title": title,
        "description": description,
        "decade": decade, "difficulty": difficulty, "regionCount": result.region_count,
        "width": result.width, "height": result.height, "accessTier": access_tier,
        "assets": {"lineArt": "line-art.png", "regionMap": "region-map.png", "regions": "regions.json"},
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return output
