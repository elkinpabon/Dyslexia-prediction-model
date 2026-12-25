"""Tests del nucleo compartido (features, schema) y del contrato de datos.

Ejecutar desde ml/:  python -m pytest tests/ -q
"""

from __future__ import annotations

import math
import os
import sys

import numpy as np
import pandas as pd
import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from config import BACKEND_DIR  # noqa: E402

sys.path.insert(0, BACKEND_DIR)
from ml_core.features import (  # noqa: E402
    FEATURE_COLUMNS,
    N_ROUNDS,
    build_feature_frame,
    payload_to_row,
)
from ml_core.schema import (  # noqa: E402
    PayloadValidationError,
    validate_evaluation_payload,
)

USER = {"gender": "Male", "age": 9, "native_lang": True, "other_lang": False}


def make_rounds(n: int, hits: int = 8, misses: int = 2):
    return [
        {"clicks": hits + misses, "hits": hits, "misses": misses,
         "score": hits, "accuracy": hits / (hits + misses),
         "missrate": misses / (hits + misses)}
        for _ in range(n)
    ]


class TestPayloadToRow:
    def test_missing_rounds_are_nan_not_zero(self):
        """CRITICO: rondas no jugadas deben ser NaN (bug del sistema viejo)."""
        row = payload_to_row(USER, make_rounds(10))
        assert row["Hits10"] == 8
        assert math.isnan(row["Hits11"])
        assert math.isnan(row["Accuracy32"])

    def test_demographics_encoding(self):
        row = payload_to_row(
            {"gender": "Female", "age": 8, "native_lang": False,
             "other_lang": True}, make_rounds(6))
        assert row["Gender"] == 0.0
        assert row["Nativelang"] == 0.0
        assert row["Otherlang"] == 1.0
        assert row["Age"] == 8.0
        assert row["Platform"] == 1.0

    def test_accuracy_derived_when_absent(self):
        rounds = [{"clicks": 10, "hits": 6, "misses": 4, "score": 6}]
        row = payload_to_row(USER, rounds)
        assert row["Accuracy1"] == pytest.approx(0.6)
        assert row["Missrate1"] == pytest.approx(0.4)


class TestBuildFeatureFrame:
    def test_output_matches_contract(self):
        df = build_feature_frame(pd.DataFrame([payload_to_row(USER, make_rounds(32))]))
        assert list(df.columns) == FEATURE_COLUMNS

    def test_aggregates_with_partial_rounds(self):
        df = build_feature_frame(pd.DataFrame([payload_to_row(USER, make_rounds(10))]))
        assert df["rounds_completed"].iloc[0] == 10
        assert df["global_accuracy"].iloc[0] == pytest.approx(0.8)
        assert df["accuracy_p50"].iloc[0] == pytest.approx(0.8)

    def test_perfect_and_poor_performers_separate(self):
        good = payload_to_row(USER, make_rounds(N_ROUNDS, hits=10, misses=0))
        bad = payload_to_row(USER, make_rounds(N_ROUNDS, hits=3, misses=7))
        df = build_feature_frame(pd.DataFrame([good, bad]))
        assert df["global_accuracy"].iloc[0] > df["global_accuracy"].iloc[1]
        assert df["low_accuracy_rounds"].iloc[0] == 0.0
        assert df["low_accuracy_rounds"].iloc[1] == 1.0
        assert df["perfect_rounds"].iloc[0] == 1.0

    def test_no_positional_features_in_model_input(self):
        """El modelo no debe consumir columnas por-ronda (no transferibles)."""
        assert not any(col[-1].isdigit() and col[0].isupper()
                       for col in FEATURE_COLUMNS if col != "Age")

    def test_vectorized_matches_single_row(self):
        rows = [payload_to_row(USER, make_rounds(k)) for k in (5, 16, 32)]
        batch = build_feature_frame(pd.DataFrame(rows))
        for i, row in enumerate(rows):
            single = build_feature_frame(pd.DataFrame([row]))
            np.testing.assert_allclose(
                batch.iloc[i].to_numpy(dtype=float),
                single.iloc[0].to_numpy(dtype=float),
                equal_nan=True,
                atol=1e-12,
            )


