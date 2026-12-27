"""Rebuild the published catalog with consistent, colorable line-art weighting."""

import base64
import json
import os
import tempfile
import urllib.request
from pathlib import Path
import re
from typing import Optional
from urllib.error import HTTPError

from color_rewind_factory.packaging import write_artwork_package
from color_rewind_factory.validation import ValidationError


REGENERATED_PROMPTS = {
    "daily-2026-12-06-seventies-picnic": (
        "Create a square black-and-white coloring-book line-art illustration of a 1970s park picnic. "
        "Show a family picnic blanket, basket, sandwiches, thermos, flowers, and TWO large park trees. "
        "Keep every object completely inside the canvas with a generous white margin. The trees must have "
        "fully enclosed trunks and fully enclosed canopy sections, with clear thin black separator lines between "
        "trunk, branches, and foliage so each area is an independent colorable cell. Draw a complete, clean "
        "uniform fine black outline around every intended color area; use delicate coloring-book line weight, "
        "not bold or heavy strokes. No line may touch the canvas edge, no open contours, "
        "no gaps, no dangling strokes, no shading, no gray, no text, no logos, and no copyrighted characters."
    ),
    "eighties-santa-1980-001": (
        "Create a portrait black-and-white coloring-book line-art illustration of a cheerful 1980s Santa in a "
        "retro living room with a television, presents, curtains, and a Christmas tree. Keep every object fully "
        "inside the canvas with a generous white margin. Santa's face must be a completely enclosed colorable "
        "cell with a continuous outline separating it from the beard and mustache; the beard, mustache, hat, "
        "face, coat, cuffs, belt, boots, presents, tree, curtains, and furniture must each have clear closed "
        "thin, uniform, delicate coloring-book black contours rather than thick bold strokes. No line may touch "
        "the canvas edge, no open contours, no gaps, no dangling strokes, "
        "no shading, no gray, no text, no logos, and no copyrighted characters."
    ),
    "daily-2026-12-11-eighties-mixtape": (
        "Create a square black-and-white coloring-book line-art illustration of an 1980s bedroom music setup: "
        "a stereo, cassette tapes, headphones, bed, lamp, curtains, wall pennant, and a small framed poster. "
        "Keep the exact objects clearly separated and fully inside the canvas with a generous white margin. "
        "Use clean medium-thin, uniform black outlines suitable for a children's coloring book: visible and crisp, "
        "but never thick, bold, chunky, or filled. Every interior area must remain white except for thin outlines; "
        "no solid black furniture, devices, shadows, or decorative shapes. Each intended color area must have a "
        "continuous closed contour, with no open gaps or dangling strokes. No line may touch the canvas edge, no "
        "shading, no gray, no text, no logos, and no copyrighted characters."
    ),
    "tv-night-1992-001": (
        "Create a square black-and-white coloring-book line-art illustration of a cozy 1990s Friday night TV scene: "
        "a television on a stand, sofa, pillows, coffee table, snacks, lamp, and living-room decor. Keep every object "
        "fully inside the canvas with a generous white margin. Use clean medium-thin, uniform black outlines suitable "
        "for a children's coloring book: visible and crisp, but never thick, bold, chunky, or filled. Every interior "
        "area must remain white except for thin outlines; no solid black furniture, devices, shadows, or decorative "
        "shapes. Each intended color area must have a continuous closed contour, with no open gaps or dangling strokes. "
        "No line may touch the canvas edge, no shading, no gray, no text, no logos, and no copyrighted characters."
    ),
}
NO_TEXT_CONSTRAINT = (
    " Absolutely no title, title banner, plaque, sign, label, caption, lettering, words, numbers, or readable "
    "characters anywhere in the artwork. Do not turn the artwork title into a visible object."
)
BACKGROUND_CONSTRAINT = (
    " Backgrounds must be detailed and colorable, not an empty white backdrop. Every scene, indoor or outdoor, "
    "must include one prominent, continuous horizontal horizon line across the background that separates the upper "
    "background from the lower ground plane; connect it to the surrounding frame or side boundaries so both sides "
    "are enclosed colorable regions. For indoor scenes, the horizon line is a continuous wall-to-floor boundary or "
    "baseboard, and the wall and floor must be separate large enclosed regions; also enclose a rug, window, shelves, "
    "and major background panels as independent cells. For outdoor scenes, use the horizon line to separate sky, "
    "distant landscape, and foreground ground into independently enclosed regions. Use simple floor or wall patterns "
    "only when their lines form closed cells. Never leave the wall and floor merged into one unbounded white area, "
    "and never omit the horizon line."
)
REPAIR_VERSION = 8


def prompt_for_manifest(manifest: dict) -> str:
    specific_prompt = REGENERATED_PROMPTS.get(manifest["artworkId"])
    if specific_prompt:
        return specific_prompt + BACKGROUND_CONSTRAINT + NO_TEXT_CONSTRAINT
    return (
        f"Create a square black-and-white coloring-book line-art illustration from the {manifest['decade']}. "
        f"Scene brief: {manifest.get('description', manifest['title'])} "
        "Recreate that scene with the listed objects clearly separated and fully inside the canvas with a generous "
        "white margin. Use clean medium-thin, uniform black outlines suitable for a children's coloring book: "
        "visible and crisp, but never thick, bold, chunky, or filled. Every interior area must remain white except "
        "for thin outlines; do not use solid black objects, shadows, shading, gray, hatching, or large black regions. "
        "Every intended color area must have a continuous closed contour so tap-to-fill works independently. Include "
        "clear separator lines between adjacent objects and details. No line may touch the canvas edge, no open gaps, "
        "no dangling strokes, no logos, and no copyrighted characters."
        + BACKGROUND_CONSTRAINT
        + NO_TEXT_CONSTRAINT
    )


