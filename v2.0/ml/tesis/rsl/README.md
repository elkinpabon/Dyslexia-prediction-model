# Revisión sistemática de literatura

Programas y registro de la revisión que respalda el marco teórico de la
memoria: detección de dislexia con aprendizaje automático a partir de datos
que una escuela puede obtener (juegos, pruebas en pantalla, aplicaciones,
escritura y voz).

| Archivo | Contenido |
|---|---|
| `buscar.py` | Consulta PubMed, OpenAlex y ERIC por sus interfaces públicas (2015–2026) y guarda `registros.json` |
| `depurar.py` | Retira duplicados por DOI o por título normalizado y numera los registros únicos (`unicos.json`) |
| `decidir.py` | Aplica la decisión de cribado de cada registro y escribe `decisiones.csv` y `conteos.json` |
| `figuras_rsl.py` | Dibuja el flujo de selección y el flujo de la actividad de dictado |
| `decisiones.csv` | Los 168 registros cribados, con su fuente, año, título, revista, DOI, decisión y motivo |
| `conteos.json` | Cadenas de búsqueda, fecha de la consulta y conteos de cada etapa |

## Resultado de la consulta del 25 de diciembre de 2026

196 registros identificados (PubMed 29, OpenAlex 162, ERIC 5), 28 duplicados,
168 cribados por título y resumen, 142 excluidos y 26 incluidos.

Los motivos de exclusión se aplican en orden y cada registro recibe el primero
que le corresponde:

| Código | Motivo | Registros |
|---|---|---|
| E1 | No es un estudio primario | 50 |
| E2 | Sin revisión por pares | 24 |
| E3 | Idioma distinto del inglés o el español | 2 |
| E4 | No construye un modelo para detectar dislexia | 11 |
| E5 | Requiere equipo especializado o pruebas aplicadas por un evaluador | 36 |
| E6 | Sin resumen recuperable o sin métrica de desempeño | 19 |

## Ejecución

Solo usan la biblioteca estándar de Python, salvo `figuras_rsl.py`, que
necesita `matplotlib`.

```bash
python ml/tesis/rsl/buscar.py ml/tesis/salida/rsl
python ml/tesis/rsl/depurar.py ml/tesis/salida/rsl
python ml/tesis/rsl/decidir.py ml/tesis/salida/rsl
python ml/tesis/rsl/figuras_rsl.py ml/tesis/rsl ml/tesis/salida
```

## Límites

- Los archivos intermedios `registros.json` y `unicos.json` contienen los
  resúmenes de los artículos y no se versionan. `decisiones.csv` es el registro
  que queda.
- Las decisiones de `decidir.py` se refieren al número que cada registro tuvo
  en la consulta de esa fecha. Una búsqueda posterior devuelve otros registros
  y otra numeración, y exige repetir el cribado.
- El cribado se hizo sobre título y resumen, sin doble revisión independiente
  ni evaluación formal del riesgo de sesgo. No se consultaron Scopus ni Web of
  Science. Los autores deben revisar `decisiones.csv` antes de darlo por
  definitivo.
