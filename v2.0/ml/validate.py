"""Validacion cientifica del bundle para el capitulo de resultados.

Complementa a evaluate.py con la evidencia que una tesis necesita ademas
de las metricas puntuales:

  1. Intervalos de confianza 95% por bootstrap (percentil, 1000 remuestreos
     del holdout) para las metricas de screening.
  2. Analisis de equidad: metricas desglosadas por genero, lengua nativa y
     banda de edad (Nativelang es la feature mas importante del modelo:
     hay que demostrar como se comporta en cada subgrupo).
  3. Sensibilidad al numero de rondas: re-evaluacion del holdout truncado
     a las primeras k rondas (evidencia de que el test completo importa y
     de como degrada el modelo con datos parciales).
  4. Figuras listas para el documento: calibracion, precision-recall con
     el punto de operacion, matriz de confusion, equidad y sensibilidad.

Reconstruye EXACTAMENTE el mismo holdout que train.py (misma semilla y
estratificacion): ninguna metrica se calcula sobre datos de entrenamiento.

Uso:    python validate.py [ruta_del_bundle]
Salida: <bundle>/validation/validation_report.json + figuras PNG (300 dpi)
"""

from __future__ import annotations

import json
import os
import sys
from typing import Dict, List, Optional

import joblib
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from sklearn.calibration import calibration_curve  # noqa: E402
from sklearn.metrics import precision_recall_curve, roc_auc_score  # noqa: E402
from sklearn.model_selection import train_test_split  # noqa: E402

from config import BACKEND_DIR, CONFIG  # noqa: E402
from data import load_dataset  # noqa: E402
from evaluate import classification_report_at_threshold  # noqa: E402

sys.path.insert(0, BACKEND_DIR)
from ml_core.features import (  # noqa: E402
    N_ROUNDS,
    ROUND_METRICS,
    build_feature_frame,
)

N_BOOTSTRAP = 1000
CI_METRICS = ("recall", "specificity", "precision", "npv", "f2",
              "roc_auc", "pr_auc", "brier")
ROUNDS_GRID = (8, 12, 16, 24, 32)
AGE_BANDS = ((7, 9), (10, 12), (13, 17))

# Paleta validada (CVD-safe) para las figuras del documento.
INK = "#0b0b0b"
INK_SOFT = "#52514e"
MUTED = "#898781"
GRID = "#e1e0d9"
BASELINE = "#c3c2b7"
SERIES = ["#2a78d6", "#1baf7a", "#eda100", "#008300"]  # orden fijo
SEQ_CMAP = matplotlib.colors.LinearSegmentedColormap.from_list(
    "seq_blue", ["#cde2fb", "#3987e5", "#0d366b"]
)

plt.rcParams.update({
    "figure.dpi": 110,
    "savefig.dpi": 300,
    "font.size": 10,
    "axes.edgecolor": BASELINE,
    "axes.labelcolor": INK_SOFT,
    "axes.titlecolor": INK,
    "xtick.color": MUTED,
    "ytick.color": MUTED,
    "axes.grid": True,
    "grid.color": GRID,
    "grid.linewidth": 0.7,
    "axes.spines.top": False,
    "axes.spines.right": False,
})


# ----------------------------------------------------------------------
# Datos: el MISMO holdout que train.py
# ----------------------------------------------------------------------

def rebuild_holdout():
    """Reconstruye el split de train.py (misma semilla y estratificacion).

    train_test_split deriva la permutacion de indices solo de n_samples,
    stratify y random_state, asi que pasar X_raw junto a X produce
    exactamente la misma asignacion de filas que en el entrenamiento.
    """
    X_raw, y = load_dataset()
    X = build_feature_frame(X_raw)
    _, X_test, _, raw_test, _, y_test = train_test_split(
        X, X_raw, y,
        test_size=CONFIG.test_size,
        stratify=y,
        random_state=CONFIG.random_seed,
    )
    return (
        X_test.reset_index(drop=True),
        raw_test.reset_index(drop=True),
        y_test.reset_index(drop=True).to_numpy(),
    )


# ----------------------------------------------------------------------
# 1. Bootstrap
# ----------------------------------------------------------------------

def bootstrap_confidence_intervals(
    y: np.ndarray, proba: np.ndarray, threshold: float
) -> Dict[str, Dict[str, float]]:
    """IC 95% (percentil) de las metricas de screening sobre el holdout."""
    rng = np.random.default_rng(CONFIG.random_seed)
    n = len(y)
    samples: Dict[str, List[float]] = {m: [] for m in CI_METRICS}

    for _ in range(N_BOOTSTRAP):
        idx = rng.integers(0, n, n)
        y_b = y[idx]
        # Remuestreo degenerado (una sola clase): no aporta metricas.
        if y_b.sum() in (0, n):
            continue
        report = classification_report_at_threshold(y_b, proba[idx], threshold)
        for metric in CI_METRICS:
            samples[metric].append(report[metric])

    point = classification_report_at_threshold(y, proba, threshold)
    return {
        metric: {
            "point": round(point[metric], 4),
            "ci95_low": round(float(np.percentile(samples[metric], 2.5)), 4),
            "ci95_high": round(float(np.percentile(samples[metric], 97.5)), 4),
        }
        for metric in CI_METRICS
    }


