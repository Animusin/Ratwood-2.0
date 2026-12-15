"""Run with python -m unittest tools.map_audit.test_plan_hamlet_views."""
import json
import tempfile
import unittest
from pathlib import Path

from tools.map_audit.plan_hamlet_views import covered, packed_cells, panorama, plan


class PanoramicViews(unittest.TestCase):
    def test_complete_coverage(self):
        mode, *shots = panorama()
        self.assertEqual(mode, "wide")
        self.assertEqual(len(shots), 168)
        self.assertEqual({z for _, _, z in shots}, {1, 2, 3, 4, 5, 8, 9, 10})
        for z in (1, 2, 3, 4, 5, 8, 9, 10):
            height = 192 if z <= 5 else 128
            visible = {(i, j) for x, y, level in shots if z == level
                       for i in range(x - 19, x + 20) for j in range(y - 16, y + 17)}
            expected = {(i, j) for i in range(1, 129) for j in range(1, height + 1)}
            self.assertFalse(expected - visible)


class PackedViews(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.survey = Path(temp.name) / "vl_manor.jsonl"
        self.bounds = Path(temp.name) / "packed.json"
        self.bounds.write_text(json.dumps({"vl_manor": [148, 0, 9, 24, 20, 2]}))
        self.tiles = [
            [x, y, z, "/area/rogue/outdoors", [{"type": "/turf/open/floor/rogue/grass"}]]
            for z in range(1, 3) for y in range(1, 21) for x in range(1, 25)
        ]
        self.tiles[0][-1].append({"type": "/obj/structure/bed/rogue"})
        self.tiles[1][-1].append({"type": "/obj/structure/flora/roguetree"})
        self.tiles[2][-1].append({"type": "/obj/item/soap", "container": "/obj/structure/closet"})
        self.tiles[-1][3] = "/area/rogue/indoors"

    def read(self, tiles):
        self.survey.write_text("".join(json.dumps(tile) + "\n" for tile in tiles))
        return packed_cells(self.survey, self.bounds, 2)

    def test_packed_coordinates_and_edge_tiles(self):
        targets, offset, width, height = self.read(self.tiles)
        self.assertEqual(offset, (148, 0, 7))
        self.assertEqual(targets, {(1, 1, 1), (24, 20, 2)})
        views = plan(targets, [], height=height, width=width)
        self.assertEqual(len(views), 2)
        for point in targets:
            self.assertTrue(any(covered(point, center) for center in views))
        self.assertEqual(plan(targets, views, height=height, width=width), [])

    def test_bad_coverage(self):
        for bad in (self.tiles[1:], self.tiles + self.tiles[:1],
                    self.tiles + [[25, 1, 1, "", []]]):
            with self.subTest(count=len(bad)):
                with self.assertRaises(ValueError):
                    self.read(bad)
