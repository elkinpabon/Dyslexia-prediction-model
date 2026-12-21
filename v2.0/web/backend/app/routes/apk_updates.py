from azure.core.exceptions import AzureError
from flask import Blueprint, current_app, redirect, request
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError

from app.models.apk_updates import PublicacionApk
from app.models.database import db
from app.services import apk_updates as updates
from app.utils.auth import admin_required
from app.utils.helpers import Response


apk_updates_bp = Blueprint('apk_updates', __name__, url_prefix='/api')


@apk_updates_bp.errorhandler(updates.ApkUpdateError)
def update_error(error):
    db.session.rollback()
    return Response.error(str(error), error.status)


@apk_updates_bp.errorhandler(AzureError)
@apk_updates_bp.errorhandler(SQLAlchemyError)
def unavailable(error):
    db.session.rollback()
    current_app.logger.warning('Servicio de APK no disponible (%s)', type(error).__name__)
    return Response.error('No se pudo acceder al almacenamiento de actualizaciones. Intenta de nuevo.', 503)


def uncached(response, status):
    response.headers['Cache-Control'] = 'no-store'
    return response, status


@apk_updates_bp.before_request
def comprobar_pausa_publicaciones():
    if request.method == 'POST' and current_app.config['APK_PUBLICACION_PAUSADA']:
        return Response.error('La publicación de APK está en mantenimiento. Intenta de nuevo más tarde.', 503)


@apk_updates_bp.get('/admin/apk-updates')
@admin_required
def admin_list():
    active = updates.latest()
    releases = db.session.scalars(
        select(PublicacionApk).where(PublicacionApk.status != 'uploading')
        .order_by(PublicacionApk.version_code.desc()).limit(30)
    )
    configured = bool(updates.approved_signer() and current_app.config['APK_STORAGE_CONNECTION_STRING'])
    return uncached(*Response.success({
        'configured': configured or 'apk_storage' in current_app.extensions,
        'current_version_code': active.version_code if active else None,
        'max_bytes': current_app.config['APK_MAX_BYTES'],
        'releases': [updates.release_data(release) for release in releases],
    }))


@apk_updates_bp.post('/admin/apk-updates/uploads')
@admin_required
def upload():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return Response.error('Indica el tamaño del APK y las novedades.', 400)
    return uncached(*Response.success(updates.begin_upload(data.get('byte_size'), data.get('notes', '')), status_code=201))


@apk_updates_bp.post('/admin/apk-updates/<release_id>/verify')
@admin_required
def verify(release_id):
    return uncached(*Response.success(
        updates.release_data(updates.complete_upload(release_id)), 'APK verificado',
    ))


@apk_updates_bp.post('/admin/apk-updates/<release_id>/publish')
@admin_required
def publish(release_id):
    return uncached(*Response.success(updates.release_data(updates.publish(release_id)), 'Actualización publicada'))


@apk_updates_bp.get('/app/updates/android')
def android_release():
    release = updates.latest()
    if release is None:
        return uncached(*Response.success(None))
    return uncached(*Response.success({
        'version_code': release.version_code,
        'version_name': release.version_name,
        'byte_size': release.byte_size,
        'sha256': release.sha256,
        'notes': release.notes,
    }))


@apk_updates_bp.get('/app/updates/android/<int:version_code>/download')
def android_download(version_code):
    release = updates.latest()
    if release is None or release.version_code != version_code:
        return uncached(*Response.error('La versión solicitada ya no está disponible.', 404))
    return uncached(redirect(updates.storage().download_url(release.id)), 302)
