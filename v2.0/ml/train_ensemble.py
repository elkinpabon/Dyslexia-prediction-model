"""Entrena la versión 5.3.0: redes y árboles monótonos con acierto por habilidad.

La app y la base de datos no cambian: el servicio calcula las variables nuevas
con las mismas 32 rondas que ya recibe.

Uso (desde v2.0):
    python ml/train_ensemble.py --compare   # validación anidada frente a la 5.0.0
    python ml/train_ensemble.py --export    # entrena y exporta el artefacto

La comparación solo usa la partición de desarrollo. En cada pliegue externo, el
umbral se elige con predicciones internas, sin ver las filas que se evalúan.
"""

from __future__ import annotations

import argparse
import json
import warnings
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
import sklearn
from joblib import Parallel, delayed
from sklearn.calibration import CalibratedClassifierCV
from sklearn.metrics import average_precision_score, precision_recall_curve, roc_auc_score
from sklearn.model_selection import StratifiedKFold, train_test_split
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold
from train_mlp import FEATURE_COLUMNS, build_feature_frame, fit_calibrated, folds

from ml_core.features import DYTECTIVE_SKILLS, SKILL_FEATURE_COLUMNS, build_skill_frame
from ml_core.screening_model import ScreeningClassifier

VERSION = "5.3.0"
TARGET_RECALL = 0.80
LOW_BAND_RECALL = 0.90
REPEATS = 3
RESULTS = Path(__file__).with_name("ensemble_results.json")


def fit_ensemble(X, y):
    """Ajusta el clasificador combinado y calibra su salida."""
    model = CalibratedClassifierCV(ScreeningClassifier(), method="sigmoid", cv=folds(), ensemble=False)
    # Los pesos de clase se aplican dentro; la calibración conserva la prevalencia.
    return model.fit(X, y)


def fit_reference(X, y):
    return fit_calibrated(X, y)[0]


RECIPES = {"5.0.0": (fit_reference, FEATURE_COLUMNS), VERSION: (fit_ensemble, SKILL_FEATURE_COLUMNS)}


def app_population(X):
    """Registros con el mismo formato y edad que los de la app."""
    return ((X["Platform"] == 1) & X["Age"].between(7, 12)).to_numpy()


def threshold_for_recall(y, scores, minimum):
    """Mayor umbral que conserva la sensibilidad pedida: el de menos falsas alertas."""
    _, recall, thresholds = precision_recall_curve(y, scores)
    return float(thresholds[np.flatnonzero(recall[:-1] >= minimum)[-1]])


def threshold_max_f2(y, scores):
    """Criterio con el que se fijó el umbral de la 5.0.0."""
    precision, recall, thresholds = precision_recall_curve(y, scores)
    precision, recall = precision[:-1], recall[:-1]
    return float(thresholds[np.argmax(5 * precision * recall / np.maximum(4 * precision + recall, 1e-12))])


def candidate_cuts(y, scores, app):
    return {
        "max_f2": threshold_max_f2(y, scores),
        "global_80": threshold_for_recall(y, scores, 0.80),
        "global_85": threshold_for_recall(y, scores, 0.85),
        "app_80": threshold_for_recall(y[app], scores[app], 0.80),
        "app_85": threshold_for_recall(y[app], scores[app], 0.85),
    }


def fold_scores(X, y, recipe, fit, predict):
    with threadpool_limits(limits=1), warnings.catch_warnings():
        warnings.simplefilter("ignore")
        train, columns = RECIPES[recipe]
        return train(X[columns].iloc[fit], y[fit]).predict_proba(X[columns].iloc[predict])[:, 1]


def strata(X, y):
    return 2 * app_population(X) + y


