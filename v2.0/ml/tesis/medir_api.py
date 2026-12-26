"""Pruebas de contrato y latencia de la API con una instancia privada (SQLite en memoria).

uso: python ml/tesis/medir_api.py [RUTA_V2] [SALIDA.json]
Sin argumentos usa la carpeta v2.0 del repositorio y escribe en ml/tesis/salida/api.json.
No usa la base remota ni modifica el repositorio: crea la app con TestingConfig.
"""
import json
import os
import platform
import socket
import statistics
import sys
import threading
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from unittest.mock import patch

AQUI = os.path.dirname(os.path.abspath(__file__))
v2 = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.abspath(os.path.join(AQUI, '..', '..'))
salida = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(AQUI, 'salida', 'api.json')
os.makedirs(os.path.dirname(salida), exist_ok=True)
sys.path.insert(0, os.path.join(v2, 'ml'))
sys.path.insert(0, os.path.join(v2, 'web', 'backend'))
os.chdir(os.path.join(v2, 'web', 'backend'))

import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from sklearn.model_selection import train_test_split  # noqa: E402

from app import create_app  # noqa: E402
from app.config import Config, TestingConfig  # noqa: E402
from app.routes import api as api_mod  # noqa: E402
from config import CONFIG  # noqa: E402
from data import load_dataset  # noqa: E402
from ml_core import InferenceService  # noqa: E402

R = {}
app = create_app(TestingConfig)
cli = app.test_client()
KEY = {'X-Api-Key': TestingConfig.API_KEY}
tok = cli.post('/api/admin/login', json={'username': TestingConfig.ADMIN_USERNAME, 'password': TestingConfig.ADMIN_PASSWORD}, headers=KEY)
AUT = {**KEY, 'Authorization': 'Bearer ' + tok.json['data']['token']}

raw, labels = load_dataset()
_, te = train_test_split(np.arange(len(raw)), stratify=labels, test_size=CONFIG.test_size, random_state=CONFIG.random_seed)
tab = raw.iloc[te].query('Platform == 1 and 7 <= Age <= 12')


def carga(row):
    rondas = []
    for i in range(1, 33):
        h, m = row[f'Hits{i}'], row[f'Misses{i}']
        if pd.isna(h) and pd.isna(m):
            h = m = 0
        rondas.append({'clicks': int(h + m), 'hits': int(h), 'misses': int(m), 'score': int(h)})
    return {'user': {'age': int(row.Age), 'gender': 'Male' if row.Gender else 'Female',
                     'native_lang': bool(row.Nativelang), 'other_lang': bool(row.Otherlang)},
            'activities': [{'name': 'screening_test', 'rounds': rondas}]}


cargas = [carga(r) for _, r in tab.iterrows()]
base = cargas[0]


def variante(**cambios):
    c = json.loads(json.dumps(base))
    for k, v in cambios.items():
        if k == 'rondas':
            c['activities'][0]['rounds'] = v(c['activities'][0]['rounds'])
        elif k == 'quitar':
            c.pop(v)
        else:
            c['user'][k] = v
    return c


def caso(ident, descripcion, esperado, metodo='post', ruta='/api/predict', cuerpo=None, cabeceras=AUT, crudo=None):
    if metodo == 'get':
        r = cli.get(ruta, headers=cabeceras)
    elif crudo is not None:
        r = cli.post(ruta, data=crudo, headers={**cabeceras, 'Content-Type': 'application/json'})
    else:
        r = cli.post(ruta, json=cuerpo, headers=cabeceras)
    j = r.get_json(silent=True) or {}
    fila = dict(id=ident, escenario=descripcion, esperado=esperado, obtenido=r.status_code,
                mensaje=j.get('message'), estado='Aprobado' if r.status_code == esperado else 'FALLA')
    R.setdefault('contrato', []).append(fila)
    return r


