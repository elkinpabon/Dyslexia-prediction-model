"""Pruebas del modelo físico en un esquema TiDB aislado y ya instalado."""

import os
from pathlib import Path
from uuid import uuid4

import pytest
from sqlalchemy import create_engine, inspect, text
from sqlalchemy.exc import IntegrityError

from app import create_app
from app.config import TestingConfig
from app.database_config import database_settings


@pytest.fixture
def conexion_mer():
    esquema = os.getenv('DB_ESQUEMA_PRUEBAS_MER')
    if not esquema:
        pytest.skip('Requiere DB_ESQUEMA_PRUEBAS_MER con las dos migraciones instaladas')

    configuracion = database_settings(os.environ, Path(__file__).resolve().parents[1])
    url = configuracion.url
    if url.get_backend_name() != 'mysql' or esquema == url.database:
        pytest.fail('El esquema de pruebas debe ser TiDB y distinto al configurado para la app')

    motor = create_engine(url.set(database=esquema), **configuracion.engine_options)
    try:
        with motor.connect() as conexion:
            transaccion = conexion.begin()
            try:
                conexion.exec_driver_sql('SET SESSION foreign_key_checks = 1')
                yield conexion
            finally:
                transaccion.rollback()
    finally:
        motor.dispose()


def ejecutar(conexion, sentencia, **parametros):
    return conexion.execute(text(sentencia), parametros)


def test_todas_las_tablas_del_modelo_existen(conexion_mer):
    migraciones = Path(__file__).resolve().parents[1] / 'migraciones'
    esperadas = {
        linea.split('`')[1]
        for nombre in ('001_modelo_escolar.sql', '002_flujos_existentes.sql')
        for linea in (migraciones / nombre).read_text(encoding='utf-8').splitlines()
        if linea.startswith('CREATE TABLE ')
    }
    esquema = inspect(conexion_mer)
    assert esperadas.issubset(esquema.get_table_names())
    assert sum(len(esquema.get_foreign_keys(tabla)) for tabla in esperadas) == 39


