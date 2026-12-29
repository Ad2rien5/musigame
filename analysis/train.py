"""Teach the AI how likely a hit is, from simulated players.

scripts/coach_runs.lua plays every local song in every mode and draws the
choices of the AI by lot, so the tree learns what a choice changes and not only
which players are good. An example is the rest of a scene after the choice.
Songs never appear on both sides of a split.
"""
import json
import os
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from sklearn.tree import DecisionTreeClassifier

from collection import ROOT, SAVE, chart_path, index, write

WORK = SAVE / "training18"
ASSET = ROOT / "src/game/assets/coach18.json"
VERSION, ROUNDS, INPUTS = 8, 2, 25
CHOICES = ("calm", "plain", "grow")
# A wider gap never makes a scene more dangerous. More speed, later parts and
# more guesses never make it safer.
KNOWN = [-1, 1, 1, 1] + [0] * (INPUTS - 4)


def play(chart, number=0, model=None):
    """One round of all simulated players on a song. Slow, so it is kept."""
    target = WORK / f"{chart.stem}-{number}.json"
    sources = [chart, *(ROOT / "src/game/music_run").glob("*.lua"), ROOT / "scripts/coach_runs.lua"]
    if not model and target.exists() and all(p.stat().st_mtime < target.stat().st_mtime for p in sources):
        return json.loads(target.read_text())
    command = [shutil.which("lua") or "lua5.4", "scripts/coach_runs.lua", chart]
    result = json.loads(subprocess.check_output(command + ([model] if model else []), cwd=ROOT, text=True,
                                                env={**os.environ, "ROUND": str(number)}))
    if not model:
        write(target, result)
    print("compared" if model else "played", chart.stem[:11], number, flush=True)
    return result


def batch(charts, rounds=ROUNDS, model=None):
    """Play songs side by side and leave the computer some room to breathe."""
    jobs = [(c, n) for c in charts for n in range(rounds)]
    with ThreadPoolExecutor(max(1, min(6, (os.cpu_count() or 2) - 2))) as pool:
        done = list(pool.map(lambda job: play(*job, model), jobs))
    groups = []
    for i in range(0, len(done), rounds):
        part = done[i:i + rounds]
        groups.append({**part[0], "rows": [r for d in part for r in d["rows"]]})
    return groups


def data(groups):
    rows = [r for g in groups for r in g["rows"]]
    return np.array([r[0] for r in rows], float), np.array([r[1] for r in rows])


def fit(groups, depth, known=None):
    x, y = data(groups)
    return DecisionTreeClassifier(max_depth=depth, min_samples_leaf=60, random_state=18, monotonic_cst=known).fit(x, y)


def drawn(groups):
    return np.array([r[2] for g in groups for r in g["rows"]])


def odds(tree, x):
    p = np.clip(tree.predict_proba(x)[:, 1], .01, .99)
    return p / (1 - p)


def loss(tree, groups, change=None):
    """Brier score of the tree, or of what the game uses: the tree and the choice."""
    x, y = data(groups)
    o = odds(tree, x) * (np.array([change[c] for c in drawn(groups)]) if change else 1)
    return float(np.mean((o / (1 + o) - y) ** 2))


def effects(tree, groups):
    """What each choice does to the odds of a hit, on top of the situation.

    The choices were drawn by lot, so nothing else explains the difference. The
    tree saw all three mixed, so the plain scene has a number of its own too.
    """
    x, y = data(groups)
    chosen = drawn(groups)
    base = np.log(odds(tree, x))

    def shift(rows):
        # Newton steps to the shift that explains the hits of these scenes.
        s = 0.0
        for _ in range(20):
            q = 1 / (1 + np.exp(-(base[rows] + s)))
            s += float((y[rows] - q).sum() / (q * (1 - q)).sum())
        return s

    return {c: round(float(np.exp(shift(chosen == c))), 3) for c in CHOICES}


def export(tree, songs, change):
    t, nodes = tree.tree_, []
    for i, feature in enumerate(t.feature):
        if feature < 0:
            counts = t.value[i, 0]
            nodes.append([0, float(counts[1] / sum(counts))])
        else:
            nodes.append([int(feature + 1), float(t.threshold[i]), int(t.children_left[i] + 1),
                          int(t.children_right[i] + 1)])
    return dict(version=VERSION, songs=songs, nodes=nodes, effects=change)


def compare(groups):
    """Hits and finished songs per mode and player, without and with the AI."""
    table = {}
    for r in (r for g in groups for r in g["results"]):
        row = table.setdefault(f"{r['mode']} {r['player']}", {}).setdefault("ai" if r["ai"] else "plain", [])
        row.append((60 * r["hits"] / max(1, r["seconds"]), r["won"], r["seconds"] / r["length"]))
    return {k: {side: dict(hitsPerMinute=round(float(np.mean([x[0] for x in rows])), 2),
                           finished=sum(x[1] for x in rows), reached=round(float(np.mean([x[2] for x in rows])), 2),
                           songs=len(rows)) for side, rows in v.items()} for k, v in table.items()}


def main():
    WORK.mkdir(exist_ok=True, parents=True)
    # Local recordings and the bundled songs, in an order that depends only on the audio.
    maps = {p.stem.split("-")[1]: p for p in (ROOT / "src/game/assets").glob("mr-*.json")}
    maps |= {k: chart_path(k) for k in index() if chart_path(k).is_file()}
    ids = sorted(maps)
    if len(ids) < 6:
        raise SystemExit("Provide at least six recordings with a map, see scripts/refresh_training.py")
    held = max(1, round(len(ids) * .1875))
    cut = len(ids) - 2 * held
    charts = [maps[k] for k in ids]
    groups = batch(charts)
    train, valid, test = groups[:cut], groups[cut:-held], groups[-held:]
    scores = {d: loss(fit(train, d, KNOWN), valid) for d in (3, 4, 5, 6)}
    depth = min(scores, key=scores.get)
    tree = fit(train, depth, KNOWN)
    _, labels = data(train)
    _, truth = data(test)
    change = effects(tree, train)
    report = dict(validation=scores, depth=depth, testBrier=loss(tree, test, change), treeAlone=loss(tree, test),
                  constantBrier=float(np.mean((truth - labels.mean()) ** 2)), examples=len(data(groups)[1]),
                  songs=dict(train=cut, validation=held, test=held))
    report["effects"] = change
    report["effectsOnUnseenSongs"] = effects(tree, valid + test)
    trial = WORK / "trial.json"
    write(trial, export(tree, cut, change))
    report["heldOut"] = compare(batch(charts[cut:], 1, trial))
    write(SAVE / "training18-report.json", report)
    write(SAVE / "levels17.json", {k: g["card"] for k, g in zip(ids, groups)})
    print(json.dumps(report, indent=1))
    if report["testBrier"] >= report["constantBrier"]:
        raise SystemExit("The tree is no better than guessing. The game keeps its rules.")
    final = fit(groups, depth, KNOWN)
    write(SAVE / "coach18.json", export(final, len(ids), effects(final, groups)))
    print(f"Copy {SAVE / 'coach18.json'} to {ASSET} to ship it.")


if __name__ == "__main__":
    main()
