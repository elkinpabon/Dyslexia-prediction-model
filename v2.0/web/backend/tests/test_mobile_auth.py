import os
import sys
from datetime import date, datetime, timedelta
from pathlib import Path

import pytest
from werkzeug.security import check_password_hash

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from app import create_app
from app.config import TestingConfig
from app.models.database import ActivityRound, Child, TestResult, User, db, edad_en
from app.models.mobile_auth import SesionAcceso
from app.routes import api
from app.routes.mobile import _attempts
from app.services import mobile_auth_service
from ml_core import InferenceService
from test_api import valid_payload

KEY = {'X-Api-Key': TestingConfig.API_KEY}


@pytest.fixture
def app():
    _attempts.clear()
    return create_app(TestingConfig)


@pytest.fixture
def client(app):
    return app.test_client()


def register(client, name='tutor', **changes):
    data = {'username': name, 'email': name + '@example.test', 'name': 'Tutor de prueba',
            'age': 30, 'password': 'ClaveDePrueba123!', **changes}
    response = client.post('/api/auth/register', json=data, headers=KEY)
    assert response.status_code == 201
    return response.json['data']


def auth(session):
    return {**KEY, 'Authorization': 'Bearer ' + session['access_token']}


def nacimiento(edad, dias=30):
    """Fecha de quien cumplió esa edad hace los días indicados."""
    dia = date.today() - timedelta(days=dias)
    return date(dia.year - edad, dia.month, min(dia.day, 28)).isoformat()


def child(client, session, client_id='child-one'):
    response = client.post('/api/mobile/children', headers=auth(session), json={
        'name': 'Perfil de prueba', 'age': 8, 'gender': 'Female', 'consent': True,
        'native_lang': False, 'other_lang': True, 'client_id': client_id,
        'birth_date': nacimiento(8), 'notes': 'Prueba de sincronización',
    })
    assert response.status_code in (200, 201)
    return response.json['data']


def test_register_hashes_password_and_tokens_without_leaking_them(client, app):
    session = register(client)
    with app.app_context():
        account = db.session.get(User, session['profile']['id'])
        assert account.password_hash != 'ClaveDePrueba123!'
        assert check_password_hash(account.password_hash, 'ClaveDePrueba123!')
        stored = SesionAcceso.query.one()
        assert stored.access_hash != session['access_token']
        assert stored.refresh_hash != session['refresh_token']
    response = client.get('/api/auth/me', headers=auth(session))
    assert response.status_code == 200
    assert 'password' not in response.get_data(as_text=True)
    assert session['access_token'] not in response.get_data(as_text=True)


def test_mantenimiento_bloquea_apis_sin_afectar_salud(client, app):
    app.config['DATOS_EN_MANTENIMIENTO'] = True
    assert client.get('/api/health').status_code == 200
    for metodo, ruta in (
        ('GET', '/api/mobile/children'), ('POST', '/api/auth/login'),
        ('GET', '/api/app/updates/android'), ('DELETE', '/api/auth/me'),
    ):
        respuesta = client.open(ruta, method=metodo, headers=KEY)
        assert respuesta.status_code == 503
        assert respuesta.json['error_code'] == 'MANTENIMIENTO'


def test_login_survives_a_new_client_and_normalizes_username(client, app):
    registered = register(client, 'Ángela')
    other_device = app.test_client()
    response = other_device.post('/api/auth/login', headers=KEY,
        json={'username': '  ÁNGELA  ', 'password': 'ClaveDePrueba123!'})
    assert response.status_code == 200
    assert response.json['data']['profile']['id'] == registered['profile']['id']
    assert response.json['data']['access_token'] != registered['access_token']


def test_registration_never_claims_an_existing_legacy_profile_by_id_or_name(client, app):
    with app.app_context():
        db.session.add(User(id='legacy-profile', name='Tutor de prueba', age=30, gender='M'))
        db.session.commit()
    session = register(client, id='legacy-profile')
    assert session['profile']['id'] != 'legacy-profile'
    with app.app_context():
        assert db.session.get(User, 'legacy-profile') is not None


