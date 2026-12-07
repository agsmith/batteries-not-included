from PIL import Image, ImageDraw

from color_rewind_factory.segmentation import encode_region_map, reinforce_region_boundaries, repair_line_art, segment_artwork


def test_enclosed_rectangle_creates_colorable_interior():
    image = Image.new("L", (30, 30), 255)
    ImageDraw.Draw(image).rectangle((5, 5, 24, 24), outline=0, width=1)
    result = segment_artwork(image)
    assert result.region_count == 2
    interiors = [region for region in result.regions if region.colorable]
    assert len(interiors) == 1
    assert result.region_map[15][15] == interiors[0].id


def test_one_pixel_gap_is_repaired_before_segmentation():
    image = Image.new("L", (30, 30), 255)
    draw = ImageDraw.Draw(image)
    draw.rectangle((5, 5, 24, 24), outline=0, width=1)
    draw.point((15, 5), fill=255)

    result = segment_artwork(image)

    interiors = [region for region in result.regions if region.colorable]
    assert len(interiors) == 1
    assert result.region_map[15][15] == interiors[0].id


def test_repair_adds_a_complete_outer_border():
    image = Image.new("L", (8, 6), 255)
    image.putpixel((3, 3), 0)
    repaired = repair_line_art(image)

    assert all(repaired.getpixel((x, 0)) == 0 for x in range(8))
    assert all(repaired.getpixel((x, 5)) == 0 for x in range(8))
    assert all(repaired.getpixel((0, y)) == 0 for y in range(6))
    assert all(repaired.getpixel((7, y)) == 0 for y in range(6))


def test_two_pixel_contour_gap_is_repaired():
    image = Image.new("L", (30, 30), 255)
    draw = ImageDraw.Draw(image)
    draw.rectangle((5, 5, 24, 24), outline=0, width=1)
    draw.line((14, 5, 15, 5), fill=255, width=1)

    result = segment_artwork(image)

    assert len([region for region in result.regions if region.colorable]) == 1


def test_region_boundaries_are_drawn_into_line_art():
    image = Image.new("L", (20, 20), 255)
    ImageDraw.Draw(image).rectangle((4, 4, 15, 15), outline=0, width=1)
    result = segment_artwork(image)
    reinforced = reinforce_region_boundaries(image, result)

    assert reinforced.getpixel((4, 10)) == 0
    assert reinforced.getpixel((15, 10)) == 0


def test_repeated_segmentation_is_deterministic():
    image = Image.new("L", (10, 10), 255)
    ImageDraw.Draw(image).line((5, 0, 5, 9), fill=0)
    assert segment_artwork(image) == segment_artwork(image)


def test_tiny_regions_are_rejected():
    image = Image.new("L", (4, 4), 255)
    result = segment_artwork(image, minimum_region_area=20)
    assert result.regions == ()


def test_region_map_encodes_ids_as_lossless_rgba():
    image = Image.new("L", (3, 3), 255)
    result = segment_artwork(image)
    encoded = encode_region_map(result)
    assert encoded.mode == "RGBA"
    assert encoded.getpixel((1, 1)) == (0, 0, 1, 255)
