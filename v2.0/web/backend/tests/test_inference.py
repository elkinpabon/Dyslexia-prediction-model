"""Conclusiones del modelo oficial en los extremos."""

from pathlib import Path

import pytest

from ml_core.inference import InferenceService

USER = {'gender': 'Female', 'age': 8, 'native_lang': True, 'other_lang': False}


@pytest.fixture(scope='module')
def service():
    return InferenceService(str(Path(__file__).parents[1] / 'ml_artifacts' / 'v5.3.0'))


@pytest.fixture(scope='module')
def backup_service():
    """Versión de respaldo: su red sí necesita la regla de resultado no concluyente."""
    return InferenceService(str(Path(__file__).parents[1] / 'ml_artifacts' / 'v5.0.0'))


def answers(failed):
    """`failed` tareas falladas en los tres intentos; el resto, a la primera."""
    return [
        {'clicks': 3, 'hits': 0, 'misses': 3, 'score': 0} if (i * 13) % 32 < failed
        else {'clicks': 1, 'hits': 1, 'misses': 0, 'score': 1}
        for i in range(32)
    ]


@pytest.mark.parametrize('failed', [24, 28, 32])
def test_failing_almost_everything_is_never_low(service, failed):
    outcome = service.predict(USER, answers(failed))
    assert outcome['prediction'] is True
    assert outcome['risk_level'] in ('Medio', 'Alto')


def test_risk_grows_with_failed_tasks(service):
    risks = [service.predict(USER, answers(n))['probability'] for n in (0, 4, 8, 12, 16, 20)]
    assert risks == sorted(risks)


@pytest.mark.parametrize('failed', [24, 28, 32])
def test_failing_almost_everything_is_inconclusive(backup_service, failed):
    outcome = backup_service.predict(USER, answers(failed))
    assert outcome['prediction'] is False
    assert outcome['risk_level'] == 'No concluyente'
    assert outcome['trace']['inconclusive'] is True
    assert 'no puede estimar' in outcome['recommendation']


def test_perfect_answers_keep_low_level(service):
    outcome = service.predict(USER, answers(0))
    assert outcome['risk_level'] == 'Bajo'
    assert outcome['trace']['inconclusive'] is False
    # Acertar todo no es motivo para pedir que se repita la prueba.
    assert outcome['trace']['above_training_range'] is True
    assert 'repetir' not in outcome['recommendation']
    assert outcome['confidence'] > 0.5


def test_atypical_pattern_without_alert_is_inconclusive(backup_service):
    # Todas las tareas resueltas al segundo intento: acierto del 50 %, por
    # encima del percentil 1, pero ninguna a la primera. El modelo devuelve
    # su probabilidad mínima; presentarlo como "riesgo bajo" sería engañoso.
    rounds = [{'clicks': 2, 'hits': 1, 'misses': 1, 'score': 1} for _ in range(32)]
    outcome = backup_service.predict(USER, rounds)
    assert outcome['prediction'] is False
    assert len(outcome['trace']['ood_features']) >= 2
    assert outcome['trace']['above_training_range'] is False
    assert outcome['trace']['inconclusive'] is True
    assert outcome['risk_level'] == 'No concluyente'
    assert 'menor confiabilidad' not in outcome['recommendation']


def test_strong_performance_is_not_inconclusive(service):
    # 28 de 32 tareas a la primera: mejor que casi todo el entrenamiento en
    # dos indicadores, sin llegar al 100 %. Debe salir "Bajo", sin reparos.
    rounds = [{'clicks': 2, 'hits': 1, 'misses': 1, 'score': 1} if i % 8 == 0 else
              {'clicks': 1, 'hits': 1, 'misses': 0, 'score': 1} for i in range(32)]
    outcome = service.predict(USER, rounds)
    assert outcome['trace']['out_of_distribution'] is True
    assert outcome['trace']['above_training_range'] is True
    assert outcome['trace']['inconclusive'] is False
    assert outcome['risk_level'] == 'Bajo'
    assert 'repetir' not in outcome['recommendation']


def test_typical_patterns_keep_their_level(service):
    def rounds(fails):
        return [{'clicks': fails(i) + 1, 'hits': 1, 'misses': fails(i), 'score': 1}
                for i in range(32)]

    some = service.predict(USER, rounds(lambda i: 1 if i % 4 == 0 else 0))
    assert some['trace']['inconclusive'] is False
    assert some['risk_level'] == 'Bajo'
    half = service.predict(USER, rounds(lambda i: i % 2))
    assert half['trace']['inconclusive'] is False
    assert half['probability'] > some['probability']


def test_alert_is_kept_below_training_range(service):
    outcome = service.predict(USER, answers(20))
    assert 'global_accuracy' in outcome['trace']['ood_features']
    assert outcome['prediction'] is True
    assert outcome['risk_level'] == 'Alto'
