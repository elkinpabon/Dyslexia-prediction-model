"""Mitigacion de la disparidad por lengua nativa: umbral por subgrupo.

Diagnostico (ver validate.py): con el umbral global F2 el modelo detecta al
78% de los ninos dislexicos con lengua nativa pero solo al 27% de los no
nativos. La causa es la tasa base: la prevalencia en no nativos es ~4%
frente a ~18% en nativos, asi que sus probabilidades calibradas casi nunca
cruzan el umbral global.

Mitigacion (igualdad de oportunidad): se selecciona un umbral de decision
POR SUBGRUPO (Nativelang) sobre predicciones out-of-fold del train, con el
criterio "recall del grupo >= objetivo" y, dentro de esa restriccion, el
umbral mas alto posible (maxima especificidad). El objetivo es el recall
OOF del umbral global, de modo que ambos grupos retengan la misma
sensibilidad: un nino dislexico sin detectar cuesta lo mismo sea cual sea
su lengua. El holdout no participa en la seleccion: solo se usa una vez
para medir el efecto. El resultado se escribe en el model card
(`subgroup_thresholds`) y el servicio de inferencia lo aplica en runtime.

Nota metodologica: maximizar F2 dentro de cada grupo NO corrige la
disparidad (se verifico: el umbral apenas se mueve), porque F2 pondera la
precision y la prevalencia del grupo no nativo es ~4x menor.

Uso:    python fairness.py [ruta_del_bundle]
Salida: model_card.json actualizado + validation/equidad_mitigada.png
"""

from __future__ import annotations

import json
import os
import sys
from typing import Dict

import joblib
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from sklearn.base import clone  # noqa: E402
from sklearn.metrics import precision_recall_curve  # noqa: E402
from sklearn.model_selection import (  # noqa: E402
    StratifiedKFold,
    cross_val_predict,
    train_test_split,
)

from config import BACKEND_DIR, CONFIG  # noqa: E402
from data import load_dataset  # noqa: E402
from evaluate import classification_report_at_threshold  # noqa: E402

sys.path.insert(0, BACKEND_DIR)
from ml_core.features import build_feature_frame  # noqa: E402

GROUP_FEATURE = "Nativelang"
GROUP_LABELS = {"1": "Lengua nativa: si", "0": "Lengua nativa: no"}

INK_SOFT = "#52514e"
MUTED = "#898781"
BASELINE = "#c3c2b7"
GRID = "#e1e0d9"
SERIES = ["#2a78d6", "#1baf7a"]

plt.rcParams.update({
    "figure.dpi": 110,
    "savefig.dpi": 300,
    "font.size": 10,
    "axes.edgecolor": BASELINE,
    "axes.labelcolor": INK_SOFT,
    "xtick.color": MUTED,
    "ytick.color": MUTED,
    "axes.grid": True,
    "grid.color": GRID,
    "grid.linewidth": 0.7,
    "axes.spines.top": False,
    "axes.spines.right": False,
})


def select_equal_opportunity_threshold(
    y_true: np.ndarray, proba: np.ndarray, target_recall: float
) -> float:
    """Umbral mas alto cuyo recall (sobre y_true/proba) >= target_recall.

    Igualdad de oportunidad: se garantiza la sensibilidad objetivo dentro
    del grupo y, con esa restriccion, se maximiza la especificidad (umbral
    mas alto = menos falsos positivos). Si ningun umbral alcanza el
    objetivo, se devuelve el de mayor recall posible.
    """
    _, recall, thresholds = precision_recall_curve(y_true, proba)
    recall = recall[:-1]

    feasible = thresholds[recall >= target_recall]
    if len(feasible):
        return float(feasible.max())
    # Objetivo inalcanzable: el mejor esfuerzo es el umbral minimo.
    return float(thresholds.min())


