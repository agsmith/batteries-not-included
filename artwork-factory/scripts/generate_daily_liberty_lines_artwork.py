"""Generate and package the next Liberty & Lines daily coloring scene."""

import json
import os
import urllib.request
from base64 import b64decode
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from color_rewind_factory.packaging import write_artwork_package

SCENES = [
    ("declaration", "The Declaration Is Signed", "1770s", "the signing of the Declaration of Independence in the Pennsylvania State House, with delegates around a table, a quill pen, parchment, tall windows, and period furnishings"),
    ("boston-tea-party", "The Boston Tea Party", "1770s", "Boston Harbor with colonial ships, tea crates, a dock, lanterns, and the early American waterfront"),
    ("oregon-trail", "Westward on the Oregon Trail", "1840s", "a covered wagon crossing the Oregon Trail with a pioneer family, oxen, prairie grass, distant mountains, and a simple trail marker"),
    ("transcontinental-railroad", "The Golden Spike", "1860s", "the first transcontinental railroad joining the nation, with two locomotives meeting, railroad workers, mountains, and a telegraph pole"),
    ("statue-liberty", "Lady Liberty Arrives", "1880s", "the Statue of Liberty welcoming ships into New York Harbor, with the statue, pedestal, steamship, water, and welcoming flags"),
    ("apollo-11", "Apollo 11 Lands on the Moon", "1960s", "the Apollo 11 moon landing with the lunar module, an astronaut, Earth, a U.S. flag, and simple craters"),
]


def request_image(prompt: str, output: Path) -> None:
    api_key = os.environ["OPENAI_API_KEY"]
    payload = json.dumps({
        "model": os.environ.get("LIBERTY_LINES_IMAGE_MODEL", "gpt-image-2.6-sunburst"),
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
    with urllib.request.urlopen(request) as response:
        output.write_bytes(b64decode(json.load(response)["data"][0]["b64_json"]))


def main() -> None:
    now = datetime.now(ZoneInfo("America/New_York"))
    if os.environ.get("GITHUB_EVENT_NAME") == "schedule" and now.hour != 0:
        print(f"Skipping scheduled invocation outside local midnight: {now.isoformat()}")
        return
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content-history"
    artwork_root = content_root / "Artwork"
    catalog_path = content_root / "catalog.json"
    slug, title, era, subject = SCENES[now.date().toordinal() % len(SCENES)]
    artwork_id = f"daily-{now.date().isoformat()}-{slug}"
    package_root = artwork_root / artwork_id
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    if not (package_root / "manifest.json").exists():
        source = content_root / f"{artwork_id}-source.png"
        request_image(
            "Create clean black-and-white United States history coloring-book line art. "
            f"Depict {subject}. Use smooth bold black outlines on pure white with large, clearly separated shapes. "
            "Every enclosed region must have a fully closed border with no breaks or dangling lines. "
            "No shading, gray fills, color, text, logos, watermark, or modern objects.",
            source,
        )
        write_artwork_package(source, package_root, artwork_id=artwork_id, title=title, decade=era, description=f"A Liberty & Lines coloring page about {title.lower()}.")
        source.unlink()
    entry = f"Artwork/{artwork_id}/manifest.json"
    if entry not in catalog["artworks"]:
        catalog["artworks"].append(entry)
        catalog["catalogVersion"] += 1
    catalog["featuredArtworkId"] = artwork_id
    catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    print(f"Liberty & Lines daily scene: {artwork_id}")


if __name__ == "__main__":
    main()
