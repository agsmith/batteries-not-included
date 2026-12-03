"""Generate the checked-in Phase 1 artwork library."""

import json
from pathlib import Path

from PIL import Image

from color_rewind_factory.packaging import write_artwork_package


root = Path(__file__).resolve().parents[2]
source_root = root / "artwork-factory" / "source-artwork"
source = root / "work-demo-line-art.png"
artwork_root = root / "apps" / "ios" / "ColorRewind" / "Resources" / "Artwork"
scenes = [
    ("arcade-1985-001", "Saturday at the Arcade", "1980s", "An afternoon of tokens, screens, and bright machines."),
    ("mixtape-1985-001", "Making a Mixtape", "1980s", "A cassette deck, headphones, and a hand-built playlist."),
    ("kitchen-1976-001", "The Harvest Gold Kitchen", "1970s", "A warm kitchen scene full of familiar analog details."),
    ("tv-night-1992-001", "Friday Night TV", "1990s", "The couch, the remote, and a night of shared television."),
    ("roller-rink-1984-001", "Roller Rink Glow", "1980s", "A joyful evening under neon lights and mirrored balls."),
]

for artwork_id, title, decade, _description in scenes:
    with Image.open(source_root / f"{artwork_id}.png") as generated:
        image = generated.convert("L")
        image.thumbnail((512, 640), Image.Resampling.LANCZOS)
        image.save(source)
    description = next(scene[3] for scene in scenes if scene[0] == artwork_id)
    write_artwork_package(source, artwork_root / artwork_id, artwork_id=artwork_id, title=title, decade=decade, description=description)

source.unlink()
catalog = {"schemaVersion": 1, "catalogVersion": 1, "artworks": [f"Artwork/{artwork_id}/manifest.json" for artwork_id, *_ in scenes]}
(root / "apps" / "ios" / "ColorRewind" / "Resources" / "catalog.json").write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
