import sys
import unittest
from pathlib import Path
from unittest import mock

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "analysis"))
import notes  # noqa: E402


class Notes(unittest.TestCase):
    def test_without_the_model_nothing_happens(self):
        with mock.patch.object(notes, "model", return_value=None):
            self.assertIsNone(notes.read(np.zeros(100), 12000))

    def test_peaks_become_notes(self):
        x = np.zeros((400, 88), "float32")
        # A chord counts once, two keys that follow quickly are two notes, a weak one is none.
        x[50, 40], x[51, 44], x[60, 40], x[200, 10], x[300, 5] = 0.9, 0.8, 0.7, 0.6, 0.3
        with mock.patch.object(notes, "curves", return_value=x):
            with mock.patch.object(notes, "model", return_value=Path("nmp.onnx")):
                data = notes.read(np.zeros(100), 12000)
        self.assertEqual(data["sure"], [0.9, 0.7, 0.6])
        self.assertTrue(all(b > a for a, b in zip(data["times"], data["times"][1:])))
        self.assertAlmostEqual(data["times"][0], 50 * 256 / 22050, places=2)

    def test_time_does_not_drift(self):
        times = notes.frames(20000)
        self.assertTrue(np.all(np.diff(times) > 0))
        # Every window moves on by the same number of samples.
        per = notes.WINDOW // notes.HOP + 1 - notes.OVERLAP
        step = (notes.WINDOW - notes.OVERLAP * notes.HOP) / notes.RATE
        self.assertAlmostEqual(times[100 * per], 100 * step, places=6)


if __name__ == "__main__":
    unittest.main()
