"""Entrenamiento del modelo de screening de dislexia.

Flujo (sin fugas de datos):
  1. Carga y limpieza (data.py) + feature engineering canonico (ml_core).
  2. Split estratificado train/test. El test NO se toca hasta el final.
  3. Comparacion de 4 candidatos con RandomizedSearchCV (5-fold, PR-AUC):
     LogisticRegression / RandomForest / HistGradientBoosting / XGBoost.
  4. Calibracion isotonica del ganador (CV interno sobre train).
  5. Seleccion de umbral con probabilidades out-of-fold: se maximiza F2
     (recall pesa 4x precision: en screening un falso negativo es un nino
     sin ayuda; un falso positivo es una consulta extra).
  6. Ajuste final sobre todo el train y evaluacion UNICA sobre test.
  7. Exporta bundle versionado: pipeline.joblib + model_card.json.

Uso:  python train.py
"""

from __future__ import annotations

import json
import os
import sys
from datetime import datetime, timezone

import joblib
import numpy as np
import pandas as pd
import sklearn
import xgboost
from scipy.stats import loguniform, randint, uniform
from sklearn.calibration import CalibratedClassifierCV
from sklearn.ensemble import HistGradientBoostingClassifier, RandomForestClassifier
from sklearn.impute import SimpleImputer
from sklearn.inspection import permutation_importance
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import precision_recall_curve
from sklearn.model_selection import (
    RandomizedSearchCV,
    StratifiedKFold,
    cross_val_predict,
    train_test_split,
)
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from xgboost import XGBClassifier

from config import BACKEND_DIR, CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold, print_report

sys.path.insert(0, BACKEND_DIR)
from ml_core.features import FEATURE_COLUMNS, build_feature_frame  # noqa: E402


def build_candidates(pos_weight: float, seed: int) -> dict:
    """Candidatos con su espacio de busqueda de hiperparametros."""
    return {
        "logistic_regression": {
            "estimator": Pipeline([
                ("imputer", SimpleImputer(strategy="median")),
                ("scaler", StandardScaler()),
                ("model", LogisticRegression(
                    class_weight="balanced", max_iter=4000, random_state=seed,
                )),
            ]),
            "params": {
                "model__C": loguniform(1e-3, 10),
            },
        },
        "random_forest": {
            "estimator": Pipeline([
                ("imputer", SimpleImputer(strategy="median")),
                ("model", RandomForestClassifier(
                    n_estimators=300,
                    class_weight="balanced_subsample",
                    random_state=seed,
                    n_jobs=-1,
                )),
            ]),
            "params": {
                "model__max_depth": randint(4, 16),
                "model__min_samples_leaf": randint(2, 20),
                "model__max_features": uniform(0.1, 0.5),
            },
        },
        # HGB y XGB manejan NaN nativamente: la ausencia de rondas es
        # informativa y no se imputa.
        "hist_gradient_boosting": {
            "estimator": Pipeline([
                ("model", HistGradientBoostingClassifier(
                    class_weight="balanced", random_state=seed,
                )),
            ]),
            "params": {
                "model__learning_rate": loguniform(0.01, 0.3),
                "model__max_depth": randint(3, 10),
                "model__max_leaf_nodes": randint(15, 63),
                "model__min_samples_leaf": randint(10, 60),
                "model__l2_regularization": loguniform(1e-3, 10),
            },
        },
        "xgboost": {
            "estimator": Pipeline([
                ("model", XGBClassifier(
                    n_estimators=400,
                    tree_method="hist",
                    scale_pos_weight=pos_weight,
                    random_state=seed,
                    eval_metric="aucpr",
                    n_jobs=-1,
                )),
            ]),
            "params": {
                "model__learning_rate": loguniform(0.01, 0.3),
                "model__max_depth": randint(3, 8),
                "model__min_child_weight": randint(1, 10),
                "model__subsample": uniform(0.6, 0.4),
                "model__colsample_bytree": uniform(0.5, 0.5),
                "model__reg_lambda": loguniform(0.1, 10),
                "model__gamma": loguniform(1e-3, 1),
            },
        },
    }


