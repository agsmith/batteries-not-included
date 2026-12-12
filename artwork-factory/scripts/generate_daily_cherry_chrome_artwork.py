"""Generate and package the next Cherry & Chrome daily coloring page."""

import json
import os
import urllib.request
from base64 import b64decode
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from color_rewind_factory.packaging import write_artwork_package

PAGES = [
    ("cherry-diner", "Cherry at the Diner", "a confident woman in a classic headscarf enjoying a milkshake at a chrome diner counter"),
    ("roadside-rocket", "Roadside Rocket", "a glamorous traveler beside a polished 1950s rocket-shaped roadside sign and a vintage convertible"),
    ("poolside-sun", "Poolside Sunshine", "a cheerful woman in a modest vintage swimsuit relaxing beside a geometric hotel pool with a parasol"),
    ("flight-attendant", "Jet Age Hostess", "a poised mid-century flight attendant with a hat, travel case, airplane window, and clouds"),
    ("convertible-cruise", "Convertible Cruise", "a smiling woman in a classic convertible on a coastal highway with palms, sunglasses, and ocean cliffs"),
    ("record-player", "Record Player Romance", "a vintage woman in a polka-dot dress choosing a record beside a turntable, music notes, and a cozy living room"),
    ("sailor-salute", "Sailor’s Salute", "a patriotic vintage fashion portrait of a smiling woman in a sailor-inspired outfit with a pennant and ship"),
    ("camping-cutie", "Happy Camper", "a cheerful woman beside a vintage camper with a picnic basket, lantern, pine trees, and a mountain lake"),
]


def request_image(prompt: str, output: Path) -> None:
    api_key = os.environ["OPENAI_API_KEY"]
    payload = json.dumps({"model": os.environ.get("CHERRY_CHROME_IMAGE_MODEL", "gpt-image-2.6-sunburst"), "prompt": prompt, "size": "1024x1024", "n": 1}).encode()
    request = urllib.request.Request("https://api.openai.com/v1/images/generations", data=payload, headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request) as response:
        output.write_bytes(b64decode(json.load(response)["data"][0]["b64_json"]))


def main() -> None:
    now = datetime.now(ZoneInfo("America/New_York"))
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content-pinup"
    artwork_root = content_root / "Artwork"
    catalog_path = content_root / "catalog.json"
    slug, title, subject = PAGES[now.date().toordinal() % len(PAGES)]
    artwork_id = f"daily-{now.date().isoformat()}-{slug}"
    package_root = artwork_root / artwork_id
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    if not (package_root / "manifest.json").exists():
        source = content_root / f"{artwork_id}-source.png"
        request_image(
            "Create tasteful, non-explicit black-and-white vintage pinup-inspired coloring-book line art. "
            f"Depict {subject}. Use glamorous 1940s–1950s poster styling, confident adult fashion, playful expression, and period details. "
            "Use smooth bold black outlines on pure white with large, clearly separated shapes. "
            "Every enclosed region must have a fully closed border with no breaks or dangling lines. "
            "No nudity, lingerie, erotic posing, sexual content, violence, shading, gray fills, text, logos, watermark, color, or modern objects.",
            source,
        )
        write_artwork_package(source, package_root, artwork_id=artwork_id, title=title, decade="1940s–1950s", description=f"A Cherry & Chrome vintage pinup-inspired coloring page: {title}.")
        source.unlink()

    entry = f"Artwork/{artwork_id}/manifest.json"
    changed = False
    if entry not in catalog["artworks"]:
        catalog["artworks"].append(entry)
        changed = True
    if catalog.get("featuredArtworkId") != artwork_id:
        catalog["featuredArtworkId"] = artwork_id
        changed = True
    if changed:
        catalog["catalogVersion"] += 1
        catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    print(f"Cherry & Chrome daily page: {artwork_id}")


if __name__ == "__main__":
    main()
