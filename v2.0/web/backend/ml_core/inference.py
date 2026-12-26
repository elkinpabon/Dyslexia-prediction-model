"""Servicio de inferencia de produccion.

Carga un bundle versionado (pipeline sklearn + model card) y expone
`predict(user, rounds)` con salida normalizada. La probabilidad devuelta
es SIEMPRE la del modelo calibrado: aqui no hay heuristicas.

Estructura del bundle (directorio):
    pipeline.joblib   Pipeline sklearn completo (imputacion -> modelo calibrado)
    model_card.json   version, umbrales, metricas de test, feature spec
"""

from __future__ import annotations

import json
import os
import time
from typing import Any, Dict, List, Optional

import joblib
import pandas as pd

from ml_core.features import (
    APP_SKILLS,
    FEATURE_COLUMNS,
    SKILL_FEATURE_COLUMNS,
    build_feature_frame,
    build_skill_frame,
    payload_to_row,
)

RISK_LOW = "Bajo"
RISK_MEDIUM = "Medio"
RISK_HIGH = "Alto"
RISK_INCONCLUSIVE = "No concluyente"

_RECOMMENDATIONS = {
    RISK_LOW: (
        "El cribado no generó una alerta. Esto no descarta la dislexia: si "
        "persisten las dificultades de lectura o escritura, consulte con un "
        "especialista."
    ),
    RISK_MEDIUM: (
        "Se observan algunos indicadores compatibles con dislexia. Se "
        "recomienda repetir el cribado y consultar con un especialista "
        "si el patrón persiste."
    ),
    RISK_HIGH: (
        "El patrón de respuestas es compatible con riesgo de dislexia. Se "
        "recomienda una evaluación profesional especializada. Este resultado "
        "NO es un diagnóstico."
    ),
    RISK_INCONCLUSIVE: (
        "Hubo tantas respuestas incorrectas que el modelo no puede estimar el "
        "riesgo. Este resultado no significa ausencia de dislexia. Repita la "
        "prueba con acompañamiento y, si las dificultades continúan, consulte "
        "con un especialista."
    ),
}


# Lado en el que salirse del rango de entrenamiento significa rendir mejor.
_BETTER_IS_HIGH = {
    "accuracy_mean": True,
    "global_accuracy": True,
    "perfect_rounds": True,
    "low_accuracy_rounds": False,
}