def test_duplicate_user_and_email_do_not_overwrite_password(client):
    register(client)
    for data in [{'username': 'TUTOR', 'email': 'other@example.test'}, {'username': 'other', 'email': 'TUTOR@EXAMPLE.TEST'}]:
        response = client.post('/api/auth/register', headers=KEY,
            json={**data, 'name': 'Otro', 'age': 30, 'password': 'OtraClave123!'})
        assert response.status_code == 409
    assert client.post('/api/auth/login', headers=KEY,
        json={'username': 'tutor', 'password': 'ClaveDePrueba123!'}).status_code == 200


def test_wrong_password_and_missing_account_have_the_same_response(client):
    register(client)
    responses = [client.post('/api/auth/login', headers=KEY,
        json={'username': name, 'password': 'incorrecta'}) for name in ('tutor', 'unknown')]
    assert [r.status_code for r in responses] == [401, 401]
    assert responses[0].json == responses[1].json


def test_refresh_rotates_both_tokens_and_revokes_old_values(client):
    previous = register(client)
    response = client.post('/api/auth/refresh', headers=KEY, json={'refresh_token': previous['refresh_token']})
    assert response.status_code == 200
    renewed = response.json['data']
    assert client.get('/api/auth/me', headers=auth(previous)).status_code == 401
    assert client.get('/api/auth/me', headers=auth(renewed)).status_code == 200
    assert client.post('/api/auth/refresh', headers=KEY, json={'refresh_token': previous['refresh_token']}).status_code == 401


def test_expired_access_refresh_and_logout_are_enforced(client, app):
    session = register(client)
    with app.app_context():
        stored = SesionAcceso.query.one()
        stored.access_expires_at = datetime.utcnow() - timedelta(seconds=1)
        db.session.commit()
    assert client.get('/api/auth/me', headers=auth(session)).status_code == 401
    renewed = client.post('/api/auth/refresh', headers=KEY, json={'refresh_token': session['refresh_token']}).json['data']
    assert client.post('/api/auth/logout', headers=auth(renewed)).status_code == 200
    assert client.get('/api/auth/me', headers=auth(renewed)).status_code == 401
    assert client.post('/api/auth/refresh', headers=KEY, json={'refresh_token': renewed['refresh_token']}).status_code == 401


def test_children_and_results_are_isolated_between_tutors(client):
    first, second = register(client, 'first'), register(client, 'second')
    profile = child(client, first)
    assert child(client, first)['id'] == profile['id']  # reintento idempotente
    assert client.get('/api/mobile/children', headers=auth(second)).json['data'] == []
    for method in ('GET', 'PUT', 'DELETE'):
        response = client.open('/api/mobile/children/' + profile['id'], method=method,
            headers=auth(second), json={'name': 'No permitido'})
        assert response.status_code == 404
    assert client.get('/api/mobile/results', headers=auth(second)).json['data'] == []


def test_mobile_session_cannot_use_admin_endpoints(client):
    session = register(client)
    for path in ('/api/users', '/api/children', '/api/results', '/api/statistics'):
        assert client.get(path, headers=auth(session)).status_code == 401
    assert client.post('/api/users', headers=KEY, json={}).status_code == 401
    assert client.post('/api/children', headers=KEY, json={}).status_code == 401
    assert client.post('/api/activities/rounds/evaluate', headers=KEY, json=valid_payload()).status_code == 401
    assert client.post('/api/speech/synthesize', headers=KEY, json={'text': 'Hola'}).status_code == 401


def test_evaluation_uses_authenticated_owner_and_rejects_another_child(client):
    first, second = register(client, 'first'), register(client, 'second')
    profile = child(client, first)
    data = valid_payload()
    data['userId'], data['childId'] = first['profile']['id'], profile['id']
    assert client.post('/api/activities/rounds/evaluate', json=data, headers=auth(second)).status_code == 403
    data['userId'] = second['profile']['id']
    assert client.post('/api/activities/rounds/evaluate', json=data, headers=auth(second)).status_code == 404
    data['userId'] = first['profile']['id']
    response = client.post('/api/activities/rounds/evaluate', json=data, headers=auth(first))
    assert response.status_code == 200
    assert response.json['data']['id'] is not None
    assert len(client.get('/api/mobile/results', headers=auth(first)).json['data']) == 1
    assert client.get('/api/mobile/results', headers=auth(second)).json['data'] == []