def nested_compare(X, y, jobs):
    """Validación cruzada anidada y repetida, con las mismas particiones para todos."""
    app = app_population(X)
    groups = {"todos": np.ones(len(y), bool), "7_12": X["Age"].between(7, 12).to_numpy(), "tablet_7_12": app}
    tasks = []
    for repeat in range(REPEATS):
        outer = StratifiedKFold(5, shuffle=True, random_state=700 + repeat).split(X, strata(X, y))
        for k, (dev, val) in enumerate(outer):
            inner = StratifiedKFold(5, shuffle=True, random_state=900 + repeat)
            for recipe in RECIPES:
                tasks.append((repeat, k, recipe, "outer", dev, val))
                for fit, held in inner.split(X.iloc[dev], strata(X, y)[dev]):
                    tasks.append((repeat, k, recipe, "inner", dev[fit], dev[held]))
    outputs = Parallel(n_jobs=jobs)(
        delayed(fold_scores)(X, y, recipe, fit, predict) for _, _, recipe, _, fit, predict in tasks)

    inner_scores, outer_scores = {}, {}
    for (repeat, k, recipe, level, _, predict), scores in zip(tasks, outputs):
        if level == "inner":
            inner_scores.setdefault((repeat, k, recipe), np.full(len(y), np.nan))[predict] = scores
        else:
            outer_scores[repeat, k, recipe] = (predict, scores)

    predictions, alerts = {}, {}
    for (repeat, k, recipe), scores in inner_scores.items():
        known = ~np.isnan(scores)
        cuts = candidate_cuts(y[known], scores[known], app[known])
        held, held_scores = outer_scores[repeat, k, recipe]
        predictions.setdefault(recipe, np.zeros((REPEATS, len(y))))[repeat, held] = held_scores
        for rule, cut in cuts.items():
            alerts.setdefault((recipe, rule), np.zeros((REPEATS, len(y)), bool))[repeat, held] = held_scores >= cut
    return groups, predictions, alerts


def rates(y, flags):
    """Sensibilidad, especificidad y precisión medias de las repeticiones."""
    tp, fp = (flags & (y == 1)).sum(1), (flags & (y == 0)).sum(1)
    return np.array([np.mean(tp / (y == 1).sum()), np.mean(fp / (y == 0).sum()) * -1 + 1,
                     np.mean(tp / np.maximum(tp + fp, 1))])


def summarize(y, groups, predictions, alerts, samples=1000):
    rng = np.random.default_rng(CONFIG.random_seed)
    report = {}
    for group, mask in groups.items():
        truth = y[mask]
        positives, negatives = np.flatnonzero(truth == 1), np.flatnonzero(truth == 0)
        draws = [np.r_[rng.choice(positives, len(positives)), rng.choice(negatives, len(negatives))]
                 for _ in range(samples)]
        interval = lambda values: [round(float(v), 4) for v in np.percentile(values, [2.5, 97.5])]
        section = {"n": int(mask.sum()), "positivos": int(truth.sum()), "recetas": {}}
        auc = {}
        for recipe, scores in predictions.items():
            s = scores[:, mask]
            auc[recipe] = np.array([np.mean([roc_auc_score(truth[d], row[d]) for row in s]) for d in draws[:300]])
            section["recetas"][recipe] = {
                "roc_auc": round(float(np.mean([roc_auc_score(truth, row) for row in s])), 4),
                "roc_auc_ic95": interval(auc[recipe]),
                "pr_auc": round(float(np.mean([average_precision_score(truth, row) for row in s])), 4),
                "umbrales": {},
            }
        difference = auc[VERSION] - auc["5.0.0"]
        section["diferencia_roc_auc_ic95"] = interval(difference)
        for (recipe, rule), flags in alerts.items():
            f = flags[:, mask]
            boot = np.array([rates(truth[d], f[:, d]) for d in draws])
            section["recetas"][recipe]["umbrales"][rule] = {
                name: {"valor": round(float(value), 4), "ic95": interval(boot[:, i])}
                for i, (name, value) in enumerate(zip(("sensibilidad", "especificidad", "precision"), rates(truth, f)))}
        report[group] = section
    return report


def development_split():
    raw, labels = load_dataset()
    features = build_feature_frame(raw).join(build_skill_frame(raw, DYTECTIVE_SKILLS))
    return train_test_split(features[SKILL_FEATURE_COLUMNS], labels.to_numpy(), stratify=labels,
                            test_size=CONFIG.test_size, random_state=CONFIG.random_seed)


