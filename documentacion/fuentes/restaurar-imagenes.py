"""Devuelve a cada PDF la resolución de sus diagramas.

Word reduce las imágenes a 220 ppp al exportar. Este programa sustituye cada imagen del PDF por la
del DOCX, limitada a 600 ppp, para que los diagramas se puedan ampliar sin perder nitidez.
exportar-pdf.ps1 lo ejecuta al terminar.

uso: python restaurar-imagenes.py [carpeta de documentos]
"""

import io
import sys
from pathlib import Path

import pymupdf
from docx import Document
from docx.oxml.ns import qn
from PIL import Image

from rutas import DOCUMENTOS

PPP = 600
Image.MAX_IMAGE_PIXELS = None


def imagenes_docx(ruta):
    """Imágenes del cuerpo del documento, en el orden en que aparecen."""
    doc = Document(ruta)
    return [doc.part.related_parts[blip.get(qn('r:embed'))].blob for blip in doc.element.body.iter(qn('a:blip'))]


def restaurar(docx, pdf):
    originales = imagenes_docx(docx)
    if not originales:
        return 0
    doc = pymupdf.open(pdf)
    huecos = []
    for pagina in doc:
        de_pagina = []
        for imagen in pagina.get_images(full=True):
            for caja in pagina.get_image_rects(imagen[0]):
                de_pagina.append((caja.y0, caja.x0, pagina.number, imagen[0], caja.width))
        huecos += sorted(de_pagina)
    if len(huecos) != len(originales):
        doc.close()
        raise SystemExit(f'{pdf.name}: {len(huecos)} imágenes en el PDF y {len(originales)} en el DOCX.')
    for (_, _, numero, xref, ancho), datos in zip(huecos, originales):
        imagen = Image.open(io.BytesIO(datos)).convert('RGB')
        limite = round(ancho / 72 * PPP)
        if imagen.width > limite:
            imagen = imagen.resize((limite, round(imagen.height * limite / imagen.width)), Image.LANCZOS)
        salida = io.BytesIO()
        imagen.quantize(256).save(salida, 'PNG', optimize=True)
        doc[numero].replace_image(xref, stream=salida.getvalue())
    temporal = pdf.with_suffix('.tmp.pdf')
    doc.save(temporal, garbage=4, deflate=True)
    doc.close()
    temporal.replace(pdf)
    return len(originales)


def main(carpeta):
    for docx in sorted(Path(carpeta).rglob('*.docx')):
        pdf = docx.with_suffix('.pdf')
        if docx.name.startswith('~') or not pdf.is_file():
            continue
        cantidad = restaurar(docx, pdf)
        if cantidad:
            print(f'{pdf.stem}: {cantidad} imágenes restituidas')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else DOCUMENTOS)