@pytest.mark.parametrize('n_rounds, status', [(31, 400), (32, 200), (33, 400)])
def test_neural_bundle_evaluates_mobile_screening(client, monkeypatch, n_rounds, status):
    model_dir = Path(__file__).resolve().parents[1] / 'ml_artifacts' / 'v5.3.0'
    service = InferenceService(str(model_dir))
    assert service.is_ready, service.load_error
    monkeypatch.setattr(api, 'inference_service', service)

    session = register(client)
    profile = child(client, session)
    payload = valid_payload(n_rounds)
    payload.update(userId=session['profile']['id'], childId=profile['id'])
    # Ejemplo de cribado: rondas de una respuesta, rondas con varias y una sin intentos.
    rounds = payload['activities'][0]['rounds']
    for i in range(n_rounds):
        hits, misses = ((0, 0), (1, 0), (0, 1), (3, 2))[i % 4]
        clicks = hits + misses
        rounds[i].update(clicks=clicks, hits=hits, misses=misses, score=hits,
                         accuracy=hits / clicks if clicks else 0,
                         missrate=misses / clicks if clicks else 0)
    response = client.post('/api/activities/rounds/evaluate', json=payload, headers=auth(session))
    assert response.status_code == status, response.get_json()
    results = client.get('/api/mobile/results', headers=auth(session)).json['data']
    if status == 400:
        assert results == []
        return

    data = response.json['data']
    assert data['model']['type'] == 'mlp_monotone_trees_sigmoid_calibrated'
    assert data['model']['version'] == '5.3.0'
    assert data['details']['total_rounds'] == 32
    assert 0 <= data['probability'] <= 100
    assert data['risk_level'] in ('Bajo', 'Medio', 'Alto')
    assert data['result'] in ('SÍ', 'NO')
    assert len(results) == 1
    assert results[0]['id'] == data['id']
    assert results[0]['details']['model_version'] == '5.3.0'
    assert len(results[0]['details']['rounds']) == 32


def test_delete_account_cascades_profiles_results_rounds_and_sessions(client, app):
    session = register(client)
    profile = child(client, session)
    data = valid_payload()
    data.update(userId=session['profile']['id'], childId=profile['id'])
    assert client.post('/api/activities/rounds/evaluate', json=data, headers=auth(session)).status_code == 200
    assert client.delete('/api/auth/me', headers=auth(session)).status_code == 200
    with app.app_context():
        for model in (User, Child, TestResult, ActivityRound, SesionAcceso):
            assert model.query.count() == 0


def test_password_reset_requires_an_emailed_one_time_token_and_revokes_sessions(
        client, app, monkeypatch):
    session = register(client)
    app.config.update(SMTP_HOST='test.invalid', SMTP_FROM='test@example.test')
    sent = []
    monkeypatch.setattr(mobile_auth_service, 'send_reset_email', lambda email, token: sent.append((email, token)))
    response = client.post('/api/auth/password/reset/request', headers=KEY, json={'email': 'tutor@example.test'})
    assert response.status_code == 200
    token = sent[0][1]
    assert token not in response.get_data(as_text=True)
    assert client.post('/api/auth/password/reset/confirm', headers=KEY,
        json={'token': 'invalid', 'password': 'NuevaClave123!'}).status_code == 400
    assert client.post('/api/auth/password/reset/confirm', headers=KEY,
        json={'token': token, 'password': 'NuevaClave123!'}).status_code == 200
    assert client.post('/api/auth/password/reset/confirm', headers=KEY,
        json={'token': token, 'password': 'OtraClave123!'}).status_code == 400
    assert client.get('/api/auth/me', headers=auth(session)).status_code == 401
    assert client.post('/api/auth/login', headers=KEY,
        json={'username': 'tutor', 'password': 'NuevaClave123!'}).status_code == 200


