#!/usr/bin/env python3
"""Check furniture and loose items in a post-init hamlet_survey.dm capture.

Run from the repository root. Add --sheets DIR after render_survey.py to
see the flagged cells in context. Percentages describe the first DMI frame.
Random item offsets, lighting and actor movement can change the client view.
Only a fixture with no source pixels is a hard visibility failure.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import csv
from functools import lru_cache
from itertools import groupby
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from render_survey import frame, parts

ITEM = "/obj/item/"
STRUCT = "/obj/structure/"
FIXTURES = {
    STRUCT + "table": "table",
    STRUCT + "chair": "chair",
    ITEM + "chair": "chair",
    STRUCT + "bed": "bed",
    STRUCT + "rack": "rack",
    STRUCT + "stone_rack": "rack",
    STRUCT + "shelf": "rack",
    STRUCT + "roguethrone": "chair",
    "/obj/machinery/artificer_table": "table",
    STRUCT + "closet/crate": "container",
    STRUCT + "bookcase": "bookcase",
    STRUCT + "mannequin": "mannequin",
}
SIZE = 32


@lru_cache(maxsize=4096)
def fixture(path):
    for prefix, kind in FIXTURES.items():
        if path == prefix or path.startswith(prefix + "/"):
            return kind
    return None


@lru_cache(maxsize=16384)
def fragments(key, dx, dy):
    """Split a sprite at tile boundaries, including negative offsets and 64px icons.

    One bit per pixel. The first mask contains all nontransparent pixels,
    the second only those opaque enough to hide another object.
    """
    image = frame(*key)
    if image is None:
        return ()
    alpha = image.getchannel("A")
    result = []
    for i in range((dx + image.width + SIZE - 1) // SIZE):
        for j in range((dy + image.height + SIZE - 1) // SIZE):
            left = SIZE * i - dx
            top = image.height + dy - SIZE * (j + 1)
            part = alpha.crop((left, top, left + SIZE, top + SIZE))
            if part.getbbox():
                ink = part.point(lambda a: 255 if a else 0, "1")
                opaque = part.point(lambda a: 255 if a >= 225 else 0, "1")
                result.append((i, j, int.from_bytes(ink.tobytes(), "little"),
                               int.from_bytes(opaque.tobytes(), "little")))
    return tuple(result)


def layers(atoms, targets):
    """Use render_survey's ordering. A shifted sprite can cover a different cell."""
    # Entire runs of floor and wall overlays are below all measured sprites.
    # Derive the cutoff from this capture, including each fixture's underlays.
    lowest = min((pos[0] for owner in targets if "view" in atoms[owner]
                  for pos, _, _, _ in parts(atoms[owner]["view"], 0, 0)), default=0)
    cells = defaultdict(list)
    serial = 0
    for owner, atom in atoms.items():
        x, y, _ = owner
        view = atom.get("view")
        if not view:
            continue
        views = [view]
        if "openspace" in atom["type"]:
            views = [child for _, child in view[9] or [] if child[1] and not child[1].startswith("staticedge")]
        for piece in views:
            for (plane, level, sub), dx, dy, key in parts(piece, 0, 0):
                if plane < lowest:
                    continue
                serial += 1
                order = (plane, level, -SIZE * y - dy, sub, serial)
                for i, j, ink, opaque in fragments(key, dx % SIZE, dy % SIZE):
                    cell = x + dx // SIZE + i, y + dy // SIZE + j
                    cells[cell].append((order, owner, ink, opaque))
    return cells


