"""Publicación de APK autenticados y metadatos para el actualizador Android."""

import hashlib
import re
import subprocess
from datetime import datetime, timedelta, timezone
from pathlib import Path
from tempfile import TemporaryDirectory
from uuid import uuid4

from azure.core.exceptions import AzureError, ResourceNotFoundError
from flask import current_app
from sqlalchemy import delete, select, update
from sqlalchemy.exc import IntegrityError

from app.models.apk_updates import ApkChannel, ApkRelease, CanalApk, PublicacionApk
from app.models.database import db
from app.services.apk_storage import AzureApkStorage


class ApkUpdateError(Exception):
    def __init__(self, message, status=400):
        super().__init__(message)
        self.status = status


def modelos_publicacion():
    if current_app.config['APK_ESQUEMA_ESCOLAR']:
        return PublicacionApk, CanalApk
    return ApkRelease, ApkChannel


def storage():
    override = current_app.extensions.get('apk_storage')
    if override is not None:
        return override
    config = current_app.config
    if not config['APK_STORAGE_CONNECTION_STRING'] or not approved_signer():
        raise ApkUpdateError('Configura el almacenamiento de APK y el certificado de publicación.', 503)
    return AzureApkStorage(config['APK_STORAGE_CONNECTION_STRING'], config['APK_STORAGE_CONTAINER'])


def approved_signer():
    fingerprint = current_app.config['APK_SIGNER_SHA256'].replace(':', '').strip().lower()
    return fingerprint if re.fullmatch(r'[a-f0-9]{64}', fingerprint) else None


def _tool(command):
    if command[0].lower().endswith('.bat') and not re.fullmatch(r'[a-zA-Z]:[\\/][\w .\\/-]+\.bat', command[0]):
        raise ApkUpdateError('La ruta de la herramienta de verificación no es válida.', 503)
    try:
        result = subprocess.run(command, capture_output=True, text=True, errors='replace', timeout=40, check=True)
    except (OSError, subprocess.TimeoutExpired):
        raise ApkUpdateError('No se pudo iniciar la verificación del APK.', 503) from None
    except subprocess.CalledProcessError:
        raise ApkUpdateError('El archivo no es un APK válido con firma verificable.', 422) from None
    return result.stdout


def inspect_apk(path):
    config = current_app.config
    info = _tool([config['APK_AAPT'], 'dump', 'badging', str(path)])
    package_line = next((line for line in info.splitlines() if line.startswith('package: ')), '')
    fields = dict(re.findall(r"(\w+)='([^']*)'", package_line))
    if fields.get('name') != config['APK_PACKAGE_NAME'] or fields.get('split'):
        raise ApkUpdateError('El APK no corresponde a DyslexiaApp o es un paquete dividido.', 422)
    abis = next((line for line in info.splitlines() if line.startswith('native-code:')), '')
    if not {'arm64-v8a', 'armeabi-v7a'} <= set(re.findall(r"'([^']+)'", abis)):
        raise ApkUpdateError('Sube el APK universal para dispositivos Android ARM.', 422)
    raw_version = fields.get('versionCode', '')
    name = fields.get('versionName', '')
    if not re.fullmatch(r'[1-9][0-9]{0,9}', raw_version) or int(raw_version) > 2147483647 or not 1 <= len(name) <= 100:
        raise ApkUpdateError('El APK no tiene una versión válida.', 422)
    signed = _tool([config['APK_APKSIGNER'], 'verify', '--verbose', '--print-certs', str(path)])
    fingerprints = re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-fA-F0-9]{64})\s*$', signed, re.MULTILINE)
    if len(fingerprints) != 1 or fingerprints[0].lower() != approved_signer():
        raise ApkUpdateError('El APK no está firmado con el certificado de distribución autorizado.', 422)
    if not re.search(r'^Verified using v[23](?:\.1)? scheme .*: true\s*$', signed, re.MULTILINE):
        raise ApkUpdateError('El APK debe usar una firma Android v2 o v3.', 422)
    return int(raw_version), name


def now():
    return datetime.now(timezone.utc).replace(tzinfo=None)


