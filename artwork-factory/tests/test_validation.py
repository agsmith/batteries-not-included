import pytest
from PIL import Image

from color_rewind_factory.validation import ValidationError, validate_line_art


def test_valid_line_art_passes():
    validate_line_art(Image.new("L", (10, 10)))


def test_oversized_line_art_fails():
    with pytest.raises(ValidationError, match="dimension"):
        validate_line_art(Image.new("L", (11, 10)), max_dimension=10)
