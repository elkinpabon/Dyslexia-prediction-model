"""Elimina duplicados (DOI o titulo normalizado) y lista los registros unicos. uso: python depurar.py CARPETA [titulos|resumen ids...]"""
import json
import os
import re
import sys
import unicodedata

d = sys.argv[1]
J = json.load(open(os.path.join(d, 'registros.json'), encoding='utf-8'))


def norm(t):
    t = unicodedata.normalize('NFD', t.lower())
    return re.sub(r'[^a-z0-9]', '', ''.join(c for c in t if unicodedata.category(c) != 'Mn'))


orden = {'PubMed': 0, 'ERIC': 1, 'OpenAlex': 2}
vistos, unicos, dup = {}, [], 0
for r in sorted(J['registros'], key=lambda r: orden[r['fuente']]):
    claves = [k for k in ((r['doi'] or '').lower() or None, norm(r['titulo']) or None) if k]
    previo = next((vistos[k] for k in claves if k in vistos), None)
    if previo is not None:
        dup += 1
        previo.setdefault('tambien', []).append(r['fuente'])
        if not previo['resumen'] and r['resumen']:
            previo['resumen'] = r['resumen']
        if not previo['doi'] and r['doi']:
            previo['doi'] = r['doi']
        continue
    for k in claves:
        vistos[k] = r
    unicos.append(r)
for i, r in enumerate(unicos, 1):
    r['n'] = i
json.dump(unicos, open(os.path.join(d, 'unicos.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
print('registros', len(J['registros']), 'duplicados', dup, 'unicos', len(unicos))
modo = sys.argv[2] if len(sys.argv) > 2 else 'titulos'
if modo == 'titulos':
    for r in unicos:
        print('%3d %s %-8s %s | %s' % (r['n'], r['anio'], (r['tipo'] or '')[:8], r['titulo'][:150], (r['revista'] or '')[:40]))
else:
    ids = set(int(x) for x in sys.argv[3:])
    for r in unicos:
        if r['n'] in ids:
            print('### %d (%s, %s, %s) %s\n%s\nDOI %s | %s | %s\n' % (r['n'], r['anio'], r['tipo'], r['idioma'], r['titulo'], re.sub(r'\s+', ' ', r['resumen'])[:int(os.environ.get('LARGO', '900'))],
                                                                      r['doi'], r['revista'], ', '.join(r['autores'][:4])))
