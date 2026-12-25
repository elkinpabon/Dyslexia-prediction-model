"""Tablas y figuras del modelo para la memoria (solo lectura sobre el repositorio).

uso: python ml/tesis/informe_modelo.py [RUTA_V2] [CARPETA_SALIDA]
Sin argumentos usa la carpeta v2.0 del repositorio y escribe en ml/tesis/salida.
Reproduce el protocolo de ml/train_mlp.py (misma semilla y particion) sin
exportar ni modificar ningun artefacto.
"""
import hashlib
import json
import os
import sys
import time
import warnings

import numpy as np
import pandas as pd

AQUI = os.path.dirname(os.path.abspath(__file__))
v2 = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.abspath(os.path.join(AQUI, '..', '..'))
out = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(AQUI, 'salida')
os.makedirs(os.path.join(out, 'fig'), exist_ok=True)
sys.path.insert(0, os.path.join(v2, 'ml'))
sys.path.insert(0, os.path.join(v2, 'web', 'backend'))
os.chdir(os.path.join(v2, 'ml'))
warnings.filterwarnings('ignore')

import joblib  # noqa: E402
import matplotlib  # noqa: E402
matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
from sklearn.calibration import calibration_curve  # noqa: E402
from sklearn.dummy import DummyClassifier  # noqa: E402
from sklearn.impute import SimpleImputer  # noqa: E402
from sklearn.linear_model import LogisticRegression  # noqa: E402
from sklearn.metrics import (average_precision_score, precision_recall_curve,  # noqa: E402
                             roc_auc_score, roc_curve)
from sklearn.model_selection import StratifiedKFold, train_test_split  # noqa: E402
from sklearn.neural_network import MLPClassifier  # noqa: E402
from sklearn.pipeline import Pipeline  # noqa: E402
from sklearn.preprocessing import StandardScaler  # noqa: E402
from sklearn.utils.class_weight import compute_sample_weight  # noqa: E402
from threadpoolctl import threadpool_limits  # noqa: E402

from config import CONFIG  # noqa: E402
from data import load_dataset  # noqa: E402
from evaluate import classification_report_at_threshold as informe  # noqa: E402
from train import select_thresholds  # noqa: E402
from train_mlp import fit_calibrated, folds  # noqa: E402
from ml_core.features import (DEMOGRAPHIC_COLUMNS, FEATURE_COLUMNS, ROUND_COLUMNS,  # noqa: E402
                              build_feature_frame)

plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 10, 'axes.spines.top': False,
                     'axes.spines.right': False, 'figure.dpi': 200, 'savefig.bbox': 'tight'})
GRIS, AZUL, ROJO, VERDE = '#555555', '#1f4e79', '#b03a2e', '#2e7d32'
R = {}


def guardar(nombre):
    from matplotlib.ticker import FuncFormatter, ScalarFormatter
    for a in plt.gcf().axes:
        for eje in (a.xaxis, a.yaxis):
            if isinstance(eje.get_major_formatter(), ScalarFormatter):
                eje.set_major_formatter(FuncFormatter(lambda v, _: f'{v:.10g}'.replace('.', ',')))
    plt.savefig(os.path.join(out, 'fig', nombre + '.png'), dpi=200)
    plt.close()


def conteos(y, p, u):
    r = informe(y, p, u)
    c = r['confusion_matrix']
    return dict(umbral=u, precision=r['precision'], sensibilidad=r['recall'], especificidad=r['specificity'],
                f1=r['f1'], f2=r['f2'], exactitud=r['accuracy'], vpn=r['npv'], vp=c['true_positives'],
                fp=c['false_positives'], fn=c['false_negatives'], vn=c['true_negatives'])


# ---------------------------------------------------------------- datos
X_raw, y_s = load_dataset()
y = y_s.to_numpy()
X = build_feature_frame(X_raw)
idx = np.arange(len(X))
i_tr, i_te = train_test_split(idx, test_size=CONFIG.test_size, stratify=y, random_state=CONFIG.random_seed)
X_tr, X_te, y_tr, y_te = X.iloc[i_tr], X.iloc[i_te], y[i_tr], y[i_te]
raw_tr, raw_te = X_raw.iloc[i_tr], X_raw.iloc[i_te]
R['particion'] = dict(n=len(X), train=len(X_tr), test=len(X_te), pos_train=int(y_tr.sum()), pos_test=int(y_te.sum()))

