"""Verify non-void survey cells against same-round Dream Seeker PNGs."""
import argparse
import csv
import json
from pathlib import Path

from PIL import Image


def index_frames(root, station_start):
    """World coordinates -> most central nonblack view, or None for black only."""
    cells = {}
    count = 0
    with (root / "frames.jsonl").open(encoding="utf-8") as f:
        for line in f:
            index, _, (cx, cy, z), result, _ = json.loads(line)
            if result == "black":
                continue
            if result != "ok" or index != count + 1:
                raise ValueError(f"Unexpected camera record {line}")
            count += 1
            path = root / f"frame-{index:03}.png"
            with Image.open(path, formats=["PNG"]) as source:
                if source.size not in ((672, 544), (1312, 1120)):
                    raise ValueError(f"Unexpected camera size {source.size} in {path}")
                image = source.convert("RGB")
            rx, ry = image.width // 64, image.height // 64
            for dy in range(-ry, ry + 1):
                for dx in range(-rx, rx + 1):
                    pos = cx + dx, cy + dy, station_start + z - 1
                    margin = min(rx - abs(dx), ry - abs(dy))
                    previous = cells.setdefault(pos, None)
                    if previous is not None and previous[0] >= margin:
                        continue
                    left, top = 32 * (rx + dx), 32 * (ry - dy)
                    if image.crop((left, top, left + 32, top + 32)).getbbox():
                        cells[pos] = margin, index, left, top
    if not count:
        raise ValueError("No accepted camera frames")
    return cells


def check_region(root, name, bounds, cells, report):
    ox, oy, world_z, width, height, levels = bounds
    seen = set()
    void = missing = black = 0
    with (root / f"{name}.jsonl").open(encoding="utf-8") as f:
        for line in f:
            x, y, z, _, atoms = json.loads(line)
            key = x, y, z
            if key in seen or not (1 <= x <= width and 1 <= y <= height and 1 <= z <= levels):
                raise ValueError(f"Unexpected {name} coordinates {key}")
            seen.add(key)
            turf = atoms[0]["type"]
            if turf == "/turf/closed/void":
                void += 1
                continue
            world = ox + x, oy + y, world_z + z - 1
            view = cells.get(world)
            if view is not None:
                report.writerow([name, x, y, z, turf, "ok", *view])
            else:
                status = "black" if world in cells else "missing"
                black += status == "black"
                missing += status == "missing"
                report.writerow([name, x, y, z, turf, status, "", "", "", ""])
    if len(seen) != width * height * levels:
        raise ValueError(f"Incomplete survey for {name}, got {len(seen)} cells")
    print(f"{name} nonvoid={len(seen) - void} void={void} missing={missing} black={black}")
    return missing + black


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--station-start", type=int, required=True)
    parser.add_argument("--packed", type=Path, help="Same packed.json as in hamlet_survey.dm")
    parser.add_argument("--maps", nargs="+", required=True, help="Survey file stems")
    args = parser.parse_args()
    base = args.station_start
    bounds = {"city": (0, 0, base, 128, 192, 5), "dungeon": (0, 0, base + 5, 200, 200, 2),
              "forest": (0, 0, base + 7, 128, 128, 3), "dream": (0, 0, base + 10, 29, 27, 1)}
    if args.packed:
        bounds.update(json.loads(args.packed.read_text(encoding="utf-8-sig")))
    cells = index_frames(args.capture, base)
    with args.out.open("w", encoding="utf-8", newline="") as out:
        report = csv.writer(out)
        report.writerow("map x y z turf status margin_tiles frame left_px top_px".split())
        failures = sum(check_region(args.capture, name, bounds[name], cells, report) for name in args.maps)
    if failures:
        raise SystemExit(f"{failures} non-void cells need inspection")


if __name__ == "__main__":
    main()