def measure(atoms, targets):
    """Count each source pixel once, even with overlapping smoothing overlays."""
    total, visible, supported, unique = Counter(), Counter(), Counter(), Counter()
    cover = defaultdict(Counter)
    for sprites in layers(atoms, targets).values():
        if not any(owner in targets for _, owner, _, _ in sprites):
            continue
        silhouettes = defaultdict(int)
        front = {}
        for _, owner, ink, opaque in sorted(sprites, reverse=True):
            new = ink & ~silhouettes[owner]
            silhouettes[owner] |= ink
            if owner in targets and new:
                total[owner] += new.bit_count()
                for other, mask in front.items():
                    if other != owner and new & mask:
                        cover[owner][other] += (new & mask).bit_count()
                        new &= ~mask
                visible[owner] += new.bit_count()
            if opaque:
                front[owner] = front.get(owner, 0) | opaque
        for owner, ink in silhouettes.items():
            if targets.get(owner) != "item":
                continue
            support = neighbors = 0
            for other, mask in silhouettes.items():
                if other == owner:
                    continue
                path = atoms[other]["type"]
                if fixture(path):
                    if other[:2] == owner[:2]:
                        support |= mask
                elif path.startswith(ITEM):
                    neighbors |= mask
            supported[owner] += (ink & support).bit_count()
            unique[owner] += (ink & ~neighbors).bit_count()
    return total, visible, supported, unique, cover


def survey_level(rows):
    atoms, targets, areas = {}, {}, {}
    stored, loose = defaultdict(Counter), Counter()
    for x, y, z, area, entries in rows:
        point = x, y
        if point in areas or x < 1 or y < 1:
            raise ValueError(f"Bad or repeated coordinate {(x, y, z)}")
        areas[point] = area
        on_surface = any(fixture(a["type"]) for a in entries if "container" not in a)
        for index, atom in enumerate(entries):
            path = atom["type"]
            if "container" in atom:
                # The survey omits 'view' for stored contents. Never classify
                # a stack inside a closed crate as a pile on top of it.
                stored[point, atom["container"]][path] += 1
                continue
            owner = x, y, index
            atoms[owner] = atom
            kind = fixture(path)
            if kind:
                targets[owner] = kind
            elif on_surface and path.startswith(ITEM):
                targets[owner] = "item"
                loose[point] += 1

    width = max(x for x, y in areas)
    height = max(y for x, y in areas)
    if len(areas) != width * height:
        raise ValueError(f"Incomplete grid on level {z}")
    total, visible, supported, unique, cover = measure(atoms, targets)
    results = []
    for owner, kind in targets.items():
        x, y, index = owner
        point = x, y
        atom = atoms[owner]
        path = atom["type"]
        view = atom.get("view")
        contents = stored.pop((point, path), Counter())
        size = total[owner]
        item = kind == "item"
        flags = []
        blockers = cover[owner]
        shutter = any("/shutter" in atoms[o]["type"] for o in blockers)
        if not size:
            flags.append("missing-item" if item else "missing-fixture")
        elif visible[owner] * 4 < size:
            if shutter:
                flags.append("shutter")
            else:
                flags.append("hidden" if not visible[owner] else "mostly-covered")
        if item and size:
            if supported[owner] * 5 < size:
                flags.append("off-support")
            if unique[owner] * 5 < size:
                flags.append("overlap")
        if not item and loose[point] >= 4:
            flags.append("pile")
        if kind == "container" and not atom.get("opened") and loose[point]:
            flags.append("loose-on-closed")

        results.append(dict(
            x=x, y=y, z=z, area=areas[point], index=index, kind=kind, path=path,
            density=atom.get("density", ""), dir=atom.get("dir", ""),
            icon=view[0] if view else "", state=view[1] if view else "",
            px=view[3] if view else "", py=view[4] if view else "",
            plane=view[5] if view else "", layer=view[6] if view else "",
            pixels=size, visible=visible[owner], pct=percent(visible[owner], size),
            pct_support=percent(supported[owner], size) if item else "",
            pct_unique=percent(unique[owner], size) if item else "",
            loose=loose[point], stored=sum(contents.values()),
            opened=atom.get("opened", ""), locked=atom.get("locked", ""),
            contents=" | ".join(f"{n} {name}" for name, n in sorted(contents.items())),
            shutter=int(shutter), flags=" ".join(flags),
            cover=" | ".join(f"{atoms[o]['type']}@{o[0]},{o[1]} ({n})" for o, n in blockers.most_common(5)),
        ))
    return results, (width, height)


def percent(count, total):
    return round(100 * count / total, 1) if total else ""