class TestSchema:
    def payload(self, **overrides):
        base = {
            "user": dict(USER),
            "activities": [{"name": "screening", "rounds": make_rounds(32)}],
        }
        base.update(overrides)
        return base

    def test_valid_payload_passes(self):
        user, rounds = validate_evaluation_payload(self.payload())
        assert user["gender"] == "Male"
        assert len(rounds) == 32

    def test_rejects_missing_user(self):
        with pytest.raises(PayloadValidationError, match="user"):
            validate_evaluation_payload({"activities": []})

    @pytest.mark.parametrize("age", [6, 13, 99, None])
    def test_rejects_ages_outside_7_to_12(self, age):
        bad = self.payload()
        bad["user"]["age"] = age
        with pytest.raises(PayloadValidationError, match="7 a 12"):
            validate_evaluation_payload(bad)

    @pytest.mark.parametrize("age", [7, 12])
    def test_accepts_age_limits(self, age):
        good = self.payload()
        good["user"]["age"] = age
        assert validate_evaluation_payload(good)[0]["age"] == age

    def test_rejects_too_few_rounds(self):
        bad = self.payload(activities=[{"name": "x", "rounds": make_rounds(2)}])
        with pytest.raises(PayloadValidationError, match="rondas"):
            validate_evaluation_payload(bad)

    def test_rejects_negative_metrics(self):
        rounds = make_rounds(6)
        rounds[3]["hits"] = -1
        bad = self.payload(activities=[{"name": "x", "rounds": rounds}])
        with pytest.raises(PayloadValidationError, match="rango"):
            validate_evaluation_payload(bad)

    def test_rejects_more_than_32_rounds(self):
        # Rechazo explicito, nunca truncado silencioso: descartar rondas
        # dejaria fuera parte del esfuerzo del nino sin aviso.
        bad = self.payload(activities=[{"name": "x", "rounds": make_rounds(50)}])
        with pytest.raises(PayloadValidationError, match="32"):
            validate_evaluation_payload(bad)

    def test_accepts_exactly_32_rounds(self):
        # El test de cribado de la app envia exactamente 32 rondas.
        _, rounds = validate_evaluation_payload(
            self.payload(activities=[{"name": "x", "rounds": make_rounds(32)}])
        )
        assert len(rounds) == 32


class TestFairnessThresholds:
    """Criterio de igualdad de oportunidad (ml/fairness.py)."""

    def test_umbral_garantiza_recall_objetivo(self):
        from fairness import select_equal_opportunity_threshold

        rng = np.random.default_rng(7)
        y = rng.integers(0, 2, 500)
        # Probabilidades correlacionadas con la etiqueta.
        proba = np.clip(y * 0.4 + rng.uniform(0, 0.6, 500), 0, 1)

        threshold = select_equal_opportunity_threshold(y, proba, 0.8)
        recall = ((proba >= threshold) & (y == 1)).sum() / (y == 1).sum()
        assert recall >= 0.8

    def test_umbral_es_el_mas_alto_posible(self):
        from fairness import select_equal_opportunity_threshold

        # Caso construido: positivos en 0.9 y 0.6, negativo en 0.7.
        y = np.array([1, 1, 0, 0])
        proba = np.array([0.9, 0.6, 0.7, 0.1])

        # recall 1.0 exige capturar el 0.6; el umbral debe ser 0.6 (el mas
        # alto que aun lo captura), no algo menor.
        threshold = select_equal_opportunity_threshold(y, proba, 1.0)
        assert threshold == pytest.approx(0.6)

    def test_objetivo_inalcanzable_devuelve_umbral_minimo(self):
        from fairness import select_equal_opportunity_threshold

        # El positivo tiene la probabilidad mas baja: ningun umbral supera
        # recall 0 salvo el minimo, que captura todo.
        y = np.array([0, 0, 1])
        proba = np.array([0.9, 0.8, 0.1])
        threshold = select_equal_opportunity_threshold(y, proba, 1.0)
        assert threshold == pytest.approx(0.1)