class InferenceService:
    """Carga unica del modelo + prediccion validada y trazable."""

    def __init__(self, artifacts_dir: str):
        self._artifacts_dir = artifacts_dir
        self._pipeline = None
        self._card: Dict[str, Any] = {}
        self._load_error: Optional[str] = None
        self._load()

    # ------------------------------------------------------------------
    # Carga
    # ------------------------------------------------------------------
    def _load(self) -> None:
        try:
            pipeline_path = os.path.join(self._artifacts_dir, "pipeline.joblib")
            card_path = os.path.join(self._artifacts_dir, "model_card.json")

            self._pipeline = joblib.load(pipeline_path)
            with open(card_path, "r", encoding="utf-8") as f:
                self._card = json.load(f)

            # Verificacion de contrato: el bundle debe haberse entrenado con
            # exactamente las mismas columnas que define ml_core.features.
            trained_cols = self._card.get("feature_columns", [])
            if trained_cols not in (FEATURE_COLUMNS, SKILL_FEATURE_COLUMNS):
                raise RuntimeError(
                    "El bundle fue entrenado con otra version del feature "
                    "engineering (feature_columns no coincide). Reentrena con "
                    "ml/train.py antes de desplegar."
                )
            self._load_error = None
        except Exception as exc:  # noqa: BLE001 - se reporta via is_ready
            self._pipeline = None
            self._load_error = str(exc)

    @property
    def is_ready(self) -> bool:
        return self._pipeline is not None

    @property
    def load_error(self) -> Optional[str]:
        return self._load_error

    # ------------------------------------------------------------------
    # Prediccion
    # ------------------------------------------------------------------
    def predict(self, user: Dict[str, Any], rounds: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Ejecuta la inferencia calibrada sobre un payload ya validado.

        Returns:
            Dict normalizado con probability, risk_level, confidence,
            recommendation y metadata de trazabilidad.
        """
        if not self.is_ready:
            raise RuntimeError(f"Modelo no disponible: {self._load_error}")

        started = time.perf_counter()

        row = payload_to_row(user, rounds, platform=1)
        raw = pd.DataFrame([row])
        features = build_feature_frame(raw)
        if self._card["feature_columns"] == SKILL_FEATURE_COLUMNS:
            features = features.join(build_skill_frame(raw, APP_SKILLS))
        probability = float(self._pipeline.predict_proba(features)[0, 1])

        threshold = float(self._card["decision_threshold"])
        # Umbral por subgrupo (igualdad de oportunidad): si el model card
        # define subgroup_thresholds, la decision usa el umbral del grupo
        # demografico del nino (ver ml/fairness.py). La probabilidad
        # calibrada NO cambia: solo el punto de corte.
        applied_threshold = self._subgroup_threshold(features, threshold)

        bands = self._card["risk_bands"]
        risk_level = self._risk_level(probability, bands)
        prediction = probability >= applied_threshold

        # Confianza: distancia de la probabilidad calibrada a la banda de
        # indecision (umbral aplicado). 0.5 = sobre el umbral, 1.0 = extremos.
        confidence = min(1.0, 0.5 + abs(probability - applied_threshold) / max(
            applied_threshold, 1 - applied_threshold
        ) * 0.5)

        # Guard de out-of-distribution: si el perfil cae fuera de los rangos
        # de entrenamiento (percentiles 1-99), el modelo no puede extrapolar
        # con garantias: se degrada la confianza y se advierte.
        ood_flags = self._out_of_distribution_flags(features)

        # La edad fuera del rango de entrenamiento invalida la extrapolacion
        # por si sola (el desempeno esperado depende fuertemente de la edad):
        # a diferencia del resto de features, no requiere un segundo flag.
        age_range = self._card.get("ood_ranges", {}).get("Age")
        age = float(features["Age"].iloc[0])
        age_out = age_range is not None and not (
            age_range[0] <= age <= age_range[1]
        )

        is_ood = age_out or len(ood_flags) >= 2
        # Acertar más que cualquier perfil de entrenamiento también queda
        # fuera de rango, pero no es motivo para dudar de un "sin alerta".
        above_range = not prediction and self._above_training_range(
            features, ood_flags
        )

        # Fuera de lo visto en entrenamiento el modelo devuelve una
        # probabilidad minima, igual que si todo fuera correcto: pasa al
        # fallar casi todo y tambien con patrones atipicos (p. ej. ninguna
        # tarea resuelta al primer intento). Sin alerta, ese "Bajo" seria
        # enganoso: no se concluye. Una alerta si se mantiene, y acertar mas
        # de lo habitual tampoco invalida el resultado.
        atypical = len(ood_flags) >= 2 and not above_range
        inconclusive = not prediction and (
            self._below_training_range(features) or atypical
        )
        if inconclusive:
            risk_level = RISK_INCONCLUSIVE

        recommendation = _RECOMMENDATIONS[risk_level]
        if age_out:
            confidence *= 0.6
            recommendation += (
                f" Nota: la edad ({int(age)} años) está fuera del rango con "
                f"el que se entrenó el modelo ({int(age_range[0])}-"
                f"{int(age_range[1])} años); este resultado debe "
                "interpretarse con especial cautela."
            )
        elif is_ood and not above_range:
            confidence *= 0.6
            if not inconclusive:
                recommendation += (
                    " Nota: el patrón de respuestas está fuera del rango "
                    "típico del modelo, por lo que este resultado tiene menor "
                    "confiabilidad; se sugiere repetir la prueba."
                )

        elapsed_ms = (time.perf_counter() - started) * 1000

        return {
            "prediction": bool(prediction),
            "probability": round(probability, 4),
            "risk_level": risk_level,
            "confidence": round(confidence, 4),
            "recommendation": recommendation,
            "trace": {
                "out_of_distribution": is_ood,
                "inconclusive": inconclusive,
                "above_training_range": above_range,
                "age_out_of_range": age_out,
                "applied_threshold": round(applied_threshold, 4),
                "ood_features": ood_flags,
                "rounds_used": len(rounds),
                "global_accuracy": round(
                    float(features["global_accuracy"].iloc[0] or 0.0), 4
                ),
                "accuracy_trend": round(
                    float(features["accuracy_trend"].iloc[0] or 0.0), 4
                ),
                "consistency_score": round(
                    float(features["consistency_score"].iloc[0] or 0.0), 4
                ),
            },
            "model": {
                "version": self._card.get("version"),
                "type": self._card.get("model_type"),
                "decision_threshold": threshold,
                "test_recall": self._card.get("test_metrics", {}).get("recall"),
                "test_roc_auc": self._card.get("test_metrics", {}).get("roc_auc"),
                "inference_ms": round(elapsed_ms, 1),
            },
        }

    def _subgroup_threshold(
        self, features: pd.DataFrame, default: float
    ) -> float:
        """Umbral de decision del subgrupo demografico, si esta definido.

        El model card puede incluir `subgroup_thresholds` (ml/fairness.py):
        umbrales por valor de una feature (p.ej. Nativelang) elegidos con
        criterio de igualdad de oportunidad sobre OOF.
        """
        spec = self._card.get("subgroup_thresholds")
        if not spec:
            return default
        feature = spec.get("feature")
        if feature not in features.columns:
            return default
        key = str(int(float(features[feature].iloc[0])))
        return float(spec.get("thresholds", {}).get(key, default))

    def _below_training_range(self, features: pd.DataFrame) -> bool:
        """Acierto por debajo del percentil 1 visto en entrenamiento."""
        ranges = self._card.get("ood_ranges", {})
        return any(
            float(features[name].iloc[0]) < ranges[name][0]
            for name in ("global_accuracy", "accuracy_mean")
            if name in ranges
        )

    def _above_training_range(
        self, features: pd.DataFrame, ood_flags: List[str]
    ) -> bool:
        """Fuera de rango solo por rendir mejor que los perfiles de entrenamiento.

        Cada indicador de acierto tiene un lado "mejor" (mas acierto, mas
        tareas a la primera, menos tareas flojas). Basta un indicador fuera
        por el lado peor para no considerarlo un buen desempeno. La
        dispersion (accuracy_std) no indica ni mejor ni peor.
        """
        ranges = self._card.get("ood_ranges", {})
        better = worse = 0
        for name in ood_flags:
            better_is_high = _BETTER_IS_HIGH.get(name)
            if better_is_high is None:
                continue
            is_high = float(features[name].iloc[0]) > ranges[name][1]
            if is_high == better_is_high:
                better += 1
            else:
                worse += 1
        return better > 0 and worse == 0

    def _out_of_distribution_flags(self, features: pd.DataFrame) -> List[str]:
        """Features fuera del rango [p1, p99] visto en entrenamiento."""
        flags: List[str] = []
        for name, (low, high) in self._card.get("ood_ranges", {}).items():
            value = float(features[name].iloc[0])
            if not (low <= value <= high):
                flags.append(name)
        return flags

    @staticmethod
    def _risk_level(probability: float, bands: Dict[str, float]) -> str:
        if probability < bands["low_upper"]:
            return RISK_LOW
        if probability < bands["medium_upper"]:
            return RISK_MEDIUM
        return RISK_HIGH

    # ------------------------------------------------------------------
    # Metadata
    # ------------------------------------------------------------------
    def model_info(self) -> Dict[str, Any]:
        """Model card resumido para /model/info y el panel admin."""
        if not self.is_ready:
            return {"ready": False, "error": self._load_error}
        card = dict(self._card)
        card.pop("feature_columns", None)  # demasiado largo para la API
        card["ready"] = True
        return card
