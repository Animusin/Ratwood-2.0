"""Audit original 41x35 Dream Seeker panoramas against a same-run Hamlet survey."""
import argparse
import json
import re
from pathlib import Path

from PIL import Image

# Width, height, levels and offset from local z to PHOTO z.
BOUNDS = {"city": (128, 192, 5, 0), "forest": (128, 128, 3, 7), "dungeon": (200, 200, 2, 5)}


def camera_log(path):
    lines = path.read_text(encoding="utf-8-sig", errors="replace").splitlines()
    markers = [line for line in lines if line.startswith(("CAMERA ", "PHOTO "))]
    if (not markers or markers[0] != "CAMERA game_light=0 alpha=0 see_in_dark=100"
            or markers[-1] != "PHOTO done"):
        raise ValueError("Expected one completed full-visibility run")
    coords = []
    for line in markers[1:-1]:
        match = re.fullmatch(r"PHOTO (\d+),(\d+),(\d+)", line)
        if not match:
            raise ValueError(f"Unexpected camera log line {line!r}")
        coords.append(tuple(map(int, match.groups())))
    if not coords or len(coords) != len(set(coords)):
        raise ValueError("Empty or repeated camera positions")
    return coords


def tile_visibility(image, center, bounds):
    """Report exact black squares. Ignore pixels outside the DMM."""
    width, height, levels, offset = bounds
    x, y, world_z = center
    z = world_z - offset
    if not (1 <= z <= levels and 1 <= x <= width and 1 <= y <= height):
        raise ValueError(f"Invalid frame center {center}")
    if image.size != (1312, 1120):
        raise ValueError(f"Wrong screenshot size {image.size} at {center}")
    # Indexed PNGs need palette lookup. Alpha must not count as RGB.
    rgb = image.convert("RGB")
    for j in range(35):
        for i in range(41):
            tx, ty = x + i - 20, y + 17 - j
            if 1 <= tx <= width and 1 <= ty <= height:
                box = (32 * i, 32 * j, 32 * (i + 1), 32 * (j + 1))
                yield (tx, ty, z), bool(rgb.crop(box).getbbox())


def audit(survey, photos, log):
    positions = camera_log(log)
    images = sorted(photos.glob("*.png"))
    if len(positions) != len(images):
        raise ValueError(f"{len(positions)} positions, {len(images)} screenshots")
    maps = ["dungeon"] if positions[0][2] in (6, 7) else ["city", "forest"]
    coverage = {name: {} for name in maps}
    for path, center in zip(images, positions):
        name = "city" if center[2] <= 5 else "dungeon" if center[2] <= 7 else "forest"
        if name not in coverage:
            raise ValueError("Supply the dungeon and city/forest tours separately")
        cells = coverage[name]
        with Image.open(path) as image:
            for pos, visible in tile_visibility(image, center, BOUNDS[name]):
                cells[pos] = cells.get(pos, False) or visible

    for name, cells in coverage.items():
        w, h, levels, _ = BOUNDS[name]
        if len(cells) != w * h * levels:
            raise ValueError(f"Incomplete {name} coverage, got {len(cells)} of {w * h * levels}")
        black = []
        void = 0
        with (survey / f"{name}.jsonl").open(encoding="utf-8-sig") as dump:
            for line in dump:
                x, y, z, _, atoms = json.loads(line)
                pos = x, y, z
                if pos not in cells:
                    raise ValueError(f"Repeated or invalid {name} position {pos}")
                if not cells.pop(pos):
                    if atoms[0]["type"] == "/turf/closed/void":
                        void += 1
                    else:
                        black.append(pos)
        if cells:
            raise ValueError(f"Missing {len(cells)} survey cells in {name}")
        print(f"{name} checked={w*h*levels} black_void={void} black_other={len(black)}")
        if black:
            raise ValueError(f"Entirely black {name} tiles, first 20: {black[:20]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("survey", type=Path, help="Directory containing survey JSONL files")
    parser.add_argument("photos", type=Path, help="Only the PNGs from this run, in filename order")
    parser.add_argument("log", type=Path, help="DreamDaemon stderr with CAMERA and PHOTO lines")
    args = parser.parse_args()
    try:
        audit(args.survey, args.photos, args.log)
    except (OSError, ValueError) as error:
        parser.exit(1, f"FAIL {error}\n")
