"""Figuras propias de la memoria: esquemas, latencia, ablacion y capturas compuestas.

uso: python ml/tesis/figuras.py [CARPETA_RESULTADOS] [CARPETA_CAPTURAS]
Lee modelo.json y api.json de la carpeta de resultados (por defecto ml/tesis/salida).
Las capturas de pantalla no estan en el repositorio: sin la segunda carpeta se omiten esos paneles.
"""
import json
import os
import sys
import textwrap

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Circle, FancyArrowPatch, FancyBboxPatch
from PIL import Image, ImageDraw, ImageFont

AQUI = os.path.dirname(os.path.abspath(__file__))
res = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(AQUI, 'salida')
caps = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else None
out = os.path.join(res, 'fig')
os.makedirs(out, exist_ok=True)
M = json.load(open(os.path.join(res, 'modelo.json'), encoding='utf-8'))
A = json.load(open(os.path.join(res, 'api.json'), encoding='utf-8'))
plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 9, 'axes.spines.top': False,
                     'axes.spines.right': False, 'savefig.bbox': 'tight'})
GRIS, AZUL, ROJO, VERDE = '#555555', '#1f4e79', '#b03a2e', '#2e7d32'
CL, CA, CR, CV, CG = '#eef3f8', '#dce8f4', '#f8e3e0', '#e3f1e4', '#f2f2f2'


def lienzo(w, h):
    fig, ax = plt.subplots(figsize=(w, h))
    ax.set_xlim(0, 100); ax.set_ylim(0, 100); ax.axis('off')
    return fig, ax


def caja(ax, x, y, w, h, texto, fc=CL, ec=AZUL, fs=8, ancho=None, negrita=False, lw=1.0):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle='round,pad=0.2,rounding_size=1.2', fc=fc, ec=ec, lw=lw))
    if ancho:
        texto = '\n'.join('\n'.join(textwrap.wrap(t, ancho)) for t in texto.split('\n'))
    ax.text(x + w / 2, y + h / 2, texto, ha='center', va='center', fontsize=fs, weight='bold' if negrita else 'normal', linespacing=1.25)


def flecha(ax, p, q, texto=None, fs=7, estilo='-|>', color=GRIS, curva=0.0, ls='-'):
    ax.add_patch(FancyArrowPatch(p, q, arrowstyle=estilo, mutation_scale=10, color=color, lw=1.0,
                                 connectionstyle=f'arc3,rad={curva}', linestyle=ls, shrinkA=1, shrinkB=1))
    if texto:
        ax.text((p[0] + q[0]) / 2, (p[1] + q[1]) / 2 + 1.5, texto, ha='center', va='bottom', fontsize=fs, color=GRIS,
                bbox=dict(fc='white', ec='none', pad=0.6))


def guardar(n):
    plt.savefig(os.path.join(out, n + '.png'), dpi=220)
    plt.close()
    print(n)


def num(v, d=1):
    return f'{v:.{d}f}'.replace('.', ',')


# 1 ------------------------------------------------------------ flujo metodologico
fig, ax = lienzo(8.4, 3.9)
pasos = [('1. Fuente secundaria', 'Conjunto DyT (Rello et al., 2020): dos archivos CSV públicos'),
         ('2. Integración y calidad', '5.039 registros y 197 columnas; revisión de nulos, duplicados y rangos'),
         ('3. Variables', '31 predictoras calculadas fila a fila, sin parámetros ajustados'),
         ('4. Partición', 'Estratificada 80/20, semilla 42; la prueba queda apartada'),
         ('5. Selección y calibración', 'Validación cruzada anidada solo con entrenamiento'),
         ('6. Umbrales', 'Fijados con predicciones fuera de pliegue'),
         ('7. Evaluación', 'Una sola vez en la partición de prueba (n = 1.008)'),
         ('8. Integración', 'API Flask y app Flutter; pruebas funcionales del sistema')]
w, h = 21.5, 34
for i, (t, d) in enumerate(pasos):
    f, c = divmod(i, 4)
    x, y = 1.5 + c * 24.6, 56 - f * 48
    col = CA if i < 4 else (CV if i < 7 else CG)
    caja(ax, x, y, w, h, '', fc=col)
    ax.text(x + w / 2, y + h - 7, '\n'.join(textwrap.wrap(t, 17)), ha='center', va='center', fontsize=7.9, weight='bold', linespacing=1.15)
    ax.text(x + w / 2, y + h / 2 - 6, '\n'.join(textwrap.wrap(d, 22)), ha='center', va='center', fontsize=7.6, linespacing=1.25)
    if c < 3:
        flecha(ax, (x + w + 0.4, y + h / 2), (x + 24.6 - 0.4, y + h / 2))
