"""Run with python -m unittest tools.map_audit.test_check_hamlet_coverage."""
import csv
from io import StringIO
import json
from pathlib import Path
import tempfile
import unittest

from PIL import Image

from tools.map_audit.check_hamlet_coverage import check_region, index_frames


class CoverageTest(unittest.TestCase):
    def test_overlap_offsets_and_retry(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            records = [[1, 1, [151, 22, 0], "black", "rejected.png"],
                       [1, 2, [151, 22, 0], "ok", "wide.png"],
                       [2, 1, [151, 23, 0], "ok", "small.png"]]
            (root / "frames.jsonl").write_text("\n".join(map(json.dumps, records)))
            image = Image.new("RGB", (1312, 1120))
            image.putpixel((20 * 32, 16 * 32), (0, 0, 1))
            image.save(root / "frame-001.png")
            image = Image.new("RGB", (672, 544))
            image.putpixel((11 * 32 + 31, 8 * 32 + 31), (1, 0, 0))
            image.save(root / "frame-002.png")
            cells = index_frames(root, 2)
            self.assertEqual(cells[151, 23, 1], (16, 1, 640, 512))
            self.assertEqual(cells[152, 23, 1], (8, 2, 352, 256))
            self.assertIsNone(cells[151, 21, 1])
            self.assertNotIn((151, 23, 2), cells)

    def test_map_void_black_and_unsurveyed(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            survey = root / "test.jsonl"
            lines = [json.dumps([x, 1, 1, "", [{"type": turf}]]) for x, turf in enumerate(
                ["/turf/closed/void", "/turf/open/floor", "/turf/closed/wall", "/turf/open/transparent/openspace"], 1)]
            survey.write_text("\n".join(lines))
            cells = {(150, 4, 9): (2, 1, 160, 96), (151, 4, 9): None}
            bounds = (148, 3, 9, 4, 1, 1)
            out = StringIO()
            self.assertEqual(check_region(root, "test", bounds, cells, csv.writer(out)), 2)
            rows = list(csv.reader(StringIO(out.getvalue())))
            self.assertEqual([r[5] for r in rows], ["ok", "black", "missing"])
            for altered in [lines[:-1], lines + lines[:1]]:
                survey.write_text("\n".join(altered))
                with self.assertRaises(ValueError):
                    check_region(root, "test", bounds, cells, csv.writer(out))
