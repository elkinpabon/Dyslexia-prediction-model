"""Entrena y compara una red neuronal sin modificar el bundle de referencia.

Uso: python ml/train_mlp.py (desde v2.0).
"""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

import joblib
import sklearn
from sklearn.calibration import CalibratedClassifierCV
from sklearn.impute import SimpleImputer
from sklearn.model_selection import GridSearchCV, StratifiedKFold, train_test_split
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.utils.class_weight import compute_sample_weight
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold, print_report
from train import FEATURE_COLUMNS, build_feature_frame, select_thresholds

MODEL_VERSION = "5.0.0"
MODEL_TYPE = "mlp_sigmoid_calibrated"
BASELINE_VERSION = "4.2.0"


def folds() -> StratifiedKFold:
    return StratifiedKFold(
        n_splits=CONFIG.cv_folds, shuffle=True, random_state=CONFIG.random_seed
    )


def fit_calibrated(X, y):
    # Los pesos solo se pasan a la red. La calibracion conserva la
    # prevalencia observada; no son pesos para el calibrador ni para scoring.
    weights = compute_sample_weight("balanced", y)
    pipeline = Pipeline([
        ("imputer", SimpleImputer(strategy="median")),
        ("scaler", StandardScaler()),
        ("model", MLPClassifier(
            activation="relu", solver="adam", early_stopping=True,
            max_iter=300, n_iter_no_change=20, random_state=CONFIG.random_seed,
        )),
    ])
    search = GridSearchCV(
        pipeline,
        {"model__hidden_layer_sizes": [(16,), (32, 16)],
         "model__alpha": [0.01, 0.1]},
        scoring="average_precision", cv=folds(), refit=False, error_score="raise",
    )
    search.fit(X, y, model__sample_weight=weights)
    calibrated = CalibratedClassifierCV(
        pipeline.set_params(**search.best_params_), method="sigmoid",
        cv=folds(), ensemble=False,
    )
    calibrated.fit(X, y, model__sample_weight=weights)
    return calibrated, search


def main() -> None:
    X_raw, y = load_dataset()
    X = build_feature_frame(X_raw)
    X_train, X_test, y_train, y_test = train_test_split(
        X, y.to_numpy(), test_size=CONFIG.test_size, stratify=y,
        random_state=CONFIG.random_seed,
    )

    # La busqueda y calibracion se repiten dentro de cada fold externo.
    # Ninguna fila usada para elegir umbrales participa en su propia prediccion.
    oof_proba = y_train.astype(float)
    with threadpool_limits(limits=1):
        for i, (fit_idx, val_idx) in enumerate(folds().split(X_train, y_train), 1):
            fold_model, _ = fit_calibrated(X_train.iloc[fit_idx], y_train[fit_idx])
            oof_proba[val_idx] = fold_model.predict_proba(X_train.iloc[val_idx])[:, 1]
            print(f"OOF: fold {i}/{CONFIG.cv_folds}", flush=True)
        thresholds = select_thresholds(y_train, oof_proba)
        model, search = fit_calibrated(X_train, y_train)
        proba = model.predict_proba(X_test)[:, 1]

    report = classification_report_at_threshold(
        y_test, proba, thresholds["decision_threshold"]
    )
    baseline_dir = Path(CONFIG.artifacts_root) / f"v{BASELINE_VERSION}"
    baseline_card = json.loads((baseline_dir / "model_card.json").read_text(encoding="utf-8"))
    baseline = joblib.load(baseline_dir / "pipeline.joblib")
    baseline_report = classification_report_at_threshold(
        y_test, baseline.predict_proba(X_test)[:, 1], baseline_card["decision_threshold"]
    )
    print_report(f"HistGradientBoosting v{BASELINE_VERSION} (umbral global)", baseline_report)
    print_report(f"Red neuronal v{MODEL_VERSION} (umbral global)", report)

    support_features = (
        "accuracy_mean", "global_accuracy", "accuracy_std", "perfect_rounds",
        "low_accuracy_rounds",
    )
    card = {
        "version": MODEL_VERSION,
        "model_type": MODEL_TYPE,
        "created_at": datetime.now(timezone.utc).isoformat(),
        "description": "Red neuronal tabular para cribado orientativo de riesgo de dislexia.",
        "feature_columns": FEATURE_COLUMNS,
        "decision_threshold": thresholds["decision_threshold"],
        "risk_bands": thresholds["risk_bands"],
        "threshold_selection": {
            "criterion": "Maximo F2 sobre predicciones fuera de fold (CV anidada)",
            "oof_recall": thresholds["oof_recall_at_decision"],
            "oof_precision": thresholds["oof_precision_at_decision"],
        },
        "test_metrics": report,
        "baseline_comparison": {"version": BASELINE_VERSION, "test_metrics": baseline_report},
        "test_by_native_language": {
            str(group): classification_report_at_threshold(
                y_test[mask], proba[mask], thresholds["decision_threshold"]
            )
            for group in (0, 1)
            for mask in [X_test["Nativelang"].to_numpy() == group]
        },
        "ood_ranges": {
            **{f: X_train[f].quantile([0.01, 0.99]).tolist() for f in support_features},
            "Age": [float(X_train["Age"].min()), float(X_train["Age"].max())],
        },
        "training": {
            "best_params": search.best_params_,
            "best_average_precision_cv": float(search.best_score_),
            "preprocessing": "imputacion por mediana y escalado estandar",
            "class_balance": "pesos inversos a la frecuencia en el entrenamiento de la red",
            "calibration": "sigmoide sobre predicciones fuera de fold sin ponderar",
            "seed": CONFIG.random_seed,
            "cv_folds": CONFIG.cv_folds,
            "scikit_learn": sklearn.__version__,
        },
        "dataset": {
            "sources": [CONFIG.desktop_csv, CONFIG.tablet_csv],
            "n_samples": len(X), "n_train": len(X_train), "n_test": len(X_test),
            "positive_rate": float(y.mean()),
        },
        "limitations": (
            "Holdout interno Dytective; las tareas de la app no son identicas. "
            "No es diagnostico ni evidencia de validacion clinica en tablet."
        ),
    }

    output = Path(CONFIG.artifacts_root) / f"v{MODEL_VERSION}"
    output.mkdir(parents=True, exist_ok=True)
    joblib.dump(model, output / "pipeline.joblib", compress=3)
    (output / "model_card.json").write_text(
        json.dumps(card, indent=2, ensure_ascii=False, allow_nan=False) + "\n", encoding="utf-8"
    )
    print(f"Bundle neuronal exportado: {output}")


if __name__ == "__main__":
    main()
