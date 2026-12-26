"""Extrae los resultados individuales sin publicar rutas locales, sesiones ni cuerpos HTTP."""
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

base = Path(sys.argv[1])
destino = Path(__file__).resolve().parents[1] / 'pruebas'
destino.mkdir(exist_ok=True)
rows = []


def add(group, module, name, status):
    key = f'{group}-{1 + sum(r[0].startswith(group+"-") for r in rows):03}'
    rows.append([key, module, name, status])


for t in ET.parse(base / 'qa-py.xml').iter('testcase'):
    path = t.get('classname').split('.')
    module = path[path.index('tests') + 1] + '.py'
    add('ML' if path[0] == 'ml' else 'API', module, t.get('name'),
        'Omitida' if t.find('skipped') is not None else 'Fallida' if len(t) else 'Aprobada')

tests, suites = {}, {}
complete = False
for line in (base / 'qa-app.jsonl').read_text(encoding='utf8').splitlines():
    if not line.startswith('{'):
        continue
    event = json.loads(line)
    if event['type'] == 'done':
        complete = True
    if event['type'] == 'suite':
        s = event['suite']
        suites[s['id']] = Path(s['path']).name
    if event['type'] == 'testStart':
        t = event['test']
        tests[t['id']] = t
    if event['type'] == 'testDone' and not event['hidden']:
        t = tests[event['testID']]
        add('APP', suites[t['suiteID']], t['name'], 'Omitida' if event['skipped']
            else 'Aprobada' if event['result'] == 'success' else 'Fallida')

if not complete:
    raise ValueError('Registro Flutter incompleto')
for s in json.loads((base / 'qa-jest.json').read_text(encoding='utf8'))['testResults']:
    for t in s['assertionResults']:
        add('WEB', Path(s['name']).name, t['fullName'],
            {'passed': 'Aprobada', 'failed': 'Fallida', 'pending': 'Omitida'}[t['status']])

api = json.loads((base / 'qa-api.json').read_text(encoding='utf8'))
for t in api['contrato']:
    rows.append([t['id'], 'medir_api.py', f"{t['escenario']} · esperado: {t['esperado']} · recibido: {t['obtenido']}",
                 'Aprobada' if t['estado'] == 'Aprobado' else 'Fallida'])
data = {k: v for k, v in api.items() if k.startswith('latencia_') or k == 'consistencia'}
data['entorno'] = api['entorno']
data['casos'] = rows
(destino / 'resultados.json').write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding='utf8')
