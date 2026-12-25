"""Validacion del payload de evaluacion que envia la app movil.

Validacion explicita y con mensajes accionables: el backend nunca pasa
datos sin sanear al modelo.
"""

from __future__ import annotations

from typing import Any, Dict, List, Tuple

MAX_ROUNDS = 32
MIN_ROUNDS = 32
MAX_METRIC_VALUE = 10_000
# Población objetivo del proyecto: niños de 7 a 12 años.
AGE_RANGE = (7, 12)


class PayloadValidationError(ValueError):
    """Error de validacion con mensaje apto para devolver al cliente."""


def validate_evaluation_payload(data: Any) -> Tuple[Dict[str, Any], List[Dict[str, Any]]]:
    """Valida y normaliza el payload de evaluación de 32 rondas.

    Returns:
        (user, rounds): usuario normalizado y lista plana de 32 rondas
        (todas las actividades concatenadas en orden).

    Raises:
        PayloadValidationError: con el primer problema encontrado.
    """
    if not isinstance(data, dict):
        raise PayloadValidationError("El cuerpo debe ser un objeto JSON")

    user = data.get("user")
    if not isinstance(user, dict):
        raise PayloadValidationError(
            "Campo 'user' requerido con gender, age, native_lang, other_lang"
        )

    age = user.get("age")
    if not isinstance(age, (int, float)) or not (AGE_RANGE[0] <= age <= AGE_RANGE[1]):
        raise PayloadValidationError(
            f"La prueba está dirigida a niños de {AGE_RANGE[0]} a {AGE_RANGE[1]} años."
        )

    gender = str(user.get("gender", "")).lower()
    if gender not in ("male", "female", "m", "f"):
        raise PayloadValidationError("'user.gender' debe ser 'Male' o 'Female'")

    activities = data.get("activities")
    if not isinstance(activities, list) or not activities:
        raise PayloadValidationError(
            "Campo 'activities' requerido: lista no vacia de actividades con rondas"
        )

    rounds: List[Dict[str, Any]] = []
    for a_idx, activity in enumerate(activities):
        if not isinstance(activity, dict):
            raise PayloadValidationError(f"activities[{a_idx}] debe ser un objeto")
        activity_rounds = activity.get("rounds", [])
        if not isinstance(activity_rounds, list):
            raise PayloadValidationError(
                f"activities[{a_idx}].rounds debe ser una lista"
            )
        for r_idx, rnd in enumerate(activity_rounds):
            rounds.append(_validate_round(rnd, a_idx, r_idx))

    if len(rounds) < MIN_ROUNDS:
        raise PayloadValidationError(
            f"Se requieren exactamente {MIN_ROUNDS} rondas para una prediccion "
            f"confiable (recibidas: {len(rounds)})"
        )

    # Rechazo explicito, NUNCA truncado silencioso: descartar rondas
    # significaria que parte del esfuerzo del nino no cuenta para la
    # prediccion sin que nadie lo sepa.
    if len(rounds) > MAX_ROUNDS:
        raise PayloadValidationError(
            f"El modelo admite como maximo {MAX_ROUNDS} rondas "
            f"(recibidas: {len(rounds)})"
        )

    normalized_user = {
        "gender": "Male" if gender.startswith("m") else "Female",
        "age": float(age),
        "native_lang": bool(user.get("native_lang", True)),
        "other_lang": bool(user.get("other_lang", False)),
    }
    return normalized_user, rounds


def _validate_round(rnd: Any, a_idx: int, r_idx: int) -> Dict[str, Any]:
    where = f"activities[{a_idx}].rounds[{r_idx}]"
    if not isinstance(rnd, dict):
        raise PayloadValidationError(f"{where} debe ser un objeto")

    out: Dict[str, Any] = {}
    for key in ("clicks", "hits", "misses", "score"):
        value = rnd.get(key, 0)
        if not isinstance(value, (int, float)) or isinstance(value, bool):
            raise PayloadValidationError(f"{where}.{key} debe ser numerico")
        if value < 0 or value > MAX_METRIC_VALUE:
            raise PayloadValidationError(
                f"{where}.{key} fuera de rango [0, {MAX_METRIC_VALUE}]"
            )
        out[key] = float(value)

    for key in ("accuracy", "missrate"):
        value = rnd.get(key)
        if value is not None:
            if not isinstance(value, (int, float)) or isinstance(value, bool):
                raise PayloadValidationError(f"{where}.{key} debe ser numerico")
            out[key] = float(min(max(value, 0.0), 1.0))

    return out
