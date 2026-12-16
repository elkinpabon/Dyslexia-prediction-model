"""Research-only skill alignment, Dytective tablet ages 7-12. No export."""

import json
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from sklearn.model_selection import train_test_split
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold
from experiment_tablet_mlp import fit_scores, select_threshold
from ml_core.features import build_feature_frame

# Rello et al., doi:10.1371/journal.pone.0241687, 'Data sets'. IDs are 1-based.
# ~Equivalent skills, not equivalent questions or interchangeable test scores.
DYTECTIVE = {"visual": range(14, 18), "sound_letter": range(1, 5), "memory": (30,),
             "heard_word": range(10, 14), "extra_letter": (23,), "missing_letter": (22,)}
MOBILE = {"visual": range(1, 6), "sound_letter": range(6, 11), "memory": range(11, 16),
          "heard_word": range(16, 21), "extra_letter": range(25, 29), "missing_letter": range(29, 33)}


def by_skill(raw, mapping):
    values = {"Age": raw["Age"]}
    for name, ids in mapping.items():
        hits = raw[[f"Hits{i}" for i in ids]].to_numpy(float)
        misses = raw[[f"Misses{i}" for i in ids]].to_numpy(float)
        attempts = hits + misses
        # Match numerator and denominator even when only one count is missing.
        valid = np.isfinite(attempts) & (attempts > 0)
        total = np.where(valid, attempts, 0).sum(axis=1)
        correct = np.where(valid, hits, 0).sum(axis=1)
        values[name] = np.divide(correct, total, out=np.full(len(raw), np.nan), where=total > 0)
    return pd.DataFrame(values, index=raw.index)


def main():
    raw, labels = load_dataset()
    dev, holdout = train_test_split(np.arange(len(raw)), stratify=labels,
                                    test_size=CONFIG.test_size, random_state=CONFIG.random_seed)
    eligible = ((raw.Platform == 1) & raw.Age.between(7, 12)).to_numpy()
    y = labels.to_numpy()
    dev = dev[eligible[dev]]
    test = holdout[eligible[holdout]]
    fit, threshold = train_test_split(dev, stratify=y[dev], test_size=0.25, random_state=CONFIG.random_seed)
    X = by_skill(raw, DYTECTIVE)
    with threadpool_limits(limits=1):
        calibration, evaluation = np.split(fit_scores(
            X.iloc[fit], y[fit], X.iloc[np.r_[threshold, test]], X.columns,
        ), [len(threshold)])
    cut = select_threshold(y[threshold], calibration, min_recall=0.60)
    baseline_dir = Path(CONFIG.artifacts_root) / "v5.0.0"
    baseline_cut = json.loads((baseline_dir / "model_card.json").read_text(encoding="utf-8"))["decision_threshold"]
    baseline_scores = joblib.load(baseline_dir / "pipeline.joblib").predict_proba(
        build_feature_frame(raw.iloc[test]))[:, 1]
    print(json.dumps({"n_fit": len(fit), "n_threshold": len(threshold), "n_test": len(test),
                      "n_test_positive": int(y[test].sum()),
                      "v5_same_records": classification_report_at_threshold(y[test], baseline_scores, baseline_cut),
                      "threshold_selection_metrics": classification_report_at_threshold(y[threshold], calibration, cut),
                      "test_metrics": classification_report_at_threshold(y[test], evaluation, cut)}, indent=2))


if __name__ == "__main__":
    main()