def sheets(source, dest, z, dims, rows):
    """Show one 5x5 crop per flagged cell, with coordinates in BYOND's frame."""
    marked = defaultdict(set)
    for row in rows:
        if row["flags"]:
            marked[row["x"], row["y"]].update(row["flags"].split())
    if not marked:
        return
    dest.mkdir(parents=True, exist_ok=True)
    try:
        title = ImageFont.truetype("DejaVuSans-Bold.ttf", 17)
        body = ImageFont.truetype("DejaVuSans.ttf", 14)
    except OSError:
        try:
            title = ImageFont.load_default(size=17)
            body = ImageFont.load_default(size=14)
        except TypeError:  # Pillow < 10.1
            title = body = ImageFont.load_default()
    locations = sorted(marked, key=lambda p: (-p[1], p[0]))
    cols, per_page = 4, 12
    w, h = 344, 394
    with Image.open(source) as render:
        if render.size != (dims[0] * SIZE, dims[1] * SIZE):
            raise ValueError(f"{source} dimensions do not match survey level {z}")
        for page, first in enumerate(range(0, len(locations), per_page), 1):
            points = locations[first:first + per_page]
            out = Image.new("RGB", (min(cols, len(points)) * w, ((len(points) + cols - 1) // cols) * h),
                            "#13191f")
            draw = ImageDraw.Draw(out)
            for i, (x, y) in enumerate(points):
                left = (x - 3) * SIZE
                top = render.height - (y + 2) * SIZE
                crop = render.crop((left, top, left + 5 * SIZE, top + 5 * SIZE))
                cx, cy = i % cols * w + 12, i // cols * h + 12
                out.paste(crop.resize((320, 320), Image.Resampling.NEAREST), (cx, cy))
                flags = marked[x, y]
                color = "#fd8472" if "missing-fixture" in flags else "#f5c85a"
                for dx in (-1, 1):
                    for dy in (-1, 1):
                        tx, ty = cx + 160 + dx * 34, cy + 160 + dy * 34
                        draw.line([(tx - dx * 11, ty), (tx, ty), (tx, ty - dy * 11)], fill=color, width=2)
                draw.text((cx, cy + 324), f"Z{z}    x {x}    y {y}", font=title, fill="#ffffff")
                lines = [""]
                for flag in sorted(flags):
                    label = f"{lines[-1]} + {flag}" if lines[-1] else flag
                    if draw.textlength(label, font=body) > 320:
                        lines.append(flag)
                    else:
                        lines[-1] = label
                draw.multiline_text((cx, cy + 347), "\n".join(lines), font=body, fill=color)
            out.save(dest / f"z{z}-{page:02}.png")


def audit(capture, output, sheet_dir=None):
    rows, failures, levels = [], [], set()
    expected_dims = None
    with capture.open("rb") as stream:
        tiles = (json.loads(line) for line in stream if line.strip())
        for z, group in groupby(tiles, lambda tile: tile[2]):
            if z in levels:
                raise ValueError(f"Level {z} occurs in multiple blocks")
            levels.add(z)
            subset, dims = survey_level(group)
            if expected_dims is not None and dims != expected_dims:
                raise ValueError(f"Level {z} has grid {dims}, expected {expected_dims}")
            expected_dims = dims
            rows.extend(subset)
            if sheet_dir:
                source = capture.parent / "renders" / f"{capture.stem}-{z}.png"
                sheets(source, sheet_dir, z, dims, subset)
            issues = Counter(flag for row in subset for flag in row["flags"].split())
            print(f"Z{z} objects={len(subset)} stored={sum(r['stored'] for r in subset)} {dict(issues)}")
            failures.extend((r["x"], r["y"], z, r["path"]) for r in subset if "missing-fixture" in r["flags"])
    if not rows:
        raise ValueError(f"No furniture in {capture}")
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)
    print(f"{len(rows)} rows, {len(levels)} levels, {len(failures)} missing fixtures in {output}")
    if failures:
        raise SystemExit(f"Empty or missing furniture sprites. First 20: {failures[:20]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path, help="Survey JSONL such as tmp/survey/city.jsonl")
    parser.add_argument("--csv", type=Path, help="Defaults to surfaces.csv beside the capture")
    parser.add_argument("--sheets", type=Path, metavar="DIR", help="Crop flagged cells from renders/city-*.png")
    args = parser.parse_args()
    audit(args.capture, args.csv or args.capture.with_name("surfaces.csv"), args.sheets)