card = json.load(open(os.path.join(v2, 'web', 'backend', 'ml_artifacts', 'v5.0.0', 'model_card.json'), encoding='utf-8'))
card51 = json.load(open(os.path.join(v2, 'web', 'backend', 'ml_artifacts', 'v5.1.0', 'model_card.json'), encoding='utf-8'))
ruta_pipe = os.path.join(v2, 'web', 'backend', 'ml_artifacts', 'v5.0.0', 'pipeline.joblib')
modelo = joblib.load(ruta_pipe)
UMBRAL = card['decision_threshold']
BAJO, MEDIO = card['risk_bands']['low_upper'], card['risk_bands']['medium_upper']
U51 = card51['decision_threshold']

# ---------------------------------------------------------------- artefacto
R['artefacto'] = {}
for v in ('5.0.0', '5.1.0', '4.2.0'):
    d = os.path.join(v2, 'web', 'backend', 'ml_artifacts', 'v' + v)
    R['artefacto'][v] = {f: dict(bytes=os.path.getsize(os.path.join(d, f)),
                                 sha256=hashlib.sha256(open(os.path.join(d, f), 'rb').read()).hexdigest())
                         for f in ('pipeline.joblib', 'model_card.json')}
final = modelo.calibrated_classifiers_[0].estimator
mlp = final.named_steps['model']
R['red'] = dict(capas=[int(c.shape[0]) for c in mlp.coefs_] + [int(mlp.coefs_[-1].shape[1])],
                parametros=int(sum(c.size for c in mlp.coefs_) + sum(b.size for b in mlp.intercepts_)),
                iteraciones=int(mlp.n_iter_), activacion=mlp.activation, salida=mlp.out_activation_,
                solver=mlp.solver, alpha=float(mlp.alpha), lr=float(mlp.learning_rate_init),
                batch=str(mlp.batch_size), early_stopping=bool(mlp.early_stopping),
                validation_fraction=float(mlp.validation_fraction), n_iter_no_change=int(mlp.n_iter_no_change),
                tol=float(mlp.tol), max_iter=int(mlp.max_iter), perdida_final=float(mlp.loss_),
                mejor_validacion=float(mlp.best_validation_score_), beta_1=float(mlp.beta_1), beta_2=float(mlp.beta_2),
                perdida=[float(v) for v in mlp.loss_curve_], validacion=[float(v) for v in mlp.validation_scores_])
cal = modelo.calibrated_classifiers_[0].calibrators[0]
R['calibrador'] = dict(a=float(cal.a_), b=float(cal.b_))

fig, ax = plt.subplots(1, 2, figsize=(8.2, 3.1))
ax[0].plot(range(1, len(mlp.loss_curve_) + 1), mlp.loss_curve_, color=AZUL)
ax[0].set_xlabel('Época'); ax[0].set_ylabel('Pérdida (entropía cruzada ponderada)'); ax[0].set_title('a) Pérdida de entrenamiento', fontsize=10)
ax[1].plot(range(1, len(mlp.validation_scores_) + 1), mlp.validation_scores_, color=ROJO)
ax[1].axvline(int(np.argmax(mlp.validation_scores_)) + 1, color=GRIS, ls='--', lw=0.8)
ax[1].set_xlabel('Época'); ax[1].set_ylabel('Exactitud en el 10 % interno'); ax[1].set_title('b) Validación para la parada temprana', fontsize=10)
plt.tight_layout(); guardar('curva_entrenamiento')

