from pathlib import Path

from PIL import Image, ImageDraw

from color_rewind_factory.packaging import write_artwork_package


def test_write_artwork_package_creates_contract_assets(tmp_path: Path):
    source = Image.new("L", (32, 32), 255)
    ImageDraw.Draw(source).rectangle((2, 2, 29, 29), outline=0, width=2)
    source_path = tmp_path / "source.png"
    source.save(source_path)
    output = write_artwork_package(source_path, tmp_path / "arcade-1985-001", artwork_id="arcade-1985-001", title="Saturday at the Arcade", decade="1980s")
    assert {path.name for path in output.iterdir()} == {"line-art.png", "region-map.png", "regions.json", "manifest.json"}
    with Image.open(output / "line-art.png") as line_art:
        assert all(line_art.getpixel((x, 0)) == 0 for x in range(line_art.width))
        assert all(line_art.getpixel((x, line_art.height - 1)) == 0 for x in range(line_art.width))
