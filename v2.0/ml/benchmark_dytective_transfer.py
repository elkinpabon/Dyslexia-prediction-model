"""Train on Dytective desktop (7–12); measure transfer to Dytective tablet.

This is a research benchmark, not a validation of the Flutter test.
"""

import json

import numpy as np
from sklearn.model_selection import train_test_split
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold
from experiment_tablet_mlp import dytective_round_features, fit_scores, select_threshold
from train_mobile_mlp import INPUTS, MIN_PRECISION, external_gate
from train_mlp import build_feature_frame

# Item IDs shared by the age-tailored instruments, per Rello et al. (2020).
# These IDs describe Dytective ONLY, not equivalent Flutter exercises.
COMMON_TASKS = (*range(1, 13), *range(14, 18), 22, 23, 30)
MIN_RECALL = 0.60  # research target, not a clinically agreed requirement


def desktop_partitions(platform, labels):
    return train_test_split(
        np.flatnonzero(platform == 0), test_size=0.25, stratify=labels[platform == 0],
        random_state=CONFIG.random_seed,
    )


def main():
    raw, target = load_dataset()
    eligible = raw["Age"].between(7, 12)
    raw = raw.loc[eligible].reset_index(drop=True)
    y = target.loc[eligible].to_numpy()
    positional = dytective_round_features(raw)
    X = build_feature_frame(raw).join(positional)
    platform = X["Platform"].to_numpy()
    fit, threshold = desktop_partitions(platform, y)
    tablet = np.flatnonzero(platform == 1)
    report = {}
    with threadpool_limits(limits=1):
        for name, columns in (
            ("screening_aggregates", INPUTS),
            ("dytective_common_item_ids", ["Age", *(f"dytective_Hits{i}" for i in COMMON_TASKS)]),
        ):
            desktop_scores, tablet_scores = np.split(fit_scores(
                X.iloc[fit], y[fit], X.iloc[np.r_[threshold, tablet]], columns,
            ), [len(threshold)])
            cutoff = select_threshold(y[threshold], desktop_scores, MIN_RECALL)
            desktop_metrics = classification_report_at_threshold(y[threshold], desktop_scores, cutoff)
            metrics = classification_report_at_threshold(y[tablet], tablet_scores, cutoff)
            report[name] = {
                "desktop_threshold_selection": {
                    "precision": desktop_metrics["precision"], "recall": desktop_metrics["recall"],
                },
                "tablet_metrics": metrics,
                "meets_precision_and_recall_target_in_tablet": (
                    metrics["precision"] >= MIN_PRECISION and metrics["recall"] >= MIN_RECALL
                ),
                "conservative_gate_in_tablet_for_comparison_only": external_gate(metrics, MIN_RECALL),
            }
    print(json.dumps({
        "source": "https://doi.org/10.1371/journal.pone.0241687",
        "age_range": [7, 12], "n_desktop_fit": len(fit), "n_desktop_threshold": len(threshold),
        "n_tablet": len(tablet), "n_tablet_positive": int(y[tablet].sum()),
        "target_recall": MIN_RECALL, "results": report,
    }, indent=2))


if __name__ == "__main__":
    main()
