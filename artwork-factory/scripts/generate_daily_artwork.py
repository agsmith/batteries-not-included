"""Generate one daily coloring-book package and append it to the remote catalog."""

import base64
import json
import os
import urllib.request
from urllib.error import HTTPError
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Optional
from zoneinfo import ZoneInfo
import re

from color_rewind_factory.packaging import write_artwork_package


SCENES = [
    # 1960s
    ("sixties-diner", "Neon Diner Date", "1960s", "a chrome diner booth, milkshakes, a jukebox, and checkerboard floor"),
    ("sixties-drive-in", "Drive-In Movie Night", "1960s", "a classic car at a drive-in movie with a speaker, snacks, and a giant screen"),
    ("sixties-record-shop", "Record Store Browsing", "1960s", "a record shop with album bins, a listening booth, and a turntable"),
    ("sixties-beach-party", "Beach Party Picnic", "1960s", "a striped umbrella, transistor radio, beach ball, cooler, and picnic basket"),
    ("sixties-space-age", "Space Age Living Room", "1960s", "pod chairs, a globe lamp, a starburst clock, and futuristic furniture"),
    ("sixties-surfboard", "Surf Shack Morning", "1960s", "surfboards, flip-flops, a beach hut, seashells, and a warm ocean horizon"),
    ("sixties-dance-hall", "Go-Go Dance Hall", "1960s", "dancers, a small band, geometric lights, and a lively dance floor"),
    ("sixties-camping", "Station Wagon Camping", "1960s", "a station wagon, tent, lantern, thermos, camp chairs, and pine trees"),
    ("sixties-bowling", "Retro Bowling Alley", "1960s", "bowling balls, pins, rental shoes, score cards, and patterned lanes"),
    ("sixties-patio", "Patio Cocktail Hour", "1960s", "woven patio chairs, a drinks cart, potted plants, and a sun umbrella"),
    ("sixties-sewing", "Sewing Room Afternoon", "1960s", "a sewing machine, fabric swatches, buttons, thread spools, and a dress pattern"),
    ("sixties-school", "First Day at School", "1960s", "a school desk, lunchbox, books, pencil sharpener, and a wall map"),
    ("sixties-pool", "Community Pool Day", "1960s", "diving boards, swim caps, striped towels, a lifeguard chair, and pool toys"),
    ("sixties-bicycle", "Bicycle Ride", "1960s", "a vintage bicycle with a basket, bell, flowers, and a quiet neighborhood"),
    ("sixties-garage", "Garage Workshop", "1960s", "a workbench, hand tools, paint cans, a bicycle, and pegboard storage"),
    ("sixties-telephone", "Long-Distance Phone Call", "1960s", "a rotary phone, telephone table, notepad, pencil, and family snapshots"),
    ("sixties-grocery", "Neighborhood Grocery", "1960s", "a market aisle with baskets, canned goods, a shopping list, and a produce stand"),
    ("sixties-train", "Railroad Platform", "1960s", "a passenger train, station clock, luggage, benches, and travel posters"),
    ("sixties-sock-hop", "School Sock Hop", "1960s", "a gymnasium dance, records, paper decorations, sneakers, and punch bowls"),
    ("sixties-garden", "Backyard Garden", "1960s", "a garden shed, watering can, sunflowers, lawn chairs, and gardening tools"),

    # 1970s
    ("seventies-kitchen", "Harvest Gold Kitchen", "1970s", "a warm kitchen with analog appliances, tile counters, and countertop details"),
    ("seventies-disco", "Disco Dance Floor", "1970s", "a mirrored ball, platform shoes, dance lights, and geometric floor tiles"),
    ("seventies-living-room", "Sunken Living Room", "1970s", "a conversation pit, shag rug, houseplants, floor cushions, and a stereo"),
    ("seventies-vinyl", "Vinyl Listening Session", "1970s", "a turntable, vinyl records, headphones, album sleeves, and speakers"),
    ("seventies-camper", "Family Camper Trip", "1970s", "a camper van, folding chairs, picnic table, cooler, and mountain campground"),
    ("seventies-skate", "Skateboard Summer", "1970s", "a skateboard, knee pads, a neighborhood ramp, sneakers, and a boombox"),
    ("seventies-fondue", "Fondue Party", "1970s", "a fondue pot, dipping plates, cocktail glasses, candles, and patterned wallpaper"),
    ("seventies-den", "Wood-Paneled Den", "1970s", "wood paneling, a recliner, globe bar, table lamp, books, and a television"),
    ("seventies-arcade", "Pinball Parlor", "1970s", "pinball machines, tokens, neon signs, stools, and a change machine"),
    ("seventies-roller", "Roller Disco", "1970s", "roller skates, disco lights, a rink, striped socks, and a mirrored ball"),
    ("seventies-roadtrip", "Open-Road Road Trip", "1970s", "a station wagon, road atlas, luggage, roadside sign, and scenic highway"),
    ("seventies-recording", "Home Recording Studio", "1970s", "a reel-to-reel recorder, microphone, mixing knobs, cables, and headphones"),
    ("seventies-craft", "Craft Room Collage", "1970s", "macramé, craft scissors, yarn, beads, glue, fabric, and a worktable"),
    ("seventies-planetarium", "Planetarium Visit", "1970s", "theater seats, constellations, a projector, star charts, and a moon model"),
    ("seventies-bus", "City Bus Ride", "1970s", "a city bus interior, fare box, route map, seats, and passengers with shopping bags"),
    ("seventies-basketball", "Driveway Basketball", "1970s", "a hoop, basketball, sneakers, chalk lines, a garage, and a neighborhood driveway"),
    ("seventies-picnic", "Park Picnic", "1970s", "a picnic blanket, wicker basket, thermos, sandwiches, frisbee, and trees"),
    ("seventies-pet", "Family Pet Portrait", "1970s", "a shaggy dog or cat, a patterned cushion, toys, food bowl, and family room"),
    ("seventies-mall", "Shopping Mall Saturday", "1970s", "escalators, storefronts, shopping bags, a fountain, and a mall directory"),
    ("seventies-cabin", "Lakeside Cabin", "1970s", "a wooden cabin, canoe, fishing rod, dock, lantern, and calm lake"),

    # 1980s
    ("eighties-arcade", "Saturday at the Arcade", "1980s", "tokens, cabinets, a high-score screen, joysticks, and patterned carpet"),
    ("eighties-mixtape", "Making a Mixtape", "1980s", "a cassette deck, headphones, handwritten labels, tapes, and a bedroom stereo"),
    ("eighties-roller-rink", "Roller Rink Glow", "1980s", "roller skates, a disco ball, neon lights, a glowing rink, and arcade games"),
    ("eighties-tv-night", "Friday Night TV", "1980s", "a couch, remote control, tube television, snacks, and a cozy television night"),
    ("eighties-bedroom", "Teen Bedroom", "1980s", "posters, a boombox, beanbag chair, cassette tapes, sneakers, and a desk"),
    ("eighties-videostore", "Video Store Friday", "1980s", "VHS shelves, a membership card, popcorn, a checkout counter, and movie cases"),
    ("eighties-skatepark", "Skatepark Afternoon", "1980s", "ramps, skateboard, helmet, knee pads, graffiti-style shapes, and sneakers"),
    ("eighties-aerobics", "Aerobics Class", "1980s", "leg warmers, headbands, cassette player, exercise mats, and upbeat movement"),
    ("eighties-computer", "Home Computer Desk", "1980s", "a CRT computer, floppy disks, dot-matrix printer, keyboard, and desk lamp"),
    ("eighties-boombox", "Boombox on the Boardwalk", "1980s", "a large boombox, boardwalk rail, sunglasses, roller skates, and ocean waves"),
    ("eighties-diner", "All-Night Diner", "1980s", "a neon diner sign, booth, fries, milkshake, jukebox, and chrome details"),
    ("eighties-bowling", "Cosmic Bowling", "1980s", "glowing bowling lanes, pins, rented shoes, score monitor, and colorful lights"),
    ("eighties-cassette", "Cassette Collection", "1980s", "a cassette rack, labels, pencil, headphones, portable player, and music magazines"),
    ("eighties-soccer", "Soccer Practice", "1980s", "a soccer ball, goal net, water bottles, cones, shin guards, and a field"),
    ("eighties-lunchbox", "School Lunch Table", "1980s", "colorful lunchboxes, juice boxes, trading cards, sandwiches, and cafeteria tables"),
    ("eighties-sleepover", "Sleepover Night", "1980s", "sleeping bags, board games, snacks, flashlights, pillows, and a portable television"),
    ("eighties-carnival", "County Fair", "1980s", "a Ferris wheel, ticket booth, cotton candy, carnival games, and prize plushies"),
    ("eighties-garageband", "Garage Band Practice", "1980s", "guitars, drum kit, amplifier, microphone, cables, and music flyers"),
    ("eighties-ski", "Ski Lodge Weekend", "1980s", "skis, goggles, boots, lodge fireplace, hot cocoa, and snow-covered trees"),
    ("eighties-mall", "Mall Food Court", "1980s", "food court tables, shopping bags, neon signs, trays, and a mall arcade"),

    # 1990s
    ("nineties-bedroom", "1990s Bedroom", "1990s", "a CD player, posters, beanbag chair, game console, magazines, and a desk"),
    ("nineties-cd-store", "CD Store Browse", "1990s", "CD racks, headphones, a listening station, album cases, and a music counter"),
    ("nineties-videogame", "Console Game Night", "1990s", "a game console, controllers, cartridges, tube television, snacks, and beanbags"),
    ("nineties-skate", "Inline Skate Day", "1990s", "inline skates, wrist guards, a park path, water bottle, and helmet"),
    ("nineties-coffeehouse", "Coffeehouse Hangout", "1990s", "a café table, mugs, notebooks, a pastry case, chalkboard menu, and plants"),
    ("nineties-pager", "Pager and Payphone", "1990s", "a payphone, pager, coins, address book, backpack, and city sidewalk"),
    ("nineties-sleepover", "Movie Sleepover", "1990s", "VHS tapes, sleeping bags, popcorn, pillows, a television, and board games"),
    ("nineties-school", "School Binder Doodles", "1990s", "a school desk, colorful binder, gel pens, stickers, textbooks, and a backpack"),
    ("nineties-computer", "Dial-Up Computer Room", "1990s", "a desktop computer, floppy disks, modem, printer, desk lamp, and rolling chair"),
    ("nineties-basketball", "Street Basketball", "1990s", "a basketball hoop, chain net, ball, sneakers, fence, and city court"),
    ("nineties-bowling", "Saturday Bowling", "1990s", "a bowling ball, pins, score screen, rental shoes, snack bar, and lanes"),
    ("nineties-skatepark", "Skateboard Competition", "1990s", "a half-pipe, skateboard, helmets, spectators, sneakers, and park railings"),
    ("nineties-camping", "Campground Weekend", "1990s", "a tent, lantern, coolers, folding chairs, marshmallows, and a campfire"),
    ("nineties-beach", "Beach Day", "1990s", "a beach towel, portable radio, sunscreen, sunglasses, beach ball, and waves"),
    ("nineties-pizza", "Pizza Night", "1990s", "a pizza box, slices, soda cans, arcade tokens, napkins, and a kitchen table"),
    ("nineties-dance", "School Dance", "1990s", "paper decorations, a DJ table, speakers, punch bowl, sneakers, and a gym floor"),
    ("nineties-mall", "Mall Photo Booth", "1990s", "a photo booth, shopping bags, coin slot, mall benches, and snapshots"),
    ("nineties-pet", "Pet on the Couch", "1990s", "a family pet, couch, remote control, toys, blanket, and living-room details"),
    ("nineties-soccer", "Neighborhood Soccer", "1990s", "a soccer ball, goal, cleats, water bottles, backpacks, and a neighborhood field"),
    ("nineties-roadtrip", "Road Trip with a Map", "1990s", "a road map, minivan, snacks, sunglasses, cassette player, and roadside scenery"),
]

