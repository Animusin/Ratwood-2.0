"""Run with python -m unittest tools.map_audit.test_check_hamlet_camera."""
from io import BytesIO
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from PIL import Image

from tools.map_audit.check_hamlet_camera import inspect_png, watch


def sample(value):
    data = BytesIO()
    image = Image.new("RGB", (2, 2))
    image.putpixel((1, 0), (0, 0, value))
    image.save(data, format="PNG")
    return data.getvalue()


class CameraCheck(unittest.TestCase):
    def test_exact_rgb_black(self):
        self.assertEqual(inspect_png(sample(0), (2, 2)), "black")
        self.assertEqual(inspect_png(sample(1), (2, 2)), "ok")
        with self.assertRaises(ValueError):
            inspect_png(sample(1), (3, 2))

    def test_retake_same_position(self):
        with tempfile.TemporaryDirectory() as folder:
            world = Path(folder)
            root = world / "tmp/production"
            root.mkdir(parents=True)
            xyz = [81, 160, 1]
            (root / "photos.json").write_text(json.dumps([xyz]))
            control = root / "photo-check"
            capture = root / "capture"
            (world / "prior.png").write_bytes(sample(1))
            good = sample(255)

            def camera(_):
                if not (control / "reply-1").exists():
                    (control / "request-1").write_text(json.dumps([1, 1, xyz, 2, 2]))
                    (world / "empty.png").write_bytes(sample(0))
                elif not (control / "reply-2").exists():
                    self.assertEqual((control / "reply-1").read_text(), "black")
                    self.assertFalse(any(capture.glob("*.png")))
                    (control / "request-2").write_text(json.dumps([1, 2, xyz, 2, 2]))
                    (world / "visible.png").write_bytes(good)
                else:
                    self.assertEqual((control / "reply-2").read_text(), "ok")
                    (control / "done").write_text("1")

            with patch("tools.map_audit.check_hamlet_camera.time.sleep", camera):
                watch(world, world, "*.png", 5)
            self.assertEqual((capture / "frame-001.png").read_bytes(), good)
            self.assertEqual(len(list(capture.glob("*.png"))), 1)
            self.assertEqual(len((capture / "frames.jsonl").read_text().splitlines()), 2)
