"""Auditoría descriptiva de la red ya entrenada; no cambia sus umbrales.

Uso desde v2.0: python ml/audit_mlp.py
"""

import argparse
import json
from pathlib import Path

import joblib
from sklearn.metrics import precision_recall_curve
from sklearn.model_selection import train_test_split

from config import CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold
from ml_core.features import build_feature_frame
from train_mlp import MODEL_VERSION


def describe_thresholds(y, scores, min_precision=0.8):
    """Cuenta solo umbrales que emiten al menos una alerta; conserva empates."""
    precision, recall, thresholds = precision_recall_curve(y, scores)
    positives = int(sum(y))
    points = []
    for p, r, threshold in zip(precision[:-1], recall[:-1], thresholds):
        tp = round(float(r) * positives)
        alerts = int((scores >= threshold).sum())
        points.append({
            "threshold": float(threshold), "precision": float(p),
            "recall": float(r), "true_positives": tp,
            "false_positives": alerts - tp, "false_negatives": positives - tp,
        })

    def best_recall(feasible):
        return max(feasible, key=lambda row: (row["recall"], row["precision"]), default=None)

    return {
        "max_precision_observed": max(points, key=lambda row: (row["precision"], row["recall"])),
        "best_recall_at_minimum_precision": best_recall(
            row for row in points if row["precision"] >= min_precision
        ),
        "best_recall_at_minimum_precision_and_zero_false_positives": best_recall(
            row for row in points if row["precision"] >= min_precision and row["false_positives"] == 0
        ),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tablet", action="store_true", help="solo registros Dytective de tablet")
    args = parser.parse_args()
    raw, labels = load_dataset()
    _, X_test, _, y_test = train_test_split(
        build_feature_frame(raw), labels.to_numpy(), stratify=labels,
        test_size=CONFIG.test_size, random_state=CONFIG.random_seed,
    )
    if args.tablet:
        tablet = X_test["Platform"].to_numpy() == 1
        X_test, y_test = X_test.loc[tablet], y_test[tablet]
    bundle = Path(CONFIG.artifacts_root) / f"v{MODEL_VERSION}"
    card = json.loads((bundle / "model_card.json").read_text(encoding="utf-8"))
    scores = joblib.load(bundle / "pipeline.joblib").predict_proba(X_test)[:, 1]
    print(json.dumps({
        "model_version": MODEL_VERSION,
        "n_test": len(y_test),
        "n_positive": int(y_test.sum()),
        "minimum_precision": 0.8,
        "platform": "tablet" if args.tablet else "desktop_and_tablet",
        "operating_metrics": classification_report_at_threshold(
            y_test, scores, card["decision_threshold"]
        ),
        "scope": "Exploratorio sobre el holdout Dytective ya usado; no sirve para fijar un umbral.",
        **describe_thresholds(y_test, scores),
    }, indent=2))


if __name__ == "__main__":
    main()