# ---------------------------------------------------------------- prueba final
p_te = modelo.predict_proba(X_te)[:, 1]
R['prueba'] = informe(y_te, p_te, UMBRAL)
assert R['prueba']['confusion_matrix'] == card['test_metrics']['confusion_matrix'], 'no reproduce la ficha'
ref = joblib.load(os.path.join(v2, 'web', 'backend', 'ml_artifacts', 'v4.2.0', 'pipeline.joblib'))
card42 = json.load(open(os.path.join(v2, 'web', 'backend', 'ml_artifacts', 'v4.2.0', 'model_card.json'), encoding='utf-8'))
p_ref = ref.predict_proba(X_te)[:, 1]
R['referencia'] = informe(y_te, p_ref, card42['decision_threshold'])
R['trivial'] = dict(exactitud_todo_negativo=float((y_te == 0).mean()), pr_auc_azar=float(y_te.mean()))

rng = np.random.default_rng(CONFIG.random_seed)
boot = {k: [] for k in ('recall', 'specificity', 'precision', 'f1', 'f2', 'accuracy', 'roc_auc', 'pr_auc', 'npv', 'brier')}
for _ in range(2000):
    b = rng.integers(0, len(y_te), len(y_te))
    if y_te[b].sum() == 0:
        continue
    r = informe(y_te[b], p_te[b], UMBRAL)
    for k in boot:
        boot[k].append(r[k])
R['ic95'] = {k: [float(np.percentile(v, 2.5)), float(np.percentile(v, 97.5))] for k, v in boot.items()}


def wilson(k, n, z=1.96):
    if n == 0:
        return [None, None]
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * np.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return [float(c - h), float(c + h)]


cm = R['prueba']['confusion_matrix']
R['wilson'] = dict(sensibilidad=wilson(cm['true_positives'], cm['true_positives'] + cm['false_negatives']),
                   especificidad=wilson(cm['true_negatives'], cm['true_negatives'] + cm['false_positives']),
                   precision=wilson(cm['true_positives'], cm['true_positives'] + cm['false_positives']),
                   vpn=wilson(cm['true_negatives'], cm['true_negatives'] + cm['false_negatives']))

lista = [BAJO, U51, 0.10, UMBRAL, 0.15, MEDIO, 0.25, 0.50]
R['umbrales_prueba'] = [conteos(y_te, p_te, u) for u in lista]
R['bandas_prueba'] = {}
for nombre, m in (('Bajo', p_te < BAJO), ('Medio', (p_te >= BAJO) & (p_te < MEDIO)), ('Alto', p_te >= MEDIO)):
    R['bandas_prueba'][nombre] = dict(n=int(m.sum()), positivos=int(y_te[m].sum()),
                                      tasa=float(y_te[m].mean()) if m.sum() else None)

# subgrupos en prueba
sub = {}
edad = X_te['Age'].to_numpy()
defs = {'Escritorio': X_te['Platform'].to_numpy() == 0, 'Tablet': X_te['Platform'].to_numpy() == 1,
        'Lengua nativa: sí': X_te['Nativelang'].to_numpy() == 1, 'Lengua nativa: no': X_te['Nativelang'].to_numpy() == 0,
        'Niñas': X_te['Gender'].to_numpy() == 0, 'Niños': X_te['Gender'].to_numpy() == 1,
        '7-8 años': (edad >= 7) & (edad <= 8), '9-12 años': (edad >= 9) & (edad <= 12),
        '7-12 años': (edad >= 7) & (edad <= 12), '13-17 años': edad >= 13,
        'Tablet, 7-12 años': (X_te['Platform'].to_numpy() == 1) & (edad <= 12)}
for k, m in defs.items():
    c = conteos(y_te[m], p_te[m], UMBRAL)
    c.update(n=int(m.sum()), positivos=int(y_te[m].sum()),
             roc_auc=float(roc_auc_score(y_te[m], p_te[m])) if 0 < y_te[m].sum() < m.sum() else None)
    sub[k] = c
R['subgrupos'] = sub

# figuras de prueba
fig, ax = plt.subplots(1, 2, figsize=(8.2, 3.6))
for p, nom, col in ((p_te, 'Red neuronal v5.0.0', AZUL), (p_ref, 'HistGradientBoosting v4.2.0', GRIS)):
    f, t, _ = roc_curve(y_te, p)
    ax[0].plot(f, t, color=col, label=nom + f' (AUC = {roc_auc_score(y_te, p):.3f})'.replace('.', ','))
    pr, rc, _ = precision_recall_curve(y_te, p)
    ax[1].plot(rc, pr, color=col, label=nom + f' (AP = {average_precision_score(y_te, p):.3f})'.replace('.', ','))
