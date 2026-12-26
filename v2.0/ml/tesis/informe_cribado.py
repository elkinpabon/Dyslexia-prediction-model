"""Tablas y figuras del modelo activo (5.3.0) para la memoria. Solo lectura.

uso, desde v2.0: python ml/tesis/informe_cribado.py [CARPETA_SALIDA]
Repite el protocolo de ml/train_ensemble.py (misma semilla y partición) y añade
intervalos, subgrupos, calibración, ablación y casos resueltos por el servicio.
"""

import hashlib
import json
import sys
import warnings
from pathlib import Path

import numpy as np
import pandas as pd

ML = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ML))
warnings.filterwarnings("ignore")

import joblib  # noqa: E402
import matplotlib  # noqa: E402

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from joblib import Parallel, delayed  # noqa: E402
from matplotlib.patches import FancyBboxPatch  # noqa: E402
from sklearn.calibration import calibration_curve  # noqa: E402
from sklearn.impute import SimpleImputer  # noqa: E402
from sklearn.linear_model import LogisticRegression  # noqa: E402
from sklearn.metrics import average_precision_score, precision_recall_curve, roc_auc_score, roc_curve  # noqa: E402
from sklearn.model_selection import StratifiedKFold  # noqa: E402
from sklearn.pipeline import make_pipeline  # noqa: E402
from sklearn.preprocessing import StandardScaler  # noqa: E402
from threadpoolctl import threadpool_limits  # noqa: E402

from config import CONFIG  # noqa: E402
from evaluate import classification_report_at_threshold as informe  # noqa: E402
from train_ensemble import VERSION, app_population, development_split, fold_scores, strata  # noqa: E402

from ml_core.features import DEMOGRAPHIC_COLUMNS, SKILL_COLUMNS  # noqa: E402
from ml_core.inference import InferenceService  # noqa: E402
from ml_core.screening_model import NETWORK_COLUMNS, TREE_COLUMNS, ScreeningClassifier  # noqa: E402

AZUL, ROJO, GRIS, VERDE = "#1f4e79", "#b03a2e", "#555555", "#2e7d32"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 10, "axes.spines.top": False,
                     "axes.spines.right": False, "savefig.bbox": "tight"})


def coma(valor, decimales=3):
    return f"{valor:.{decimales}f}".replace(".", ",")


def resumen(y, p, corte):
    r = informe(y, p, corte)
    r["roc_auc"] = float(roc_auc_score(y, p))
    return r


def intervalos(y, p, corte, n=2000):
    rng = np.random.default_rng(CONFIG.random_seed)
    muestras = []
    while len(muestras) < n:
        b = rng.integers(0, len(y), len(y))
        if 0 < y[b].sum() < len(b):
            muestras.append(informe(y[b], p[b], corte))
    claves = ("recall", "specificity", "precision", "npv", "accuracy", "f1", "f2", "roc_auc", "pr_auc", "brier")
    return {k: [float(v) for v in np.percentile([m[k] for m in muestras], [2.5, 97.5])] for k in claves}


def constantes(X, conservar):
    """Anula variables sin cambiar la forma de la entrada."""
    X = X.copy()
    X[[c for c in X if c not in conservar]] = 0.0
    return X


def variante(nombre, X, y, fit, held):
    with threadpool_limits(limits=1), warnings.catch_warnings():
        warnings.simplefilter("ignore")
        if nombre == "Regresión logística":
            columnas = NETWORK_COLUMNS
            m = make_pipeline(SimpleImputer(strategy="median"), StandardScaler(),
                              LogisticRegression(C=0.05, max_iter=3000, class_weight="balanced"))
            return m.fit(X[columnas].iloc[fit], y[fit]).predict_proba(X[columnas].iloc[held])[:, 1]
        opciones = {"Solo redes": dict(tree_share=0.0, n_trees=1), "Solo árboles monótonos": dict(tree_share=1.0, n_networks=1)}
        if nombre == "Solo demografía y dispositivo":
            X = constantes(X, DEMOGRAPHIC_COLUMNS)
        elif nombre == "Sin demografía":
            X = constantes(X, [c for c in X if c not in DEMOGRAPHIC_COLUMNS])
        elif nombre == "Sin acierto por habilidad":
            X = constantes(X, [c for c in X if c not in SKILL_COLUMNS])
        m = ScreeningClassifier(**opciones.get(nombre, {}))
        return m.fit(X.iloc[fit], y[fit]).predict_proba(X.iloc[held])[:, 1]


