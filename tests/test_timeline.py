"""Timing checks stay runnable without Torch or commercial recordings."""
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "analysis"))
sys.path.insert(0, str(ROOT / "scripts"))
import timeline
from check_timing import metrics


class TimelineTest(unittest.TestCase):
    def test_grid(self):
        grid = timeline.track("unused", lambda _: ([0, .5, 1, 1.5, 3], [0]))
        self.assertEqual(grid["bpm"], 120)
        self.assertEqual(grid["regularity"], .75)
        self.assertEqual(grid["longestGap"], 1.5)
        for t in ([], [0, 1, 1, 2], [0, 1, .9, 2]):
            with self.assertRaises(ValueError):
                timeline.track("unused", lambda _: (t, []))

    def test_duplicate_matches(self):
        f1, error = metrics([1, 2], [.4, .99, 1.01, 2.01])
        self.assertAlmostEqual(f1, 2/3)
        self.assertAlmostEqual(error, 10)
        self.assertEqual(metrics([1], []), (0, None))

    @patch("timeline.shutil.disk_usage")
    def test_disk_reserve(self, usage):
        usage.return_value.free = 2 * 1024**3 + 1024
        timeline.check_space(1024)
        with self.assertRaises(OSError):
            timeline.check_space(1025)