# ----------------------------------------------------------------------
# 2. Equidad por subgrupos
# ----------------------------------------------------------------------

def _group_metrics(
    y: np.ndarray, proba: np.ndarray, mask: np.ndarray, threshold: float
) -> Optional[Dict[str, float]]:
    """Metricas de un subgrupo; None si no hay datos suficientes."""
    n = int(mask.sum())
    y_g, p_g = y[mask], proba[mask]
    n_pos = int(y_g.sum())
    if n < 20 or n_pos == 0 or n_pos == n:
        return None

    report = classification_report_at_threshold(y_g, p_g, threshold)
    return {
        "n": n,
        "n_positivos": n_pos,
        "recall": round(report["recall"], 4),
        "specificity": round(report["specificity"], 4),
        "precision": round(report["precision"], 4),
        "roc_auc": round(float(roc_auc_score(y_g, p_g)), 4),
    }


def fairness_report(
    X_test: pd.DataFrame, y: np.ndarray, proba: np.ndarray, threshold: float
) -> Dict[str, Dict]:
    """Metricas por genero, lengua nativa y banda de edad."""
    gender = X_test["Gender"].to_numpy()
    native = X_test["Nativelang"].to_numpy()
    age = X_test["Age"].to_numpy()

    groups = {
        "genero": {
            "Masculino": gender == 1,
            "Femenino": gender == 0,
        },
        "lengua_nativa": {
            "Nativa: si": native == 1,
            "Nativa: no": native == 0,
        },
        "banda_edad": {
            f"{low}-{high}": (age >= low) & (age <= high)
            for low, high in AGE_BANDS
        },
    }

    return {
        dimension: {
            name: (_group_metrics(y, proba, mask, threshold)
                   or {"n": int(mask.sum()),
                       "nota": "subgrupo insuficiente para metricas fiables"})
            for name, mask in members.items()
        }
        for dimension, members in groups.items()
    }


# ----------------------------------------------------------------------
# 3. Sensibilidad al numero de rondas
# ----------------------------------------------------------------------

def _truncate_rounds(raw: pd.DataFrame, k: int) -> pd.DataFrame:
    """Simula un cribado con solo las primeras k rondas (resto = NaN)."""
    out = raw.copy()
    for i in range(k + 1, N_ROUNDS + 1):
        for metric in ROUND_METRICS:
            out[f"{metric}{i}"] = np.nan
    return out


def rounds_sensitivity(
    pipeline, raw_test: pd.DataFrame, y: np.ndarray, threshold: float
) -> List[Dict[str, float]]:
    """Metricas del holdout truncado a k rondas, para cada k del grid."""
    results = []
    for k in ROUNDS_GRID:
        features = build_feature_frame(_truncate_rounds(raw_test, k))
        proba = pipeline.predict_proba(features)[:, 1]
        report = classification_report_at_threshold(y, proba, threshold)
        results.append({
            "rondas": k,
            "recall": round(report["recall"], 4),
            "specificity": round(report["specificity"], 4),
            "roc_auc": round(report["roc_auc"], 4),
            "pr_auc": round(report["pr_auc"], 4),
        })
    return results


# ----------------------------------------------------------------------
# 4. Figuras
# ----------------------------------------------------------------------

