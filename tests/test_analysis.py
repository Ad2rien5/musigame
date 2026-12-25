"""Exercise the same feature and phrase code without downloading model weights."""

import unittest

import numpy as np

from analysis.analyze import RATE, compose, features


class MusicTest(unittest.TestCase):
    def test_isolation(self):
        time = np.arange(10 * RATE) / RATE
        beats = time % 0.5 < 0.07
        stems = {
            "drums": np.sin(2 * np.pi * 100 * time) * beats,
            "bass": np.sin(2 * np.pi * 60 * time) * (0.5 + 0.4 * np.sin(time * 5)),
            "vocals": np.sin(2 * np.pi * (190 * time + 12 * time**2)),
            "other": np.sin(2 * np.pi * 850 * time) * 0.5,
        }
        original, chroma = features(stems)
        chart = compose(original, chroma, 10)
        self.assertEqual(chart["selectedStart"], 0)
        self.assertEqual(chart["selectedDuration"], 10)
        self.assertGreater(len(chart["beats"]), 8)
        self.assertLessEqual(
            np.median([abs(t - round(2 * t) / 2) for t in chart["beats"]]), 0.05
        )
        for key in stems:
            muted, _ = features({**stems, key: np.zeros_like(time)})
            self.assertGreater(original[key].max(), 0.2)
            self.assertEqual(muted[key].max(), 0)
            if key == "drums":
                self.assertEqual(muted["kick"].max(), 0)
            if key == "vocals":
                self.assertGreater(
                    np.mean(abs(original["pitch"] - muted["pitch"])), 0.05
                )

    def test_highlight(self):
        n = 120 * 25
        layers = {
            k: np.zeros(n)
            for k in (
                "bass",
                "drums",
                "vocals",
                "other",
                "kick",
                "snare",
                "hat",
                "energy",
                "harmony",
                "timbre",
                "onset",
            )
        }
        for i, k in enumerate(("bass", "drums", "other", "vocals")):
            layers[k][1500 + 375 * i : 1875 + 375 * i] = 1
        layers["energy"][1500:] = 0.65
        layers["kick"][1500::12] = 1
        chroma = np.zeros((12, n))
        chart = compose(layers, chroma, 120)
        self.assertGreater(chart["selectedStart"], 30)
        self.assertEqual(chart, compose(layers, chroma, 120))
        self.assertGreaterEqual(len({e["kind"] for e in chart["gameplayEvents"]}), 3)


if __name__ == "__main__":
    unittest.main()
