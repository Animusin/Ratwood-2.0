"""Non-destructive jumps on a city survey. See jump_action and thrownthing.

throw_at moves a person one cardinal step per tick, including diagonal
aims in atoms_movable/Move. A jump with range 2 can cross one empty tile
or step across a border. At range 3 the first landing comes before the
extra running throw. It must support the jumper on its own.

Edges already walkable at equal or lower risk are omitted. Each stored
edge gives all transit coordinates for inspecting the proposed path.
"""
from collections import defaultdict

from access_graph import STEP, offset


def jumps(city, distance, bridge, from_hangs=False):
    if distance not in (1, 2, 3):
        raise ValueError(f"Unsupported jump range {distance}")
    # Throwing suppresses zFall until the throw finalizes. A raised bridge
    # is flyable, but cannot be used to take off or land.
    gaps = (city.air - city.covered) | city.unsafe_ground
    if not bridge:
        gaps.update(city.bridges)
    ground = city.walk - gaps
    unavailable = city.solid | city.high_furniture | city.windows.keys() | city.secrets
    # Keyed doors and gates are ordinary walking vertices. Do not silently
    # assume they are unlocked or already raised inside the jump.
    transit = (ground | gaps) - unavailable - city.doors.keys() - city.gates
    launch = ground - city.water.keys() - city.windows.keys()
    if from_hangs:
        # Only vertices with an incoming hang/traverse/descend can launch.
        # They must actually be reached through a climb during the search.
        launch |= city.hanging - unavailable
    landing = ground - unavailable
    hazards = (gaps | city.water.keys()) & transit
    starts = set(city.denied)
    if from_hangs:
        starts.update(city.hanging)
    if distance > 1:
        for obstacle in hazards:
            for d in STEP:
                p = offset(obstacle, d)
                if p in launch:
                    starts.add(p)
    if distance > 2:
        starts |= {offset(p, d) for p in starts for d in STEP if p in transit}

    result = defaultdict(dict)

    def visit(origin, crossed, route, opposite):
        p = route[-1]
        for direction in STEP:
            if direction & opposite:
                continue
            q = offset(p, direction)
            if q in city.jump_denied.get(p, ()):
                continue
            over = crossed or q in city.denied.get(p, ())
            if over and q in landing and q not in city.adjacent.get(origin, ()):
                result[origin].setdefault(q, route[1:])
            if len(route) < distance and q in transit:
                reverse = {1: 2, 2: 1, 4: 8, 8: 4}[direction]
                visit(origin, over or q in hazards, (*route, q), opposite | reverse)

    for p in sorted(starts & launch):
        visit(p, p in city.hanging, (p,), 0)
    return dict(result)
