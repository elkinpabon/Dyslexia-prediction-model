from datetime import datetime, timedelta

from app.models.database import TestResult as Result, db
from app.models.learning import LearningAssignment, StudentAccessCode, StudentSession
from app.routes import api
from app.services import learning_service
from test_mobile_auth import KEY, app, auth, child, client, register


def assign(client, adult, profile, activity='screening_test'):
    response = client.post(f"/api/learning/students/{profile['id']}/assignments",
                           json={'activity': activity, 'client_id': 'test_assignment_01'}, headers=auth(adult))
    assert response.status_code == 201, response.json
    return response.json['data']


def code(client, adult, assignment):
    response = client.post(f"/api/learning/assignments/{assignment['id']}/code", headers=auth(adult))
    assert response.status_code == 200
    return response.json['data']['code']


def enter(client, pin):
    response = client.post('/api/student/access', json={'code': pin}, headers=KEY)
    assert response.status_code == 200, response.json
    data = response.json['data']
    assert not {'child_id', 'owner_id', 'name', 'demographics', 'result_id'} & data.keys()
    return {**KEY, 'Authorization': 'Student ' + data['token']}


def rounds(count):
    return [{'round_number': i, 'clicks': 2, 'hits': 1, 'misses': 1, 'score': 1}
            for i in range(1, count + 1)]


def test_classroom_and_assignment_permissions(client):
    teacher, family = register(client, 'docente', is_teacher=True), register(client, 'familia')
    assert teacher['profile']['is_teacher'] is True
    assert family['profile']['is_teacher'] is False
    student = child(client, teacher)
    assert client.post('/api/learning/classrooms', json={'name': 'Lectura'}, headers=auth(family)).status_code == 403
    room = client.post('/api/learning/classrooms', json={'name': 'Lectura'}, headers=auth(teacher)).json['data']
    endpoint = f"/api/learning/students/{student['id']}/classroom"
    assert client.put(endpoint, json={'classroom_id': room['id']}, headers=auth(family)).status_code == 404
    assert client.put(endpoint, json={'classroom_id': room['id']}, headers=auth(teacher)).status_code == 200
    attempt = assign(client, teacher, student)
    assert assign(client, teacher, student)['id'] == attempt['id']
    assert client.post(f"/api/learning/assignments/{attempt['id']}/code", headers=auth(family)).status_code == 404
    assert client.get('/api/learning/dashboard', headers=auth(family)).json['data']['students'] == []
    roster = client.get('/api/learning/dashboard', headers=auth(teacher)).json['data']['students']
    assert roster[0]['classroom_id'] == room['id']
    assert roster[0]['assignment']['status'] == 'assigned'
    assert client.get('/api/admin/learning/dashboard', headers=auth(teacher)).status_code == 401
    assert client.put('/api/learning/role', json={'is_teacher': True},
                      headers=auth(family)).json['data']['is_teacher'] is True
    assert client.get('/api/auth/me', headers=auth(family)).json['data']['is_teacher'] is True


def test_code_is_single_use_and_transfer_revokes_previous_device(client, app):
    adult = register(client)
    attempt = assign(client, adult, child(client, adult))
    pin = code(client, adult, attempt)
    assert len(pin) == 4 and pin.isdecimal()
    old_device = enter(client, pin)
    assert client.post('/api/student/access', json={'code': pin}, headers=KEY).status_code == 404
    assert client.get('/api/mobile/children', headers=old_device).status_code == 401
    assert client.post('/api/student/start', headers=old_device).status_code == 200
    assert client.put('/api/student/progress', headers=old_device, json={'rounds': rounds(3)}).status_code == 200
    new_device = enter(client, code(client, adult, attempt))
    assert client.get('/api/student/session', headers=old_device).status_code == 401
    assert client.get('/api/student/session', headers=new_device).json['data']['rounds'] == rounds(3)
    assert client.put('/api/student/progress', headers=new_device, json={'rounds': rounds(1)}).status_code == 200
    modified = rounds(3)
    modified[0]['score'] = 0
    assert client.put('/api/student/progress', headers=new_device, json={'rounds': modified}).status_code == 409
    with app.app_context():
        assert db.session.get(StudentSession, attempt['id']).token_hash != new_device['Authorization'].split()[1]
        row = db.session.get(LearningAssignment, attempt['id'])
        assert learning_service.status_for(row, now=datetime.utcnow() + timedelta(minutes=3)) == 'stale'


def test_expired_code_and_attempt_limit(client, app):
    adult = register(client)
    attempt = assign(client, adult, child(client, adult))
    pin = code(client, adult, attempt)
    with app.app_context():
        record = db.session.scalar(db.select(StudentAccessCode))
        record.expires_at = datetime.utcnow() - timedelta(seconds=1)
        db.session.commit()
    for _ in range(6):
        assert client.post('/api/student/access', json={'code': pin}, headers=KEY).status_code == 404
    assert client.post('/api/student/access', json={'code': pin}, headers=KEY).status_code == 429


