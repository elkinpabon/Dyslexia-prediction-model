# Documentación de DyslexiaApp

Entregables de ingeniería del sistema en su versión final: aplicación 1.3.14
(compilación 18) y servicio web con el modelo de cribado 5.0.0. El
[índice y control documental](documentos/00_indice_y_control/00_indice_y_control.pdf)
enumera todo el contenido.

## Documentos

Cada documento está en `documentos/`, en su propia carpeta, en DOCX y en PDF.

| Código | Documento | Contenido |
| --- | --- | --- |
| IND-01 | [Índice y control documental](documentos/00_indice_y_control/00_indice_y_control.pdf) | Inventario de documentos, diagramas y matrices |
| ERS-01 | [Especificación de requisitos](documentos/01_especificacion_de_requisitos/01_especificacion_de_requisitos.pdf) | 13 requisitos funcionales y 8 no funcionales |
| HU-01 | [Historias de usuario](documentos/02_historias_de_usuario/02_historias_de_usuario.pdf) | 13 historias con criterios de aceptación |
| CU-01 | [Casos de uso](documentos/03_casos_de_uso/03_casos_de_uso.pdf) | Diagrama general y 13 casos de uso con su diagrama |
| DAS-01 | [Arquitectura](documentos/04_arquitectura/04_arquitectura.pdf) | Componentes, código, despliegue y decisiones |
| BDD-01 | [Diseño de datos](documentos/05_diseno_de_datos/05_diseno_de_datos.pdf) | Esquema de 27 tablas y almacenamiento local |
| UML-01 | [Modelos UML](documentos/06_modelos_uml/06_modelos_uml.pdf) | Clases, secuencias, actividades y estados |
| IMP-01 | [Implementación](documentos/07_implementacion/07_implementacion.pdf) | Tecnologías, aplicación, servicio, modelo, dictado y voz |
| INT-01 | [Integración](documentos/08_integracion/08_integracion.pdf) | Interfaces, rutas, respuestas y fallos |
| PRU-01 | [Pruebas](documentos/09_pruebas/09_pruebas.pdf) | Estrategia, suites, casos y resultados |
| DEP-01 | [Despliegue y operación](documentos/10_despliegue_y_operacion/10_despliegue_y_operacion.pdf) | Entorno, canalización, configuración y operación |
| MTD-01 | [Memoria técnica](documentos/11_memoria_tecnica/11_memoria_tecnica.pdf) | Resumen del producto por fases del ciclo de vida |

Cada requisito funcional tiene una historia de usuario y un caso de uso con el
mismo número: RF-05, HU-05 y CU-05 describen el cribado.

## Diagramas

Cada diagrama está en `diagramas/`, en su propia carpeta, con la fuente
editable y las versiones SVG, PDF y PNG.

- `03_casos_uso/`: el diagrama general (`CU-00`) y uno por caso de uso
  (`CU-01` a `CU-13`).
- `04_componentes/`, `05_clases/`, `06_` a `10_` (secuencias), `11_` y `12_`
  (actividades), `13_estados_asignacion/` y `arquitectura_despliegue/`.
- `modelo_entidad_relacion/`: incluye además la fuente DBML.

## Matrices

- `matrices/trazabilidad_requisitos/trazabilidad_requisitos.xlsx`: requisitos,
  historias, casos de uso, casos de prueba y su relación.
- `matrices/diccionario_datos/diccionario_datos.xlsx`: las 27 tablas, sus 223
  campos y sus 39 claves foráneas.

## Cómo se generan

Las fuentes están en `fuentes/`. Requieren Python 3.10 con las dependencias de
`fuentes/requirements.txt`, `@mermaid-js/mermaid-cli` y Microsoft Word.

```powershell
cd documentacion/fuentes
python casos_uso.py              # diagramas de casos de uso
./render_diagramas.ps1           # SVG, PDF y PNG de las fuentes Mermaid
python generar_entregables.py    # 12 documentos DOCX y 2 matrices XLSX
./exportar_pdf.ps1               # índices y PDF
```

| Archivo | Función |
| --- | --- |
| `especificacion.py` | Fuente única de actores, requisitos, historias y casos de uso |
| `datos.py` | Lectura del esquema SQL y descripción de tablas y campos |
| `documentos_requisitos.py`, `documentos_diseno.py`, `documentos_construccion.py` | Contenido de cada documento |
| `matrices.py` | Matriz de trazabilidad y diccionario de datos |
| `docx_base.py` | Formato común: portada, control, índice, tablas y figuras |
| `casos_uso.py` | Dibujo de los diagramas de casos de uso |
| `restaurar_imagenes.py` | Devuelve a los PDF la resolución de los diagramas |

## Alcance

El resultado del cribado es orientativo y no constituye un diagnóstico. La
publicación y la distribución del instalador de Android y el panel web con que
se gestionan fueron herramientas del equipo durante el desarrollo: no forman
parte del producto y no generan requisitos.
