"""Umbral, población de la app y contrato del artefacto 5.3.0."""

import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from config import CONFIG  # noqa: E402
from train_ensemble import VERSION, app_population, threshold_for_recall  # noqa: E402

from ml_core.features import APP_SKILLS, build_skill_frame, payload_to_row  # noqa: E402
from ml_core.inference import InferenceService  # noqa: E402


def test_threshold_is_the_highest_that_keeps_the_recall():
    y = np.array([0, 0, 1, 0, 1, 1, 1, 1])
    scores = np.array([.1, .2, .3, .4, .5, .6, .7, .8])
    cut = threshold_for_recall(y, scores, .80)
    assert cut == .5
    assert (scores[y == 1] >= cut).mean() == .8


def test_app_population_is_tablet_from_7_to_12():
    X = pd.DataFrame({"Platform": [1, 1, 1, 0], "Age": [7, 12, 13, 9]})
    assert app_population(X).tolist() == [True, True, False, False]


def test_skill_accuracy_uses_only_its_tasks():
    user = {"gender": "Male", "age": 9}
    rounds = [{"clicks": 2, "hits": 1 if 10 <= i < 15 else 2, "misses": 1 if 10 <= i < 15 else 0} for i in range(32)]
    skills = build_skill_frame(pd.DataFrame([payload_to_row(user, rounds)]), APP_SKILLS).iloc[0]
    assert skills["skill_memory"] == .5
    assert skills.drop(["skill_memory", "skill_mean"]).eq(1).all()


def test_failing_half_is_never_lower_risk_than_doing_well():
    service = InferenceService(str(Path(CONFIG.artifacts_root) / f"v{VERSION}"))
    for age in range(7, 13):
        user = {"gender": "Female", "age": age, "native_lang": True, "other_lang": False}
        good = service.predict(user, [{"clicks": 10, "hits": 9, "misses": 1}] * 32)
        poor = service.predict(user, [{"clicks": 10, "hits": 5, "misses": 5}] * 32)
        assert poor["probability"] > good["probability"]
        assert poor["risk_level"] != "Bajo"


def test_bundle_keeps_the_service_contract():
    service = InferenceService(str(Path(CONFIG.artifacts_root) / f"v{VERSION}"))
    assert service.is_ready, service.load_error
    user = {"gender": "Female", "age": 9, "native_lang": True, "other_lang": False}
    rounds = [{"clicks": 4, "hits": 3 if i % 3 else 1, "misses": 1 if i % 3 else 3} for i in range(32)]
    result = service.predict(user, rounds)
    assert result["model"]["version"] == VERSION
    assert 0 <= result["probability"] <= 1
    assert result["prediction"] == (result["probability"] >= result["trace"]["applied_threshold"])
    bands = service.model_info()["risk_bands"]
    assert bands["low_upper"] <= service.model_info()["decision_threshold"] <= bands["medium_upper"]


if __name__ == "__main__":
    sys.exit(pytest.main([__file__, "-q"]))
