"""Feature engineering canonico del modelo de dislexia.

Este modulo es la UNICA definicion del vector de entrada del modelo.
Lo importan tanto el entrenamiento (ml/train.py) como la inferencia
(backend Flask), de modo que no puede existir divergencia entre ambos.

DECISION DE DISENO CLAVE (transferibilidad de dominio):
El modelo NO consume metricas por-ronda posicionales (Clicks7, Hits28...)
ni conteos crudos dependientes de escala. Las rondas de la app movil no
corresponden semanticamente a las rondas del dataset Dytective: un modelo
entrenado sobre columnas posicionales aprende la identidad de cada tarea
Dytective y responde con la tasa base ante datos de la app (verificado
experimentalmente). Solo se usan demografia + ratios y estadisticas de la
DISTRIBUCION del desempeno, que transfieren entre dominios.

Reglas criticas:
- Las rondas NO jugadas se representan como NaN (NUNCA como 0): rellenar
  con ceros haria que un nino con pocas rondas parezca que fallo todas.
- `rounds_completed` captura explicitamente cuantas rondas reales hay.
"""

from __future__ import annotations

import math
import warnings
from typing import Any, Dict, List

import numpy as np
import pandas as pd

N_ROUNDS = 32
ROUND_METRICS = ("Clicks", "Hits", "Misses", "Score", "Accuracy", "Missrate")

DEMOGRAPHIC_COLUMNS = ["Gender", "Nativelang", "Otherlang", "Age", "Platform"]

#: Columnas crudas de entrada (intermedias, NO las consume el modelo).
ROUND_COLUMNS = [
    f"{metric}{i}" for i in range(1, N_ROUNDS + 1) for metric in ROUND_METRICS
]

#: Agregados invariantes a posicion y escala (la entrada real del modelo).
AGGREGATE_COLUMNS = [
    "rounds_completed",
    "global_accuracy",
    "global_missrate",
    "accuracy_mean",
    "accuracy_std",
    "accuracy_p10",
    "accuracy_p25",
    "accuracy_p50",
    "accuracy_p75",
    "accuracy_p90",
    "accuracy_trend",
    "accuracy_first_half",
    "accuracy_second_half",
    "accuracy_improvement",
    "accuracy_tercile_1",
    "accuracy_tercile_2",
    "accuracy_tercile_3",
    "missrate_mean",
    "missrate_std",
    "missrate_p90",
    "consistency_score",
    "error_concentration",
    "worst_round_accuracy",
    "best_round_accuracy",
    "low_accuracy_rounds",
    "perfect_rounds",
]

#: Orden EXACTO de columnas que consume el modelo. Cualquier cambio aqui
#: obliga a reentrenar (el model card registra esta lista y el backend la
#: verifica al cargar el bundle).
FEATURE_COLUMNS = DEMOGRAPHIC_COLUMNS + AGGREGATE_COLUMNS

#: Tareas (desde 1) que miden cada habilidad en Dytective y en la app. Las de
#: Dytective siguen la descripción de Rello et al. (2020),
#: doi:10.1371/journal.pone.0241687. Son habilidades análogas, no preguntas
#: equivalentes. Las tareas 21-24 de la app (oraciones) no tienen un equivalente
#: respondido en todas las edades y solo cuentan en los agregados.
DYTECTIVE_SKILLS = {
    "visual": range(14, 18), "sound_letter": range(1, 5), "memory": range(30, 31),
    "heard_word": range(10, 14), "extra_letter": range(23, 24), "missing_letter": range(22, 23),
}
APP_SKILLS = {
    "visual": range(1, 6), "sound_letter": range(6, 11), "memory": range(11, 16),
    "heard_word": range(16, 21), "extra_letter": range(25, 29), "missing_letter": range(29, 33),
}
SKILL_COLUMNS = [f"skill_{name}" for name in APP_SKILLS] + ["skill_mean"]

#: Entrada de los modelos que también usan el acierto por habilidad (5.3.0).
SKILL_FEATURE_COLUMNS = FEATURE_COLUMNS + SKILL_COLUMNS


