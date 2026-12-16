"""Train on real app screening records and gate export on an external cohort."""

import argparse
import json
import re
import sys
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from scipy.stats import beta
from sklearn.calibration import CalibratedClassifierCV
from sklearn.compose import ColumnTransformer
from sklearn.frozen import FrozenEstimator
from sklearn.impute import SimpleImputer
from sklearn.metrics import precision_recall_curve
from sklearn.model_selection import train_test_split
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.utils.class_weight import compute_sample_weight
from threadpoolctl import threadpool_limits

from config import BACKEND_DIR, CONFIG
from evaluate import classification_report_at_threshold

sys.path.insert(0, BACKEND_DIR)
from ml_core.features import FEATURE_COLUMNS, build_feature_frame, payload_to_row  # noqa: E402
from ml_core.schema import validate_evaluation_payload  # noqa: E402

MODEL_VERSION = "6.0.0"
MIN_PRECISION = 0.80
INPUTS = [c for c in FEATURE_COLUMNS if c not in {
    "rounds_completed", "Gender", "Nativelang", "Otherlang", "Platform",
}]


def load_cohort(path, protocol):
    rows, labels, participants = [], [], set()
    with path.open(encoding="utf-8") as source:
        for line_no, line in enumerate(source, 1):
            if not line.strip():
                continue
            try:
                item = json.loads(line)
                if not isinstance(item, dict) or set(item) != {
                    "participant_id", "protocol_version", "reference_label", "screening",
                }:
                    raise ValueError("campos de registro incorrectos")
                participant = item["participant_id"]
                if (not isinstance(participant, str)
                        or not re.fullmatch(r"[a-z0-9_-]{1,80}", participant)
                        or participant in participants):
                    raise ValueError("código seudónimo inválido o repetido")
                label = item["reference_label"]
                if item["protocol_version"] != protocol or type(label) is not int or label not in (0, 1):
                    raise ValueError("versión del cribado o etiqueta de referencia incorrecta")
                payload = item["screening"]
                if not isinstance(payload, dict) or set(payload) != {"user", "activities"}:
                    raise ValueError("cribado debe contener solo user y activities")
                profile = payload["user"]
                if not isinstance(profile, dict) or set(profile) != {"age", "gender", "native_lang", "other_lang"}:
                    raise ValueError("perfil de cribado inválido o con campos adicionales")
                if type(profile["age"]) is not int or any(
                    type(profile[key]) is not bool for key in ("native_lang", "other_lang")
                ):
                    raise ValueError("edad y campos de idioma inválidos")
                activities = payload["activities"]
                if (not isinstance(activities, list) or len(activities) != 1
                        or not isinstance(activities[0], dict)
                        or set(activities[0]) != {"name", "rounds"}
                        or activities[0]["name"] != "screening_test"):
                    raise ValueError("se requiere una única actividad screening_test")
                raw_rounds = activities[0]["rounds"]
                if not isinstance(raw_rounds, list) or any(
                    not isinstance(rnd, dict) or set(rnd) != {"clicks", "hits", "misses"}
                    for rnd in raw_rounds
                ):
                    raise ValueError("cada ronda debe contener solo clicks, hits y misses")
                user, rounds = validate_evaluation_payload(payload)
                if not 7 <= user["age"] <= 12:
                    raise ValueError("este protocolo se limita a edades de 7 a 12 años")
                for rnd in rounds:
                    clicks, hits, misses = (rnd[key] for key in ("clicks", "hits", "misses"))
                    if not all(value.is_integer() for value in (clicks, hits, misses)) or clicks != hits + misses:
                        raise ValueError("conteos de ronda inválidos")
                if not any(rnd["clicks"] for rnd in rounds):
                    raise ValueError("cribado sin intentos")
                rows.append(payload_to_row(user, rounds, platform=1))
                labels.append(label)
                participants.add(participant)
            except (ValueError, KeyError, TypeError) as error:
                raise ValueError(f"{path.name}, línea {line_no}: registro inválido ({error})") from None
    if set(labels) != {0, 1}:
        raise ValueError(f"{path.name}: se requieren ambas clases")
    return build_feature_frame(pd.DataFrame(rows)), np.array(labels), participants


def require_disjoint(development_ids, external_ids):
    if development_ids & external_ids:
        raise ValueError("Hay participantes compartidos entre desarrollo y validación externa.")


def select_threshold(labels, scores, minimum_recall):
    precision, recall, thresholds = precision_recall_curve(labels, scores)
    valid = np.flatnonzero((precision[:-1] >= MIN_PRECISION) & (recall[:-1] >= minimum_recall))
    best = max(valid, key=lambda i: (recall[i], precision[i]), default=None)
    return float(thresholds[best]) if best is not None else None


