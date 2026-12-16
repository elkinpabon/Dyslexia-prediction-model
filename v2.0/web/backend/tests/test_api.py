"""Tests de integración del API Flask.

Cubren el contrato completo que consume la app móvil: autenticación por
API key, health, model info, validación de payloads e inferencia real
(se carga el bundle de ml_artifacts).

Ejecutar desde web/backend:  python -m pytest tests -q
"""

import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from app import create_app  # noqa: E402
from app.config import TestingConfig  # noqa: E402
from app.routes import api  # noqa: E402
from ml_core import InferenceService  # noqa: E402

API_KEY = TestingConfig.API_KEY
HEADERS = {"Content-Type": "application/json", "X-Api-Key": API_KEY}


class SqliteMemoryConfig(TestingConfig):
    SQLALCHEMY_DATABASE_URI = "sqlite:///:memory:"


@pytest.fixture()
def client():
    app = create_app(SqliteMemoryConfig)
    with app.test_client() as test_client:
        yield test_client


def admin_headers(client):
    """Cabeceras con API key + token de administrador válido."""
    response = client.post(
        "/api/admin/login",
        json={
            "username": SqliteMemoryConfig.ADMIN_USERNAME,
            "password": SqliteMemoryConfig.ADMIN_PASSWORD,
        },
        headers=HEADERS,
    )
    token = response.get_json()["data"]["token"]
    return {**HEADERS, "Authorization": f"Bearer {token}"}


def valid_payload(n_rounds=32):
    return {
        "userId": "test_user",
        "childId": "test_child",
        "userName": "Tutor Test",
        "childName": "Nino Test",
        "childAge": 8,
        "user": {
            "gender": "Male",
            "age": 8,
            "native_lang": True,
            "other_lang": False,
        },
        "activities": [{
            "name": "screening_test",
            "displayName": "Prueba de Cribado",
            "rounds": [
                {"clicks": 10, "hits": 8, "misses": 2, "score": 8,
                 "accuracy": 0.8, "missrate": 0.2}
                for _ in range(n_rounds)
            ],
        }],
    }


class TestAuth:
    def test_health_no_requiere_api_key(self, client):
        response = client.get("/api/health")
        assert response.status_code == 200

    def test_endpoints_rechazan_sin_api_key(self, client):
        response = client.post(
            "/api/activities/rounds/evaluate", json=valid_payload()
        )
        assert response.status_code == 401

    def test_endpoints_rechazan_api_key_invalida(self, client):
        response = client.get(
            "/api/model/info", headers={"X-Api-Key": "clave-incorrecta"}
        )
        assert response.status_code == 401


class TestHealthAndInfo:
    def test_health_reporta_modelo_cargado(self, client):
        data = client.get("/api/health").get_json()["data"]
        assert data["model_loaded"] is True
        assert data["model_version"] is not None

    def test_health_devuelve_503_si_el_modelo_no_esta_disponible(self, client, monkeypatch):
        class UnavailableModel:
            is_ready = False
            load_error = "bundle no disponible"

        monkeypatch.setattr(api, "inference_service", UnavailableModel())
        response = client.get("/api/health")
        assert response.status_code == 503
        data = response.get_json()["data"]
        assert data["status"] == "degraded"
        assert data["model_loaded"] is False
        assert data["database_connected"] is True

    def test_model_info_expone_model_card(self, client):
        data = client.get("/api/model/info", headers=HEADERS).get_json()["data"]
        assert data["ready"] is True
        assert "decision_threshold" in data
        assert "risk_bands" in data
        assert "test_metrics" in data


