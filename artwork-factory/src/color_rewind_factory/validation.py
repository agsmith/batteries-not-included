"""Deterministic checks for generated artwork inputs."""

from PIL import Image


class ValidationError(ValueError):
    pass


def validate_line_art(image: Image.Image, *, max_dimension: int = 8192) -> None:
    if image.width < 1 or image.height < 1:
        raise ValidationError("image must not be empty")
    if image.width > max_dimension or image.height > max_dimension:
        raise ValidationError("image exceeds dimension limit")
    if image.mode not in {"1", "L", "LA", "RGB", "RGBA"}:
        raise ValidationError(f"unsupported image mode: {image.mode}")
