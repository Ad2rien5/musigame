"""Fit hit probabilities on disjoint recordings, then refit for local play."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import shutil
import time
import subprocess
import numpy as np
from sklearn.tree import DecisionTreeClassifier
from collection import SAVE, ROOT, chart_path, index, write

WORK = SAVE / "training17"


def simulate(chart, model=None):
    target = WORK / chart.name
    sources = [chart, *SAVE.glob(f"v3-*-{chart.name.split('-')[1]}.json"),
               *(ROOT/"src/game/music_run").glob("*.lua"), ROOT/"scripts/run_bot.lua",
               ROOT/"scripts/simulate.lua"]
    if not model and target.exists() and all(p.stat().st_mtime < target.stat().st_mtime for p in sources):
        return json.loads(target.read_text())
    cmd = [shutil.which("lua") or "lua5.4", "scripts/simulate.lua", chart]
    if model:
        cmd.append(model)
    result = json.loads(subprocess.check_output(cmd, cwd=ROOT, text=True))
    if not model:
        write(target, result)
    print("evaluated" if model else "sampled", chart.stem[:17], flush=True)
    return result


def batch(paths, model=None):
    with ThreadPoolExecutor(5) as pool:
        return list(pool.map(lambda p: simulate(p, model), paths))


def data(groups):
    rows = [r for g in groups for r in g["rows"]]
    return np.array([x for x, _ in rows]), np.array([y for _, y in rows])


def fit(groups, depth):
    x, y = data(groups)
    return DecisionTreeClassifier(max_depth=depth, min_samples_leaf=30, random_state=13).fit(x, y)


def loss(tree, groups):
    x, y = data(groups)
    return float(np.mean((tree.predict_proba(x)[:, 1]-y)**2))


def export(tree, songs, groups):
    t = tree.tree_
    nodes = []
    for i, feature in enumerate(t.feature):
        if feature < 0:
            counts = t.value[i, 0]
            nodes.append([0, float(counts[1]/sum(counts))])
        else:
            nodes.append([int(feature+1), float(t.threshold[i]), int(t.children_left[i]+1), int(t.children_right[i]+1)])
    x, y = data(groups)
    rates = [float(y[x[:, 0] == level].mean()) if (x[:, 0] == level).any() else float(y.mean()) for level in range(1, 6)]
    targets = np.clip(np.array(rates)*.25 + .75*np.linspace(.08,.38,5), .04,.55)
    return dict(version=5, songs=songs, nodes=nodes, targets=np.maximum.accumulate(targets).tolist())


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--collect", action="store_true")
    parser.add_argument("--follow", action="store_true", help="Wait for a running batch and fit its completed stem maps")
    args = parser.parse_args()
    WORK.mkdir(exist_ok=True, parents=True)
    files = index()
    ids = sorted(files)
    if len(ids) < 6:
        raise ValueError("Provide at least six distinct recordings for disjoint splits")
    held = max(1, round(len(ids)*.1875))
    cut = len(ids) - 2*held
    if args.follow:
        last = -1
        while True:
            available = [chart_path(k) for k in ids if chart_path(k).name.startswith("mr-")]
            if len(available) != last:
                last = len(available)
                changed = time.monotonic()
                print(f"Stem maps {last}/{len(ids)}", flush=True)
                batch(available)
            if last == len(ids):
                break
            if time.monotonic() - changed > 1800:
                raise TimeoutError("No map in 30 minutes. Check music_lab.py and resume the batch.")
            time.sleep(20)
    paths = [chart_path(k) for k in ids]
    if not all(p.is_file() for p in paths):
        raise ValueError("Run analysis/collection.py first")
    baseline = batch(paths)
    if args.collect:
        return
    train, valid, test = baseline[:cut], baseline[cut:-held], baseline[-held:]
    scores = {d: loss(fit(train, d), valid) for d in (3, 4, 5, 6)}
    depth = min(scores, key=scores.get)
    tree = fit(train, depth)
    _, labels = data(train)
    _, truth = data(test)
    report = dict(validation=scores, depth=depth, testBrier=loss(tree, test),
                  constantBrier=float(np.mean((truth-labels.mean())**2)), examples=len(data(baseline)[1]),
                  stems=sum(p.name.startswith("mr-") for p in paths))
    evaluation = WORK / "evaluation.json"
    write(evaluation, export(tree, cut, train))
    after = batch(paths, evaluation)
    report["songs"] = [dict(name=files[k]["name"], split="train" if i<cut else "validation" if i<cut+held else "test",
                            before=baseline[i]["results"], after=after[i]["results"])
                       for i,k in enumerate(ids)]
    write(WORK / f"report-{report['stems']}-stems.json", report)
    cards = {}
    for key, group in zip(ids, baseline):
        v = group["results"]["human_1"]
        cards[key] = dict(length=v["duration"], difficulty=v["difficulty"], boss=v["boss"])
    write(SAVE / "levels17.json", cards)
    write(SAVE / "training17-report.json", report)
    write(SAVE / "risk17.json", export(fit(baseline, depth), len(ids), baseline))
    print({k:v for k,v in report.items() if k != "songs"})


if __name__ == "__main__":
    main()