def test_la_sesion_puede_renovarse_y_revocarse(client, app):
    anterior = register(client, is_teacher=True)
    identificador = anterior['profile']['id']
    respuesta = client.put('/api/auth/me', headers=auth(anterior),
                           json={'name': 'Docente de prueba', 'age': 40})
    assert respuesta.status_code == 200
    assert respuesta.json['data']['is_teacher']
    with app.app_context():
        cuenta = db.session.get(User, identificador)
        assert cuenta.name == 'Docente de prueba'
        assert cuenta.age == 40

    renovada = client.post('/api/auth/refresh', headers=KEY,
                           json={'refresh_token': anterior['refresh_token']})
    assert renovada.status_code == 200
    vigente = renovada.json['data']
    assert client.get('/api/auth/me', headers=auth(anterior)).status_code == 401
    assert client.post('/api/auth/logout', headers=auth(vigente)).status_code == 200
    assert client.get('/api/auth/me', headers=auth(vigente)).status_code == 401
    inicio = client.post('/api/auth/login', headers=KEY,
                         json={'username': 'tutor', 'password': 'ClaveDePrueba123!'})
    assert inicio.status_code == 200
    assert client.delete('/api/auth/me', headers=auth(inicio.json['data'])).status_code == 200
    with app.app_context():
        assert db.session.get(User, identificador) is None
        assert SesionAcceso.query.count() == 0


def test_reset_without_smtp_is_explicit_and_never_returns_a_token(client, app):
    register(client)
    app.config.update(SMTP_HOST='', SMTP_FROM='')
    response = client.post('/api/auth/password/reset/request', headers=KEY, json={'email': 'tutor@example.test'})
    assert response.status_code == 503
    assert response.json['error_code'] == 'MAIL_NOT_CONFIGURED'


def test_recovery_email_has_text_html_and_inline_app_icon(app, monkeypatch):
    from contextlib import nullcontext
    from email import policy
    from email.parser import BytesParser
    from unittest.mock import Mock

    smtp = Mock()
    monkeypatch.setattr(mobile_auth_service.smtplib, 'SMTP', lambda *args, **kwargs: nullcontext(smtp))
    app.config.update(SMTP_HOST='test.invalid', SMTP_FROM='DyslexiaApp <acceso@example.test>')
    token = 'codigo-de-prueba-contiguo'
    with app.app_context():
        mobile_auth_service.send_reset_email('tutor@example.test', token)

    smtp.send_message.assert_called_once()
    mensaje = BytesParser(policy=policy.default).parsebytes(smtp.send_message.call_args.args[0].as_bytes())
    assert mensaje['Subject'] == 'DyslexiaApp: restablecimiento de contraseña'
    texto = mensaje.get_body(preferencelist=('plain',)).get_content()
    html = mensaje.get_body(preferencelist=('html',)).get_content()
    iconos = [parte for parte in mensaje.walk() if parte.get_content_type() == 'image/png']
    assert token in texto and token in html
    assert '15 minutos' in texto and '15 minutos' in html
    assert len(iconos) == 1
    assert f'src="cid:{iconos[0]["Content-ID"][1:-1]}"' in html
    assert iconos[0].get_content_disposition() == 'inline'
    assert iconos[0].get_content().startswith(b'\x89PNG\r\n\x1a\n')


def test_auth_attempts_are_rate_limited(client, app):
    app.config['MOBILE_AUTH_MAX_REQUESTS'] = 1
    data = {'username': 'missing', 'password': 'incorrecta'}
    assert client.post('/api/auth/login', headers=KEY, json=data).status_code == 401
    assert client.post('/api/auth/login', headers=KEY, json=data).status_code == 429


def test_resolving_a_mobile_identity_uses_one_database_query(client, app):
    from sqlalchemy import event
    session = register(client)
    statements = []
    with app.app_context():
        engine = db.engine
        def capture(connection, cursor, statement, parameters, context, many):
            statements.append(statement)
        event.listen(engine, 'before_cursor_execute', capture)
        try:
            assert client.get('/api/auth/me', headers=auth(session)).status_code == 200
        finally:
            event.remove(engine, 'before_cursor_execute', capture)
    assert len(statements) == 1


