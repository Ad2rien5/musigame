"""Check the model interchange with no personal recordings or torch runtime."""
from pathlib import Path
import sys
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "analysis"))
from train import INPUTS, KNOWN, VERSION, effects, export, fit
from collection import key


class TrainingTest(unittest.TestCase):
    def test_export(self):
        rows = [([i / 4, i % 5] + [0] * (INPUTS - 2), int(i < 200)) for i in range(400)]
        groups = [{"rows": rows}]
        tree = fit(groups, 3, KNOWN)
        model = export(tree, 1, {})
        self.assertEqual(model["version"], VERSION)
        for x, _ in rows:
            node = model["nodes"][0]
            while node[0]:
                branch = 2 if x[node[0]-1] <= node[1] else 3
                node = model["nodes"][node[branch]-1]
            np.testing.assert_allclose(node[1], tree.predict_proba([x])[0, 1])

    def test_effects(self):
        # Half of the plain scenes hit, a quarter of the calm ones.
        rows = [([0] * INPUTS, int(i % 2 == 0), "plain") for i in range(400)]
        rows += [([0] * INPUTS, int(i % 4 == 0), "calm") for i in range(400)]
        rows += [([0] * INPUTS, int(i % 2 == 0), c) for c in ("grow", "hunt") for i in range(400)]
        groups = [{"rows": rows}]
        change = effects(fit(groups, 3), groups)
        self.assertAlmostEqual(change["calm"] / change["plain"], 1 / 3, places=2)
        self.assertAlmostEqual(change["hunt"] / change["plain"], 1, places=2)
        # The tree knows only the mix of all scenes, 7 of 16. A plain one is hit in half.
        self.assertAlmostEqual(change["plain"], 9 / 7, places=2)

    def test_a_wider_gap_is_never_more_dangerous(self):
        # The players were hit more often with wide gaps, by pure chance.
        rows = [([i % 200] + [0] * (INPUTS - 1), int(i % 200 > 90)) for i in range(400)]
        tree = fit([{"rows": rows}], 4, KNOWN)
        chances = tree.predict_proba([[gap] + [0] * (INPUTS - 1) for gap in range(0, 200, 10)])[:, 1]
        self.assertTrue((np.diff(chances) <= 1e-9).all())

    def test_title_normalization(self):
        self.assertEqual(key("Senden Daha Güzel"), key("Senden Daha Guzel"))
        self.assertEqual(key("Şımarık"), key("Simarik"))