def test_asignacion_ronda_codigo_y_sesion_respetan_su_alumno(conexion_mer):
    c = conexion_mer
    espacio, cuenta, version, sesion, asignacion = (uuid4().hex for _ in range(5))
    ejecutar(c, """
        INSERT INTO espacios VALUES (:id, 'escolar', 'Prueba', 'activo', UTC_TIMESTAMP(6))
    """, id=espacio)
    ejecutar(c, """
        INSERT INTO cuentas (id_cuenta, nombre_visible, estado, creado_en, actualizado_en)
        VALUES (:id, 'Docente de prueba', 'activa', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
    """, id=cuenta)
    ejecutar(c, """
        INSERT INTO membresias_espacio (id_espacio, id_cuenta, rol, iniciada_en)
        VALUES (:espacio, :cuenta, 'docente', UTC_TIMESTAMP(6))
    """, espacio=espacio, cuenta=cuenta)
    ejecutar(c, """
        INSERT INTO alumnos (id_espacio, id_alumno, nombre_uso, estado, creado_en, actualizado_en)
        VALUES (:espacio, 'a', 'Alumno A', 'activo', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6)),
               (:espacio, 'b', 'Alumno B', 'activo', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
    """, espacio=espacio)
    ejecutar(c, """
        INSERT INTO versiones_actividad
        VALUES (:id, :id, '1', 'practica', 'Prueba', 1, UTC_TIMESTAMP(6))
    """, id=version)
    ejecutar(c, """
        INSERT INTO sesiones_actividad
            (id_espacio, id_sesion_actividad, id_alumno, id_version_actividad, supervisada_por_cuenta,
             id_intento_dispositivo, origen, finalizada_en, recibida_en)
        VALUES (:espacio, :sesion, 'a', :version, :cuenta, :sesion,
                'historico', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
    """, espacio=espacio, sesion=sesion, version=version, cuenta=cuenta)
    sentencia = """
        INSERT INTO asignaciones_actividad
            (id_asignacion, id_espacio, id_alumno, id_cuenta_responsable, id_version_actividad,
             id_solicitud_cliente, rondas_esperadas, contexto_demografico, creada_en, id_sesion_actividad)
        VALUES (:asignacion, :espacio, :alumno, :cuenta, :version, :solicitud,
                1, JSON_OBJECT(), UTC_TIMESTAMP(6), :sesion)
    """
    datos = dict(asignacion=asignacion, espacio=espacio, cuenta=cuenta, version=version, solicitud='intento')
    with pytest.raises(IntegrityError) as ajena:
        ejecutar(c, sentencia, alumno='b', sesion=sesion, **datos)
    assert ajena.value.orig.args[0] == 1452

    ejecutar(c, sentencia, alumno='a', sesion=None, **datos)
    with pytest.raises(IntegrityError) as duplicada:
        ejecutar(c, sentencia, alumno='a', sesion=None, **{**datos, 'asignacion': uuid4().hex})
    assert duplicada.value.orig.args[0] == 1062

    ejecutar(c, 'INSERT INTO rondas_asignacion VALUES (:id, 1, JSON_OBJECT())', id=asignacion)
    huella = uuid4().hex * 2
    ejecutar(c, """
        INSERT INTO codigos_acceso_alumno (huella_codigo, id_asignacion, vence_en)
        VALUES (:huella, :id, DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 1 MINUTE))
    """, huella=huella, id=asignacion)
    ejecutar(c, """
        INSERT INTO sesiones_acceso_alumno (id_asignacion, huella_sesion, vence_en)
        VALUES (:id, :huella, DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 1 MINUTE))
    """, huella=huella, id=asignacion)
    ejecutar(c, """
        UPDATE asignaciones_actividad SET id_sesion_actividad = :sesion WHERE id_asignacion = :id
    """, sesion=sesion, id=asignacion)
    assert ejecutar(c, """
        SELECT a.id_sesion_actividad FROM asignaciones_actividad a
        JOIN rondas_asignacion r USING (id_asignacion)
        JOIN codigos_acceso_alumno k USING (id_asignacion)
        JOIN sesiones_acceso_alumno s USING (id_asignacion)
        WHERE k.huella_codigo = :huella
    """, huella=huella).scalar_one() == sesion

    ejecutar(c, 'DELETE FROM asignaciones_actividad WHERE id_asignacion = :id', id=asignacion)
    for tabla in ('rondas_asignacion', 'codigos_acceso_alumno', 'sesiones_acceso_alumno'):
        assert ejecutar(c, f'SELECT 1 FROM {tabla} WHERE id_asignacion = :id', id=asignacion).first() is None
    assert ejecutar(c, """
        SELECT id_sesion_actividad FROM sesiones_actividad
        WHERE id_espacio = :espacio AND id_sesion_actividad = :sesion
    """, espacio=espacio, sesion=sesion).scalar_one() == sesion


def test_canal_apk_referencia_una_version_existente(conexion_mer):
    c = conexion_mer
    canal = uuid4().hex
    codigo = int(canal[:7], 16)
    with pytest.raises(IntegrityError) as huerfano:
        ejecutar(c, 'INSERT INTO canales_apk VALUES (:canal, :codigo)', canal=canal, codigo=codigo)
    assert huerfano.value.orig.args[0] == 1452
    ejecutar(c, """
        INSERT INTO publicaciones_apk
            (id_publicacion, codigo_version, nombre_version, tamano_bytes, notas, estado,
             creada_en, carga_vence_en)
        VALUES (:id, :codigo, '1.0.0', 1, '', 'publicada', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
    """, id=canal, codigo=codigo)
    ejecutar(c, 'INSERT INTO canales_apk VALUES (:canal, :codigo)', canal=canal, codigo=codigo)
    assert ejecutar(c, """
        SELECT nombre_version FROM publicaciones_apk JOIN canales_apk USING (codigo_version)
        WHERE nombre = :canal
    """, canal=canal).scalar_one() == '1.0.0'