def main() -> None:
    seed = CONFIG.random_seed
    bundle_dir = sys.argv[1] if len(sys.argv) > 1 else CONFIG.artifacts_dir
    card_path = os.path.join(bundle_dir, "model_card.json")

    pipeline = joblib.load(os.path.join(bundle_dir, "pipeline.joblib"))
    with open(card_path, encoding="utf-8") as f:
        card = json.load(f)
    global_threshold = float(card["decision_threshold"])

    print("=" * 72)
    print(f"UMBRALES POR SUBGRUPO ({GROUP_FEATURE}) — bundle v{card['version']}")
    print("=" * 72)

    # ---- Mismo split y misma CV que el entrenamiento -------------------
    X_raw, y = load_dataset()
    X = build_feature_frame(X_raw)
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=CONFIG.test_size, stratify=y, random_state=seed
    )
    y_train = y_train.reset_index(drop=True)
    y_test = y_test.reset_index(drop=True)
    X_train = X_train.reset_index(drop=True)
    X_test = X_test.reset_index(drop=True)

    # ---- OOF sobre train con el modelo clonado (sin ajustar) -----------
    # clone() reproduce el CalibratedClassifierCV con los hiperparametros
    # ganadores pero sin pesos: cross_val_predict re-entrena por fold, asi
    # que ninguna prediccion OOF ve su propia fila.
    print("\nCalculando predicciones out-of-fold sobre train "
          "(5-fold, puede tardar un momento)...")
    cv = StratifiedKFold(n_splits=CONFIG.cv_folds, shuffle=True,
                         random_state=seed)
    oof_proba = cross_val_predict(
        clone(pipeline), X_train, y_train, cv=cv,
        method="predict_proba", n_jobs=-1,
    )[:, 1]

    # ---- Umbral por subgrupo sobre OOF (igualdad de oportunidad) --------
    # Objetivo: el recall OOF que el umbral global consigue a nivel
    # poblacional; ambos grupos deben retener esa misma sensibilidad.
    target_recall = float(
        card.get("threshold_selection", {}).get("oof_recall", 0.75)
    )
    print(f"\nRecall objetivo por grupo (OOF global): {target_recall:.2f}")

    train_groups = X_train[GROUP_FEATURE].to_numpy()
    thresholds: Dict[str, float] = {}
    for key in GROUP_LABELS:
        mask = train_groups == float(key)
        thresholds[key] = round(
            select_equal_opportunity_threshold(
                y_train.to_numpy()[mask], oof_proba[mask], target_recall
            ),
            4,
        )
        print(f"  {GROUP_LABELS[key]:22s} umbral (OOF) = {thresholds[key]:.4f} "
              f"(global: {global_threshold:.4f})")

    # ---- Efecto en el holdout (evaluacion unica) ------------------------
    test_proba = pipeline.predict_proba(X_test)[:, 1]
    test_groups = X_test[GROUP_FEATURE].to_numpy()

    effect: Dict[str, Dict] = {}
    print("\n--- Efecto en holdout (antes -> despues) ---")
    for key, label in GROUP_LABELS.items():
        mask = test_groups == float(key)
        y_g, p_g = y_test.to_numpy()[mask], test_proba[mask]
        before = classification_report_at_threshold(y_g, p_g, global_threshold)
        after = classification_report_at_threshold(y_g, p_g, thresholds[key])
        effect[key] = {
            "label": label,
            "n": int(mask.sum()),
            "recall_antes": round(before["recall"], 4),
            "recall_despues": round(after["recall"], 4),
            "specificity_antes": round(before["specificity"], 4),
            "specificity_despues": round(after["specificity"], 4),
            "precision_antes": round(before["precision"], 4),
            "precision_despues": round(after["precision"], 4),
        }
        print(f"  {label:22s} recall {before['recall']:.3f} -> "
              f"{after['recall']:.3f} | especificidad "
              f"{before['specificity']:.3f} -> {after['specificity']:.3f}")

    # ---- Actualizar model card ------------------------------------------
    card["subgroup_thresholds"] = {
        "feature": GROUP_FEATURE,
        "thresholds": thresholds,
        "criterion": (
            "Igualdad de oportunidad: umbral mas alto con recall OOF del "
            f"grupo >= {target_recall:.2f} (el recall OOF del umbral "
            "global). Mitiga la disparidad de sensibilidad causada por la "
            "diferencia de prevalencia entre grupos."
        ),
        "holdout_effect": effect,
    }
    with open(card_path, "w", encoding="utf-8") as f:
        json.dump(card, f, indent=2, ensure_ascii=False)
    print(f"\nModel card actualizado: {card_path}")

    # ---- Figura antes/despues -------------------------------------------
    out_dir = os.path.join(bundle_dir, "validation")
    os.makedirs(out_dir, exist_ok=True)

    labels = [effect[k]["label"] for k in GROUP_LABELS]
    before_vals = [effect[k]["recall_antes"] for k in GROUP_LABELS]
    after_vals = [effect[k]["recall_despues"] for k in GROUP_LABELS]

    x = np.arange(len(labels))
    width = 0.36
    fig, ax = plt.subplots(figsize=(5.6, 4.0))
    bars_a = ax.bar(x - width / 2, before_vals, width,
                    color=SERIES[0], label="Umbral global")
    bars_b = ax.bar(x + width / 2, after_vals, width,
                    color=SERIES[1], label="Umbral por subgrupo")
    for bars in (bars_a, bars_b):
        for bar in bars:
            ax.text(bar.get_x() + bar.get_width() / 2,
                    bar.get_height() + 0.02, f"{bar.get_height():.2f}",
                    ha="center", color=INK_SOFT, fontsize=9)
    ax.set_xticks(x, labels)
    ax.set_ylim(0, 1.05)
    ax.set_ylabel("Recall (sensibilidad)")
    ax.set_title("Mitigacion de equidad: recall antes y despues")
    ax.grid(axis="x", visible=False)
    ax.legend(frameon=False, loc="upper right", fontsize=9)
    fig_path = os.path.join(out_dir, "equidad_mitigada.png")
    fig.savefig(fig_path, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    print(f"Figura: {fig_path}")


if __name__ == "__main__":
    main()
