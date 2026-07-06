"""Metricas de evaluacion del modelo de screening.

Reutilizado por train.py (evaluacion final) y ejecutable por CLI para
re-evaluar un bundle existente contra el dataset:

    python evaluate.py [ruta_del_bundle]
"""

from __future__ import annotations

import json
import sys
from typing import Dict

import numpy as np
from sklearn.metrics import (
    average_precision_score,
    balanced_accuracy_score,
    brier_score_loss,
    confusion_matrix,
    fbeta_score,
    roc_auc_score,
)


def classification_report_at_threshold(
    y_true: np.ndarray, y_proba: np.ndarray, threshold: float
) -> Dict:
    """Reporte completo de metricas a un umbral dado.

    Incluye las metricas que importan en screening clinico: sensibilidad
    (recall), especificidad, VPP (precision), VPN, ademas de las de
    ranking (ROC-AUC, PR-AUC) y calibracion (Brier).
    """
    y_pred = (y_proba >= threshold).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, y_pred).ravel()

    sensitivity = tp / (tp + fn) if (tp + fn) else 0.0
    specificity = tn / (tn + fp) if (tn + fp) else 0.0
    precision = tp / (tp + fp) if (tp + fp) else 0.0
    npv = tn / (tn + fn) if (tn + fn) else 0.0

    return {
        "threshold": float(threshold),
        "accuracy": float((tp + tn) / (tp + tn + fp + fn)),
        "balanced_accuracy": float(
            balanced_accuracy_score(y_true, y_pred)
        ),
        "precision": float(precision),
        "recall": float(sensitivity),
        "specificity": float(specificity),
        "npv": float(npv),
        "f1": float(fbeta_score(y_true, y_pred, beta=1.0, zero_division=0)),
        "f2": float(fbeta_score(y_true, y_pred, beta=2.0, zero_division=0)),
        "roc_auc": float(roc_auc_score(y_true, y_proba)),
        "pr_auc": float(average_precision_score(y_true, y_proba)),
        "brier": float(brier_score_loss(y_true, y_proba)),
        "confusion_matrix": {
            "true_negatives": int(tn),
            "false_positives": int(fp),
            "false_negatives": int(fn),
            "true_positives": int(tp),
        },
    }


def print_report(title: str, report: Dict) -> None:
    cm = report["confusion_matrix"]
    print(f"\n===== {title} =====")
    print(f"  Umbral de decision : {report['threshold']:.3f}")
    print(f"  ROC-AUC            : {report['roc_auc']:.3f}")
    print(f"  PR-AUC             : {report['pr_auc']:.3f}")
    print(f"  Recall (sensibil.) : {report['recall']:.3f}")
    print(f"  Especificidad      : {report['specificity']:.3f}")
    print(f"  Precision (VPP)    : {report['precision']:.3f}")
    print(f"  VPN                : {report['npv']:.3f}")
    print(f"  F1 / F2            : {report['f1']:.3f} / {report['f2']:.3f}")
    print(f"  Balanced accuracy  : {report['balanced_accuracy']:.3f}")
    print(f"  Accuracy           : {report['accuracy']:.3f}")
    print(f"  Brier (calibracion): {report['brier']:.4f}")
    print(
        f"  Matriz: TN={cm['true_negatives']} FP={cm['false_positives']} "
        f"FN={cm['false_negatives']} TP={cm['true_positives']}"
    )


def main() -> None:
    """Re-evalua un bundle existente contra todo el dataset (sanity check)."""
    import joblib
    import pandas as pd

    from config import CONFIG, BACKEND_DIR
    from data import load_dataset

    sys.path.insert(0, BACKEND_DIR)
    from ml_core.features import build_feature_frame

    bundle_dir = sys.argv[1] if len(sys.argv) > 1 else CONFIG.artifacts_dir
    pipeline = joblib.load(f"{bundle_dir}/pipeline.joblib")
    with open(f"{bundle_dir}/model_card.json", encoding="utf-8") as f:
        card = json.load(f)

    X_raw, y = load_dataset()
    X = build_feature_frame(X_raw)
    proba = pipeline.predict_proba(X)[:, 1]

    report = classification_report_at_threshold(
        y.to_numpy(), proba, card["decision_threshold"]
    )
    print_report(f"Bundle {card['version']} sobre dataset completo", report)
    print("\nNOTA: incluye datos de entrenamiento; para metricas honestas ver")
    print("      'test_metrics' del model_card.json (holdout nunca visto).")


if __name__ == "__main__":
    main()