flecha(ax, (1.5 + 3 * 24.6 + w / 2, 55.5), (1.5 + w / 2, 42.6), curva=0.0)
ax.text(50, 98, 'Estudio del clasificador (datos secundarios, diseño retrospectivo)', ha='center', fontsize=8, color=AZUL)
ax.text(50, 1, 'Pasos 1 a 7: evaluación predictiva.   Paso 8: desarrollo de software y verificación funcional.', ha='center', fontsize=7.5, color=GRIS)
guardar('flujo_metodologico')

# 2 ------------------------------------------------------------ protocolo de particion
p = M['particion']
fig, ax = lienzo(8.4, 4.4)
caja(ax, 16, 86, 68, 11, f"Conjunto integrado: {p['n']:,} registros ({p['pos_train'] + p['pos_test']} con dislexia)".replace(',', '.'), fc=CG, ec=GRIS, negrita=True)
caja(ax, 2, 64, 66, 12, f"Entrenamiento: {p['train']:,} registros ({p['pos_train']} con dislexia)".replace(',', '.'), fc=CA, negrita=True)
caja(ax, 74, 64, 24, 12, f"Prueba: {p['test']:,}\n({p['pos_test']} con dislexia)".replace(',', '.'), fc=CR, ec=ROJO, negrita=True)
flecha(ax, (40, 85.5), (35, 76.8)); flecha(ax, (62, 85.5), (86, 76.8))
ax.text(50, 80.5, 'partición estratificada 80/20, semilla 42', ha='center', fontsize=7.2, color=GRIS)
caja(ax, 2, 30, 31, 26, 'Validación cruzada externa\n(5 pliegues)\n\nEn cada pliegue se ajustan\nimputador, escalador, red,\nbúsqueda (5 pliegues internos)\ny calibración', fs=7.0)
caja(ax, 37, 30, 31, 26, 'Predicciones fuera de pliegue\npara las 4.031 filas\n\nUmbral de alerta 0,1201\nBandas 0,0461 y 0,1802', fs=7.4, fc=CV, ec=VERDE)
caja(ax, 2, 4, 66, 16, 'Reajuste final con las 4.031 filas de entrenamiento: misma receta, búsqueda de hiperparámetros y calibración.\nEl artefacto (pipeline.joblib) contiene imputador, escalador, red y calibrador.', fs=7.4, ancho=92)
caja(ax, 74, 4, 24, 52, 'Evaluación única\n\nNo interviene en\nla imputación, el\nescalado, la búsqueda,\nla calibración ni la\nelección de umbrales', fs=7.4, fc='#fdf3f2', ec=ROJO)
flecha(ax, (17.5, 63.5), (17.5, 56.8)); flecha(ax, (33.6, 43), (36.6, 43)); flecha(ax, (52.5, 29.5), (52.5, 20.8))
flecha(ax, (68.6, 12), (73.6, 12), color=ROJO); flecha(ax, (86, 63.5), (86, 56.8), color=ROJO)
guardar('protocolo_particion')

# 3 ------------------------------------------------------------ red neuronal
fig, ax = plt.subplots(figsize=(8.2, 3.7))
ax.set_xlim(0, 100); ax.set_ylim(0, 50); ax.set_aspect('equal'); ax.axis('off')
capas = [(8, 7, '31 variables\n(5 demográficas y\n26 de desempeño)', '#cfd8dc'), (30, 8, 'Capa oculta 1\n32 neuronas, ReLU', CA),
         (50, 6, 'Capa oculta 2\n16 neuronas, ReLU', CA), (68, 1, 'Salida\n1 neurona,\nlogística', CR)]
pos = []
for x, n, et, col in capas:
    ys = [27 + (i - (n - 1) / 2) * 4.4 for i in range(n)]
    pos.append([(x, yy) for yy in ys])
for a, b in zip(pos[:-1], pos[1:]):
    for p1 in a:
        for p2 in b:
            ax.plot([p1[0], p2[0]], [p1[1], p2[1]], color='#b0b8c0', lw=0.35, zorder=1)