ax[0].plot([0, 1], [0, 1], color='#aaaaaa', ls='--', lw=0.8)
ax[0].scatter([1 - R['prueba']['specificity']], [R['prueba']['recall']], color=ROJO, zorder=5, s=22)
ax[0].set_xlabel('1 − especificidad'); ax[0].set_ylabel('Sensibilidad'); ax[0].set_title('a) Curva ROC', fontsize=10); ax[0].legend(fontsize=7, loc='lower right')
ax[1].axhline(y_te.mean(), color='#aaaaaa', ls='--', lw=0.8)
ax[1].scatter([R['prueba']['recall']], [R['prueba']['precision']], color=ROJO, zorder=5, s=22)
ax[1].set_xlabel('Sensibilidad'); ax[1].set_ylabel('Precisión'); ax[1].set_title('b) Curva precisión-sensibilidad', fontsize=10); ax[1].legend(fontsize=7, loc='upper right')
plt.tight_layout(); guardar('roc_pr')

fig, ax = plt.subplots(figsize=(3.9, 3.3))
m = np.array([[cm['true_negatives'], cm['false_positives']], [cm['false_negatives'], cm['true_positives']]])
ax.imshow(m, cmap='Blues')
for (i, j), v in np.ndenumerate(m):
    et = [['VN', 'FP'], ['FN', 'VP']][i][j]
    ax.text(j, i, f'{et}\n{v}', ha='center', va='center', color='white' if v > m.max() / 2 else 'black', fontsize=11)
ax.set_xticks([0, 1]); ax.set_xticklabels(['Sin alerta', 'Alerta']); ax.set_yticks([0, 1]); ax.set_yticklabels(['Sin dislexia', 'Con dislexia'])
ax.set_xlabel('Decisión del modelo'); ax.set_ylabel('Etiqueta del conjunto de datos')
for s in ax.spines.values():
    s.set_visible(False)
guardar('matriz_confusion')

fig, ax = plt.subplots(1, 2, figsize=(8.2, 3.3))
fr, mp = calibration_curve(y_te, p_te, n_bins=8, strategy='quantile')
ax[0].plot([0, 0.5], [0, 0.5], color='#aaaaaa', ls='--', lw=0.8)
ax[0].plot(mp, fr, marker='o', color=AZUL, ms=4)
ax[0].set_xlabel('Probabilidad media estimada'); ax[0].set_ylabel('Proporción observada de casos positivos'); ax[0].set_title('a) Diagrama de fiabilidad (8 cuantiles)', fontsize=10)
R['calibracion'] = dict(prob_media=[float(v) for v in mp], observada=[float(v) for v in fr])
bins = np.linspace(0, max(0.6, float(p_te.max())), 31)
ax[1].hist(p_te[y_te == 0], bins=bins, color=GRIS, alpha=0.6, label='Sin dislexia', density=True)
ax[1].hist(p_te[y_te == 1], bins=bins, color=ROJO, alpha=0.6, label='Con dislexia', density=True)
ax[1].set_ylim(0, ax[1].get_ylim()[1] * 1.42)
for u, e in ((BAJO, 'Bajo | Medio'), (UMBRAL, 'Umbral de alerta'), (MEDIO, 'Medio | Alto')):
    ax[1].axvline(u, color='black', ls=':', lw=0.9)
    ax[1].text(u + 0.004, 0.99, e, rotation=90, va='top', ha='left', fontsize=7, transform=ax[1].get_xaxis_transform())
ax[1].set_xlabel('Probabilidad calibrada'); ax[1].set_ylabel('Densidad'); ax[1].set_title('b) Distribución por clase', fontsize=10); ax[1].legend(fontsize=7)
plt.tight_layout(); guardar('calibracion')