DAILY_ARTWORK_RE = re.compile(r"^daily-(\d{4}-\d{2}-\d{2})-(.+)$")
RECENT_THEME_WINDOW = 30


def _daily_history(catalog: dict) -> list[tuple[date, str]]:
    history: list[tuple[date, str]] = []
    for entry in catalog.get("artworks", []):
        artwork_id = Path(entry).parent.name
        match = DAILY_ARTWORK_RE.match(artwork_id)
        if not match:
            continue
        try:
            history.append((date.fromisoformat(match.group(1)), match.group(2)))
        except ValueError:
            continue
    return sorted(history)


def _publication_date(local_date: date, catalog: dict, *, scheduled: bool) -> date:
    """Choose the next missing date when a scheduled run arrives late."""
    history = _daily_history(catalog)
    if not history:
        return local_date
    latest_date = history[-1][0]
    if scheduled:
        return max(local_date, latest_date + timedelta(days=1))
    return local_date


def _select_scene(publication_date: date, catalog: dict) -> tuple[str, str, str, str]:
    """Select a deterministic scene while avoiding recent theme reuse."""
    recent_slugs = {slug for _, slug in _daily_history(catalog)[-RECENT_THEME_WINDOW:]}
    start = publication_date.toordinal() % len(SCENES)
    for offset in range(len(SCENES)):
        scene = SCENES[(start + offset) % len(SCENES)]
        if scene[0] not in recent_slugs:
            return scene
    return SCENES[start]


