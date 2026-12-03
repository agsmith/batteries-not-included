"""Generate the checked-in Phase 1 artwork library."""

import json
from pathlib import Path

from PIL import Image, ImageDraw

from color_rewind_factory.packaging import write_artwork_package


root = Path(__file__).resolve().parents[2]
source = root / "work-demo-line-art.png"
artwork_root = root / "apps" / "ios" / "ColorRewind" / "Resources" / "Artwork"
scenes = [
    ("arcade-1985-001", "Saturday at the Arcade", "1980s", "An afternoon of tokens, screens, and bright machines."),
    ("mixtape-1985-001", "Making a Mixtape", "1980s", "A cassette deck, headphones, and a hand-built playlist."),
    ("kitchen-1976-001", "The Harvest Gold Kitchen", "1970s", "A warm kitchen scene full of familiar analog details."),
    ("tv-night-1992-001", "Friday Night TV", "1990s", "The couch, the remote, and a night of shared television."),
    ("roller-rink-1984-001", "Roller Rink Glow", "1980s", "A joyful evening under neon lights and mirrored balls."),
]

for index, (artwork_id, title, decade, _description) in enumerate(scenes):
    image = Image.new("L", (256, 256), 255)
    draw = ImageDraw.Draw(image)
    draw.rectangle((8, 8, 247, 247), outline=0, width=5)
    draw.line((128, 8, 128, 247), fill=0, width=5)
    draw.ellipse((34, 58, 102, 196), outline=0, width=5)
    draw.ellipse((154, 58, 222, 196), outline=0, width=5)
    if index % 2:
        draw.rectangle((48, 92, 94, 148), outline=0, width=5)
        draw.rectangle((162, 92, 208, 148), outline=0, width=5)
    else:
        draw.line((52, 100, 90, 155), fill=0, width=5)
        draw.line((166, 155, 204, 100), fill=0, width=5)
    image.save(source)
    write_artwork_package(source, artwork_root / artwork_id, artwork_id=artwork_id, title=title, decade=decade)

source.unlink()
catalog = {"schemaVersion": 1, "catalogVersion": 1, "artworks": [f"Artwork/{artwork_id}/manifest.json" for artwork_id, *_ in scenes]}
(root / "apps" / "ios" / "ColorRewind" / "Resources" / "catalog.json").write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