def compare(jobs):
    X, _, y, _ = development_split()
    X = X.reset_index(drop=True)
    report = summarize(y, *nested_compare(X, y, jobs))
    RESULTS.write_text(json.dumps({
        "protocolo": f"Validación anidada 5x5, {REPEATS} repeticiones, solo partición de desarrollo",
        "grupos": report}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    for group, section in report.items():
        print(f"\n{group}: n={section['n']}, positivos={section['positivos']}, "
              f"IC95 de la diferencia de ROC={section['diferencia_roc_auc_ic95']}")
        for recipe, values in section["recetas"].items():
            print(f"  {recipe}: ROC {values['roc_auc']} {values['roc_auc_ic95']}  PR {values['pr_auc']}")
            for rule, metric in values["umbrales"].items():
                print(f"    {rule:10s}" + "  ".join(
                    f"{name[:5]} {m['valor']:.3f} {m['ic95']}" for name, m in metric.items()))


def export(jobs):
    X, X_test, y, y_test = development_split()
    app = app_population(X)
    parts = list(StratifiedKFold(5, shuffle=True, random_state=CONFIG.random_seed).split(X, strata(X, y)))
    oof = np.empty(len(y))
    for (_, held), scores in zip(parts, Parallel(n_jobs=jobs)(
            delayed(fold_scores)(X, y, VERSION, fit, held) for fit, held in parts)):
        oof[held] = scores
    # La app siempre es tablet y de 7 a 12 años: el umbral se fija en esa población.
    decision = threshold_for_recall(y[app], oof[app], TARGET_RECALL)
    low = min(threshold_for_recall(y[app], oof[app], LOW_BAND_RECALL), decision)
    with threadpool_limits(limits=1):
        model = fit_ensemble(X, y)
        scores = model.predict_proba(X_test)[:, 1]

    root = Path(CONFIG.artifacts_root)
    reference = json.loads((root / "v5.0.0" / "model_card.json").read_text(encoding="utf-8"))
    test_app = app_population(X_test)
    card = {
        "version": VERSION, "model_type": "mlp_monotone_trees_sigmoid_calibrated",
        "created_at": datetime.now(timezone.utc).isoformat(),
        "description": "Redes neuronales y árboles monótonos para cribado orientativo de riesgo de dislexia.",
        "feature_columns": SKILL_FEATURE_COLUMNS,
        "decision_threshold": round(decision, 4),
        "risk_bands": {"low_upper": round(low, 4), "medium_upper": reference["risk_bands"]["medium_upper"]},
        "threshold_selection": {
            "criterion": f"Mayor umbral con sensibilidad fuera de pliegue >= {TARGET_RECALL} en tablet de 7 a 12 años",
            "oof": classification_report_at_threshold(y, oof, round(decision, 4)),
            "oof_tablet_7_12": classification_report_at_threshold(y[app], oof[app], round(decision, 4)),
        },
        "test_metrics": classification_report_at_threshold(y_test, scores, round(decision, 4)),
        "test_metrics_tablet_7_12": classification_report_at_threshold(
            y_test[test_app], scores[test_app], round(decision, 4)),
        "ood_ranges": reference["ood_ranges"],
        "training": {
            **ScreeningClassifier().get_params(),
            "class_balance": "pesos inversos a la frecuencia", "calibration": "sigmoide sin ponderar",
            "scikit_learn": sklearn.__version__,
        },
        "dataset": {**reference["dataset"], "n_threshold_population": int(app.sum())},
        "limitations": (
            "La partición de prueba Dytective ya se había consultado en versiones anteriores: la estimación "
            "principal es la validación anidada (ml/ensemble_results.json). Las tareas de la app no son "
            "idénticas. No es diagnóstico ni evidencia de validación clínica."),
    }
    output = root / f"v{VERSION}"
    output.mkdir(exist_ok=True)
    joblib.dump(model, output / "pipeline.joblib", compress=3)
    (output / "model_card.json").write_text(
        json.dumps(card, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({k: card[k] for k in (
        "decision_threshold", "risk_bands", "threshold_selection", "test_metrics", "test_metrics_tablet_7_12")}, indent=1))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--compare", action="store_true")
    parser.add_argument("--export", action="store_true")
    parser.add_argument("--jobs", type=int, default=-2)
    args = parser.parse_args()
    if not (args.compare or args.export):
        parser.error("indica --compare, --export o ambos")
    if args.compare:
        compare(args.jobs)
    if args.export:
        export(args.jobs)


if __name__ == "__main__":
    main()