for (x, n, et, col), ps in zip(capas, pos):
    for k, (px, py) in enumerate(ps):
        if n > 1 and k == n // 2 and n >= 6:
            ax.text(px, py, '⋮', ha='center', va='center', fontsize=11, zorder=3, bbox=dict(fc='white', ec='none', pad=0.1))
        else:
            ax.add_patch(Circle((px, py), 1.5, fc=col, ec=AZUL, lw=0.8, zorder=2))
    ax.text(x, 4.5, et, ha='center', va='center', fontsize=7.2, linespacing=1.25)
ax.add_patch(FancyBboxPatch((77, 22.5), 17, 9, boxstyle='round,pad=0.2,rounding_size=1', fc=CV, ec=VERDE, lw=1))
ax.text(85.5, 27, 'Calibración\nsigmoide', ha='center', va='center', fontsize=7.8)
ax.add_patch(FancyArrowPatch((69.8, 27), (76.6, 27), arrowstyle='-|>', mutation_scale=9, color=GRIS, lw=1))
ax.add_patch(FancyArrowPatch((85.5, 22), (85.5, 14.5), arrowstyle='-|>', mutation_scale=9, color=GRIS, lw=1))
ax.text(85.5, 9.5, 'Probabilidad calibrada\ncomparada con 0,1201\ny con las bandas', ha='center', va='center', fontsize=7.4, linespacing=1.25)
ax.text(40, 48, f"Pesos y sesgos: {M['red']['parametros']:,} parámetros".replace(',', '.'), ha='center', fontsize=8, color=AZUL)
guardar('red_neuronal')

# 4 ------------------------------------------------------------ despliegue
fig, ax = lienzo(8.4, 4.3)
caja(ax, 1, 60, 24, 30, 'Dispositivo Android\n\nApp Flutter 1.3.12\nSQLite local: avance,\npendientes y resultados', fs=7.6, fc=CG, ec=GRIS)
caja(ax, 1, 14, 24, 24, 'Navegador\n\nPanel de administración\n(React, Vite)', fs=7.6, fc=CG, ec=GRIS)
ax.add_patch(FancyBboxPatch((34, 8), 38, 86, boxstyle='round,pad=0.2,rounding_size=1.5', fc='#fafcfe', ec=AZUL, lw=1.0, ls='--'))
ax.text(53, 90.5, 'Azure Container Apps (Canadá Central)', ha='center', fontsize=7.8, weight='bold', color=AZUL)
caja(ax, 37, 58, 32, 28, 'Contenedor Docker\nGunicorn: 2 procesos × 4 hilos\nAPI Flask 3.0\nValidación, sesiones y límite\nde peticiones', fs=7.4)
caja(ax, 37, 34, 32, 18, 'ml_core: variables + inferencia\nArtefacto v5.0.0\n(pipeline.joblib y model_card.json)', fs=7.4, fc=CV, ec=VERDE)
caja(ax, 37, 12, 32, 16, 'Panel React\n(mismo origen HTTPS que la API)', fs=7.4)
caja(ax, 79, 76, 20, 18, 'TiDB Cloud\n(MySQL con TLS)\n27 tablas', fs=7.2, fc=CG, ec=GRIS)
caja(ax, 79, 56, 20, 14, 'Azure Blob Storage\nAPK publicado', fs=7.2, fc=CG, ec=GRIS)
caja(ax, 79, 38, 20, 13, 'Correo saliente\n(recuperar clave)', fs=7.0, fc=CG, ec=GRIS)
caja(ax, 79, 20, 20, 13, 'Servicio de voz\n(audio de instrucciones)', fs=7.0, fc=CG, ec=GRIS)
caja(ax, 79, 2, 20, 13, 'GitHub Actions →\nContainer Registry', fs=7.0, fc=CG, ec=GRIS)
flecha(ax, (25.6, 75), (36.6, 73), 'HTTPS / JSON'); flecha(ax, (25.6, 26), (36.6, 22), 'HTTPS')
flecha(ax, (53, 57.5), (53, 52.6)); flecha(ax, (69.6, 80), (78.6, 85), 'TLS'); flecha(ax, (69.6, 72), (78.6, 63))
flecha(ax, (69.6, 66), (78.6, 45)); flecha(ax, (69.6, 60), (78.6, 27)); flecha(ax, (78.6, 8), (72.6, 10), 'imagen', ls='--')
guardar('despliegue')