def select_thresholds(y_true: np.ndarray, oof_proba: np.ndarray) -> dict:
    """Umbral de decision (max F2) + bandas de riesgo desde OOF."""
    precision, recall, thresholds = precision_recall_curve(y_true, oof_proba)
    # precision/recall tienen len = len(thresholds)+1; alinear.
    precision, recall = precision[:-1], recall[:-1]

    beta2 = CONFIG.threshold_beta ** 2
    f_beta = (1 + beta2) * precision * recall / np.maximum(
        beta2 * precision + recall, 1e-12
    )
    best_idx = int(np.argmax(f_beta))
    decision = float(thresholds[best_idx])

    # Banda baja: umbral mas alto que aun retiene `low_band_recall`.
    low_candidates = thresholds[recall >= CONFIG.low_band_recall]
    low_upper = float(low_candidates.max()) if len(low_candidates) else decision / 2

    # Banda alta: umbral mas bajo con precision >= high_band_precision.
    high_candidates = thresholds[precision >= CONFIG.high_band_precision]
    medium_upper = (
        float(high_candidates.min()) if len(high_candidates) else decision * 1.5
    )

    # Coherencia: Bajo < decision <= Alto.
    low_upper = min(low_upper, decision)
    medium_upper = max(medium_upper, decision)

    return {
        "decision_threshold": round(decision, 4),
        "risk_bands": {
            "low_upper": round(low_upper, 4),
            "medium_upper": round(min(medium_upper, 0.99), 4),
        },
        "oof_f2_at_decision": round(float(f_beta[best_idx]), 4),
        "oof_recall_at_decision": round(float(recall[best_idx]), 4),
        "oof_precision_at_decision": round(float(precision[best_idx]), 4),
    }


