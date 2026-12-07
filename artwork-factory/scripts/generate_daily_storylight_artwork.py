"""Generate and package the next Storylight daily coloring story."""

import json
import os
import urllib.request
from base64 import b64decode
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from color_rewind_factory.packaging import write_artwork_package


STORIES = [
    ("creation", "The Creation", "Genesis 1", "light, stars, plants, animals, and a peaceful garden"),
    ("noah-ark", "Noah’s Ark", "Genesis 6–9", "Noah’s ark, friendly animals, birds, clouds, and gentle waves"),
    ("abraham-stars", "Abraham Counts the Stars", "Genesis 15", "Abraham beneath a star-filled sky and a quiet desert landscape"),
    ("moses-basket", "Moses in the Basket", "Exodus 2", "a baby basket among reeds by the river with a caring sister nearby"),
    ("david-goliath", "David and Goliath", "1 Samuel 17", "David with a sling, a valley, stones, and a brave peaceful expression"),
    ("daniel-lions", "Daniel in the Lions’ Den", "Daniel 6", "Daniel praying peacefully among friendly resting lions"),
    ("jonah-whale", "Jonah and the Great Fish", "Jonah 1–2", "Jonah, a great fish, waves, and a hopeful ocean scene"),
    ("nativity", "The Nativity", "Luke 2", "the infant Jesus in a manger with Mary, Joseph, animals, and a bright star"),
    ("good-samaritan", "The Good Samaritan", "Luke 10", "a traveler receiving kind care beside a peaceful road"),
    ("lost-sheep", "The Lost Sheep", "Luke 15", "a shepherd finding a small sheep among hills and flowers"),
]


def request_image(prompt: str, output: Path) -> None:
    api_key = os.environ["OPENAI_API_KEY"]
    payload = json.dumps({"model": os.environ.get("STORYLIGHT_IMAGE_MODEL", "gpt-image-2.6-sunburst"), "prompt": prompt, "size": "1024x1024", "n": 1}).encode()
    request = urllib.request.Request("https://api.openai.com/v1/images/generations", data=payload, headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request) as response:
        output.write_bytes(b64decode(json.load(response)["data"][0]["b64_json"]))


def main() -> None:
    now = datetime.now(ZoneInfo("America/New_York"))
    if os.environ.get("GITHUB_EVENT_NAME") == "schedule" and now.hour != 0:
        print(f"Skipping scheduled invocation outside local midnight: {now.isoformat()}")
        return
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content-bible"
    artwork_root = content_root / "Artwork"
    catalog_path = content_root / "catalog.json"
    slug, title, reference, subject = STORIES[now.date().toordinal() % len(STORIES)]
    artwork_id = f"daily-{now.date().isoformat()}-{slug}"
    package_root = artwork_root / artwork_id
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))

    if not (package_root / "manifest.json").exists():
        source = content_root / f"{artwork_id}-source.png"
        request_image(
            "Create clean black-and-white children’s Bible coloring-book line art. "
            f"Depict {subject}. Use thick smooth black outlines on pure white with large, clearly separated shapes. "
            "Every enclosed region must have a fully closed border with no breaks or dangling lines. "
            "No shading, gray fills, text, logos, watermark, color, violence, or frightening imagery.",
            source,
        )
        write_artwork_package(source, package_root, artwork_id=artwork_id, title=title, decade=reference, description=f"A Storylight coloring story from {reference}.")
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
    print(f"Storylight daily story: {artwork_id} ({reference})")


if __name__ == "__main__":
    main()