with patch.object(Config, 'RATE_LIMIT_MAX_REQUESTS', 100000):
    r = caso('PI-01', 'Consulta de salud sin credenciales', 200, 'get', '/api/health', cabeceras={})
    R['health'] = r.json['data']
    r = caso('PI-02', 'Predicción con las 32 tareas y datos válidos', 200, cuerpo=base)
    R['respuesta_valida'] = r.json
    caso('PI-03', 'Sin cabecera X-Api-Key', 401, cuerpo=base, cabeceras={})
    caso('PI-04', 'Clave de API correcta, sin sesión', 401, cuerpo=base, cabeceras=KEY)
    caso('PI-05', 'Token de sesión alterado', 401, cuerpo=base, cabeceras={**KEY, 'Authorization': 'Bearer abc.def.ghi'})
    caso('PI-06', 'Cuerpo que no es JSON', 400, crudo='esto no es json')
    caso('PI-07', "Falta el objeto 'user'", 400, cuerpo=variante(quitar='user'))
    caso('PI-08', 'Edad de 6 años (bajo el rango)', 400, cuerpo=variante(age=6))
    caso('PI-09', 'Edad de 13 años (sobre el rango)', 400, cuerpo=variante(age=13))
    caso('PI-10', 'Edad enviada como texto', 400, cuerpo=variante(age='ocho'))
    caso('PI-11', 'Género no admitido', 400, cuerpo=variante(gender='X'))
    caso('PI-12', "Falta la lista 'activities'", 400, cuerpo=variante(quitar='activities'))
    caso('PI-13', 'Prueba incompleta: 31 tareas', 400, cuerpo=variante(rondas=lambda x: x[:31]))
    caso('PI-14', 'Prueba con 33 tareas', 400, cuerpo=variante(rondas=lambda x: x + x[:1]))
    caso('PI-15', 'Aciertos enviados como texto', 400, cuerpo=variante(rondas=lambda x: [{**x[0], 'hits': 'tres'}] + x[1:]))
    caso('PI-16', 'Fallos negativos', 400, cuerpo=variante(rondas=lambda x: [{**x[0], 'misses': -1}] + x[1:]))
    caso('PI-17', 'Toques por encima de 10.000', 400, cuerpo=variante(rondas=lambda x: [{**x[0], 'clicks': 10001}] + x[1:]))
    # mismo envio repetido: la salida debe ser identica
    probs = {cli.post('/api/predict', json=base, headers=AUT).json['data']['probability'] for _ in range(50)}
    R.setdefault('contrato', []).append(dict(id='PI-18', escenario='El mismo envío repetido 50 veces', esperado='1 valor',
                                             obtenido=f'{len(probs)} valor', mensaje=str(sorted(probs)), estado='Aprobado' if len(probs) == 1 else 'FALLA'))
    # artefacto no disponible (fallo simulado en memoria)
    with patch.object(api_mod.inference_service, '_pipeline', None):
        caso('PI-19', 'Modelo no cargado (fallo simulado)', 503, cuerpo=base)
        r = cli.get('/api/health')
        R['contrato'].append(dict(id='PI-20', escenario='Salud con el modelo no cargado (fallo simulado)', esperado=503, obtenido=r.status_code,
                                  mensaje=r.json.get('message'), estado='Aprobado' if r.status_code == 503 else 'FALLA'))

# limite de peticiones con el valor por defecto
api_mod._request_log.clear()
limite = Config.RATE_LIMIT_MAX_REQUESTS
codigos = [cli.post('/api/predict', json=base, headers=AUT).status_code for _ in range(limite + 5)]
R['contrato'].append(dict(id='PI-21', escenario=f'{limite + 5} envíos seguidos desde la misma dirección (límite {limite} por {Config.RATE_LIMIT_WINDOW_SECONDS} s)',
                          esperado=f'{limite} × 200 y 5 × 429', obtenido=f'{codigos.count(200)} × 200 y {codigos.count(429)} × 429',
                          mensaje='Demasiadas peticiones', estado='Aprobado' if codigos.count(200) == limite and codigos.count(429) == 5 else 'FALLA'))
api_mod._request_log.clear()

# consistencia script - API en los 220 registros de tablet (7-12) de la particion de prueba
import joblib  # noqa: E402
from ml_core.features import APP_SKILLS, build_feature_frame, build_skill_frame  # noqa: E402
modelo = joblib.load(os.path.join(Config.ML_ARTIFACTS_DIR, 'pipeline.joblib'))
card = json.load(open(os.path.join(Config.ML_ARTIFACTS_DIR, 'model_card.json'), encoding='utf-8'))
variables = build_feature_frame(tab).set_index(tab.index).join(build_skill_frame(tab, APP_SKILLS))
ref = modelo.predict_proba(variables[card['feature_columns']])[:, 1]
dif, etiquetas, niveles, ejemplos = [], 0, {}, {}
with patch.object(Config, 'RATE_LIMIT_MAX_REQUESTS', 100000):
    for c, esperado in zip(cargas, ref):
        d = cli.post('/api/predict', json=c, headers=AUT).json['data']
        dif.append(abs(d['probability'] - float(esperado)))
        etiquetas += int(d['prediction'] == (esperado >= card['decision_threshold']))
        clave = d['risk_level'] + (' con alerta' if d['prediction'] else ' sin alerta')
        niveles[clave] = niveles.get(clave, 0) + 1
        ejemplos.setdefault(clave, dict(entrada=c, salida=d))