# ---------------------------------------------------------------- OOF anidado (validacion)
t0 = time.time()
oof = y_tr.astype(float).copy()
pliegue = np.zeros(len(y_tr), dtype=int)
por_pliegue = []
with threadpool_limits(limits=1):
    for i, (fi, vi) in enumerate(folds().split(X_tr, y_tr), 1):
        m_f, s_f = fit_calibrated(X_tr.iloc[fi], y_tr[fi])
        oof[vi] = m_f.predict_proba(X_tr.iloc[vi])[:, 1]
        pliegue[vi] = i
        por_pliegue.append(dict(pliegue=i, n=len(vi), positivos=int(y_tr[vi].sum()), mejores=str(s_f.best_params_),
                                roc_auc=float(roc_auc_score(y_tr[vi], oof[vi])),
                                pr_auc=float(average_precision_score(y_tr[vi], oof[vi]))))
        print('OOF', i, round(time.time() - t0), 's', flush=True)
    _, busqueda = fit_calibrated(X_tr, y_tr)
sel = select_thresholds(y_tr, oof)
R['oof'] = dict(seleccion=sel, coincide_con_ficha=bool(abs(sel['decision_threshold'] - UMBRAL) < 1e-9),
                roc_auc=float(roc_auc_score(y_tr, oof)), pr_auc=float(average_precision_score(y_tr, oof)),
                segundos=round(time.time() - t0, 1))
cv = busqueda.cv_results_
R['busqueda'] = [dict(parametros=str(p), media=float(m), desviacion=float(s), puesto=int(r))
                 for p, m, s, r in zip(cv['params'], cv['mean_test_score'], cv['std_test_score'], cv['rank_test_score'])]
for d in por_pliegue:
    m = pliegue == d['pliegue']
    d.update({k: v for k, v in conteos(y_tr[m], oof[m], sel['decision_threshold']).items()
              if k in ('precision', 'sensibilidad', 'especificidad', 'f1', 'f2', 'vp', 'fp', 'fn', 'vn')})
R['pliegues'] = por_pliegue
R['pliegues_resumen'] = {k: [float(np.mean([d[k] for d in por_pliegue])), float(np.std([d[k] for d in por_pliegue], ddof=1))]
                         for k in ('roc_auc', 'pr_auc', 'precision', 'sensibilidad', 'especificidad', 'f1', 'f2')}
lista_v = sorted(set([sel['risk_bands']['low_upper'], U51, 0.10, sel['decision_threshold'], 0.15,
                      sel['risk_bands']['medium_upper'], 0.25, 0.50]))
R['umbrales_oof'] = [conteos(y_tr, oof, u) for u in lista_v]

pr, rc, th = precision_recall_curve(y_tr, oof)
pr, rc = pr[:-1], rc[:-1]
f2 = 5 * pr * rc / np.maximum(4 * pr + rc, 1e-12)
fig, ax = plt.subplots(figsize=(6.2, 3.4))
ax.plot(th, rc, color=AZUL, label='Sensibilidad')
ax.plot(th, pr, color=ROJO, label='Precisión')
ax.plot(th, f2, color=VERDE, label='F2')
for u, e in ((sel['risk_bands']['low_upper'], 'Bajo | Medio'), (sel['decision_threshold'], 'Alerta'), (sel['risk_bands']['medium_upper'], 'Medio | Alto')):
    ax.axvline(u, color='black', ls=':', lw=0.9)
    ax.text(u, 1.03, e, ha='center', va='bottom', fontsize=7, clip_on=False)
ax.set_xlim(0, 0.5); ax.set_ylim(0, 1); ax.set_xlabel('Umbral sobre la probabilidad calibrada'); ax.set_ylabel('Valor de la métrica')
ax.legend(fontsize=8, loc='upper right', bbox_to_anchor=(1.0, 0.9))
guardar('umbral_validacion')

# ---------------------------------------------------------------- ablacion (5 pliegues en entrenamiento)
MEJ = dict(hidden_layer_sizes=(32, 16), alpha=0.01)