def casos_servicio(servicio):
    """Pruebas simuladas con la forma de la app: tres intentos por tarea y secuencias en memoria."""
    fases = np.repeat(range(7), [5, 5, 5, 5, 4, 4, 4])

    def prueba(acierto, semilla):
        rng, tareas = np.random.default_rng(semilla), []
        for t in range(32):
            if fases[t] == 2:
                n = [2, 3, 3, 4, 5][t - 10]
                h = int(rng.binomial(n, acierto))
                tareas.append((h, n - h))
            else:
                m = 0
                while rng.random() > acierto and m < 3:
                    m += 1
                tareas.append((int(m < 3), m))
        return tareas

    niveles, respuesta = {}, None
    for acierto in (1.0, .95, .85, .75, .65, .5, .35, .2):
        cuenta = {"alerta": 0, "Bajo": 0, "Medio": 0, "Alto": 0, "No concluyente": 0}
        for i in range(120):
            usuario = {"gender": "Male" if i % 2 else "Female", "age": 7 + i % 6, "native_lang": True, "other_lang": False}
            tareas = prueba(acierto, 1000 + i)
            r = servicio.predict(usuario, [{"clicks": h + m, "hits": h, "misses": m} for h, m in tareas])
            cuenta["alerta"] += r["prediction"]
            cuenta[r["risk_level"]] += 1
            if respuesta is None and r["risk_level"] == "Alto":
                respuesta = {"usuario": usuario, "tareas": tareas, "salida": r}
        niveles[str(acierto)] = {k: v / 120 for k, v in cuenta.items()}
    return respuesta, niveles


def guardar(carpeta, nombre):
    from matplotlib.ticker import FuncFormatter, ScalarFormatter
    for ax in plt.gcf().axes:
        for eje in (ax.xaxis, ax.yaxis):
            if isinstance(eje.get_major_formatter(), ScalarFormatter):
                eje.set_major_formatter(FuncFormatter(lambda v, _: f"{v:.10g}".replace(".", ",")))
    plt.savefig(carpeta / f"{nombre}.png", dpi=220)
    plt.close()


def figura_roc(carpeta, y, p, corte):
    r = resumen(y, p, corte)
    _, ax = plt.subplots(1, 2, figsize=(8.2, 3.6))
    f, t, _ = roc_curve(y, p)
    ax[0].plot(f, t, color=AZUL, label=f"Modelo (área = {coma(r['roc_auc'])})")
    ax[0].plot([0, 1], [0, 1], color="#aaaaaa", ls="--", lw=.8, label="Azar (área = 0,500)")
    ax[0].scatter([1 - r["specificity"]], [r["recall"]], color=ROJO, zorder=5, s=24)
    ax[0].set(xlabel="1 − especificidad", ylabel="Sensibilidad")
    ax[0].set_title("a) Curva ROC", fontsize=10)
    ax[0].legend(fontsize=7.5, loc="lower right")
    pr, rc, _ = precision_recall_curve(y, p)
    ax[1].plot(rc, pr, color=AZUL, label=f"Modelo (área = {coma(average_precision_score(y, p))})")
    ax[1].axhline(y.mean(), color="#aaaaaa", ls="--", lw=.8, label=f"Prevalencia ({coma(y.mean())})")
    ax[1].scatter([r["recall"]], [r["precision"]], color=ROJO, zorder=5, s=24)
    ax[1].set(xlabel="Sensibilidad", ylabel="Precisión")
    ax[1].set_title("b) Curva de precisión y sensibilidad", fontsize=10)
    ax[1].legend(fontsize=7.5, loc="upper right")
    plt.tight_layout()
    guardar(carpeta, "roc_pr")


