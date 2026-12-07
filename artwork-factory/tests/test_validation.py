import pytest
from PIL import Image

from color_rewind_factory.segmentation import segment_artwork
from color_rewind_factory.validation import ValidationError, validate_closed_regions, validate_line_art


def test_valid_line_art_passes():
    validate_line_art(Image.new("L", (10, 10)))


def test_oversized_line_art_fails():
    with pytest.raises(ValidationError, match="dimension"):
        validate_line_art(Image.new("L", (11, 10)), max_dimension=10)


def test_open_outer_contour_fails_closed_region_validation():
    result = segment_artwork(Image.new("L", (30, 30), 255), repair_gaps=False)
    with pytest.raises(ValidationError, match="no colorable"):
        validate_closed_regions(result)


def test_closed_artwork_has_only_colorable_regions():
    from PIL import ImageDraw
    image = Image.new("L", (30, 30), 255)
    ImageDraw.Draw(image).rectangle((5, 5, 24, 24), outline=0, width=1)
    validate_closed_regions(segment_artwork(image, repair_gaps=False))