def retry_prompt(manifest: dict, attempt: int) -> str:
    if attempt == 0:
        return prompt_for_manifest(manifest)
    if attempt >= 2:
        return (
            f"Create a very simple {manifest['decade']} black-and-white coloring-book page for: "
            f"{manifest.get('description', manifest['title'])}. Draw a clean rectangular inner frame, "
            "one prominent continuous horizontal horizon line connected to both side boundaries, an upper wall or "
            "sky region, and a lower floor or ground region separated by that line; for indoor scenes, make it a "
            "continuous baseboard. "
            "Add only five to eight large, simple objects from the scene, each drawn as a separate closed outline. "
            "Add one enclosed rug and two large enclosed background details such as a window, shelves, or wall panel. "
            "Use white interiors and thin, uniform black outlines only: absolutely no filled black areas, gray, "
            "shading, hatching, text, lettering, logos, or open strokes. Every outline must connect to itself, "
            "every wall and floor area must be independently colorable, and nothing may touch the canvas edge."
            + NO_TEXT_CONSTRAINT
        )
    return (
        prompt_for_manifest(manifest)
        + " The previous attempt was rejected because it did not contain enough closed colorable regions. "
        + "Make every object a clear outlined shape with many enclosed white interiors. Draw a large closed "
        + "inner frame, one prominent continuous horizontal horizon line joined to both side boundaries, a separate "
        + "closed wall or sky panel above it, and a separate closed floor or ground panel below it. For indoor scenes, "
        + "make the horizon line a baseboard and include an enclosed rug, window, shelves, and background panel. "
        + "Do not merge objects into one silhouette and do not leave any open contour."
    )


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
        with urllib.request.urlopen(request, timeout=120) as response:
            result = json.load(response)
    except TimeoutError as error:
        raise ValidationError("image generation request timed out") from error
    except HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"OpenAI image generation failed ({error.code}): {detail}") from error
    except OSError as error:
        # A socket timeout can surface as an OSError on the hosted runner.
        # Convert it to a validation failure so this artwork can fall back
        # instead of holding the entire catalog publication indefinitely.
        if "timed out" not in str(error).lower():
            raise
        raise ValidationError("image generation request timed out") from error
    output.write_bytes(base64.b64decode(result["data"][0]["b64_json"]))


def rebuild_package(content_root: Path, entry: str, *, regenerate: bool = False) -> str:
    original_package_root = content_root / Path(entry).parent
    base_name = re.sub(r"-v\d+$", "", original_package_root.name)
    versioned_name = f"{base_name}-v{REPAIR_VERSION}"
    package_root = original_package_root.parent / versioned_name
    manifest_path = content_root / entry
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    artwork_id = manifest["artworkId"]
    source_path = original_package_root / "line-art.png"
    temporary_source: Optional[Path] = None

    # Keep the daily repair bounded: one normal generation and one simplified
    # retry are enough to improve a package; the last known-good source is
    # safer than spending an unbounded amount of time on one image.
    attempts = range(2) if regenerate else range(1)
    for attempt in attempts:
        if regenerate:
            temporary_source = Path(tempfile.mkstemp(prefix=f"{artwork_id}-", suffix=".png")[1])
            request_image(retry_prompt(manifest, attempt), temporary_source)
            source_path = temporary_source
        try:
            write_artwork_package(
                source_path,
                package_root,
                artwork_id=artwork_id,
                title=manifest["title"],
                decade=manifest["decade"],
                description=manifest.get("description", "Original nostalgic line art."),
                difficulty=manifest.get("difficulty", "easy"),
                access_tier=manifest.get("accessTier", "free"),
                artwork_version=REPAIR_VERSION,
            )
            return f"Artwork/{versioned_name}/manifest.json"
        except ValidationError:
            if not regenerate:
                raise
        finally:
            if temporary_source:
                temporary_source.unlink(missing_ok=True)
    # Never let one uncooperative model response prevent the catalog from being
    # rebuilt. Repackage the last known-good source as v7; the next repair run
    # can improve it without exposing an invalid or partial catalog.
    write_artwork_package(
        original_package_root / "line-art.png",
        package_root,
        artwork_id=artwork_id,
        title=manifest["title"],
        decade=manifest["decade"],
        description=manifest.get("description", "Original nostalgic line art."),
        difficulty=manifest.get("difficulty", "easy"),
        access_tier=manifest.get("accessTier", "free"),
        artwork_version=REPAIR_VERSION,
    )
    print(f"Reused last known-good source for {artwork_id}")
    return f"Artwork/{versioned_name}/manifest.json"


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content"
    catalog_path = content_root / "catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    repaired_entries = []
    for entry in catalog["artworks"]:
        artwork_id = json.loads((content_root / entry).read_text(encoding="utf-8"))["artworkId"]
        repaired_entries.append(rebuild_package(content_root, entry, regenerate=True))
        print(f"Rebuilt {artwork_id}")
    catalog["artworks"] = repaired_entries
    catalog["catalogVersion"] += 1
    catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    print(f"Catalog version: {catalog['catalogVersion']}")


if __name__ == "__main__":
    main()