# 5 ------------------------------------------------------------ arbol del problema
fig, ax = lienzo(8.4, 4.6)
caja(ax, 3, 41, 94, 17, 'Problema central: en la educación básica ecuatoriana las señales de riesgo de dislexia en niños de 7 a 12 años '
     'se identifican tarde, y el docente o la familia no disponen de un instrumento de cribado orientativo que puedan aplicar por su cuenta.', fc=CR, ec=ROJO, fs=7.8, ancho=98)
efectos = ['La intervención empieza cuando el rezago lector ya se acumuló', 'La derivación al especialista depende de la percepción del adulto',
           'Las familias no tienen un registro objetivo que entregar al profesional']
causas = ['Cobertura incompleta de los Departamentos de Consejería Estudiantil', 'La evaluación psicopedagógica formal es individual y especializada',
          'Los estudios y herramientas de cribado en español no se validaron en Ecuador', 'Los modelos publicados rara vez se entregan como producto utilizable']
for i, t in enumerate(efectos):
    x = 2 + i * 33
    caja(ax, x, 74, 30, 22, t, fc=CG, ec=GRIS, fs=7.4, ancho=28)
    flecha(ax, (x + 15, 58.6), (x + 15, 73.6))
for i, t in enumerate(causas):
    x = 1 + i * 25
    caja(ax, x, 3, 23, 25, t, fc=CA, fs=7.2, ancho=22)
    flecha(ax, (x + 11.5, 28.6), (x + 11.5, 40.6))
ax.text(0.5, 99, 'Efectos', fontsize=8, weight='bold', color=GRIS, va='top'); ax.text(0.5, 33, 'Causas', fontsize=8, weight='bold', color=AZUL, va='top')
guardar('arbol_problema')

# 6 ------------------------------------------------------------ navegacion
fig, ax = lienzo(8.4, 4.0)
caja(ax, 1, 40, 15, 20, 'Registro o\ninicio de\nsesión', fs=7.6)
caja(ax, 21, 40, 16, 20, 'Términos y\nautorización\ndel adulto', fs=7.6)
caja(ax, 42, 40, 14, 20, 'Inicio\n(selección\nde perfil)', fs=7.6, negrita=True)
flecha(ax, (16.6, 50), (20.6, 50)); flecha(ax, (37.6, 50), (41.6, 50))
dest = [(82, 'Perfiles: crear, editar o eliminar', CG), (62, 'Prueba de cribado: 7 fases, 32 tareas', CV), (42, 'Juegos de práctica (5), sin predicción', CG),
        (22, 'Perfil docente: aulas, asignaciones y código temporal', CG), (2, 'Configuración: tema, sonidos, ayuda y cuenta', CG)]
for y, t, c in dest:
    caja(ax, 61, y, 20, 15, t, fs=7.2, fc=c, ec=VERDE if c == CV else GRIS, ancho=20)
    flecha(ax, (56.6, 50), (60.6, y + 7.5))
caja(ax, 85, 72, 14, 13, 'Resultado\norientativo\ny aviso', fs=7.2, fc=CV, ec=VERDE)
caja(ax, 85, 50, 14, 13, 'Informe PDF\ne historial', fs=7.2, fc=CV, ec=VERDE)
flecha(ax, (81.6, 71), (84.6, 76)); flecha(ax, (92, 71.6), (92, 63.6))
guardar('navegacion')

# 7 ------------------------------------------------------------ latencia
claves = [('latencia_secuencial', '1\n(secuencial)'), ('latencia_concurrente_4', '4'), ('latencia_concurrente_8', '8'), ('latencia_concurrente_16', '16')]
fig, ax = plt.subplots(figsize=(6.0, 3.1))
xs = range(len(claves))
med = [A[k]['mediana_ms'] for k, _ in claves]; p95 = [A[k]['p95_ms'] for k, _ in claves]
ax.bar([x - 0.2 for x in xs], med, 0.4, color=AZUL, label='Mediana')
ax.bar([x + 0.2 for x in xs], p95, 0.4, color='#9db7d1', label='Percentil 95')
for x, a, b in zip(xs, med, p95):
    ax.text(x - 0.2, a + 3, num(a, 0), ha='center', fontsize=7.5); ax.text(x + 0.2, b + 3, num(b, 0), ha='center', fontsize=7.5)