class TestEvaluate:
    def test_evaluacion_exitosa_contrato_completo(self, client):
        response = client.post(
            "/api/activities/rounds/evaluate",
            json=valid_payload(),
            headers=admin_headers(client),
        )
        assert response.status_code == 200
        data = response.get_json()["data"]

        assert data["result"] in ("SÍ", "NO")
        assert 0 <= data["probability"] <= 100
        assert 0 <= data["confidence"] <= 100
        assert data["risk_level"] in ("Bajo", "Medio", "Alto")
        assert data["recommendation"]
        assert data["model"]["version"]

    def test_rechaza_payload_sin_user(self, client):
        payload = valid_payload()
        del payload["user"]
        response = client.post(
            "/api/activities/rounds/evaluate", json=payload, headers=admin_headers(client)
        )
        assert response.status_code == 400
        assert "user" in response.get_json()["message"]

    def test_rechaza_pocas_rondas(self, client):
        response = client.post(
            "/api/activities/rounds/evaluate",
            json=valid_payload(n_rounds=2),
            headers=admin_headers(client),
        )
        assert response.status_code == 400
        assert "rondas" in response.get_json()["message"]

    def test_rechaza_mas_de_32_rondas(self, client):
        # Nunca truncar en silencio: con >32 rondas parte del esfuerzo del
        # nino quedaria fuera de la prediccion sin aviso.
        response = client.post(
            "/api/activities/rounds/evaluate",
            json=valid_payload(n_rounds=33),
            headers=admin_headers(client),
        )
        assert response.status_code == 400
        assert "32" in response.get_json()["message"]

    def test_acepta_exactamente_32_rondas(self, client):
        # El test de cribado de la app envia exactamente 32 rondas.
        response = client.post(
            "/api/activities/rounds/evaluate",
            json=valid_payload(n_rounds=32),
            headers=admin_headers(client),
        )
        assert response.status_code == 200
        data = response.get_json()["data"]
        assert data["details"]["total_rounds"] == 32

    def test_rechaza_edad_invalida(self, client):
        payload = valid_payload()
        payload["user"]["age"] = 99
        response = client.post(
            "/api/activities/rounds/evaluate", json=payload, headers=admin_headers(client)
        )
        assert response.status_code == 400

    def test_edad_fuera_de_rango_de_entrenamiento_advierte(self, client):
        # El modelo se entreno con edades 7-17; el esquema admite 3-25.
        # Fuera de ese rango la prediccion se devuelve con advertencia
        # explicita y confianza degradada.
        payload = valid_payload()
        payload["user"]["age"] = 20
        payload["childAge"] = 20
        response = client.post(
            "/api/predict", json=payload, headers=admin_headers(client)
        )
        assert response.status_code == 200
        data = response.get_json()["data"]
        assert data["trace"]["age_out_of_range"] is True
        assert "edad" in data["recommendation"]

    def test_umbral_por_subgrupo_de_lengua_nativa(self, client, monkeypatch):
        baseline_dir = Path(__file__).resolve().parents[1] / "ml_artifacts" / "v4.2.0"
        service = InferenceService(str(baseline_dir))
        assert service.is_ready, service.load_error
        monkeypatch.setattr(api, "inference_service", service)
        # El model card de referencia define umbrales por subgrupo (igualdad de
        # oportunidad): la decision usa el umbral del grupo demografico.
        def applied(native):
            payload = valid_payload()
            payload["user"]["native_lang"] = native
            response = client.post(
                "/api/predict", json=payload, headers=admin_headers(client)
            )
            assert response.status_code == 200
            return response.get_json()["data"]["trace"]["applied_threshold"]

        native_threshold = applied(True)
        non_native_threshold = applied(False)
        # No nativos: umbral menor para retener la misma sensibilidad
        # con una prevalencia ~4x mas baja.
        assert non_native_threshold < native_threshold

    def test_predict_sin_persistencia(self, client):
        response = client.post(
            "/api/predict", json=valid_payload(), headers=admin_headers(client)
        )
        assert response.status_code == 200
        data = response.get_json()["data"]
        assert "probability" in data
        assert "risk_level" in data
        assert data["trace"]["rounds_used"] == 32

    def test_evaluacion_persiste_resultado(self, client):
        client.post(
            "/api/activities/rounds/evaluate",
            json=valid_payload(),
            headers=admin_headers(client),
        )
        results = client.get(
            "/api/results", headers=admin_headers(client)
        ).get_json()["data"]
        assert len(results) == 1
        assert results[0]["result"] in ("SÍ", "NO")


class TestAdminPanel:
    """Autenticación y autorización del panel de administración."""

    def test_login_correcto_emite_token(self, client):
        response = client.post(
            "/api/admin/login",
            json={
                "username": SqliteMemoryConfig.ADMIN_USERNAME,
                "password": SqliteMemoryConfig.ADMIN_PASSWORD,
            },
            headers=HEADERS,
        )
        assert response.status_code == 200
        data = response.get_json()["data"]
        assert data["token"]
        assert data["expires_in_seconds"] > 0

    def test_login_credenciales_incorrectas(self, client):
        response = client.post(
            "/api/admin/login",
            json={"username": "admin", "password": "incorrecta"},
            headers=HEADERS,
        )
        assert response.status_code == 401

    def test_datos_de_menores_requieren_token_admin(self, client):
        # Con solo la API key (como la app móvil) NO se puede listar.
        for path in ("/api/users", "/api/children", "/api/results",
                     "/api/statistics"):
            response = client.get(path, headers=HEADERS)
            assert response.status_code == 401, path

    def test_token_invalido_rechazado(self, client):
        response = client.get(
            "/api/users",
            headers={**HEADERS, "Authorization": "Bearer token-falso"},
        )
        assert response.status_code == 401

    def test_listados_accesibles_con_token(self, client):
        headers = admin_headers(client)
        for path in ("/api/users", "/api/children", "/api/results",
                     "/api/statistics"):
            response = client.get(path, headers=headers)
            assert response.status_code == 200, path

    def test_paginacion_de_resultados(self, client):
        # Dos evaluaciones persistidas; limit=1 devuelve solo una.
        for _ in range(2):
            client.post(
                "/api/activities/rounds/evaluate",
                json=valid_payload(),
                headers=admin_headers(client),
            )
        results = client.get(
            "/api/results?limit=1", headers=admin_headers(client)
        ).get_json()["data"]
        assert len(results) == 1

    def test_crear_usuario_valida_payload(self, client):
        # El alta administrativa conserva la validación; la app usa /auth/register.
        response = client.post("/api/users", json={}, headers=admin_headers(client))
        assert response.status_code == 400

        response = client.post(
            "/api/users",
            json={"id": "u1", "name": "Tutor", "age": 30,
                  "gender": "Male"},
            headers=admin_headers(client),
        )
        assert response.status_code == 200
