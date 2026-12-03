"""Generate the checked-in Phase 1 sample artwork package."""

from pathlib import Path

from PIL import Image, ImageDraw

from color_rewind_factory.packaging import write_artwork_package


root = Path(__file__).resolve().parents[2]
source = root / "work-demo-line-art.png"
output = root / "apps" / "ios" / "ColorRewind" / "Resources" / "Artwork" / "arcade-1985-001"
image = Image.new("L", (256, 256), 255)
draw = ImageDraw.Draw(image)
draw.rectangle((8, 8, 247, 247), outline=0, width=5)
draw.line((128, 8, 128, 247), fill=0, width=5)
draw.ellipse((34, 58, 102, 196), outline=0, width=5)
draw.ellipse((154, 58, 222, 196), outline=0, width=5)
image.save(source)
write_artwork_package(source, output, artwork_id="arcade-1985-001", title="Saturday at the Arcade", decade="1980s")
source.unlink()
