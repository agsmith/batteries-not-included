import importlib.util
from pathlib import Path


SCRIPT = Path(__file__).parents[1] / "scripts" / "repair_existing_artwork.py"
SPEC = importlib.util.spec_from_file_location("repair_existing_artwork", SCRIPT)
repair = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(repair)


def test_all_repair_prompts_require_a_horizon_line():
    manifest = {
        "artworkId": "generic-scene",
        "title": "Generic Scene",
        "decade": "1980s",
        "description": "a nostalgic indoor room",
    }

    for attempt in range(3):
        prompt = repair.retry_prompt(manifest, attempt)
        assert "horizon line" in prompt.lower()
        assert "closed" in prompt.lower()


def test_indoor_prompt_requires_separate_background_cells():
    manifest = {
        "artworkId": "generic-scene",
        "title": "Generic Scene",
        "decade": "1980s",
        "description": "a nostalgic indoor room",
    }

    prompt = repair.prompt_for_manifest(manifest).lower()
    for required in ("wall", "floor", "baseboard", "rug", "window", "shelves"):
        assert required in prompt