R['consistencia'] = dict(casos=len(cargas), diferencia_maxima=float(max(dif)), dentro_de_tolerancia=int(sum(x <= 5e-5 for x in dif)),
                         tolerancia=5e-5, etiquetas_iguales=etiquetas, version=card['version'], niveles=niveles)
R['ejemplos'] = ejemplos

# arranque: carga del artefacto
t = []
for _ in range(10):
    a = time.perf_counter()
    s = InferenceService(Config.ML_ARTIFACTS_DIR)
    t.append((time.perf_counter() - a) * 1000)
    assert s.is_ready
R['carga_modelo_ms'] = dict(n=10, mediana=statistics.median(t), minimo=min(t), maximo=max(t))

# latencia por HTTP real (waitress, como run.py) en 127.0.0.1
from waitress.server import create_server  # noqa: E402
with socket.socket() as s:
    s.bind(('127.0.0.1', 0))
    puerto = s.getsockname()[1]
srv = create_server(app, host='127.0.0.1', port=puerto, threads=8)
hilo = threading.Thread(target=srv.run, daemon=True)
hilo.start()
time.sleep(1)
URL = f'http://127.0.0.1:{puerto}/api/predict'


def enviar(c):
    datos = json.dumps(c).encode()
    req = urllib.request.Request(URL, data=datos, headers={**AUT, 'Content-Type': 'application/json'})
    a = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            cuerpo = json.loads(resp.read())
            return resp.status, (time.perf_counter() - a) * 1000, cuerpo['data']['model']['inference_ms'], len(datos)
    except urllib.error.HTTPError as e:
        return e.code, (time.perf_counter() - a) * 1000, None, len(datos)


def resumen(res, pared):
    lat = sorted(r[1] for r in res)
    inf = [r[2] for r in res if r[2] is not None]
    return dict(solicitudes=len(res), correctas=sum(r[0] == 200 for r in res), errores=sum(r[0] != 200 for r in res),
                mediana_ms=statistics.median(lat), p95_ms=float(np.percentile(lat, 95)), p99_ms=float(np.percentile(lat, 99)),
                minimo_ms=lat[0], maximo_ms=lat[-1], inferencia_mediana_ms=statistics.median(inf) if inf else None,
                inferencia_p95_ms=float(np.percentile(inf, 95)) if inf else None,
                segundos=pared, por_segundo=len(res) / pared, bytes_peticion=res[0][3])


with patch.object(Config, 'RATE_LIMIT_MAX_REQUESTS', 100000):
    for c in cargas[:20]:
        enviar(c)  # calentamiento
    a = time.perf_counter()
    sec = [enviar(cargas[i % len(cargas)]) for i in range(500)]
    R['latencia_secuencial'] = resumen(sec, time.perf_counter() - a)
    for hilos in (4, 8, 16):
        a = time.perf_counter()
        with ThreadPoolExecutor(hilos) as ex:
            con = list(ex.map(enviar, [cargas[i % len(cargas)] for i in range(400)]))
        R[f'latencia_concurrente_{hilos}'] = resumen(con, time.perf_counter() - a)
srv.close()

import flask  # noqa: E402
import sklearn  # noqa: E402
import waitress  # noqa: E402
from importlib.metadata import version  # noqa: E402
R['entorno'] = dict(so=platform.platform(), procesador=platform.processor(), nucleos=os.cpu_count(), python=platform.python_version(),
                    flask=version('flask'), scikit_learn=sklearn.__version__, waitress=version('waitress'),
                    numpy=np.__version__, pandas=pd.__version__, base='SQLite en memoria (TestingConfig)')
try:
    import psutil
    R['entorno']['ram_gb'] = round(psutil.virtual_memory().total / 2 ** 30, 1)
except Exception:
    pass
json.dump(R, open(salida, 'w', encoding='utf-8'), indent=1, ensure_ascii=False, default=str)
print('LISTO')