def red():
    return Pipeline([('imputer', SimpleImputer(strategy='median')), ('scaler', StandardScaler()),
                     ('model', MLPClassifier(activation='relu', solver='adam', early_stopping=True, max_iter=300,
                                             n_iter_no_change=20, random_state=CONFIG.random_seed, **MEJ))])


def cv_eval(nombre, Xc, fabrica, pesos=True, paso='model'):
    aps, rocs, rec, pre = [], [], [], []
    crudo = np.zeros(len(y_tr))
    with threadpool_limits(limits=1):
        for fi, vi in folds().split(Xc, y_tr):
            est = fabrica()
            kw = {f'{paso}__sample_weight': compute_sample_weight('balanced', y_tr[fi])} if pesos else {}
            est.fit(Xc.iloc[fi], y_tr[fi], **kw)
            p = est.predict_proba(Xc.iloc[vi])[:, 1]
            crudo[vi] = p
            aps.append(average_precision_score(y_tr[vi], p)); rocs.append(roc_auc_score(y_tr[vi], p))
            pred = p >= 0.5
            rec.append(float((pred & (y_tr[vi] == 1)).sum() / max(y_tr[vi].sum(), 1)))
            pre.append(float((pred & (y_tr[vi] == 1)).sum() / max(pred.sum(), 1)))
    print('ablacion', nombre, round(float(np.mean(aps)), 4), flush=True)
    return dict(config=nombre, n_variables=int(Xc.shape[1]), pr_auc=[float(np.mean(aps)), float(np.std(aps, ddof=1))],
                roc_auc=[float(np.mean(rocs)), float(np.std(rocs, ddof=1))],
                sens_05=float(np.mean(rec)), prec_05=float(np.mean(pre)),
                alertas_05=int((crudo >= 0.5).sum()), vp_05=int(((crudo >= 0.5) & (y_tr == 1)).sum()))


crudas = raw_tr[DEMOGRAPHIC_COLUMNS + ROUND_COLUMNS]
hm = raw_tr[DEMOGRAPHIC_COLUMNS + [c for c in ROUND_COLUMNS if c.startswith(('Hits', 'Misses'))]]
R['ablacion'] = [
    cv_eval('Solo demografía y plataforma', X_tr[DEMOGRAPHIC_COLUMNS], red),
    cv_eval('Demografía + acierto global + tareas con intentos', X_tr[DEMOGRAPHIC_COLUMNS + ['global_accuracy', 'rounds_completed']], red),
    cv_eval('31 variables agregadas, sin pesos de clase', X_tr, red, pesos=False),
    cv_eval('31 variables agregadas, con pesos de clase (receta final)', X_tr, red),
    cv_eval('Solo las 26 agregadas, sin demografía', X_tr[[c for c in FEATURE_COLUMNS if c not in DEMOGRAPHIC_COLUMNS]], red),
    cv_eval('Aciertos y fallos por posición (64) + demografía', hm, red),
    cv_eval('Columnas originales por posición (192) + demografía', crudas, red),
    cv_eval('Regresión logística, 31 variables', X_tr,
            lambda: Pipeline([('imputer', SimpleImputer(strategy='median')), ('scaler', StandardScaler()),
                              ('model', LogisticRegression(max_iter=2000, class_weight='balanced'))]), pesos=False),
    cv_eval('Clasificador trivial (prevalencia)', X_tr,
            lambda: Pipeline([('imputer', SimpleImputer(strategy='median')), ('model', DummyClassifier(strategy='prior'))]), pesos=False),
]

