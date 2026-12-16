#!/usr/bin/env python3
"""Check Hamlet fixtures in a post-smoothing city.jsonl, with optional CSV output."""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path

S = '/obj/structure/'
TERMINAL = S + 'roguemachine/'
LAMP = '/obj/machinery/light/rogue/'
TORCH = LAMP + 'torchholder'
POST = LAMP + 'lanternpost'
TABLE = S + 'table/'
CHAIR = S + 'chair/wood'
SHELF = S + 'rack/rogue/shelf'
FENCE = S + 'fluff/railing/stonehedge'
SIGN = S + 'fluff/'
BANK_SITES = {
    "steward": (52, 140, 3),
    "vaultbank": (66, 150, 1),
    "vaultbank/merchant": (60, 104, 3),
    "vaultbank/church": (80, 126, 3),
    "vaultbank/bathhouse": (78, 99, 1),
    "vaultbank/innkeeper": (79, 104, 1),
}
MOUNT = {1:(0,-1), 2:(0,1), 4:(-1,0), 8:(1,0)}


def targets(x, y, z, offset):
    return x + offset[0], y + offset[1], z


def audit(capture, output):
    walls, objects, fixtures = set(), {}, {}
    blocked, warded = set(), set()
    floor = set()
    machines = {TERMINAL+kind: p for kind, p in BANK_SITES.items()}
    seen = []
    wall_faces = {}
    with capture.open('rb') as stream:
        for line in stream:
            x,y,z,area,atoms = json.loads(line)
            p = x,y,z
            if atoms[0]['type'].startswith('/turf/open/floor/'):
                floor.add(p)
            if atoms[0].get('noteleport'):
                warded.add(p)
            if any(a['density'] and 'container' not in a and not a['type'].startswith('/mob/') for a in atoms):
                blocked.add(p)
            if atoms[0]['density']:
                walls.add(p)
            kinds = [a['type'] for a in atoms[1:] if 'container' not in a]
            if kinds:
                objects[p] = tuple(kinds)
            for atom in atoms[1:]:
                kind = atom['type']
                # Devices on opposite sides may draw at exactly the same
                # position even when both operator tiles are reachable.
                view = atom.get('view')
                if view and 'container' not in atom and kind.startswith((TERMINAL, LAMP, SHELF, SIGN + 'walldeco/')):
                    px, py = view[3:5]
                    mounted = (px, py) in ((0, 32), (0, -32), (32, 0), (-32, 0))
                    if mounted or (px == py == 0 and kind.startswith(TERMINAL)):
                        face = x + px // 32, y + py // 32, z
                        wall_faces.setdefault(face, []).append((p, kind))
                if kind in machines:
                    seen.append((kind, p, atom['dir']))
                if kind.startswith((LAMP, TABLE, CHAIR, SHELF, FENCE,
                                    SIGN+'customsign', SIGN+'sellsign', SIGN+'buysign')):
                    fixtures.setdefault(p, []).append((kind, atom.get('view')))
    def has(p, prefix):
        return any(k.startswith(prefix) for k in objects.get(p, ()))
    def faces(p, name, direction):
        return any(t == name and v and v[2] == direction for t,v in fixtures.get(p, ()))
    records,errors,counts = [],[],Counter()
    for face, entries in wall_faces.items():
        if face in walls and any(kind.startswith(TERMINAL) for _, kind in entries):
            counts['terminal faces'] += 1
            if len(entries) > 1:
                errors.append((face, 'overlapping terminal', entries))
    if sorted(seen) != sorted((kind, p, 2) for kind,p in machines.items()):
        errors.append(('treasury', seen, 'expected one south-facing machine at each site'))
    if not has((53,140,3), TABLE) or has((52,140,3), '/obj/item/paper/steward_report'):
        errors.append(((53,140,3),'steward','missing writing table or paper covering terminal'))
    for x,y,z in machines.values():
        if (x,y-1,z) in blocked:
            errors.append(((x,y,z),'operator','blocked access from south'))
    # Both sides of a service counter must stay clear. The two slits over
    # the bridge have a drop outside, so check only the tower side there.
    shutters = {
        (46,96,1): (1,2), (49,99,1): (1,2), (55,149,2): (1,2),
        (63,84,2): (4,8), (76,98,2): (4,8), (76,110,2): (4,8),
        (54,139,2): (4,8), (65,84,3): (2,), (67,84,3): (2,),
    }
    for p,sides in shutters.items():
        if not has(p, S+'mineral_door/wood/deadbolt/shutter') or not has(p, TABLE):
            errors.append((p,'shutter','missing window or counter'))
        for direction in sides:
            point = targets(*p, MOUNT[direction])
            if point in blocked:
                errors.append((point,'shutter','blocked service side'))
    for y in (144,145):
        for x in (98,100,101,102):
            if (x,y,2) in blocked:
                errors.append(((x,y,2),'cemetery','blocked gate approach'))
    for point in ((71,41,2), (73,41,2), (44,51,2), (44,53,2)):
        if point in blocked:
            errors.append((point,'residence','blocked entry'))
    for x in (62,70):
        p = x,84,4
        if not has(p, S+'bars/grille') or has(p, S+'fluff/railing/border'):
            errors.append((p,'gatehouse','missing platform or blocked way to ladder'))
    # Shadowstep tests every traversed area. Include the glazed side doors,
    # windows at the vault, both cells and the landing behind each gate.
    required = {
        (61,153,2), (71,153,2), (71,155,2), (53,137,2), (51,138,2),
        (63,85,1), (66,83,1), (67,83,1), (68,84,1), (60,84,4), (72,84,4), (66,147,1),
        *((x,144,1) for x in range(65,68)), *((x,155,1) for x in range(56,60)),
        *((53,y,1) for y in range(151,155)), *((x,86,3) for x in range(64,69)),
        *((x,y,2) for x in range(65,68) for y in (85,134,146)),
        *((x,134,3) for x in range(62,71)),
        *((x,148,3) for x in (65,67)),
    }
    if required - warded:
        errors.append(('teleport', sorted(required - warded), 'unprotected crossing'))
    if (66,110,2) in warded:
        errors.append(((66,110,2),'teleport','public street should stay open'))
    counts['warded_area_checks'] = len(required)
    shelf_faces = {
        (x + round(view[3] / 32), y + round(view[4] / 32), z)
        for (x,y,z),items in fixtures.items() for kind,view in items
        if kind.startswith(SHELF) and view
    }
    # Keep one direct approach to each freestanding rack. Players can
    # walk through these, so density alone misses a blocked corner.
    for face in sorted(shelf_faces - walls):
        if face in blocked:
            errors.append((face, SHELF, 'shelf overlaps a solid object'))
        approaches = {targets(*face, offset) for offset in MOUNT.values()}
        if not any(not has(q, (S+'stairs', S+'ladder', S+'mineral_door', TERMINAL))
                   for q in (approaches & floor) - blocked - shelf_faces):
            errors.append((face, SHELF, 'no clear cardinal approach'))
    for (x,y,z),items in sorted(fixtures.items()):
        p = x,y,z
        for kind,view in items:
            if not view:
                errors.append((p,kind,'no visible appearance'))
                continue
            asset,state,d,px,py = view[:5]
            check = 'visual'
            if kind.startswith(TORCH):
                counts['sconces'] += 1
                offset = (0, 1 if py > 0 else -1) if abs(py) >= 20 else MOUNT[d]
                check = targets(x,y,z,offset) in walls
            elif kind.startswith(LAMP+'candle') and '/floorcandle' not in kind:
                counts['wall candles'] += 1
                support = x + px//32, y + py//32, z
                check = (px in (-32,0,32) and py in (-32,0,32)
                         and abs(px) + abs(py) <= 32
                         and (support in walls or has(support, S+'fluff/statue/knight')))
            elif kind == POST:
                counts['posts'] += 1
                check = d in (1,2)
            elif kind.startswith(SHELF):
                counts['shelves'] += 1
                # A non-dense rack can still hide a door or the square
                # where a player needs to stand to operate a terminal.
                face = x + round(px / 32), y + round(py / 32), z
                if has(face, (S+'stairs', S+'ladder', S+'mineral_door', TERMINAL)):
                    errors.append((face, kind, 'shelf covers passage or terminal'))
                # Largest racks stand on their own. The three sales counters
                # are fixed to the merchant's shutter frame.
                support = x,y+1,z
                check = d == 2 and (kind.endswith('/biggest') or (
                    py > 0 and (support in walls or has(support, S+'bars/passage/shutter'))))
            elif kind.startswith(CHAIR):
                counts['chairs'] += 1
                near = {direction for direction,(dx,dy) in MOUNT.items()
                        if has((x-dx,y-dy,z),TABLE)}
                check = not near or d in near
            elif kind.startswith(TABLE):
                counts['tables'] += 1
                if kind == TABLE+'church/m':
                    check = faces((x-1,y,z),TABLE+'church',2) and faces((x+1,y,z),TABLE+'church',1)
                elif kind == TABLE+'vtable':
                    check = has((x+1,y,z), TABLE+'vtable/v2')
                elif kind == TABLE+'vtable/v2':
                    check = TABLE+'vtable' in objects.get((x-1,y,z), ())
            elif kind == FENCE:
                counts['hedges'] += 1
                check = state == 'stonehedge'
            elif kind.startswith(SIGN):
                counts['signs'] += 1
                check = bool(asset and state)
            if check is False:
                errors.append((p,kind,'orientation, support or sprite'))
            records.append((*p,kind,asset,state,d,px,py,*view[5:8],check))
    if output:
        with output.open('w',newline='',encoding='utf-8-sig') as f:
            writer = csv.writer(f)
            writer.writerow('x y z type icon state dir px py plane layer alpha check'.split())
            writer.writerows(records)
    print(dict(counts))
    if errors:
        raise SystemExit(f'{len(errors)} fixture errors. First 20: {errors[:20]}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture',type=Path)
    parser.add_argument('--csv',type=Path)
    args = parser.parse_args()
    audit(args.capture, args.csv)
