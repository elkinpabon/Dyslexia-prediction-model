"""Busqueda de la revision sistematica en PubMed, OpenAlex y ERIC. uso: python buscar.py CARPETA_SALIDA
Guarda la respuesta de cada fuente y un archivo unificado registros.json. No envia datos personales."""
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
UA = {'User-Agent': 'rsl-script/1.0'}
DESDE, HASTA = 2015, 2026


def get(url, intento=0):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
            return r.read()
    except Exception as e:
        if intento < 4:
            time.sleep(3 + 4 * intento)
            return get(url, intento + 1)
        raise e


A = ['dyslexia', 'dislexia']
B = ['machine learning', 'deep learning', 'neural network', 'neural networks', 'artificial intelligence', 'aprendizaje automático', 'redes neuronales']
C = ['screening', 'detection', 'prediction', 'risk', 'cribado', 'detección']
D = ['game', 'games', 'gamified', 'mobile', 'app', 'application', 'tablet', 'web', 'online', 'handwriting', 'writing', 'eye tracking']
registros = []

# ---------------------------------------------------------------- PubMed
def grupo_pm(ts):
    return '(' + ' OR '.join('"%s"[Title/Abstract]' % t for t in ts) + ')'


q_pm = ' AND '.join(grupo_pm(g) for g in (A, B, C, D)) + ' AND ("%d"[Date - Publication] : "%d"[Date - Publication])' % (DESDE, HASTA)
u = 'https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi?db=pubmed&retmax=1000&retmode=json&term=' + urllib.parse.quote(q_pm)
r = json.loads(get(u))
ids = r['esearchresult']['idlist']
print('PubMed', r['esearchresult']['count'])
for i in range(0, len(ids), 150):
    time.sleep(0.5)
    x = get('https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pubmed&retmode=xml&id=' + ','.join(ids[i:i + 150]))
    for art in ET.fromstring(x).iter('PubmedArticle'):
        tit = ''.join(art.find('.//ArticleTitle').itertext()) if art.find('.//ArticleTitle') is not None else ''
        res = ' '.join(''.join(a.itertext()) for a in art.iter('AbstractText'))
        doi = next((e.text for e in art.iter('ArticleId') if e.get('IdType') == 'doi'), None)
        anio = next((e.text for e in art.iter('Year')), None)
        rev = art.find('.//Journal/Title')
        tipos = [p.text for p in art.iter('PublicationType')]
        aut = [((a.find('LastName').text or '') if a.find('LastName') is not None else '') for a in art.iter('Author')]
        registros.append(dict(fuente='PubMed', id=art.find('.//PMID').text, titulo=tit, resumen=res, doi=doi, anio=anio,
                              revista=rev.text if rev is not None else '', tipo=';'.join(tipos), autores=aut[:6], idioma=(art.find('.//Language').text if art.find('.//Language') is not None else '')))

# ---------------------------------------------------------------- OpenAlex
def grupo_oa(ts):
    return '(' + ' OR '.join('"%s"' % t for t in ts) + ')'


q_oa = ' AND '.join(grupo_oa(g) for g in (A, B, C, D))
cursor, n_oa = '*', 0
while cursor:
    u = ('https://api.openalex.org/works?filter=title_and_abstract.search:%s,publication_year:%d-%d,type:article|review|preprint&per-page=200&cursor=%s'
         % (urllib.parse.quote(q_oa), DESDE, HASTA, urllib.parse.quote(cursor)))
    r = json.loads(get(u))
    if n_oa == 0:
        print('OpenAlex', r['meta']['count'])
    for w in r['results']:
        inv = w.get('abstract_inverted_index') or {}
        pos = sorted((p, k) for k, ps in inv.items() for p in ps)
        fu = (w.get('primary_location') or {}).get('source') or {}
        registros.append(dict(fuente='OpenAlex', id=w['id'].rsplit('/', 1)[-1], titulo=w.get('title') or '', resumen=' '.join(k for _, k in pos),
                              doi=(w.get('doi') or '').replace('https://doi.org/', '') or None, anio=str(w.get('publication_year')),
                              revista=fu.get('display_name') or '', tipo=w.get('type') or '', idioma=w.get('language') or '',
                              autores=[(a['author']['display_name'] or '').split(' ')[-1] for a in w.get('authorships', [])[:6]]))
        n_oa += 1
    cursor = r['meta'].get('next_cursor') if r['results'] else None
    time.sleep(0.4)

# ---------------------------------------------------------------- ERIC
def grupo_er(ts):
    return '(' + ' OR '.join('"%s"' % t for t in ts) + ')'


q_er = ' AND '.join(grupo_er(g) for g in (A, B, C, D))
ini, n_er = 0, None
while True:
    u = ('https://api.ies.ed.gov/eric/?search=%s&format=json&rows=200&start=%d&fields=id,title,author,description,publicationdateyear,source,publicationtype,language,peerreviewed,url'
         % (urllib.parse.quote(q_er + ' AND publicationdateyear:[%d TO %d]' % (DESDE, HASTA)), ini))
    r = json.loads(get(u))['response']
    if n_er is None:
        n_er = r['numFound']
        print('ERIC', n_er)
    for d in r['docs']:
        registros.append(dict(fuente='ERIC', id=d['id'], titulo=d.get('title') or '', resumen=d.get('description') or '', doi=None, anio=str(d.get('publicationdateyear')),
                              revista=d.get('source') or '', tipo=';'.join(d.get('publicationtype') or []), idioma=';'.join(d.get('language') or []),
                              autores=[(a or '').split(',')[0] for a in (d.get('author') or [])[:6]]))
    ini += 200
    if ini >= n_er:
        break
    time.sleep(0.4)

json.dump(dict(fecha=time.strftime('%Y-%m-%d'), consultas=dict(PubMed=q_pm, OpenAlex=q_oa, ERIC=q_er), registros=registros),
          open(os.path.join(out, 'registros.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
por = {}
for x in registros:
    por[x['fuente']] = por.get(x['fuente'], 0) + 1
print('recuperados', por, 'total', len(registros))