def test_perfiles_solo_de_7_a_12_anos(client):
    session = register(client)

    def crear(**datos):
        return client.post('/api/mobile/children', headers=auth(session), json={
            'name': 'Perfil', 'gender': 'Male', 'consent': True, **datos})

    for edad in (7, 12):
        assert crear(age=edad).status_code == 201
    for edad in (1, 6, 13, 25, 8.5, True, '8', None):
        respuesta = crear(age=edad)
        assert respuesta.status_code == 400
        assert '7 y 12' in respuesta.json['message']
    # La fecha de nacimiento manda sobre la edad enviada.
    assert crear(age=8, birth_date=nacimiento(13)).status_code == 400
    assert crear(age=8, birth_date=nacimiento(6)).status_code == 400
    creado = crear(age=8, birth_date=nacimiento(11))
    assert creado.status_code == 201 and creado.json['data']['age'] == 11
    ruta = '/api/mobile/children/' + creado.json['data']['id']
    editar = {'name': 'Perfil', 'gender': 'Male', 'consent': True}
    assert client.put(ruta, headers=auth(session), json={**editar, 'age': 13}).status_code == 400
    assert client.put(ruta, headers=auth(session), json={**editar, 'age': 12}).status_code == 200


def test_edad_cumplida_en_el_limite():
    assert edad_en(date(2019, 12, 24), date(2026, 12, 24)) == 7
    assert edad_en(date(2019, 12, 25), date(2026, 12, 24)) == 6
    assert edad_en(date(2013, 12, 25), date(2026, 12, 24)) == 12
    assert edad_en(date(2013, 12, 24), date(2026, 12, 24)) == 13


def test_perfil_antiguo_fuera_de_rango_no_inicia_cribado(client, app):
    session = register(client)
    perfil = child(client, session)
    with app.app_context():
        registro = db.session.get(Child, perfil['id'])
        registro.birth_date = date.fromisoformat(nacimiento(13))
        db.session.commit()
    assert client.get('/api/mobile/children', headers=auth(session)).json['data'][0]['age'] == 13
    payload = valid_payload()
    payload.update(userId=session['profile']['id'], childId=perfil['id'])
    respuesta = client.post('/api/activities/rounds/evaluate', headers=auth(session), json=payload)
    assert respuesta.status_code == 400 and '7 a 12' in respuesta.json['message']
    ruta = f"/api/learning/students/{perfil['id']}/assignments"
    cribado = client.post(ruta, headers=auth(session),
                          json={'activity': 'screening_test', 'client_id': 'test_assignment_02'})
    assert cribado.status_code == 400 and '7 a 12' in cribado.json['message']
    practica = client.post(ruta, headers=auth(session),
                           json={'activity': 'audio_dictation', 'client_id': 'test_assignment_03'})
    assert practica.status_code == 201


def test_reenviar_la_misma_prueba_no_duplica_el_resultado(client, app):
    session = register(client)
    perfil = child(client, session)
    payload = valid_payload()
    payload.update(userId=session['profile']['id'], childId=perfil['id'], clientResultId='pending_1766600000000')

    def evaluar(datos):
        respuesta = client.post('/api/activities/rounds/evaluate', headers=auth(session), json=datos)
        assert respuesta.status_code == 200, respuesta.json
        return respuesta.json['data']

    primero, repetido = evaluar(payload), evaluar(payload)
    assert repetido['id'] == primero['id']
    for clave in ('result', 'probability', 'confidence', 'risk_level', 'recommendation'):
        assert repetido[clave] == primero[clave]
    assert repetido['details']['total_rounds'] == 32
    assert repetido['model']['version'] == primero['model']['version']
    # Otra prueba con las mismas respuestas sí es un resultado nuevo.
    otra = evaluar({**payload, 'clientResultId': 'pending_1766600999999'})
    assert otra['id'] != primero['id']

    # Las versiones anteriores de la app no envían identificador.
    antiguo = {k: v for k, v in payload.items() if k != 'clientResultId'}
    antiguo['activities'] = [{'name': 'screening_test', 'rounds': [
        {'clicks': 2, 'hits': 1, 'misses': 1, 'score': 1} for _ in range(32)]}]
    a, b = evaluar(antiguo), evaluar(antiguo)
    assert a['id'] == b['id'] and a['id'] not in (primero['id'], otra['id'])
    with app.app_context():
        fila = db.session.get(TestResult, a['id'])
        fila.created_at = datetime.utcnow() - timedelta(minutes=10)
        db.session.commit()
    assert evaluar(antiguo)['id'] != a['id']
    with app.app_context():
        assert db.session.scalar(db.select(db.func.count()).select_from(TestResult)) == 4
    historial = client.get('/api/mobile/results', headers=auth(session)).json['data']
    assert len(historial) == 4
