"""Confirm each native Dream Seeker frame before the offline camera moves."""
import argparse
from io import BytesIO
import json
from pathlib import Path
import time

from PIL import Image


def inspect_png(data, size, *, check_center=False):
    with Image.open(BytesIO(data), formats=["PNG"]) as image:
        if image.size != size:
            raise ValueError(f"Expected {size}, got {image.size}")
        rgb = image.convert("RGB")
        if check_center:
            # Both camera views have an odd number of 32 px tiles per axis.
            if any(d % 64 != 32 for d in size):
                raise ValueError(f"No central 32 px tile in {size}")
            x, y = (d // 2 for d in size)
            rgb = rgb.crop((x - 16, y - 16, x + 16, y + 16))
        return "ok" if rgb.getbbox() else "black"


def publish(path, data):
    temporary = path.with_suffix(".part")
    temporary.write_bytes(data)
    temporary.rename(path)


def watch(world, screenshots, pattern, timeout, *, check_center=False):
    root = world / "tmp/production"
    control = root / "photo-check"
    dest = root / "capture"
    if not (root / "photos.json").is_file() or not screenshots.is_dir():
        raise ValueError("Check the world photos.json and the Dream Seeker screenshots directory")
    dest.mkdir(exist_ok=True)
    if any(dest.glob("frame-*.png")) or (dest / "frames.jsonl").exists():
        raise ValueError("Use a fresh capture directory")
    control.mkdir()
    seen = set(screenshots.glob(pattern))
    (control / "ready").touch()
    print("Ready for DreamDaemon", flush=True)
    accepted = 0
    request = 1
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        time.sleep(0.15)
        done = control / "done"
        if done.is_file() and done.stat().st_size:
            if not accepted or int(done.read_text()) != accepted:
                raise ValueError("Incomplete series")
            print(f"Verified {accepted} frames in {request - 1} attempts", flush=True)
            return
        marker = control / f"request-{request}"
        if not marker.is_file():
            continue
        fresh = set(screenshots.glob(pattern)) - seen
        if not fresh:
            continue
        if len(fresh) != 1:
            raise ValueError(f"Ambiguous screenshot order for request {request}")
        source = fresh.pop()
        try:
            index, attempt, xyz, width, height = json.loads(marker.read_text())
            data = source.read_bytes()
            result = inspect_png(data, (width, height), check_center=check_center)
        except (OSError, json.JSONDecodeError):
            # Dream Seeker or DreamDaemon may still be writing.
            continue
        if index != accepted + 1:
            raise ValueError(f"Unexpected frame index {index}")
        seen.add(source)
        if result == "ok":
            publish(dest / f"frame-{index:03}.png", data)
            accepted += 1
        with (dest / "frames.jsonl").open("a", encoding="utf-8") as log:
            log.write(json.dumps([index, attempt, xyz, result, source.name]) + "\n")
        publish(control / f"reply-{request}", result.encode("ascii"))
        if result == "black" and attempt >= 5:
            raise ValueError(f"Repeated black frames at {xyz}")
        request += 1
        deadline = time.monotonic() + 60
    raise TimeoutError(f"Missing request or screenshot {request}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("world", type=Path)
    parser.add_argument("screenshots", type=Path)
    parser.add_argument("--pattern", default="RATWOOD KEEP *.png")
    parser.add_argument("--timeout", type=int, default=600, help="Seconds to wait for the first frame")
    parser.add_argument("--check-center", action="store_true",
                        help="Retake when the central 32 px tile is black, even with visible surroundings")
    args = parser.parse_args()
    watch(args.world, args.screenshots, args.pattern, args.timeout, check_center=args.check_center)
