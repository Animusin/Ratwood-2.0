#!/usr/bin/env python3
"""Stage the Hamlet hall and cistern or SteamCastle in a fresh test world."""
import argparse
import json
from pathlib import Path

from tools.mapmerge2.dmm import Coordinate, DMM


FRAMES = [[99, 122, 6], [99, 122, 7], [99, 129, 6], [99, 135, 6],
          [99, 116, 6], [93, 122, 6], [105, 122, 6]]


def prepare(world: Path, camera: bool, original: bool, steam: bool = False) -> None:
    root = Path(__file__).resolve().parents[2]
    world = world.resolve(strict=True)
    layout = Path("_maps/map_files/otherz/hamlet_dungeon.dmm")
    destination = (world / layout).resolve(strict=True)
    original_map = root / layout
    if (not destination.is_relative_to(world) or destination.samefile(original_map)
            or destination.read_bytes() != original_map.read_bytes()):
        raise ValueError("Expected a fresh, separate copy of the Hamlet dungeon")
    if original and (not camera or steam):
        raise ValueError("Use --original only for the before camera pass")
    control = world / "tmp/production"
    control.mkdir(exist_ok=True, parents=True)
    photos = control / "photos.json"
    marker = control / ("steam-check" if steam else "vigil-fixture")
    if any((control / name).exists() for name in ("photos.json", "steam-check", "vigil-fixture")):
        raise ValueError("Test copy already configured")
    dungeon = DMM.from_file(destination)
    hall = "skeletonroom" if original else "hamlet_vigil"
    rooms = [("SteamCastle", 17, 18)] if steam else [(hall, 92, 115), ("hamlet_cistern", 94, 130)]
    for room, x, y in rooms:
        template = DMM.from_file(world / f"_maps/dungeon_generator/room/{room}.dmm")
        for (i, j, z), key in template.grid.items():
            pos = Coordinate(i + x - 1, j + y - 1, z)
            if dungeon.get_tile(pos)[0] != "/turf/closed/dungeon_void":
                raise ValueError(f"{room} overlaps the map at {pos}")
            dungeon.set_tile(pos, template.dictionary[key])
    destination.write_bytes(dungeon.to_bytes())
    if camera:
        frames = FRAMES
        if steam:
            frames = [[x, y, z] for x, y in ((42, 20), (64, 36), (19, 37)) for z in (7, 6)]
            frames.extend([[36, 28, 6], [25, 80, 6], [59, 80, 6]])
        photos.write_text(json.dumps(frames), encoding="utf-8")
    else:
        marker.touch(exist_ok=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("world", type=Path, help="Root of a disposable test copy")
    parser.add_argument("--camera", action="store_true", help="Write photos.json for Dream Seeker")
    parser.add_argument("--original", action="store_true", help="Photograph the shared hall before changes")
    parser.add_argument("--steam", action="store_true", help="Stage the three SteamCastle ladders")
    options = parser.parse_args()
    prepare(options.world, options.camera, options.original, options.steam)
