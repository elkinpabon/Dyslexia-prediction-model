"""ml_core: nucleo compartido de ML (features, esquema, inferencia).

Fuente unica de verdad importada por:
- El backend Flask (inferencia en produccion).
- El pipeline de entrenamiento en ml/ (via sys.path).

Esto garantiza que el feature engineering de entrenamiento e inferencia
sea EXACTAMENTE el mismo codigo, eliminando el train/serve skew.
"""

from ml_core.features import FEATURE_COLUMNS, build_feature_frame, payload_to_row
from ml_core.inference import InferenceService
from ml_core.schema import PayloadValidationError, validate_evaluation_payload

__all__ = [
    "FEATURE_COLUMNS",
    "build_feature_frame",
    "payload_to_row",
    "InferenceService",
    "PayloadValidationError",
    "validate_evaluation_payload",
]
