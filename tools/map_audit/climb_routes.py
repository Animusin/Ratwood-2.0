#!/usr/bin/env python3
"""Directed traversal edges from post-initialization BYOND surveys.

This is a geometry model, not a simulator of player movement. Only an arrival
at an open, unoccupied floor ends a climb. Keep hangs as separate nodes.
Use 4-neighbour paths for ordinary travel. Diagonal interactions near corners
and travel over several hanging tiles need a follow-up check in the game.
"""
from __future__ import annotations

import argparse
import csv
from collections import Counter
from dataclasses import dataclass
import json
from pathlib import Path
import sys

CARDINAL = {1:(0,1),2:(0,-1),4:(1,0),8:(-1,0)}
DIRECTIONS = {**CARDINAL, 5:(1,1), 6:(1,-1), 9:(-1,1), 10:(-1,-1)}
AIR = '/turf/open/transparent/openspace'
STRUCTURE = '/obj/structure/'
WALL = '/turf/closed/wall/'
FLOOR = '/turf/open/floor/'
WATER = '/turf/open/water'
DOOR = STRUCTURE + 'mineral_door'


@dataclass(slots=True)
class Cell:
    kind: str
    area: str
    difficulty: int
    blocked_up: bool
    blocked_in: bool
    blocked_down: bool
    platform: bool
    dense: bool
    no_climb: bool
    aid: int
    ladders: dict | None

    @property
    def air(self):
        return self.kind.startswith(AIR) and not self.platform

    @property
    def solid(self):
        return self.kind.startswith('/turf/closed')

    def bonus(self, direction):
        return self.aid + (self.ladders or {}).get(direction, 0)


def load(path: Path):
    cells = {}
    with path.open('rb') as source:
        for line in source:
            if not line.strip():
                continue
            x, y, z, area, atoms = json.loads(line)
            t = atoms[0]
            ladders = None
            aid = 0
            dense = no_climb = False
            for a in atoms[1:]:
                path = a['type']
                if path.startswith((STRUCTURE+'chair', STRUCTURE+'table')):
                    aid = 1
                if path.startswith((STRUCTURE+'wallladder', STRUCTURE+'rope_ladder')):
                    if ladders is None:
                        ladders = {}
                    d = a['dir']
                    ladders[d] = max(ladders.get(d,0),8 if 'wallladder' in path else 5)
                if not a.get('density') or path.startswith('/mob/'):
                    continue
                if path.startswith(STRUCTURE) and not a.get('climbable'):
                    no_climb = True
                if not path.startswith((DOOR,STRUCTURE+'chair',STRUCTURE+'table',STRUCTURE+'fluff/railing')):
                    dense = True
            cells[x,y,z] = Cell(sys.intern(t['type']),sys.intern(area),
                int(t.get('climbdiff',0)) if t.get('wallclimb') else -1,
                any(a.get('block_out_up') for a in atoms),
                any(a.get('block_in_up') for a in atoms),
                any(a.get('block_in_down') for a in atoms),
                bool(t.get('platform')),dense,no_climb,aid,ladders)
    return cells


def survey(grid, out):
    counts = Counter()
    with (out/'climbs.csv').open('w',newline='',encoding='utf-8') as cf, \
         (out/'perimeter.csv').open('w',newline='',encoding='utf-8-sig') as pf:
        edges, details = csv.writer(cf), csv.writer(pf)
        edges.writerow('x1 y1 z1 x2 y2 z2 skill action'.split())
        details.writerow('x y z wall_x wall_y wall_z area wall type difficulty aid minimum_solo minimum_team landing_x landing_y landing_z'.split())
        def link(p,q,skill,action):
            edges.writerow((*p,*q,skill,action))
            counts[action] += 1
        for p,start in grid.items():
            x,y,z = p
            if start.solid:
                continue
            up = (x,y,z+1)
            head = grid.get(up)
            if start.air:
                # The clicked open tile needs an adjacent climbable wall.
                # A skill of 6 skips the extra point for traversing sideways.
                neighbors = [grid.get((x+dx,y+dy,z)) for dx,dy in CARDINAL.values()]
                viable = [n.difficulty for n in neighbors if n and n.difficulty>=0]
                side = min(viable,default=99)
                below = (x,y,z-1)
                low = grid.get(below)
                down = low and not (low.solid or low.blocked_down or low.dense)
                for dx,dy in CARDINAL.values():
                    q = (x+dx,y+dy,z)
                    n = grid.get(q)
                    if not n or n.solid or n.dense:
                        continue
                    if down:
                        link(q,below,0,'descend-hang' if low.air else 'descend')
                    if side <= 6:
                        link(q,p,0 if not side else min(side+1,6),'traverse')
                    if not n.air and not n.no_climb:
                        link(p,q,0,'exit-hang')
            if start.dense:
                continue
            for direction,(dx,dy) in DIRECTIONS.items():
                w = x+dx,y+dy,z
                wall = grid.get(w)
                if not wall or not wall.solid:
                    continue
                if not wall.kind.startswith(WALL) and wall.difficulty<0:
                    continue
                top = (x+dx,y+dy,z+1)
                upper = grid.get(top)
                landing = up if not upper or upper.solid or upper.kind.startswith(AIR) else top
                bonus = start.bonus(direction)
                action = None
                if wall.difficulty < 0:
                    action = 'disabled'
                elif not head or not head.kind.startswith(AIR):
                    action = 'no-headroom'
                elif start.blocked_up or head.blocked_in:
                    action = 'blocked-z'
                elif grid[landing].no_climb:
                    action = 'blocked-landing'
                elif direction not in CARDINAL and all(grid[k].solid or grid[k].dense for k in ((x+dx,y,z),(x,y+dy,z))):
                    action = 'corner'
                req = team = ''
                if not action:
                    action = 'hang' if landing == up else 'vault'
                    if direction not in CARDINAL:
                        action += '-diagonal'
                    req = max(0,wall.difficulty-bonus)
                    team = max(0,wall.difficulty-bonus-(not start.aid))
                    link(p,landing,req,action)
                else:
                    counts[action]+=1
                details.writerow((*p,*w,wall.area,wall.kind,action,wall.difficulty,bonus,req,team,*landing))
    return counts


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture',type=Path)
    opt = parser.parse_args()
    cells = load(opt.capture)
    print(len(cells), survey(cells,opt.capture.parent))
