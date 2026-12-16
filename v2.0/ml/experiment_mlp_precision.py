"""Compara variantes de MLP para alertas de alta precisión, sin exportarlas.

Usa solo la partición de desarrollo de v5.0.0. En cada fold externo,
separa ajuste del modelo, elección del umbral y evaluación.
"""

import json

import numpy as np
from sklearn.impute import SimpleImputer
from sklearn.metrics import average_precision_score
from sklearn.model_selection import train_test_split
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.utils.class_weight import compute_sample_weight
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from ml_core.features import build_feature_frame
from train_mlp import fit_calibrated, folds


def select_alert_threshold(y, scores, *, zero_false_alerts=False, min_alerts=5):
    """Maximiza positivos detectados respecto a restricciones en calibración."""
    selected, best_tp = None, 0
    for threshold in np.unique(scores)[::-1]:
        hits = y[scores >= threshold]
        tp = int(hits.sum())
        if len(hits) < min_alerts or tp / len(hits) < 0.8:
            continue
        if zero_false_alerts and tp != len(hits):
            continue
        if tp > best_tp:
            selected, best_tp = float(threshold), tp
    return selected


def fit_variant(X, y, name):
    if name == "mlp_reference_recipe":
        model, _ = fit_calibrated(X, y)
        return lambda data: model.predict_proba(data)[:, 1]

    ensemble = name == "mlp_ensemble"
    models = []
    for seed in ((42, 43, 44) if ensemble else (42,)):
        model = Pipeline([
            ("imputer", SimpleImputer(strategy="median", add_indicator=True)),
            ("scaler", StandardScaler()),
            ("model", MLPClassifier(
                hidden_layer_sizes=(24, 12) if ensemble else (16,),
                activation="relu" if ensemble else "tanh",
                alpha=0.1, early_stopping=True, n_iter_no_change=20,
                max_iter=300, random_state=seed,
            )),
        ])
        # Una variante mantiene la prevalencia; la otra atenúa el balanceo.
        weights = np.sqrt(compute_sample_weight("balanced", y)) if ensemble else None
        models.append(model.fit(X, y, model__sample_weight=weights))
    return lambda data: np.mean([model.predict_proba(data)[:, 1] for model in models], axis=0)


def summarize(y, alerts):
    tp = int(np.sum((y == 1) & alerts))
    fp = int(np.sum((y == 0) & alerts))
    positives = int(y.sum())
    return {
        "true_positives": tp, "false_positives": fp,
        "false_negatives": positives - tp, "true_negatives": len(y) - positives - fp,
        "precision": tp / (tp + fp) if tp + fp else None,
        "recall": tp / positives,
    }


def main():
    raw, labels = load_dataset()
    X, _, y, _ = train_test_split(
        build_feature_frame(raw), labels.to_numpy(), stratify=labels,
        test_size=CONFIG.test_size, random_state=CONFIG.random_seed,
    )
    report = {}
    with threadpool_limits(limits=1):
        for name in ("mlp_reference_recipe", "mlp_tanh", "mlp_ensemble"):
            ap = []
            predictions = {strict: np.zeros(len(y), dtype=bool) for strict in (False, True)}
            thresholds_found = dict.fromkeys(predictions, 0)
            for fold, (development_idx, evaluation_idx) in enumerate(folds().split(X, y), 1):
                fit_idx, threshold_idx = train_test_split(
                    development_idx, stratify=y[development_idx], test_size=0.25,
                    random_state=CONFIG.random_seed + fold,
                )
                predict = fit_variant(X.iloc[fit_idx], y[fit_idx], name)
                calibration_scores = predict(X.iloc[threshold_idx])
                evaluation_scores = predict(X.iloc[evaluation_idx])
                ap.append(average_precision_score(y[evaluation_idx], evaluation_scores))
                for strict in predictions:
                    threshold = select_alert_threshold(
                        y[threshold_idx], calibration_scores, zero_false_alerts=strict
                    )
                    if threshold is not None:
                        thresholds_found[strict] += 1
                        predictions[strict][evaluation_idx] = evaluation_scores >= threshold
            report[name] = {
                "mean_average_precision_cv": float(np.mean(ap)),
                **{
                    label: {**summarize(y, predictions[strict]), "folds_with_threshold": thresholds_found[strict]}
                    for strict, label in ((False, "target_80"), (True, "target_80_and_zero_false_alerts"))
                },
            }
            print(f"Evaluado: {name}", flush=True)
    print(json.dumps({"n_development": len(y), "n_positive": int(y.sum()), "results": report}, indent=2))


if __name__ == "__main__":
    main()