def lower_bound(successes, trials):
    # Exact binomial lower bound. Alpha 0.025 per metric, giving at least
    # 95% simultaneous coverage for the two bounds under independent sampling.
    return float(beta.ppf(0.025, successes, trials - successes + 1)) if successes else 0.0


def external_gate(report, minimum_recall):
    counts = report["confusion_matrix"]
    tp, fp, fn = (counts[key] for key in ("true_positives", "false_positives", "false_negatives"))
    precision_lower, recall_lower = lower_bound(tp, tp + fp), lower_bound(tp, tp + fn)
    return {
        "passed": fp == 0 and precision_lower >= MIN_PRECISION and recall_lower >= minimum_recall,
        "precision_minimum": MIN_PRECISION, "recall_minimum": minimum_recall,
        "precision_lower_bound": precision_lower, "recall_lower_bound": recall_lower,
        "max_observed_false_positives": 0,
    }


def fit_candidate(X, y, minimum_recall):
    fit, rest = train_test_split(np.arange(len(y)), test_size=0.4, stratify=y,
                                 random_state=CONFIG.random_seed)
    calibration, threshold = train_test_split(rest, test_size=0.5, stratify=y[rest],
                                               random_state=CONFIG.random_seed)
    if any(len(set(y[idx])) != 2 for idx in (fit, calibration, threshold)):
        raise ValueError("No hay suficientes registros por clase para las tres particiones internas.")
    base = Pipeline([
        ("features", ColumnTransformer([("signals", "passthrough", INPUTS)])),
        ("imputer", SimpleImputer(strategy="median")),
        ("scaler", StandardScaler()),
        ("model", MLPClassifier(hidden_layer_sizes=(32, 16), alpha=0.1, max_iter=600,
                                random_state=CONFIG.random_seed)),
    ])
    base.fit(X.iloc[fit], y[fit], model__sample_weight=compute_sample_weight("balanced", y[fit]))
    model = CalibratedClassifierCV(FrozenEstimator(base), method="sigmoid")
    model.fit(X.iloc[calibration], y[calibration])
    threshold_scores = model.predict_proba(X.iloc[threshold])[:, 1]
    return model, select_threshold(y[threshold], threshold_scores, minimum_recall)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--development", type=Path, required=True)
    parser.add_argument("--external", type=Path, required=True)
    parser.add_argument("--protocol", required=True)
    parser.add_argument("--min-recall", type=float, required=True)
    parser.add_argument("--output", type=Path, required=True, help="nuevo directorio para el candidato")
    args = parser.parse_args()
    if not 0 < args.min_recall < 1 or not args.protocol.strip() or args.output.exists():
        parser.error("indica un protocolo, sensibilidad entre 0 y 1 y un directorio de salida nuevo")
    try:
        X, y, ids = load_cohort(args.development, args.protocol)
        X_external, y_external, external_ids = load_cohort(args.external, args.protocol)
        require_disjoint(ids, external_ids)
        with threadpool_limits(limits=1):
            model, cut = fit_candidate(X, y, args.min_recall)
            if cut is None:
                print(json.dumps({"status": "rejected", "reason": "no_development_threshold"}))
                return 2
            scores = model.predict_proba(X_external)[:, 1]
    except (OSError, ValueError) as error:
        parser.error(str(error))

    metrics = classification_report_at_threshold(y_external, scores, cut)
    gate = external_gate(metrics, args.min_recall)
    card = {
        "version": MODEL_VERSION, "model_type": "mobile_mlp_sigmoid_calibrated",
        "protocol_version": args.protocol, "feature_columns": FEATURE_COLUMNS,
        "selected_features": INPUTS, "decision_threshold": cut,
        "risk_bands": {"low_upper": cut / 2, "medium_upper": cut},
        "test_metrics": metrics, "external_gate": gate,
        "dataset": {"n_development": len(y), "n_external": len(y_external)},
        "ood_ranges": {"Age": [7, 12]},
        "limitations": "Candidato de cribado; no diagnostica dislexia ni garantiza cero falsas alertas futuras.",
    }
    print(json.dumps(card, indent=2, ensure_ascii=False))
    if not gate["passed"]:
        return 2
    args.output.mkdir(parents=True)
    joblib.dump(model, args.output / "pipeline.joblib", compress=3)
    (args.output / "model_card.json").write_text(json.dumps(card, indent=2, ensure_ascii=False), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
