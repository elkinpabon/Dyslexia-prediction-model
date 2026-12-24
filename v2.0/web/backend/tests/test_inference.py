"""Conclusiones del modelo oficial en los extremos."""

from pathlib import Path

import pytest

from ml_core.inference import InferenceService

USER = {'gender': 'Female', 'age': 8, 'native_lang': True, 'other_lang': False}


@pytest.fixture(scope='module')
def service():
    return InferenceService(str(Path(__file__).parents[1] / 'ml_artifacts' / 'v5.0.0'))


def answers(failed):
    """`failed` tareas falladas en los tres intentos; el resto, a la primera."""
    return [
        {'clicks': 3, 'hits': 0, 'misses': 3, 'score': 0} if (i * 13) % 32 < failed
        else {'clicks': 1, 'hits': 1, 'misses': 0, 'score': 1}
        for i in range(32)
    ]


@pytest.mark.parametrize('failed', [24, 28, 32])
def test_failing_almost_everything_is_inconclusive(service, failed):
    outcome = service.predict(USER, answers(failed))
    assert outcome['prediction'] is False
    assert outcome['risk_level'] == 'No concluyente'
    assert outcome['trace']['inconclusive'] is True
    assert 'no puede estimar' in outcome['recommendation']


def test_perfect_answers_keep_low_level(service):
    outcome = service.predict(USER, answers(0))
    assert outcome['risk_level'] == 'Bajo'
    assert outcome['trace']['inconclusive'] is False


def test_alert_is_kept_below_training_range(service):
    outcome = service.predict(USER, answers(20))
    assert 'global_accuracy' in outcome['trace']['ood_features']
    assert outcome['prediction'] is True
    assert outcome['risk_level'] == 'Alto'