def main() -> None:
    seed = CONFIG.random_seed
    print("=" * 72)
    print("ENTRENAMIENTO MODELO DISLEXIA v" + CONFIG.model_version)
    print("=" * 72)

    # ---- 1. Datos y features -----------------------------------------
    X_raw, y = load_dataset()
    X = build_feature_frame(X_raw)
    print(f"\nDataset: {len(X)} muestras | {X.shape[1]} features | "
          f"positivos: {int(y.sum())} ({y.mean():.1%})")

    # ---- 2. Split unico ------------------------------------------------
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=CONFIG.test_size, stratify=y, random_state=seed
    )
    pos_weight = float((y_train == 0).sum() / max((y_train == 1).sum(), 1))
    print(f"Train: {len(X_train)} | Test (holdout): {len(X_test)} | "
          f"scale_pos_weight: {pos_weight:.2f}")

    # ---- 3. Comparacion de candidatos ----------------------------------
    cv = StratifiedKFold(n_splits=CONFIG.cv_folds, shuffle=True, random_state=seed)
    results = {}
    print("\n--- Busqueda de hiperparametros (scoring: PR-AUC, 5-fold) ---")
    for name, spec in build_candidates(pos_weight, seed).items():
        search = RandomizedSearchCV(
            spec["estimator"],
            spec["params"],
            n_iter=CONFIG.search_iterations,
            scoring="average_precision",
            cv=cv,
            random_state=seed,
            n_jobs=-1,
            refit=True,
        )
        search.fit(X_train, y_train)
        results[name] = search
        print(f"  {name:26s} PR-AUC(cv) = {search.best_score_:.4f}")

    best_name = max(results, key=lambda k: results[k].best_score_)
    best_estimator = results[best_name].best_estimator_
    print(f"\n>> Ganador: {best_name} "
          f"(PR-AUC cv = {results[best_name].best_score_:.4f})")
    print(f"   Hiperparametros: {results[best_name].best_params_}")

    # ---- 4-5. Calibracion + umbral con OOF ------------------------------
    print("\n--- Calibracion isotonica + seleccion de umbral (OOF) ---")
    calibrated = CalibratedClassifierCV(best_estimator, method="isotonic", cv=cv)
    oof_proba = cross_val_predict(
        calibrated, X_train, y_train, cv=cv, method="predict_proba", n_jobs=-1
    )[:, 1]
    thresholds = select_thresholds(y_train.to_numpy(), oof_proba)
    print(f"  Umbral F2-optimo: {thresholds['decision_threshold']:.3f} "
          f"(recall OOF {thresholds['oof_recall_at_decision']:.2f}, "
          f"precision OOF {thresholds['oof_precision_at_decision']:.2f})")
    print(f"  Bandas de riesgo: Bajo < {thresholds['risk_bands']['low_upper']:.3f} "
          f"<= Medio < {thresholds['risk_bands']['medium_upper']:.3f} <= Alto")

    # ---- 6. Ajuste final + evaluacion unica en holdout ------------------
    calibrated.fit(X_train, y_train)
    test_proba = calibrated.predict_proba(X_test)[:, 1]
    test_report = classification_report_at_threshold(
        y_test.to_numpy(), test_proba, thresholds["decision_threshold"]
    )
    print_report("EVALUACION FINAL (holdout nunca visto)", test_report)

    # Importancia por permutacion (explicabilidad global honesta).
    print("\n--- Importancia por permutacion (top 15, PR-AUC en holdout) ---")
    perm = permutation_importance(
        calibrated, X_test, y_test, scoring="average_precision",
        n_repeats=3, random_state=seed, n_jobs=-1,
    )
    order = np.argsort(perm.importances_mean)[::-1][:15]
    top_features = [
        {"feature": FEATURE_COLUMNS[i],
         "importance": round(float(perm.importances_mean[i]), 5)}
        for i in order
    ]
    for item in top_features:
        print(f"  {item['feature']:28s} {item['importance']:+.5f}")

    # ---- 7. Exportar bundle versionado ----------------------------------
    os.makedirs(CONFIG.artifacts_dir, exist_ok=True)
    joblib.dump(calibrated, os.path.join(CONFIG.artifacts_dir, "pipeline.joblib"))

    cv_comparison = {
        name: {
            "pr_auc_cv": round(float(search.best_score_), 4),
            "best_params": {k: (round(v, 5) if isinstance(v, float) else int(v))
                            for k, v in search.best_params_.items()},
        }
        for name, search in results.items()
    }

    # Rangos de entrenamiento para deteccion de out-of-distribution en
    # inferencia: si un perfil cae fuera de estos rangos, el backend degrada
    # la confianza y lo advierte (el modelo no puede extrapolar).
    ood_features = [
        "accuracy_mean", "global_accuracy", "accuracy_std",
        "perfect_rounds", "low_accuracy_rounds", "Age",
    ]
    ood_ranges = {
        f: [float(np.nanpercentile(X_train[f], 1)),
            float(np.nanpercentile(X_train[f], 99))]
        for f in ood_features
    }

    model_card = {
        "version": CONFIG.model_version,
        "model_type": f"{best_name}_isotonic_calibrated",
        "created_at": datetime.now(timezone.utc).isoformat(),
        "description": (
            "Screening de riesgo de dislexia a partir de metricas de "
            "desempeno en juegos (dataset Dytective). La probabilidad es "
            "calibrada; el umbral maximiza F2 (prioriza recall)."
        ),
        "decision_threshold": thresholds["decision_threshold"],
        "risk_bands": thresholds["risk_bands"],
        "threshold_selection": {
            "criterion": f"F-beta (beta={CONFIG.threshold_beta}) sobre OOF",
            "oof_recall": thresholds["oof_recall_at_decision"],
            "oof_precision": thresholds["oof_precision_at_decision"],
        },
        "test_metrics": test_report,
        "ood_ranges": ood_ranges,
        "cv_comparison": cv_comparison,
        "top_features": top_features,
        "dataset": {
            "sources": [CONFIG.desktop_csv, CONFIG.tablet_csv],
            "n_samples": int(len(X)),
            "n_train": int(len(X_train)),
            "n_test": int(len(X_test)),
            "positive_rate": round(float(y.mean()), 4),
        },
        "feature_columns": FEATURE_COLUMNS,
        "environment": {
            "python": sys.version.split()[0],
            "scikit_learn": sklearn.__version__,
            "xgboost": xgboost.__version__,
            "pandas": pd.__version__,
        },
        "limitations": (
            "Entrenado con datos Dytective (edades 7-17, tareas de escritorio "
            "y tablet). Las actividades de la app son analogas pero no "
            "identicas: el resultado es un cribado orientativo, no un "
            "diagnostico. Reentrenar con datos propios cuando existan."
        ),
    }
    card_path = os.path.join(CONFIG.artifacts_dir, "model_card.json")
    with open(card_path, "w", encoding="utf-8") as f:
        json.dump(model_card, f, indent=2, ensure_ascii=False)

    print(f"\nArtefactos exportados a: {CONFIG.artifacts_dir}")
    print("  - pipeline.joblib")
    print("  - model_card.json")
    print("\nENTRENAMIENTO COMPLETADO")


if __name__ == "__main__":
    main()
