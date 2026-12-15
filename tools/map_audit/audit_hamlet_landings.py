"""Check for scenery on Hamlet ladder and stair tiles after map initialization."""
import argparse
from collections import Counter
import json
from pathlib import Path


LADDER = "/obj/structure/ladder"
STAIR = "/obj/structure/stairs"
# Both exceptions exist in OpenKeep. The bin is movable (see hamlet_camp_test).
# The middle step under the lamp faces a window. Both door lanes must stay free.
CITY = {
    (15, 174, 2): (LADDER + "/earth", ["/obj/item/roguebin/water/gross"]),
    (65, 146, 2): (STAIR + "/stone", []),
    (66, 146, 2): (STAIR + "/stone", ["/obj/machinery/light/roguestreet/midlamp"]),
    (67, 146, 2): (STAIR + "/stone", []),
}


def audit(capture):
    expected = CITY.copy() if capture.stem == "city" else {}
    errors = []
    counts = Counter()
    with capture.open("rb") as stream:
        for line in stream:
            if b"/obj/structure/ladder" not in line and b"/obj/structure/stairs" not in line:
                continue
            x, y, z, _, atoms = json.loads(line)
            pos = x, y, z
            steps, solid = [], []
            for atom in atoms:
                kind = atom["type"]
                if "container" in atom or kind.startswith("/mob/"):
                    continue
                if kind in (LADDER, STAIR) or kind.startswith((LADDER + "/", STAIR + "/")):
                    steps.append(kind)
                    counts["ladder" if kind.startswith(LADDER) else "stairs"] += 1
                elif atom["density"]:
                    solid.append(kind)
            if not steps:
                continue
            if pos in expected:
                kind, allowed = expected.pop(pos)
                if (steps, solid) != ([kind], allowed):
                    errors.append((pos, steps, solid))
            elif solid or sum(s == LADDER or s.startswith(LADDER + "/") for s in steps) > 1:
                errors.append((pos, steps, solid))
    errors.extend((pos, "missing step") for pos in expected)
    print(f"{capture.stem} ladders={counts['ladder']} stairs={counts['stairs']} errors={len(errors)}")
    if errors:
        raise SystemExit(f"Review {capture}: {errors[:20]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", nargs="+", type=Path)
    for path in parser.parse_args().captures:
        audit(path)
