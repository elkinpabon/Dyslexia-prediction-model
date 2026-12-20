from hashlib import sha256
from datetime import datetime, timedelta, timezone
from io import BytesIO
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

import pytest
from azure.core.exceptions import ResourceNotFoundError
from sqlalchemy import text

from test_mobile_auth import KEY, app, auth, client, register
from app.models.database import db
from app.services import apk_updates
from app.services.apk_storage import AzureApkStorage


class TestStorage:
    __test__ = False

    def __init__(self):
        self.uploads = {}
        self.releases = {}
        self.promoted = []

    def upload_url(self, release_id, expires):
        assert expires.tzinfo
        return f'https://storage.example.test/staging/{release_id}.apk?write=1'

    def staging_chunks(self, release_id, expected_size):
        if release_id not in self.uploads:
            raise ResourceNotFoundError('No disponible')
        stream = BytesIO(self.uploads[release_id])
        return iter(lambda: stream.read(4), b'')

    def promote(self, release_id, path, verified_hash):
        contents = path.read_bytes()
        assert sha256(contents).hexdigest() == verified_hash
        self.promoted.append(release_id)
        self.releases[release_id] = contents

    def verify_available(self, release_id, byte_size, verified_hash):
        contents = self.releases.get(release_id)
        return contents is not None and len(contents) == byte_size and sha256(contents).hexdigest() == verified_hash

    def download_url(self, release_id):
        assert release_id in self.releases
        return f'https://storage.example.test/verified/{release_id}.apk?read=1'


@pytest.fixture
def storage(app):
    test_storage = TestStorage()
    app.extensions['apk_storage'] = test_storage
    app.config['APK_SIGNER_SHA256'] = 'a' * 64
    return test_storage


@pytest.fixture
def admin(client, app):
    response = client.post('/api/admin/login', headers=KEY, json={
        'username': app.config['ADMIN_USERNAME'], 'password': app.config['ADMIN_PASSWORD'],
    })
    return {**KEY, 'Authorization': 'Bearer ' + response.json['data']['token']}


def begin(client, admin, body=b'archivo simulado'):
    response = client.post('/api/admin/apk-updates/uploads', headers=admin, json={
        'byte_size': len(body), 'notes': 'Corrección del flujo docente.',
    })
    assert response.status_code == 201, response.json
    return response.json['data']['id']


def verify(client, admin, upload_id):
    return client.post(f'/api/admin/apk-updates/{upload_id}/verify', headers=admin)


def publish(client, admin, upload_id):
    return client.post(f'/api/admin/apk-updates/{upload_id}/publish', headers=admin)


def test_only_admin_can_upload_and_publish(client, storage):
    adult = register(client)
    headers = auth(adult)
    for suffix in ('uploads', 'draft/verify', 'draft/publish'):
        assert client.post(f'/api/admin/apk-updates/{suffix}', headers=headers).status_code == 401
    assert client.get('/api/admin/apk-updates', headers=headers).status_code == 401


def test_renovar_revision_del_panel_invalida_sesiones_anteriores(client, app, admin):
    assert client.get('/api/admin/apk-updates', headers=admin).status_code == 200
    app.config['ADMIN_TOKEN_REVISION'] = 'revision-nueva'
    assert client.get('/api/admin/apk-updates', headers=admin).status_code == 401