def test_app_en_esquema_de_27_tablas(conexion_mer, monkeypatch):
    from app.routes import api

    url = conexion_mer.engine.url
    configuracion = database_settings(os.environ, Path(__file__).resolve().parents[1])

    class ConfiguracionTiDB(TestingConfig):
        SQLALCHEMY_DATABASE_URI = url
        SQLALCHEMY_ENGINE_OPTIONS = configuracion.engine_options

    app = create_app(ConfiguracionTiDB)
    credencial = {'X-Api-Key': app.config['API_KEY']}
    nombre = 'prueba-' + uuid4().hex
    with app.test_client() as cliente:
        def pedir(metodo, ruta, estado, datos=None, cabeceras=None):
            respuesta = cliente.open('/api' + ruta, method=metodo, json=datos, headers=cabeceras or credencial)
            assert respuesta.status_code == estado, (ruta, respuesta.status_code, respuesta.json.get('error_code'))
            return respuesta.json['data']

        cuenta = pedir('POST', '/auth/register', 201, {
            'username': nombre, 'email': f'{nombre}@example.test', 'password': 'SoloPruebaFicticia42',
            'name': 'Docente ficticio', 'age': 34, 'is_teacher': True,
        })
        docente = {**credencial, 'Authorization': 'Bearer ' + cuenta['access_token']}
        try:
            aula = pedir('POST', '/learning/classrooms', 201, {'name': 'Aula ficticia'}, docente)
            perfil = pedir('POST', '/mobile/children', 201, {
                'name': 'Alumno ficticio', 'age': 8, 'gender': 'M', 'consent': True, 'classroom_id': aula['id'],
            }, docente)
            alumno = perfil['id']
            assert pedir('GET', '/learning/dashboard', 200, cabeceras=docente)['students'][0]['classroom_id'] == aula['id']

            for actividad, cantidad in (('audio_dictation', 10), ('screening_test', 32)):
                tarea = pedir('POST', f'/learning/students/{alumno}/assignments', 201, {
                    'activity': actividad, 'client_id': uuid4().hex,
                }, docente)
                codigo = pedir('POST', f'/learning/assignments/{tarea["id"]}/code', 200, cabeceras=docente)['code']
                sesion = pedir('POST', '/student/access', 200, {'code': codigo})
                estudiante = {**credencial, 'Authorization': 'Student ' + sesion['token']}
                pedir('POST', '/student/start', 200, cabeceras=estudiante)
                rondas = [
                    {'round_number': n, 'clicks': 1, 'hits': 1, 'misses': 0, 'score': 1}
                    for n in range(1, cantidad + 1)
                ]
                pedir('PUT', '/student/progress', 200, {'rounds': rondas[:3], 'elapsed_seconds': 3}, estudiante)
                assert len(pedir('GET', '/student/session', 200, cabeceras=estudiante)['rounds']) == 3
                with monkeypatch.context() as sin_modelo:
                    sin_modelo.setattr(api, 'inference_service', type('ModeloCaido', (), {'is_ready': False})())
                    pedir('POST', '/student/submit', 200, {'rounds': rondas, 'elapsed_seconds': 10}, estudiante)
                with conexion_mer.engine.connect() as lectura:
                    estados = ejecutar(lectura, """
                        SELECT estado FROM trabajos_cribado WHERE id_sesion_actividad = :sesion
                    """, sesion=tarea['id']).scalars().all()
                if actividad == 'screening_test':
                    assert estados == ['pendiente']
                    pedir('POST', f'/learning/assignments/{tarea["id"]}/evaluate', 200, cabeceras=docente)
                else:
                    assert estados == []
                    assert pedir('GET', '/mobile/results', 200, cabeceras=docente) == []

            resultados = pedir('GET', '/mobile/results', 200, cabeceras=docente)
            assert len(resultados) == 1 and len(resultados[0]['details']['rounds']) == 32
        finally:
            pedir('DELETE', '/auth/me', 200, cabeceras=docente)