def figura_modelo(carpeta):
    _, ax = plt.subplots(figsize=(9, 3.7))
    ax.set(xlim=(0, 100), ylim=(0, 42))
    ax.axis("off")

    def caja(x, y, w, h, texto, fondo, borde):
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.4", fc=fondo, ec=borde, lw=1.1))
        ax.text(x + w / 2, y + h / 2, texto, ha="center", va="center", fontsize=8.2, linespacing=1.4)

    def flecha(a, b):
        ax.annotate("", b, a, arrowprops=dict(arrowstyle="-|>", color=GRIS, lw=1.1))

    caja(1, 11, 21, 20, "31 variables\n5 demográficas\n19 de rendimiento\n7 de habilidad", "#eceff1", GRIS)
    caja(28, 24, 31, 14, f"12 redes neuronales\n{len(NETWORK_COLUMNS)} entradas, capas de\n64 y 32 neuronas", "#dce9f5", AZUL)
    caja(28, 4, 31, 14, f"6 modelos de árboles monótonos\n{len(TREE_COLUMNS)} entradas; acertar más\nno sube el riesgo", "#e3f1e4", VERDE)
    caja(65, 14, 13, 14, "Promedio\n50 % y 50 %", "#fff4dc", "#b9770e")
    caja(83, 14, 15, 14, "Calibración\nsigmoide:\nprobabilidad", "#f8e1de", ROJO)
    for a, b in (((22.6, 24), (27.4, 31)), ((22.6, 18), (27.4, 11)), ((59.6, 31), (64.4, 24)),
                 ((59.6, 11), (64.4, 18)), ((78.6, 21), (82.4, 21))):
        flecha(a, b)
    guardar(carpeta, "modelo_combinado")


def figura_protocolo(carpeta, corte, bandas):
    _, ax = plt.subplots(figsize=(9, 4.7))
    ax.set(xlim=(0, 100), ylim=(0, 58))
    ax.axis("off")

    def caja(x, y, w, h, texto, fondo, borde, peso="normal"):
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.4", fc=fondo, ec=borde, lw=1.1))
        ax.text(x + w / 2, y + h / 2, texto, ha="center", va="center", fontsize=8, linespacing=1.4, weight=peso)

    def flecha(a, b, color=GRIS):
        ax.annotate("", b, a, arrowprops=dict(arrowstyle="-|>", color=color, lw=1.1))

    caja(16, 50, 68, 6.5, "Conjunto integrado: 5.039 registros (540 con dislexia)", "#f2f2f2", GRIS, "bold")
    ax.text(50, 46.6, "partición estratificada 80/20, semilla 42", ha="center", fontsize=7.6, color=GRIS)
    caja(1, 36, 66, 7, "Desarrollo: 4.031 registros (432 con dislexia)", "#dce9f5", AZUL, "bold")
    caja(74, 36, 25, 7, "Prueba: 1.008\n(108 con dislexia)", "#f8e1de", ROJO, "bold")
    caja(1, 16, 31, 15, "Validación anidada\n5 pliegues externos y 5 internos,\n3 repeticiones\n\nEstima el desempeño", "#eef4fa", AZUL)
    caja(36, 16, 31, 15, "Predicciones fuera de pliegue\n\n" f"Umbral de alerta {coma(corte, 4)}\n"
         f"Niveles: {coma(bandas['low_upper'], 4)} y {coma(bandas['medium_upper'], 4)}", "#e3f1e4", VERDE)
    caja(1, 2, 66, 9, "Ajuste final con las 4.031 filas\nEl artefacto contiene las redes, los árboles y la calibración", "#eef4fa", AZUL)
    caja(74, 2, 25, 29, "Comprobación final\n\nNo interviene en el\najuste, la calibración\nni los umbrales", "#fdf3f1", ROJO)
    for a, b, c in (((34, 49.4), (34, 43.8), GRIS), ((80, 49.4), (86, 43.8), GRIS), ((16.5, 35.4), (16.5, 31.8), GRIS),
                    ((51.5, 35.4), (51.5, 31.8), GRIS), ((51.5, 15.4), (51.5, 11.8), GRIS), ((86.5, 35.4), (86.5, 31.8), ROJO),
                    ((67.6, 6.5), (73.4, 6.5), ROJO)):
        flecha(a, b, c)
    guardar(carpeta, "protocolo_particion")