# ---------------------------------------------------------------- descriptivos y figuras de datos
todo = X_raw.assign(y=y)
R['edad_por_clase'] = todo.groupby('y')['Age'].agg(['mean', 'std', 'median']).round(2).to_dict('index')
R['edad_dist'] = todo.groupby(['Age', 'y']).size().unstack(fill_value=0).to_dict('index')
R['plataforma_clase'] = todo.groupby(['Platform', 'y']).size().unstack(fill_value=0).to_dict('index')
R['nativelang_plataforma'] = todo.groupby(['Platform', 'Nativelang'])['y'].agg(['size', 'sum']).to_dict('index')
R['otherlang_plataforma'] = todo.groupby(['Platform', 'Otherlang'])['y'].agg(['size', 'sum']).to_dict('index')
R['genero_clase'] = todo.groupby(['Gender', 'y']).size().unstack(fill_value=0).to_dict('index')
tab = X_raw[X_raw['Platform'] == 1]
grupos = {'7-8': (7, 8), '9-11': (9, 11), '12-17': (12, 17)}
faltan = {}
for g, (a, b) in grupos.items():
    t = tab[(tab['Age'] >= a) & (tab['Age'] <= b)]
    faltan[g] = dict(n=len(t), sin_datos=[int(i) for i in range(1, 33) if t[f'Hits{i}'].isna().mean() > 0.95],
                     pct=[float(t[f'Hits{i}'].isna().mean()) for i in range(1, 33)])
R['tablet_faltantes'] = faltan
hits = X_raw[[f'Hits{i}' for i in range(1, 33)]].to_numpy(float)
miss = X_raw[[f'Misses{i}' for i in range(1, 33)]].to_numpy(float)
jug = (np.nan_to_num(hits) + np.nan_to_num(miss)) > 0
R['tareas_con_intentos'] = {('escritorio' if k == 0 else 'tablet'): dict(min=int(v.min()), mediana=float(np.median(v)), max=int(v.max()),
                                                                           con_32=int((v == 32).sum()))
                            for k, v in ((0, jug[X_raw['Platform'].to_numpy() == 0].sum(1)), (1, jug[X_raw['Platform'].to_numpy() == 1].sum(1)))}
acc_cols = X_raw[[f'Accuracy{i}' for i in range(1, 33)]]
R['accuracy_original'] = dict(max=float(acc_cols.max().max()), fuera_0_1=int(((acc_cols > 1) | (acc_cols < 0)).sum().sum()),
                              celdas=int(acc_cols.notna().sum().sum()))
R['nulos_features_train'] = {c: int(X_tr[c].isna().sum()) for c in X_tr.columns if X_tr[c].isna().sum() > 0}
R['medianas_imputador'] = {c: float(v) for c, v in zip(FEATURE_COLUMNS, final.named_steps['imputer'].statistics_)}
desc = X.assign(y=y).groupby('y')[['global_accuracy', 'accuracy_std', 'accuracy_trend', 'consistency_score',
                                   'error_concentration', 'low_accuracy_rounds', 'perfect_rounds', 'rounds_completed']].agg(['mean', 'std']).round(3)
R['features_por_clase'] = {str(k): {f'{a}_{b}': float(v) for (a, b), v in fila.items()} for k, fila in desc.iterrows()}
R['features_global'] = X.describe().T[['mean', 'std', 'min', '50%', 'max']].round(4).to_dict('index')
R['ood'] = card['ood_ranges']

fig, ax = plt.subplots(1, 2, figsize=(8.2, 3.2))
edades = sorted(todo['Age'].unique())
c0 = [int(((todo['Age'] == e) & (todo['y'] == 0)).sum()) for e in edades]
c1 = [int(((todo['Age'] == e) & (todo['y'] == 1)).sum()) for e in edades]
ax[0].bar(edades, c0, color=GRIS, label='Sin dislexia'); ax[0].bar(edades, c1, bottom=c0, color=ROJO, label='Con dislexia')
ax[0].axvspan(6.5, 12.5, color='#1f4e79', alpha=0.07); ax[0].set_ylim(0, 960); ax[0].text(6.6, 915, 'Población objetivo (7 a 12 años)', ha='left', fontsize=7)
ax[0].set_xlabel('Edad (años)'); ax[0].set_ylabel('Registros'); ax[0].set_xticks(edades); ax[0].legend(fontsize=7, loc='center right'); ax[0].set_title('a) Edad y clase', fontsize=10)
pl = ['Escritorio', 'Tablet']
n0 = [int(((todo['Platform'] == k) & (todo['y'] == 0)).sum()) for k in (0, 1)]
n1 = [int(((todo['Platform'] == k) & (todo['y'] == 1)).sum()) for k in (0, 1)]
ax[1].bar(pl, n0, color=GRIS); ax[1].bar(pl, n1, bottom=n0, color=ROJO)
for k in (0, 1):
    ax[1].text(k, n0[k] + n1[k] + 40, f'{n1[k]} de {n0[k] + n1[k]}\n({100 * n1[k] / (n0[k] + n1[k]):.1f} %)'.replace('.', ','), ha='center', fontsize=8)
