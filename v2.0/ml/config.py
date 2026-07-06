"""Configuracion central del pipeline de ML."""

from __future__ import annotations

import os
from dataclasses import dataclass, field

ML_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(ML_DIR)
BACKEND_DIR = os.path.join(PROJECT_DIR, "web", "backend")


@dataclass(frozen=True)
class Config:
    # Datos
    dataset_dir: str = os.path.join(PROJECT_DIR, "dataset")
    desktop_csv: str = "Dyt-desktop.csv"
    tablet_csv: str = "Dyt-tablet.csv"

    # Salida de artefactos (los consume el backend directamente)
    model_version: str = "4.2.0"
    artifacts_root: str = os.path.join(BACKEND_DIR, "ml_artifacts")

    # Reproducibilidad y validacion
    random_seed: int = 42
    test_size: float = 0.2
    cv_folds: int = 5

    # Objetivo de screening: F-beta con beta=2 pondera recall 4x sobre
    # precision (un falso negativo cuesta mas que un falso positivo).
    threshold_beta: float = 2.0
    # Banda de riesgo bajo: probabilidad bajo la cual el modelo retiene
    # este recall sobre validacion (zona segura de descarte).
    low_band_recall: float = 0.90
    # Banda de riesgo alto: precision minima para considerar alerta fuerte.
    high_band_precision: float = 0.60

    # Busqueda de hiperparametros
    search_iterations: int = 20

    @property
    def artifacts_dir(self) -> str:
        return os.path.join(self.artifacts_root, f"v{self.model_version}")


CONFIG = Config()
