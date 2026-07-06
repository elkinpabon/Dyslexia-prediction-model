"""Carga y limpieza del dataset Dytective (desktop + tablet).

Salida: DataFrame crudo con las columnas base que espera
ml_core.features.build_feature_frame (NaN donde falten metricas) y el
vector objetivo y (1 = dislexia).
"""

from __future__ import annotations

import os
import sys
from typing import Tuple

import pandas as pd

from config import BACKEND_DIR, CONFIG

sys.path.insert(0, BACKEND_DIR)

from ml_core.features import DEMOGRAPHIC_COLUMNS, ROUND_COLUMNS  # noqa: E402

_BINARY_MAPS = {
    "Gender": {"Male": 1, "Female": 0},
    "Nativelang": {"Yes": 1, "No": 0},
    "Otherlang": {"Yes": 1, "No": 0},
    "Dyslexia": {"Yes": 1, "No": 0},
}


def load_dataset() -> Tuple[pd.DataFrame, pd.Series]:
    """Carga ambos CSV, limpia, codifica y anade la feature Platform."""
    desktop = _load_csv(os.path.join(CONFIG.dataset_dir, CONFIG.desktop_csv))
    tablet = _load_csv(os.path.join(CONFIG.dataset_dir, CONFIG.tablet_csv))

    desktop["Platform"] = 0.0
    tablet["Platform"] = 1.0

    df = pd.concat([desktop, tablet], ignore_index=True)

    # Sin etiqueta -> fuera. Duplicados exactos -> fuera (evita fuga
    # train/test por copias identicas).
    df = df.dropna(subset=["Dyslexia"])
    df = df.drop_duplicates().reset_index(drop=True)

    y = df["Dyslexia"].astype(int)
    X = df[DEMOGRAPHIC_COLUMNS + ROUND_COLUMNS].copy()

    return X, y


def _load_csv(path: str) -> pd.DataFrame:
    df = pd.read_csv(path, sep=";")

    for col, mapping in _BINARY_MAPS.items():
        if col in df.columns:
            df[col] = df[col].map(mapping)

    # Todo lo demas a numerico; valores corruptos -> NaN (imputados en el
    # pipeline, nunca antes del split).
    for col in df.columns:
        df[col] = pd.to_numeric(df[col], errors="coerce")

    # copy() defragmenta el DataFrame tras las conversiones columna a columna.
    return df.copy()
