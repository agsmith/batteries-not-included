"""Generate one daily coloring-book package and append it to the remote catalog."""

import base64
import json
import os
import urllib.request
from urllib.error import HTTPError
from datetime import date
from pathlib import Path

from color_rewind_factory.packaging import write_artwork_package


SCENES = [
    ("arcade", "Saturday at the Arcade", "1980s", "tokens, cabinets, and a high-score screen"),
    ("mixtape", "Making a Mixtape", "1980s", "a cassette deck, headphones, and handwritten labels"),
    ("roller-rink", "Roller Rink Glow", "1980s", "roller skates, a disco ball, and a glowing rink"),
    ("tv-night", "Friday Night TV", "1990s", "a couch, remote control, and a cozy television night"),
    ("kitchen", "The Harvest Gold Kitchen", "1970s", "a warm kitchen with analog appliances and countertop details"),
]


def request_image(prompt: str, output: Path) -> None:
    api_key = os.environ["OPENAI_API_KEY"]
    payload = json.dumps({
        "model": os.environ.get("COLOR_REWIND_IMAGE_MODEL", "gpt-image-2.6-sunburst"),
        "prompt": prompt,
        "size": "1024x1024",
        "n": 1,
    }).encode()
    request = urllib.request.Request(
        "https://api.openai.com/v1/images/generations",
        data=payload,
        headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request) as response:
            result = json.load(response)
    except HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"OpenAI image generation failed ({error.code}): {detail}") from error
    output.write_bytes(base64.b64decode(result["data"][0]["b64_json"]))


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content"
    artwork_root = content_root / "Artwork"
    catalog_path = content_root / "catalog.json"
    today = date.today().isoformat()
    slug, title, decade, subject = SCENES[date.today().toordinal() % len(SCENES)]
    artwork_id = f"daily-{today}-{slug}"
    package_root = artwork_root / artwork_id
    if (package_root / "manifest.json").exists():
        print(f"Artwork already exists: {artwork_id}")
        return

    source = content_root / f"{artwork_id}-source.png"
    prompt = (
        "Create a clean black-and-white coloring-book line-art illustration. "
        f"Nostalgic {decade} scene: {subject}. "
        "Use thick crisp black outlines on a pure white background, separated enclosed regions, "
        "no shading, no gray fills, no text, no logos, no copyrighted characters, and no color."
    )
    request_image(prompt, source)
    write_artwork_package(
        source,
        package_root,
        artwork_id=artwork_id,
        title=title,
        decade=decade,
        description=f"A daily Color Rewind scene featuring {subject}.",
    )
    source.unlink()

    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    entry = f"Artwork/{artwork_id}/manifest.json"
    if entry not in catalog["artworks"]:
        catalog["artworks"].append(entry)
        catalog["catalogVersion"] += 1
    catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    print(f"Generated {artwork_id}")


if __name__ == "__main__":
    main()