def payload_to_row(user: Dict[str, Any], rounds: List[Dict[str, Any]],
                   platform: int = 1) -> Dict[str, float]:
    """Convierte el payload de la app (usuario + rondas) en una fila cruda.

    Args:
        user: {'gender': 'Male'|'Female', 'age': int,
               'native_lang': bool, 'other_lang': bool}
        rounds: lista de dicts con clicks/hits/misses/score/accuracy/missrate.
        platform: 0=desktop, 1=tablet (la app movil es 1).

    Returns:
        Dict columna -> valor con NaN en rondas no jugadas.
    """
    row: Dict[str, float] = {
        "Gender": 1.0 if str(user.get("gender", "Male")).lower().startswith("m") else 0.0,
        "Nativelang": 1.0 if user.get("native_lang", True) else 0.0,
        "Otherlang": 1.0 if user.get("other_lang", False) else 0.0,
        "Age": float(user.get("age", 0) or 0),
        "Platform": float(platform),
    }

    for i in range(1, N_ROUNDS + 1):
        if i <= len(rounds):
            r = rounds[i - 1] or {}
            hits = float(r.get("hits", 0) or 0)
            misses = float(r.get("misses", 0) or 0)
            clicks = float(r.get("clicks", hits + misses) or 0)
            attempts = hits + misses
            accuracy = r.get("accuracy")
            missrate = r.get("missrate")
            # Derivar accuracy/missrate si la app no los envia.
            if accuracy is None:
                accuracy = hits / attempts if attempts > 0 else 0.0
            if missrate is None:
                missrate = misses / attempts if attempts > 0 else 0.0
            row[f"Clicks{i}"] = clicks
            row[f"Hits{i}"] = hits
            row[f"Misses{i}"] = misses
            row[f"Score{i}"] = float(r.get("score", hits) or 0)
            row[f"Accuracy{i}"] = float(accuracy)
            row[f"Missrate{i}"] = float(missrate)
        else:
            # Ronda no jugada -> faltante real.
            for metric in ROUND_METRICS:
                row[f"{metric}{i}"] = math.nan

    return row


