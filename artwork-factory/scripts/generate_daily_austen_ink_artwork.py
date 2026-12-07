"""Generate and package the next Austen & Ink daily coloring page."""

import json
import os
import urllib.request
from base64 import b64decode
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from color_rewind_factory.packaging import write_artwork_package

PAGES = [
    ("pride-prejudice", "A Letter at Pemberley", "Pride and Prejudice", "a Regency country house garden, a young woman reading a letter, flowering branches, and a graceful manor in the distance"),
    ("sense-sensibility", "The Lakeside Walk", "Sense and Sensibility", "two Regency-era sisters walking beside a lake with a cottage, swans, flowers, and gentle hills"),
    ("emma", "A Village Afternoon", "Emma", "a cheerful Regency-era village garden with a picnic basket, ribbons, flowers, and an English cottage"),
    ("mansfield-park", "Music at Mansfield", "Mansfield Park", "a stately Regency drawing room with a pianoforte, fan, floral curtains, and sheet music"),
    ("persuasion", "The Seaside Promenade", "Persuasion", "a Regency seaside promenade with a parasol, shells, waves, a naval ship, and a lighthouse"),
    ("northanger-abbey", "The Old Library", "Northanger Abbey", "a grand old abbey library with an ornate key, arched windows, candles, and books"),
]

def request_image(prompt: str, output: Path) -> None:
    api_key = os.environ["OPENAI_API_KEY"]
    payload = json.dumps({"model": os.environ.get("AUSTEN_IMAGE_MODEL", "gpt-image-2.6-sunburst"), "prompt": prompt, "size": "1024x1024", "n": 1}).encode()
    request = urllib.request.Request("https://api.openai.com/v1/images/generations", data=payload, headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request) as response:
        output.write_bytes(b64decode(json.load(response)["data"][0]["b64_json"]))

def main() -> None:
    now = datetime.now(ZoneInfo("America/New_York"))
    if os.environ.get("GITHUB_EVENT_NAME") == "schedule" and now.hour != 0:
        print(f"Skipping scheduled invocation outside local midnight: {now.isoformat()}")
        return
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content-austen"
    artwork_root = content_root / "Artwork"
    catalog_path = content_root / "catalog.json"
    slug, title, novel, subject = PAGES[now.date().toordinal() % len(PAGES)]
    artwork_id = f"daily-{now.date().isoformat()}-{slug}"
    package_root = artwork_root / artwork_id
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    if not (package_root / "manifest.json").exists():
        source = content_root / f"{artwork_id}-source.png"
        request_image(
            "Create elegant black-and-white Regency-era coloring-book line art. "
            f"Depict {subject}. Use smooth bold black outlines on pure white with large, clearly separated shapes. "
            "Every enclosed region must have a fully closed border with no breaks or dangling lines. "
            "No shading, gray fills, text, logos, watermark, color, or modern objects.", source)
        write_artwork_package(source, package_root, artwork_id=artwork_id, title=title, decade=novel, description=f"An Austen & Ink coloring page inspired by {novel}.")
        source.unlink()
    entry = f"Artwork/{artwork_id}/manifest.json"
    if entry not in catalog["artworks"]:
        catalog["artworks"].append(entry)
        catalog["catalogVersion"] += 1
    catalog["featuredArtworkId"] = artwork_id
    catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    print(f"Austen & Ink daily page: {artwork_id} ({novel})")

if __name__ == "__main__":
    main()