def _save(fig, out_dir: str, name: str) -> str:
    path = os.path.join(out_dir, name)
    fig.savefig(path, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    return name


def fig_calibration(y, proba, brier: float, out_dir: str) -> str:
    frac_pos, mean_pred = calibration_curve(
        y, proba, n_bins=10, strategy="quantile"
    )
    fig, ax = plt.subplots(figsize=(5.2, 4.2))
    ax.plot([0, 1], [0, 1], "--", color=BASELINE, linewidth=1.2,
            label="Calibracion perfecta")
    ax.plot(mean_pred, frac_pos, "-o", color=SERIES[0], linewidth=2,
            markersize=5, label="Modelo (isotonico)")
    ax.set_xlabel("Probabilidad predicha (media por decil)")
    ax.set_ylabel("Frecuencia real de dislexia")
    ax.set_title("Curva de calibracion (holdout)")
    ax.text(0.97, 0.05, f"Brier = {brier:.4f}", transform=ax.transAxes,
            ha="right", color=INK_SOFT)
    ax.legend(frameon=False, loc="upper left")
    return _save(fig, out_dir, "calibracion.png")


def fig_pr_curve(y, proba, threshold: float, out_dir: str) -> str:
    precision, recall, thresholds = precision_recall_curve(y, proba)
    report = classification_report_at_threshold(y, proba, threshold)

    fig, ax = plt.subplots(figsize=(5.2, 4.2))
    ax.plot(recall, precision, color=SERIES[0], linewidth=2,
            label=f"PR-AUC = {report['pr_auc']:.3f}")
    ax.axhline(y.mean(), linestyle="--", color=BASELINE, linewidth=1.2,
               label=f"Azar (prevalencia = {y.mean():.3f})")
    ax.plot(report["recall"], report["precision"], "o", color="#104281",
            markersize=9, markeredgecolor="white", markeredgewidth=1.5,
            zorder=5)
    ax.annotate(
        f"Umbral F2 = {threshold:.3f}\n"
        f"recall {report['recall']:.2f} / prec. {report['precision']:.2f}",
        xy=(report["recall"], report["precision"]),
        xytext=(report["recall"] - 0.05, report["precision"] + 0.12),
        ha="right", color=INK_SOFT, fontsize=9,
    )
    ax.set_xlabel("Recall (sensibilidad)")
    ax.set_ylabel("Precision (VPP)")
    ax.set_title("Curva precision-recall con punto de operacion")
    ax.set_xlim(0, 1.02)
    ax.set_ylim(0, 1.02)
    ax.legend(frameon=False, loc="upper right")
    return _save(fig, out_dir, "precision_recall.png")


def fig_confusion(report: Dict, out_dir: str) -> str:
    cm = report["confusion_matrix"]
    matrix = np.array([
        [cm["true_negatives"], cm["false_positives"]],
        [cm["false_negatives"], cm["true_positives"]],
    ])
    fig, ax = plt.subplots(figsize=(4.6, 4.0))
    ax.imshow(matrix, cmap=SEQ_CMAP)
    ax.grid(False)
    for (i, j), value in np.ndenumerate(matrix):
        share = value / matrix.sum()
        ax.text(j, i, f"{value}\n({share:.1%})", ha="center", va="center",
                color="white" if value > matrix.max() * 0.5 else INK,
                fontsize=11)
    ax.set_xticks([0, 1], ["No dislexia", "Dislexia"])
    ax.set_yticks([0, 1], ["No dislexia", "Dislexia"])
    ax.set_xlabel("Prediccion del modelo")
    ax.set_ylabel("Etiqueta real")
    ax.set_title(f"Matriz de confusion (umbral = {report['threshold']:.3f})")
    return _save(fig, out_dir, "matriz_confusion.png")


def fig_fairness(fairness: Dict, global_recall: float, out_dir: str) -> str:
    labels, recalls, sizes = [], [], []
    for dimension, members in fairness.items():
        for name, metrics in members.items():
            if "recall" in metrics:
                labels.append(f"{name}  (n={metrics['n']})")
                recalls.append(metrics["recall"])
                sizes.append(metrics["n"])

    fig, ax = plt.subplots(figsize=(6.4, 0.55 * len(labels) + 1.4))
    positions = np.arange(len(labels))[::-1]
    ax.barh(positions, recalls, height=0.62, color=SERIES[0])
    ax.axvline(global_recall, linestyle="--", color=BASELINE, linewidth=1.2,
               label=f"Recall global ({global_recall:.2f})")
    ax.legend(frameon=False, loc="lower right", fontsize=8.5)
    for pos, value in zip(positions, recalls):
        ax.text(value + 0.015, pos, f"{value:.2f}", va="center",
                color=INK_SOFT, fontsize=9)
    ax.set_yticks(positions, labels)
    ax.set_xlim(0, 1.05)
    ax.set_xlabel("Recall (sensibilidad) del subgrupo")
    ax.set_title("Equidad: recall por subgrupo demografico")
    ax.grid(axis="y", visible=False)
    return _save(fig, out_dir, "equidad_subgrupos.png")


def fig_sensitivity(sensitivity: List[Dict], out_dir: str) -> str:
    ks = [row["rondas"] for row in sensitivity]
    metrics = [
        ("recall", "Recall"),
        ("specificity", "Especificidad"),
        ("roc_auc", "ROC-AUC"),
        ("pr_auc", "PR-AUC"),
    ]
    # Posiciones de las etiquetas directas: separadas al menos 0.06 en y
    # para que no colisionen cuando los valores finales quedan juntos.
    finals = sorted(
        ((row := [r[key] for r in sensitivity])[-1], key, label, row)
        for (key, label) in metrics
    )
    label_y: Dict[str, float] = {}
    previous = -1.0
    for value, key, _, _ in finals:
        label_y[key] = max(value, previous + 0.06)
        previous = label_y[key]

    fig, ax = plt.subplots(figsize=(5.8, 4.2))
    for (key, label), color in zip(metrics, SERIES):
        values = [row[key] for row in sensitivity]
        ax.plot(ks, values, "-o", color=color, linewidth=2, markersize=5)
        ax.text(ks[-1] + 0.7, label_y[key], label, color=color,
                va="center", fontsize=9)
    ax.set_xticks(ks)
    ax.set_xlim(ks[0] - 1, ks[-1] + 7)
    ax.set_ylim(0, 1.02)
    ax.set_xlabel("Rondas disponibles (primeras k)")
    ax.set_ylabel("Valor de la metrica")
    ax.set_title("Sensibilidad al numero de rondas (holdout truncado)")
    return _save(fig, out_dir, "sensibilidad_rondas.png")


# ----------------------------------------------------------------------
# Main
# ----------------------------------------------------------------------

def main() -> None:
    bundle_dir = sys.argv[1] if len(sys.argv) > 1 else CONFIG.artifacts_dir
    pipeline = joblib.load(os.path.join(bundle_dir, "pipeline.joblib"))
    with open(os.path.join(bundle_dir, "model_card.json"), encoding="utf-8") as f:
        card = json.load(f)
    threshold = float(card["decision_threshold"])

    out_dir = os.path.join(bundle_dir, "validation")
    os.makedirs(out_dir, exist_ok=True)

    print("=" * 72)
    print(f"VALIDACION CIENTIFICA — bundle v{card['version']}")
    print("=" * 72)

    X_test, raw_test, y_test = rebuild_holdout()
    proba = pipeline.predict_proba(X_test)[:, 1]
    report = classification_report_at_threshold(y_test, proba, threshold)

    # Sanity check: el holdout reconstruido debe reproducir el model card.
    delta = abs(report["recall"] - card["test_metrics"]["recall"])
    if delta > 1e-6:
        raise RuntimeError(
            "El holdout reconstruido no coincide con el del entrenamiento "
            f"(recall {report['recall']:.4f} vs card "
            f"{card['test_metrics']['recall']:.4f}). Revisa seed/split."
        )
    print(f"\nHoldout reproducido: n={len(y_test)}, "
          f"positivos={int(y_test.sum())} ({y_test.mean():.1%}) [OK]")

    print(f"\n--- 1. Bootstrap ({N_BOOTSTRAP} remuestreos, IC 95%) ---")
    cis = bootstrap_confidence_intervals(y_test, proba, threshold)
    for metric, values in cis.items():
        print(f"  {metric:12s} {values['point']:.3f} "
              f"[{values['ci95_low']:.3f}, {values['ci95_high']:.3f}]")

    print("\n--- 2. Equidad por subgrupos ---")
    fairness = fairness_report(X_test, y_test, proba, threshold)
    for dimension, members in fairness.items():
        for name, metrics in members.items():
            if "recall" in metrics:
                print(f"  {dimension:14s} {name:14s} n={metrics['n']:<5d} "
                      f"recall={metrics['recall']:.3f} "
                      f"espec.={metrics['specificity']:.3f} "
                      f"AUC={metrics['roc_auc']:.3f}")
            else:
                print(f"  {dimension:14s} {name:14s} n={metrics['n']:<5d} "
                      f"(insuficiente)")

    print("\n--- 3. Sensibilidad al numero de rondas ---")
    sensitivity = rounds_sensitivity(pipeline, raw_test, y_test, threshold)
    for row in sensitivity:
        print(f"  k={row['rondas']:<3d} recall={row['recall']:.3f} "
              f"espec.={row['specificity']:.3f} "
              f"ROC-AUC={row['roc_auc']:.3f} PR-AUC={row['pr_auc']:.3f}")

    print("\n--- 4. Figuras ---")
    figures = [
        fig_calibration(y_test, proba, report["brier"], out_dir),
        fig_pr_curve(y_test, proba, threshold, out_dir),
        fig_confusion(report, out_dir),
        fig_fairness(fairness, report["recall"], out_dir),
        fig_sensitivity(sensitivity, out_dir),
    ]
    for name in figures:
        print(f"  {os.path.join(out_dir, name)}")

    report_path = os.path.join(out_dir, "validation_report.json")
    with open(report_path, "w", encoding="utf-8") as f:
        json.dump(
            {
                "bundle_version": card["version"],
                "n_test": int(len(y_test)),
                "n_test_positivos": int(y_test.sum()),
                "decision_threshold": threshold,
                "bootstrap_n": N_BOOTSTRAP,
                "metricas_ic95": cis,
                "equidad": fairness,
                "sensibilidad_rondas": sensitivity,
                "figuras": figures,
            },
            f,
            indent=2,
            ensure_ascii=False,
        )
    print(f"\nReporte completo: {report_path}")


if __name__ == "__main__":
    main()
