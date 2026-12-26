"""Check the model interchange with no personal recordings or torch runtime."""
from pathlib import Path
import sys
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "analysis"))
from train import export, fit
from collection import key


class TrainingTest(unittest.TestCase):
    def test_export(self):
        rows = [([i % 5 + 1, i / 100] + [0] * 19, int(i >= 50)) for i in range(100)]
        groups = [{"rows": rows}]
        tree = fit(groups, 3)
        model = export(tree, 1, groups)
        self.assertEqual(model["targets"], sorted(model["targets"]))
        for x, _ in rows:
            node = model["nodes"][0]
            while node[0]:
                branch = 2 if x[node[0]-1] <= node[1] else 3
                node = model["nodes"][node[branch]-1]
            np.testing.assert_allclose(node[1], tree.predict_proba([x])[0, 1])

    def test_title_normalization(self):
        self.assertEqual(key("Senden Daha Güzel"), key("Senden Daha Guzel"))
        self.assertEqual(key("Şımarık"), key("Simarik"))
