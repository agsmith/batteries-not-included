from datetime import date
from pathlib import Path
import runpy


SCRIPT = Path(__file__).parents[1] / "scripts" / "generate_daily_artwork.py"
MODULE = runpy.run_path(str(SCRIPT))


def catalog_with_daily(*artwork_ids: str) -> dict:
    return {"artworks": [f"Artwork/{artwork_id}/manifest.json" for artwork_id in artwork_ids]}


def test_scheduled_run_advances_to_next_missing_day_when_late() -> None:
    catalog = catalog_with_daily("daily-2026-12-11-eighties-mixtape")

    assert MODULE["_publication_date"](date(2026, 12, 11), catalog, scheduled=True) == date(2026, 12, 12)


def test_manual_run_uses_today() -> None:
    catalog = catalog_with_daily("daily-2026-12-11-eighties-mixtape")

    assert MODULE["_publication_date"](date(2026, 12, 12), catalog, scheduled=False) == date(2026, 12, 12)


def test_existing_manual_date_is_idempotent() -> None:
    catalog = catalog_with_daily("daily-2026-12-12-eighties-mixtape")

    assert MODULE["_existing_slug_for_date"](date(2026, 12, 12), catalog) == "eighties-mixtape"


def test_scene_selection_skips_recent_theme() -> None:
    catalog = catalog_with_daily(
        "daily-2026-12-01-eighties-mixtape",
        "daily-2026-12-02-eighties-roller-rink",
    )

    slug, *_ = MODULE["_select_scene"](date(2026, 12, 1), catalog)

    assert slug not in {"eighties-mixtape", "eighties-roller-rink"}