ax[1].set_ylim(0, max(n0) * 1.3); ax[1].set_ylabel('Registros'); ax[1].set_title('b) Plataforma y clase', fontsize=10)
plt.tight_layout(); guardar('datos_edad_plataforma')

fig, ax = plt.subplots(figsize=(7.4, 2.6))
M = np.array([faltan[g]['pct'] for g in grupos])
ax.imshow(M, cmap='Greys', aspect='auto', vmin=0, vmax=1)
ax.set_yticks(range(3)); ax.set_yticklabels([f'{g} años (n = {faltan[g]["n"]})' for g in grupos])
ax.set_xticks(range(32)); ax.set_xticklabels(range(1, 33), fontsize=7); ax.set_xlabel('Pregunta de Dytective (posición)')
for s in ax.spines.values():
    s.set_visible(True)
guardar('tablet_faltantes')

cols_f = ['global_accuracy', 'accuracy_std', 'consistency_score', 'low_accuracy_rounds']
tit = ['Acierto global', 'Desviación del acierto', 'Consistencia', 'Proporción de tareas con acierto < 0,5']
fig, ax = plt.subplots(1, 4, figsize=(8.6, 2.7))
for a, c, t in zip(ax, cols_f, tit):
    a.boxplot([X.loc[y == 0, c].dropna(), X.loc[y == 1, c].dropna()], labels=['Sin', 'Con'], widths=0.6, showfliers=False,
              medianprops=dict(color=ROJO))
    a.set_title(t, fontsize=8)
plt.tight_layout(); guardar('variables_por_clase')

# ejemplo trabajado con un registro publico de la particion de prueba (tablet, 7-12)
cand = np.where((X_te['Platform'].to_numpy() == 1) & (X_te['Age'].to_numpy() <= 12) & (X_te['rounds_completed'].to_numpy() >= 18))[0]
ej = {}
for nombre, cond in (('Bajo', lambda p: p < BAJO), ('Medio', lambda p: (p >= BAJO) & (p < UMBRAL)),
                     ('Medio con alerta', lambda p: (p >= UMBRAL) & (p < MEDIO)), ('Alto', lambda p: p >= MEDIO)):
    k = [c for c in cand if cond(p_te[c])]
    if not k:
        continue
    k = k[0]
    fila = raw_te.iloc[k]
    ej[nombre] = dict(posicion_en_prueba=int(k), edad=int(fila['Age']), genero=int(fila['Gender']), nativelang=int(fila['Nativelang']),
                      otherlang=int(fila['Otherlang']), etiqueta=int(y_te[k]), probabilidad=float(p_te[k]),
                      hits=[None if np.isnan(fila[f'Hits{i}']) else int(fila[f'Hits{i}']) for i in range(1, 33)],
                      misses=[None if np.isnan(fila[f'Misses{i}']) else int(fila[f'Misses{i}']) for i in range(1, 33)],
                      features={c: (None if pd.isna(X_te.iloc[k][c]) else round(float(X_te.iloc[k][c]), 4)) for c in FEATURE_COLUMNS})
R['ejemplos'] = ej

def claves(o):
    if isinstance(o, dict):
        return {(k if isinstance(k, str) else str(k)): claves(v) for k, v in o.items()}
    if isinstance(o, (list, tuple)):
        return [claves(v) for v in o]
    if isinstance(o, (np.integer,)):
        return int(o)
    if isinstance(o, (np.floating,)):
        return float(o)
    return o


json.dump(claves(R), open(os.path.join(out, 'modelo.json'), 'w', encoding='utf-8'), indent=1, ensure_ascii=False, default=str)
print('LISTO', round(time.time() - t0), 's')
