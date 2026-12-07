"""Deterministic checks for generated artwork inputs and color regions."""

from PIL import Image

from .segmentation import SegmentationResult


class ValidationError(ValueError):
    pass


def validate_line_art(image: Image.Image, *, max_dimension: int = 8192) -> None:
    if image.width < 1 or image.height < 1:
        raise ValidationError("image must not be empty")
    if image.width > max_dimension or image.height > max_dimension:
        raise ValidationError("image exceeds dimension limit")
    if image.mode not in {"1", "L", "LA", "RGB", "RGBA"}:
        raise ValidationError(f"unsupported image mode: {image.mode}")


def validate_closed_regions(result: SegmentationResult, *, minimum_open_area: int = 16) -> None:
    """Reject white regions that leak through an open artwork border."""
    if minimum_open_area < 1:
        raise ValueError("minimum_open_area must be positive")
    leaks = [
        region
        for region in result.regions
        if not region.colorable
        and region.area >= minimum_open_area
        and not (region.x == 0 or region.y == 0 or region.x + region.width == result.width or region.y + region.height == result.height)
    ]
    if leaks:
        details = ", ".join(f"id={region.id} area={region.area}" for region in leaks[:5])
        raise ValidationError(f"artwork contains open or uncolorable regions: {details}")
    if not any(region.colorable for region in result.regions):
        raise ValidationError("artwork contains no colorable regions")
