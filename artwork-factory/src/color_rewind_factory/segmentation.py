"""Small, deterministic baseline segmenter for monochrome line artwork.

This intentionally uses Pillow and Python data structures so the proof of concept
has no native OpenCV dependency. It is not the final AI-art repair pipeline.
"""

from collections import deque
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Union

from PIL import Image, ImageFilter


@dataclass(frozen=True)
class Region:
    id: int
    area: int
    x: int
    y: int
    width: int
    height: int
    colorable: bool


@dataclass(frozen=True)
class SegmentationResult:
    width: int
    height: int
    region_map: tuple[tuple[int, ...], ...]
    regions: tuple[Region, ...]

    @property
    def region_count(self) -> int:
        return len(self.regions)


def reinforce_region_boundaries(image: Image.Image, result: SegmentationResult) -> Image.Image:
    """Draw a visible black boundary around every segmented region.

    The generated source remains the basis for the artwork, but the final
    region map is authoritative for coloring. Redrawing transitions between
    region IDs keeps the visible line art and the tappable cells in lockstep,
    even when an AI-generated contour is faint or partially missing.
    """

    grayscale = image.convert("L")
    pixels = grayscale.load()
    boundary = bytearray(result.width * result.height)
    for y, row in enumerate(result.region_map):
        for x, region_id in enumerate(row):
            if region_id == 0:
                continue
            for neighbor_x, neighbor_y in _neighbors(x, y, result.width, result.height):
                if result.region_map[neighbor_y][neighbor_x] != region_id:
                    boundary[y * result.width + x] = 1
                    break
            else:
                if x in (0, result.width - 1) or y in (0, result.height - 1):
                    boundary[y * result.width + x] = 1
    for index, is_boundary in enumerate(boundary):
        if is_boundary:
            pixels[index % result.width, index // result.width] = 0
    return grayscale


def _neighbors(x: int, y: int, width: int, height: int) -> Iterable[tuple[int, int]]:
    if x > 0:
        yield x - 1, y
    if x + 1 < width:
        yield x + 1, y
    if y > 0:
        yield x, y - 1
    if y + 1 < height:
        yield x, y + 1


def repair_line_art(image: Image.Image, *, gap_radius: int = 2) -> Image.Image:
    """Close small breaks and add a complete perimeter to dark outlines.

    Generated line art commonly contains small holes in otherwise closed
    contours. A grayscale morphological closing expands dark pixels and then
    contracts them, sealing gaps up to ``gap_radius`` pixels wide. A solid
    one-pixel perimeter is then added so artwork touching the canvas edge
    cannot leave a cell open to the outside.
    """

    if gap_radius < 0:
        raise ValueError("gap_radius must not be negative")
    grayscale = image.convert("L")
    if min(grayscale.getdata(), default=255) >= 200:
        return grayscale
    if gap_radius == 0:
        repaired = grayscale
    else:
        kernel_size = gap_radius * 2 + 1
        repaired = grayscale.filter(ImageFilter.MinFilter(kernel_size)).filter(ImageFilter.MaxFilter(kernel_size))
    pixels = repaired.load()
    width, height = repaired.size
    for x in range(width):
        pixels[x, 0] = 0
        pixels[x, height - 1] = 0
    for y in range(height):
        pixels[0, y] = 0
        pixels[width - 1, y] = 0
    return repaired


def segment_artwork(
    image: Image.Image,
    minimum_region_area: int = 4,
    *,
    repair_gaps: bool = True,
    gap_radius: int = 2,
) -> SegmentationResult:
    """Return connected white regions separated by dark line boundaries.

    Region zero is reserved for boundary pixels. The outer background is marked
    non-colorable; enclosed regions are colorable. Inputs are normalized to
    grayscale and never modified.
    """

    if minimum_region_area < 1:
        raise ValueError("minimum_region_area must be positive")
    if image.width < 1 or image.height < 1:
        raise ValueError("image must not be empty")

    grayscale = repair_line_art(image, gap_radius=gap_radius) if repair_gaps else image.convert("L")
    width, height = grayscale.size
    pixels = grayscale.load()
    visited = [[False] * width for _ in range(height)]
    region_map = [[0] * width for _ in range(height)]
    regions: list[Region] = []
    next_id = 1

    for y in range(height):
        for x in range(width):
            if visited[y][x] or pixels[x, y] < 200:
                visited[y][x] = True if pixels[x, y] < 200 else visited[y][x]
                continue

            queue = deque([(x, y)])
            visited[y][x] = True
            points: list[tuple[int, int]] = []
            min_x = max_x = x
            min_y = max_y = y
            touches_edge = False
            touches_inner_border = False

            while queue:
                current_x, current_y = queue.popleft()
                points.append((current_x, current_y))
                min_x, max_x = min(min_x, current_x), max(max_x, current_x)
                min_y, max_y = min(min_y, current_y), max(max_y, current_y)
                touches_edge |= current_x in (0, width - 1) or current_y in (0, height - 1)
                touches_inner_border |= current_x in (1, width - 2) or current_y in (1, height - 2)
                for neighbor_x, neighbor_y in _neighbors(current_x, current_y, width, height):
                    if not visited[neighbor_y][neighbor_x] and pixels[neighbor_x, neighbor_y] >= 200:
                        visited[neighbor_y][neighbor_x] = True
                        queue.append((neighbor_x, neighbor_y))

            if len(points) < minimum_region_area:
                continue
            colorable = not touches_edge and not touches_inner_border
            for point_x, point_y in points:
                region_map[point_y][point_x] = next_id
            regions.append(Region(next_id, len(points), min_x, min_y, max_x - min_x + 1, max_y - min_y + 1, colorable))
            next_id += 1

    return SegmentationResult(width, height, tuple(tuple(row) for row in region_map), tuple(regions))


def segment_file(path: Union[str, Path], minimum_region_area: int = 4) -> SegmentationResult:
    with Image.open(path) as image:
        return segment_artwork(image, minimum_region_area)


def encode_region_map(result: SegmentationResult) -> Image.Image:
    """Encode IDs in RGB channels with opaque alpha for cross-platform PNG decoding."""
    pixels = bytearray(result.width * result.height * 4)
    for y, row in enumerate(result.region_map):
        for x, region_id in enumerate(row):
            index = (y * result.width + x) * 4
            if region_id > 0xFFFFFF:
                raise ValueError("region IDs must fit in 24 bits for the PNG wire format")
            pixels[index:index + 4] = bytes((region_id >> 16, region_id >> 8, region_id & 0xFF, 0xFF))
    return Image.frombytes("RGBA", (result.width, result.height), bytes(pixels))