def test_submission_persists_without_model_and_retries_once(client, app, monkeypatch):
    adult = register(client)
    attempt = assign(client, adult, child(client, adult))
    student = enter(client, code(client, adult, attempt))
    assert client.post('/api/student/submit', json={'rounds': rounds(32)}, headers=student).status_code == 409
    client.post('/api/student/start', headers=student)
    assert client.post('/api/student/submit', json={'rounds': rounds(31)}, headers=student).status_code == 400
    with monkeypatch.context() as patch:
        patch.setattr(api, 'inference_service', type('Offline', (), {'is_ready': False})())
        assert client.post('/api/student/submit', json={'rounds': rounds(32)}, headers=student).json['data'] == {'submitted': True}
        roster = client.get('/api/learning/dashboard', headers=auth(adult)).json['data']['students']
        assert roster[0]['assignment']['status'] == 'pending_result'
        assert roster[0]['assignment']['completed_rounds'] == 32
    retry = f"/api/learning/assignments/{attempt['id']}/evaluate"
    assert client.post(retry, headers=auth(adult)).status_code == 200
    assert client.post(retry, headers=auth(adult)).status_code == 200
    assert client.post('/api/student/submit', json={'rounds': rounds(32)}, headers=student).status_code == 200
    with app.app_context():
        assert db.session.scalar(db.select(db.func.count()).select_from(Result)) == 1


def test_random_order_reaches_model_in_bank_order(client, app, monkeypatch):
    adult = register(client)
    attempt = assign(client, adult, child(client, adult))
    student = enter(client, code(client, adult, attempt))
    client.post('/api/student/start', headers=student)
    # Se presentan al revés: la tarea n tiene n aciertos.
    shuffled = [{'round_number': i, 'task_number': 33 - i, 'clicks': 33 - i, 'hits': 33 - i, 'misses': 0,
                 'score': 33 - i} for i in range(1, 33)]
    repeated = [shuffled[0], {**shuffled[1], 'task_number': 32}]
    assert client.put('/api/student/progress', json={'rounds': repeated}, headers=student).status_code == 400
    outside = [{**shuffled[0], 'task_number': 33}]
    assert client.put('/api/student/progress', json={'rounds': outside}, headers=student).status_code == 400
    assert client.put('/api/student/progress', json={'rounds': shuffled[:5]}, headers=student).status_code == 200
    assert client.get('/api/student/session', headers=student).json['data']['rounds'] == shuffled[:5]

    received, predict = [], api.inference_service.predict

    def spy(user, rounds):
        received.extend(rounds)
        return predict(user, rounds)

    monkeypatch.setattr(api.inference_service, 'predict', spy)
    assert client.post('/api/student/submit', json={'rounds': shuffled}, headers=student).status_code == 200
    if not received:
        retry = f"/api/learning/assignments/{attempt['id']}/evaluate"
        assert client.post(retry, headers=auth(adult)).status_code == 200
    assert [row['hits'] for row in received] == list(range(1, 33))
    with app.app_context():
        result = db.session.scalar(db.select(Result))
        assert [(row.round_number, row.hits) for row in result.rounds] == [(n, n) for n in range(1, 33)]


def test_practice_does_not_invoke_prediction(client, app):
    adult = register(client)
    assignment = assign(client, adult, child(client, adult), 'audio_dictation')
    student = enter(client, code(client, adult, assignment))
    client.post('/api/student/start', headers=student)
    assert client.post('/api/student/submit', json={'rounds': rounds(10)}, headers=student).status_code == 200
    with app.app_context():
        assert db.session.get(LearningAssignment, assignment['id']).completed_at is not None
        assert db.session.scalar(db.select(db.func.count()).select_from(Result)) == 0


def test_creates_profile_in_owned_classroom_and_cancellation_revokes_session(client, app):
    teacher = register(client, 'profesor', is_teacher=True)
    another = register(client, 'otrodocente', is_teacher=True)
    room = client.post('/api/learning/classrooms', json={'name': 'Lectura'}, headers=auth(teacher)).json['data']
    payload = {'name': 'Alumno de prueba', 'age': 8, 'gender': 'Female',
               'consent': True, 'classroom_id': room['id']}
    assert client.post('/api/mobile/children', json=payload, headers=auth(another)).status_code == 404
    response = client.post('/api/mobile/children', json=payload, headers=auth(teacher))
    assert response.status_code == 201
    profile = response.json['data']
    assert client.get('/api/learning/dashboard', headers=auth(teacher)).json['data']['students'][0]['classroom_id'] == room['id']
    assignment = assign(client, teacher, profile)
    student = enter(client, code(client, teacher, assignment))
    client.post('/api/student/start', headers=student)
    client.put('/api/student/progress', json={'rounds': rounds(2)}, headers=student)
    assert client.delete(f"/api/learning/assignments/{assignment['id']}", headers=auth(teacher)).status_code == 200
    assert client.get('/api/student/session', headers=student).status_code == 401
    assert assign(client, teacher, profile)['id'] != assignment['id']