def build_feature_frame(raw: pd.DataFrame) -> pd.DataFrame:
    """Construye el DataFrame final de features en el orden [FEATURE_COLUMNS].

    Acepta un DataFrame con columnas demograficas + de ronda (NaN en rondas
    faltantes) y produce SOLO features invariantes. Vectorizado: se usa
    igual con 1 fila (inferencia) que con 5000 (entrenamiento).
    """
    df = raw.copy()

    for col in DEMOGRAPHIC_COLUMNS + ROUND_COLUMNS:
        if col not in df.columns:
            df[col] = np.nan

    hits = df[[f"Hits{i}" for i in range(1, N_ROUNDS + 1)]].to_numpy(dtype=float)
    misses = df[[f"Misses{i}" for i in range(1, N_ROUNDS + 1)]].to_numpy(dtype=float)

    # IMPORTANTE: las ratios por ronda se derivan SIEMPRE de Hits/Misses.
    # Las columnas Accuracy/Missrate del dataset Dytective NO estan todas
    # en escala [0,1] (algunas rondas usan otra metrica), asi que confiar
    # en ellas mezcla escalas y rompe la transferencia con la app.
    attempts = hits + misses
    with np.errstate(invalid="ignore", divide="ignore"):
        acc_m = np.where(attempts > 0, hits / np.maximum(attempts, 1e-8), np.nan)
        mr_m = np.where(attempts > 0, misses / np.maximum(attempts, 1e-8), np.nan)

    # Ronda "jugada" = tuvo al menos un intento registrado.
    played = ~np.isnan(acc_m)
    acc = acc_m  # alias para la tendencia

    out = df[DEMOGRAPHIC_COLUMNS].reset_index(drop=True)
    feats: Dict[str, np.ndarray] = {}

    # nanpercentile / nanmean sobre filas sin datos emiten RuntimeWarning y
    # devuelven NaN: ese NaN es exactamente lo que queremos (lo imputa o
    # gestiona el modelo), asi que silenciamos el warning localmente.
    with warnings.catch_warnings():
        warnings.simplefilter("ignore", category=RuntimeWarning)

        total_hits = np.nansum(hits, axis=1)
        total_misses = np.nansum(misses, axis=1)
        total_attempts = total_hits + total_misses

        feats["rounds_completed"] = played.sum(axis=1).astype(float)
        feats["global_accuracy"] = np.where(
            total_attempts > 0, total_hits / np.maximum(total_attempts, 1e-8), np.nan
        )
        feats["global_missrate"] = np.where(
            total_attempts > 0, total_misses / np.maximum(total_attempts, 1e-8), np.nan
        )

        feats["accuracy_mean"] = np.nanmean(acc_m, axis=1)
        feats["accuracy_std"] = np.nanstd(acc_m, axis=1)
        for p in (10, 25, 50, 75, 90):
            feats[f"accuracy_p{p}"] = np.nanpercentile(acc_m, p, axis=1)

        feats["accuracy_trend"] = _rowwise_trend(acc, played)

        half = N_ROUNDS // 2
        first = np.nanmean(acc_m[:, :half], axis=1)
        second = np.nanmean(acc_m[:, half:], axis=1)
        feats["accuracy_first_half"] = first
        feats["accuracy_second_half"] = second
        feats["accuracy_improvement"] = second - first

        third = N_ROUNDS // 3
        feats["accuracy_tercile_1"] = np.nanmean(acc_m[:, :third], axis=1)
        feats["accuracy_tercile_2"] = np.nanmean(acc_m[:, third:2 * third], axis=1)
        feats["accuracy_tercile_3"] = np.nanmean(acc_m[:, 2 * third:], axis=1)

        feats["missrate_mean"] = np.nanmean(mr_m, axis=1)
        feats["missrate_std"] = np.nanstd(mr_m, axis=1)
        feats["missrate_p90"] = np.nanpercentile(mr_m, 90, axis=1)

        mean_acc = feats["accuracy_mean"]
        cv = np.where(mean_acc > 0, feats["accuracy_std"] / np.maximum(mean_acc, 1e-8), np.nan)
        feats["consistency_score"] = 1.0 / (1.0 + cv)

        max_misses = np.nanmax(np.where(played, misses, np.nan), axis=1)
        feats["error_concentration"] = np.where(
            total_misses > 0, max_misses / np.maximum(total_misses, 1e-8), np.nan
        )
        feats["worst_round_accuracy"] = np.nanmin(acc_m, axis=1)
        feats["best_round_accuracy"] = np.nanmax(acc_m, axis=1)

        n_played = np.maximum(played.sum(axis=1), 1)
        feats["low_accuracy_rounds"] = np.nansum((acc_m < 0.5), axis=1) / n_played
        feats["perfect_rounds"] = np.nansum((acc_m >= 0.999), axis=1) / n_played

    for name in AGGREGATE_COLUMNS:
        out[name] = feats[name]

    return out[FEATURE_COLUMNS]


def build_skill_frame(raw: pd.DataFrame, skills: Dict[str, range]) -> pd.DataFrame:
    """Acierto por habilidad; NaN si no hubo intentos en ninguna de sus tareas."""
    values: Dict[str, np.ndarray] = {}
    with warnings.catch_warnings():
        warnings.simplefilter("ignore", category=RuntimeWarning)
        for name, tasks in skills.items():
            hits = raw[[f"Hits{i}" for i in tasks]].to_numpy(dtype=float)
            attempts = hits + raw[[f"Misses{i}" for i in tasks]].to_numpy(dtype=float)
            accuracy = np.where(attempts > 0, hits / np.maximum(attempts, 1e-8), np.nan)
            values[f"skill_{name}"] = np.nanmean(accuracy, axis=1)
        values["skill_mean"] = np.nanmean(np.column_stack(list(values.values())), axis=1)
    return pd.DataFrame(values, index=raw.index)[SKILL_COLUMNS]


def _rowwise_trend(values: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Pendiente de regresion lineal por fila sobre los valores presentes."""
    n_rows = values.shape[0]
    trends = np.zeros(n_rows, dtype=float)
    for i in range(n_rows):
        idx = np.where(mask[i])[0]
        if len(idx) >= 3:
            trends[i] = float(np.polyfit(idx, values[i, idx], 1)[0])
    return trends