ax.set_xticks(list(xs)); ax.set_xticklabels([e for _, e in claves]); ax.set_xlabel('Clientes simultáneos'); ax.set_ylabel('Latencia de POST /api/predict (ms)')
ax.legend(fontsize=7.5, frameon=False)
guardar('latencia_api')

# 8 ------------------------------------------------------------ ablacion
ab = [a for a in M['ablacion']]
orden = [0, 4, 1, 2, 7, 3, 6, 5]
nombres = {0: 'Solo demografía y plataforma (5)', 4: 'Solo desempeño agregado (26)', 1: 'Demografía + acierto global + n.º de tareas (7)',
           2: '31 variables, sin pesos de clase', 7: 'Regresión logística, 31 variables', 3: '31 variables con pesos de clase (receta final)',
           6: 'Columnas originales por posición (197)', 5: 'Aciertos y fallos por posición (69)'}
fig, ax = plt.subplots(figsize=(7.2, 3.3))
for k, i in enumerate(orden):
    m, s = ab[i]['pr_auc']
    ax.barh(k, m, xerr=s, color=AZUL if i == 3 else ('#c9a9a4' if i in (5, 6) else '#9aa5b1'), ecolor=GRIS, capsize=2.5, height=0.62)
    ax.text(m + s + 0.008, k, num(m, 3), va='center', fontsize=7.5)
ax.axvline(M['ablacion'][8]['pr_auc'][0], color=ROJO, ls='--', lw=0.9)
ax.text(M['ablacion'][8]['pr_auc'][0] + 0.004, len(orden) - 0.35, 'prevalencia', color=ROJO, fontsize=7, va='bottom')
ax.set_yticks(range(len(orden))); ax.set_yticklabels([nombres[i] for i in orden], fontsize=7.6); ax.invert_yaxis()
ax.set_xlabel('Área bajo la curva precisión-sensibilidad (media de 5 pliegues ± DE)'); ax.set_xlim(0, 0.56)
ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f'{v:g}'.replace('.', ',')))
guardar('ablacion')

# 9 ------------------------------------------------------------ capturas compuestas
if caps is None:
    sys.exit(0)
try:
    FU = ImageFont.truetype('arialbd.ttf', 44)
except Exception:
    FU = ImageFont.load_default()


def panel(nombres, cols, salida, ancho=1500, etiquetas=True, sep=28):
    ims = []
    for n in nombres:
        im = Image.open(os.path.join(caps, n)).convert('RGB')
        im = im.resize((ancho, int(im.height * ancho / im.width)), Image.LANCZOS)
        ims.append(im)
    filas = (len(ims) + cols - 1) // cols
    altos = [max(i.height for i in ims[f * cols:(f + 1) * cols]) for f in range(filas)]
    cab = 64 if etiquetas else 0
    hoja = Image.new('RGB', (cols * ancho + (cols + 1) * sep, sum(altos) + filas * (cab + sep) + sep), 'white')
    d = ImageDraw.Draw(hoja)
    y = sep
    for f in range(filas):
        for c, im in enumerate(ims[f * cols:(f + 1) * cols]):
            x = sep + c * (ancho + sep)
            if etiquetas:
                d.text((x + 4, y + 6), 'abcdefghij'[f * cols + c] + ')', fill='black', font=FU)
            hoja.paste(im, (x, y + cab))
            d.rectangle([x - 1, y + cab - 1, x + im.width, y + cab + im.height], outline='#9a9a9a', width=2)
        y += altos[f] + cab + sep
    hoja.save(os.path.join(out, salida + '.png'), optimize=True)
    print(salida, hoja.size)


panel(['k03_inicio.png', 'k05_nuevo_perfil.png', '07_terminos.png', '14_edad_bloqueada.png'], 2, 'cap_acceso')
panel(['kc_intro1.png', 'kc_1_identificar.png', 'kc_2_visual.png', 'kc_3_memoria.png', 'kc_4_completar.png', 'kc_5_dictado.png',
       'kc_6_auditivo.png', 'kc_7_velocidad.png'], 2, 'cap_tareas')
panel(['kc_resultado.png', 'kc_res2.png'], 1, 'cap_resultado', ancho=2000)
panel(['t4_resultado.png'], 1, 'cap_noconcluyente', ancho=1700, etiquetas=False)
panel(['informe_t.png'], 1, 'cap_informe', ancho=1200, etiquetas=False)
panel(['n_menu.png', 'kg_memoria_r1.png', 'kd_seguimiento.png', 'ke_estad1.png'], 2, 'cap_practica')