@pytest.mark.parametrize('esquema_escolar', [False, True])
def test_published_release_is_downloadable_and_requires_newer_version(
        app, client, admin, storage, monkeypatch, esquema_escolar):
    app.config['APK_ESQUEMA_ESCOLAR'] = esquema_escolar
    app_endpoint = '/api/app/updates/android'
    monkeypatch.setattr(apk_updates, 'inspect_apk', lambda _: (42, '1.2.0'))
    contents = b'archivo simulado'
    draft = begin(client, admin, contents)
    assert publish(client, admin, draft).status_code == 409
    assert client.get(app_endpoint, headers=KEY).json['data'] is None
    assert verify(client, admin, draft).status_code == 409
    storage.uploads[draft] = contents
    result = verify(client, admin, draft)
    assert result.status_code == 200, result.json
    assert result.json['data']['status'] == 'draft'
    assert verify(client, admin, draft).status_code == 200
    assert storage.promoted == [draft]
    assert client.get(app_endpoint + '/42/download', headers=KEY).status_code == 404
    assert publish(client, admin, draft).status_code == 200
    assert publish(client, admin, draft).status_code == 200
    response = client.get(app_endpoint, headers=KEY)
    assert response.headers['Cache-Control'] == 'no-store'
    assert response.json['data']['version_code'] == 42
    assert response.json['data']['sha256'] == sha256(contents).hexdigest()
    if esquema_escolar:
        with app.app_context():
            assert db.session.scalar(text('SELECT estado FROM publicaciones_apk')) == 'publicada'
    download = client.get(app_endpoint + '/42/download', headers=KEY)
    assert download.status_code == 302
    assert f'/verified/{draft}.apk' in download.location

    older = begin(client, admin, contents)
    storage.uploads[older] = contents
    monkeypatch.setattr(apk_updates, 'inspect_apk', lambda _: (41, '1.1.9'))
    assert verify(client, admin, older).status_code == 200
    assert publish(client, admin, older).status_code == 409
    assert client.get(app_endpoint, headers=KEY).json['data']['version_code'] == 42


def test_pausa_bloquea_escrituras_y_mantiene_lectura(app, client, admin):
    app.config['APK_PUBLICACION_PAUSADA'] = True
    for sufijo in ('uploads', 'apk/verify', 'apk/publish'):
        respuesta = client.post(f'/api/admin/apk-updates/{sufijo}', headers=admin)
        assert respuesta.status_code == 503
    assert client.get('/api/app/updates/android', headers=KEY).status_code == 200


def test_rejects_truncated_or_wrong_signature(client, admin, storage, monkeypatch):
    upload_id = begin(client, admin, b'abcd')
    for wrong_size in (b'abc', b'abcde'):
        storage.uploads[upload_id] = wrong_size
        assert verify(client, admin, upload_id).status_code == 422
    storage.uploads[upload_id] = b'abcd'
    monkeypatch.setattr(apk_updates, '_tool', lambda command: (
        "package: name='ec.espe.edu.dyslexia_app' versionCode='12' versionName='1.1.2'\n"
        "native-code: 'arm64-v8a' 'armeabi-v7a'"
        if command[1] == 'dump' else f"Signer #1 certificate SHA-256 digest: {'b' * 64}\n"
    ))
    response = verify(client, admin, upload_id)
    assert response.status_code == 422
    assert 'certificado' in response.json['message']
    assert storage.promoted == []


def test_inspection_checks_identity_distribution_and_signature(app, monkeypatch):
    app.config['APK_SIGNER_SHA256'] = 'a' * 64
    badging = "package: name='ec.espe.edu.dyslexia_app' versionCode='12' versionName='1.1.2'\nnative-code: 'arm64-v8a' 'armeabi-v7a'"
    monkeypatch.setattr(apk_updates, '_tool', lambda command:
        badging if command[1] == 'dump' else
        f"Verified using v2 scheme (APK Signature Scheme v2): true\nSigner #1 certificate SHA-256 digest: {'a' * 64}\n")
    with app.app_context():
        assert apk_updates.inspect_apk(Path('simulado.apk')) == (12, '1.1.2')
        badging = badging.replace('ec.espe.edu.dyslexia_app', 'ec.espe.otra')
        with pytest.raises(apk_updates.ApkUpdateError, match='no corresponde'):
            apk_updates.inspect_apk(Path('simulado.apk'))


def test_blob_links_are_scoped_to_one_private_object_and_https():
    storage = AzureApkStorage(
        'DefaultEndpointsProtocol=https;AccountName=exampleaccount;'
        'AccountKey=ZHVtbXkta2V5;EndpointSuffix=core.windows.net',
        'android-updates',
    )
    upload_link = urlsplit(storage.upload_url('synthetic', datetime.now(timezone.utc) + timedelta(minutes=20)))
    download_link = urlsplit(storage.download_url('synthetic'))
    assert upload_link.path == '/android-updates/staging/synthetic.apk'
    assert download_link.path == '/android-updates/verified/synthetic.apk'
    assert set(parse_qs(upload_link.query)['sp'][0]) == {'c', 'w'}
    assert parse_qs(download_link.query)['sp'] == ['r']
    assert parse_qs(upload_link.query)['spr'] == ['https']
    assert parse_qs(download_link.query)['spr'] == ['https']