def _existing_slug_for_date(publication_date: date, catalog: dict) -> Optional[str]:
    for entry_date, slug in _daily_history(catalog):
        if entry_date == publication_date:
            return slug
    return None


def request_image(prompt: str, output: Path) -> None:
    api_key = os.environ["OPENAI_API_KEY"]
    payload = json.dumps({
        "model": os.environ.get("COLOR_REWIND_IMAGE_MODEL", "gpt-image-2.6-sunburst"),
        "prompt": prompt,
        "size": "1024x1024",
        "n": 1,
    }).encode()
    request = urllib.request.Request(
        "https://api.openai.com/v1/images/generations",
        data=payload,
        headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request) as response:
            result = json.load(response)
    except HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"OpenAI image generation failed ({error.code}): {detail}") from error
    output.write_bytes(base64.b64decode(result["data"][0]["b64_json"]))


def main() -> None:
    local_now = datetime.now(ZoneInfo("America/New_York"))
    root = Path(__file__).resolve().parents[2]
    content_root = root / "content"
    artwork_root = content_root / "Artwork"
    catalog_path = content_root / "catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    scheduled = os.environ.get("GITHUB_EVENT_NAME") == "schedule"
    publication_date = _publication_date(local_now.date(), catalog, scheduled=scheduled)
    existing_slug = _existing_slug_for_date(publication_date, catalog)
    if existing_slug and not scheduled:
        slug, title, decade, subject = next(scene for scene in SCENES if scene[0] == existing_slug)
    else:
        slug, title, decade, subject = _select_scene(publication_date, catalog)
    today = publication_date.isoformat()
    artwork_id = f"daily-{today}-{slug}"
    package_root = artwork_root / artwork_id
    entry = f"Artwork/{artwork_id}/manifest.json"
    catalog_changed = False

    if not (package_root / "manifest.json").exists():
        source = content_root / f"{artwork_id}-source.png"
        prompt = (
            "Create a clean black-and-white coloring-book line-art illustration. "
            f"Nostalgic {decade} scene: {subject}. "
            "Use thick crisp black outlines on a pure white background. Every cell and shape must have "
            "a fully closed black border with no breaks, open contours, dangling lines, or gaps; keep "
            "all important details away from the canvas edge. No shading, no gray fills, no text, no "
            "logos, no copyrighted characters, and no color."
        )
        request_image(prompt, source)
        write_artwork_package(
            source,
            package_root,
            artwork_id=artwork_id,
            title=title,
            decade=decade,
            description=f"A daily Color Rewind scene featuring {subject}.",
        )
        source.unlink()
        print(f"Generated {artwork_id}")
    else:
        print(f"Artwork already exists: {artwork_id}")

    if entry not in catalog["artworks"]:
        catalog["artworks"].append(entry)
        catalog["catalogVersion"] += 1
        catalog_changed = True
    if catalog.get("featuredArtworkId") != artwork_id:
        catalog["featuredArtworkId"] = artwork_id
        if not catalog_changed:
            catalog["catalogVersion"] += 1
        catalog_changed = True
    catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    if catalog_changed:
        print(f"Featured artwork: {artwork_id}")


if __name__ == "__main__":
    main()