def begin_upload(size, notes):
    if type(size) is not int or not 1 <= size <= current_app.config['APK_MAX_BYTES']:
        raise ApkUpdateError('El APK supera el tamaño permitido o está vacío.')
    if not isinstance(notes, str) or len(notes.strip()) > 1500:
        raise ApkUpdateError('Las novedades pueden tener hasta 1500 caracteres.')
    store = storage()
    timestamp = now()
    Publicacion, _ = modelos_publicacion()
    release = Publicacion(id=uuid4().hex, byte_size=size, notes=notes.strip(), status='uploading',
                          created_at=timestamp, upload_expires_at=timestamp + timedelta(minutes=20))
    url = store.upload_url(release.id, release.upload_expires_at.replace(tzinfo=timezone.utc))
    db.session.execute(delete(Publicacion).where(
        Publicacion.status == 'uploading', Publicacion.upload_expires_at < timestamp - timedelta(days=1),
    ))
    db.session.add(release)
    db.session.commit()
    return {'id': release.id, 'upload_url': url}


def complete_upload(release_id):
    Publicacion, _ = modelos_publicacion()
    release = db.session.get(Publicacion, release_id)
    if release is None:
        raise ApkUpdateError('No se encontró la carga.', 404)
    if release.status in ('draft', 'published'):
        return release
    if release.upload_expires_at < now():
        raise ApkUpdateError('La carga caducó. Vuelve a seleccionar el archivo.', 409)

    store = storage()
    with TemporaryDirectory(prefix='apk-verification-') as directory:
        path = Path(directory) / 'release.apk'
        written = 0
        digest = hashlib.sha256()
        try:
            with path.open('wb') as target:
                for chunk in store.staging_chunks(release_id, release.byte_size):
                    written += len(chunk)
                    if written > release.byte_size:
                        break
                    target.write(chunk)
                    digest.update(chunk)
        except ResourceNotFoundError:
            raise ApkUpdateError('No se recibió el archivo. Completa la subida primero.', 409) from None
        if written != release.byte_size:
            raise ApkUpdateError('El tamaño del archivo no coincide con el de la carga.', 422)
        version, name = inspect_apk(path)
        existing = db.session.scalar(select(Publicacion.id).where(Publicacion.version_code == version))
        if existing is not None and existing != release.id:
            raise ApkUpdateError('Ese número de compilación ya está registrado.', 409)
        verified_hash = digest.hexdigest()
        store.promote(release_id, path, verified_hash)

    # No volver a «borrador» una versión que otro proceso ya finalizó o publicó.
    try:
        changed = db.session.execute(
            update(Publicacion).where(Publicacion.id == release_id, Publicacion.status == 'uploading')
            .values(version_code=version, version_name=name, sha256=verified_hash, status='draft')
        )
        db.session.commit()
    except IntegrityError:
        db.session.rollback()
        raise ApkUpdateError('Ese número de compilación ya está registrado.', 409) from None
    if not changed.rowcount:
        db.session.refresh(release)
    return release


def latest():
    Publicacion, Canal = modelos_publicacion()
    return db.session.scalar(select(Publicacion).join(
        Canal, Canal.version_code == Publicacion.version_code
    ).where(Canal.name == 'android', Publicacion.status == 'published'))


def publish(release_id):
    Publicacion, Canal = modelos_publicacion()
    release = db.session.get(Publicacion, release_id, with_for_update=True)
    if release is None:
        raise ApkUpdateError('No se encontró la versión.', 404)
    if release.status == 'published' and latest() == release:
        return release
    if release.status != 'draft':
        raise ApkUpdateError('Solo se puede publicar un borrador verificado.', 409)
    if not storage().verify_available(release.id, release.byte_size, release.sha256):
        raise ApkUpdateError('El archivo verificado no está disponible.', 409)
    try:
        with db.session.begin_nested():
            db.session.add(Canal(name='android', version_code=release.version_code))
            db.session.flush()
    except IntegrityError:
        advanced = db.session.execute(
            update(Canal).where(Canal.name == 'android', Canal.version_code < release.version_code)
            .values(version_code=release.version_code)
        )
        if not advanced.rowcount:
            raise ApkUpdateError('Publica un número de compilación mayor que el actual.', 409) from None
    release.status = 'published'
    release.published_at = now()
    db.session.commit()
    return release


def release_data(release):
    return {
        'id': release.id, 'version_code': release.version_code, 'version_name': release.version_name,
        'byte_size': release.byte_size, 'sha256': release.sha256, 'notes': release.notes,
        'status': release.status,
        'published_at': release.published_at.isoformat() + 'Z' if release.published_at else None,
    }