def main():
    salida = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).with_name("salida")
    figuras = salida / "fig"
    figuras.mkdir(parents=True, exist_ok=True)
    X, X_te, y, y_te = development_split()
    carpeta = Path(CONFIG.artifacts_root) / f"v{VERSION}"
    ficha = json.loads((carpeta / "model_card.json").read_text(encoding="utf-8"))
    corte, bandas = ficha["decision_threshold"], ficha["risk_bands"]
    p = joblib.load(carpeta / "pipeline.joblib").predict_proba(X_te)[:, 1]
    R = {"version": VERSION, "umbral": corte, "bandas": bandas, "prueba": resumen(y_te, p, corte)}
    assert R["prueba"]["confusion_matrix"] == ficha["test_metrics"]["confusion_matrix"]
    R["artefacto"] = {f.name: {"bytes": f.stat().st_size, "sha256": hashlib.sha256(f.read_bytes()).hexdigest()}
                      for f in (carpeta / "pipeline.joblib", carpeta / "model_card.json")}
    R["ic95"] = intervalos(y_te, p, corte)
    niveles = {"Bajo": p < bandas["low_upper"], "Alto": p >= bandas["medium_upper"]}
    niveles["Medio"] = ~niveles["Bajo"] & ~niveles["Alto"]
    R["niveles"] = {k: {"n": int(m.sum()), "positivos": int(y_te[m].sum()), "tasa": float(y_te[m].mean())}
                    for k, m in niveles.items()}
    edad = X_te["Age"]
    grupos = {
        "Escritorio": X_te.Platform == 0, "Tableta": X_te.Platform == 1, "Nativelang sí": X_te.Nativelang == 1,
        "Nativelang no": X_te.Nativelang == 0, "Niñas": X_te.Gender == 0, "Niños": X_te.Gender == 1,
        "7 a 8": edad <= 8, "9 a 12": edad.between(9, 12), "7 a 12": edad <= 12,
        "Tableta 7 a 12": (X_te.Platform == 1) & (edad <= 12)}
    R["subgrupos"] = {}
    for k, m in grupos.items():
        m = m.to_numpy()
        R["subgrupos"][k] = {"n": int(m.sum()), "positivos": int(y_te[m].sum()), **resumen(y_te[m], p[m], corte)}
    observada, media = calibration_curve(y_te, p, n_bins=8, strategy="quantile")
    R["calibracion"] = {"media": media.tolist(), "observada": observada.tolist()}

    app = app_population(X)
    partes = list(StratifiedKFold(5, shuffle=True, random_state=CONFIG.random_seed).split(X, strata(X, y)))
    oof = np.empty(len(y))
    for (_, held), s in zip(partes, Parallel(n_jobs=-2)(delayed(fold_scores)(X, y, VERSION, f, h) for f, h in partes)):
        oof[held] = s
    cortes = (bandas["low_upper"], corte, 0.12, bandas["medium_upper"], 0.5)
    R["umbrales"] = {g: [resumen(y[m], oof[m], c) for c in cortes] for g, m in (("todos", np.ones(len(y), bool)), ("app", app))}

    nombres = ["Solo demografía y dispositivo", "Sin demografía", "Regresión logística", "Sin acierto por habilidad",
               "Solo árboles monótonos", "Solo redes", "Modelo completo"]
    trabajos = [(n, f, h) for n in nombres for f, h in partes]
    R["ablacion"] = {n: {"roc": [], "pr": [], "oof": np.empty(len(y))} for n in nombres}
    for (n, _, h), s in zip(trabajos, Parallel(n_jobs=-2)(delayed(variante)(n, X, y, f, h) for n, f, h in trabajos)):
        d = R["ablacion"][n]
        d["oof"][h] = s
        d["roc"].append(roc_auc_score(y[h], s))
        d["pr"].append(average_precision_score(y[h], s))
    for d in R["ablacion"].values():
        s = d.pop("oof")
        d["roc_app"], d["pr_app"] = float(roc_auc_score(y[app], s[app])), float(average_precision_score(y[app], s[app]))
        for k in ("roc", "pr"):
            d[k] = [float(np.mean(d[k])), float(np.std(d[k], ddof=1))]

    # Registro de ejemplo de la tabla de variables: niño de 10 años en tableta con 27 tareas.
    m = ((X_te.Platform == 1) & (X_te.Age == 10) & (X_te.rounds_completed == 27)
         & np.isclose(X_te.global_accuracy, 92 / 105)).to_numpy()
    R["ejemplo_variables"] = [{"probabilidad": float(p[i]), "etiqueta": int(y_te[i]),
                               **{c: float(X_te.iloc[i][c]) for c in X_te}} for i in np.flatnonzero(m)]
    R["respuesta_alto"], R["alertas_por_acierto"] = casos_servicio(InferenceService(str(carpeta)))
    R["entradas"] = {"redes": len(NETWORK_COLUMNS), "arboles": len(TREE_COLUMNS)}
    figura_roc(figuras, y_te, p, corte)
    figura_modelo(figuras)
    figura_protocolo(figuras, corte, bandas)
    (salida / "cribado.json").write_text(json.dumps(R, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print("listo")


if __name__ == "__main__":
    main()
