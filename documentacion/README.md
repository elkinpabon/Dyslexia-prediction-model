# Documentación de DyslexiaApp

Entregables de ingeniería del sistema en su versión final: aplicación 1.3.18
(compilación 22) y servicio web con el modelo de cribado 5.3.0. El
[índice y control documental](<documentos/00 Índice y control documental/00 Índice y control documental.pdf>)
enumera todo el contenido.

## Documentos

Cada documento está en `documentos/`, en una carpeta con su mismo nombre, en
DOCX y en PDF. El manual de usuario y el informe de ejecución se conservan en
`manual de usuario/` y `pruebas/`, respectivamente.

| Código | Documento | Contenido |
| --- | --- | --- |
| IND-01 | [00 Índice y control documental](<documentos/00 Índice y control documental/00 Índice y control documental.pdf>) | Inventario de documentos, diagramas y matrices |
| ERS-01 | [01 Especificación de requisitos de software](<documentos/01 Especificación de requisitos de software/01 Especificación de requisitos de software.pdf>) | 13 requisitos funcionales y 8 no funcionales |
| HU-01 | [02 Historias de usuario](<documentos/02 Historias de usuario/02 Historias de usuario.pdf>) | 13 historias con criterios de aceptación |
| CU-01 | [03 Especificación de casos de uso](<documentos/03 Especificación de casos de uso/03 Especificación de casos de uso.pdf>) | Diagrama general y 13 casos de uso con su diagrama |
| DAS-01 | [04 Descripción de la arquitectura](<documentos/04 Descripción de la arquitectura/04 Descripción de la arquitectura.pdf>) | Componentes, código, despliegue y decisiones |
| BDD-01 | [05 Diseño de datos](<documentos/05 Diseño de datos/05 Diseño de datos.pdf>) | Esquema de 27 tablas explicado en cinco partes y almacenamiento local |
| UML-01 | [06 Modelos UML](<documentos/06 Modelos UML/06 Modelos UML.pdf>) | Clases, secuencias, actividades y estados |
| IMP-01 | [07 Implementación](<documentos/07 Implementación/07 Implementación.pdf>) | Tecnologías, aplicación, servicio, modelo, dictado y voz |
| INT-01 | [08 Integración](<documentos/08 Integración/08 Integración.pdf>) | Interfaces, rutas, respuestas y fallos |
| PRU-01 | [09 Plan y resultados de pruebas](<documentos/09 Plan y resultados de pruebas/09 Plan y resultados de pruebas.pdf>) | Estrategia, suites, casos y resultados |
| PRU-02 | [Informe de ejecución de pruebas](<pruebas/Informe de ejecución de pruebas.pdf>) · [Word](<pruebas/Informe de ejecución de pruebas.docx>) | [Evidencias](pruebas/): 411 casos, capturas de Jest, código, Android y panel |
| DEP-01 | [10 Despliegue y operación](<documentos/10 Despliegue y operación/10 Despliegue y operación.pdf>) | Entorno, canalización, configuración y operación |
| MTD-01 | [11 Memoria técnica](<documentos/11 Memoria técnica/11 Memoria técnica.pdf>) | Resumen del producto por fases del ciclo de vida |
| MAN-01 | [Manual de usuario](<manual de usuario/Manual de usuario.pdf>) | Uso de la aplicación y del panel web, con capturas |

Cada requisito funcional tiene una historia de usuario y un caso de uso con el
mismo número: RF-05, HU-05 y CU-05 describen el cribado.

## Diagramas

Los diagramas están en `diagramas/`, en una carpeta por tipo. Cada uno tiene
sus versiones SVG, PDF y PNG, y los que se escriben en Mermaid, también su
fuente editable (`.mmd`).

| Carpeta | Diagramas |
| --- | --- |
| `01 Casos de uso` | `CU-00 Diagrama general` y uno por caso de uso, de `CU-01 Registrar y administrar la cuenta` a `CU-13 Consultar resultados e historial` |
| `02 Arquitectura` | `Diagrama de componentes` y `Diagrama de despliegue` |
| `03 Clases` | `Diagrama de clases` |
| `04 Secuencia` | `Secuencia general`, `Secuencia de acceso`, `Secuencia del cribado`, `Secuencia de la actividad asignada` y `Secuencia de recuperación de la contraseña` |
| `05 Actividad` | `Actividad del cribado` y `Actividad de un juego de práctica` |
| `06 Estados` | `Estados de una actividad asignada` |
| `07 Entidad-relación` | `Esquema completo` y sus cinco partes |

El modelo entidad-relación se presenta completo, con las claves de las 27
tablas, y dividido en cinco partes que muestran todos los campos:

| Parte | Contenido |
| --- | --- |
| `Parte 1 Cuentas y acceso` | Cuentas de los adultos, sesiones, recuperación de la contraseña y espacio de cada cuenta |
| `Parte 2 Niños y aulas` | Perfiles de los niños y su ubicación en las aulas |
| `Parte 3 Cribado y modelo` | Núcleo del sistema: sesiones de actividad, rondas y resultado que calcula el modelo |
| `Parte 4 Actividades asignadas` | Flujo del aula: asignación, código del estudiante, avance y entrega |
| `Parte 5 Tablas de apoyo` | Tablas sin uso en esta versión y distribución interna |

La carpeta incluye además el esquema en DBML (`Esquema completo.dbml`).

## Capturas

`capturas/app` y `capturas/panel` guardan las pantallas de la aplicación y del panel
web que usa el manual. Todas las personas y los datos que muestran son ficticios.

## Matrices

- `matrices/Matriz de trazabilidad de requisitos.xlsx`: requisitos, historias,
  casos de uso, casos de prueba y su relación.
- `matrices/Diccionario de datos.xlsx`: las 27 tablas, sus 223 campos y sus 39
  claves foráneas.

## Cómo se generan

Los programas están en `fuentes/`. Requieren Python 3.10 con las dependencias
de `fuentes/requirements.txt`, `@mermaid-js/mermaid-cli` y Microsoft Word.

```powershell
cd documentacion/fuentes
python dibujar-casos-de-uso.py       # diagramas de casos de uso
python generar-entidad-relacion.py   # fuentes Mermaid del esquema completo y de sus partes
./renderizar-diagramas.ps1           # SVG, PDF y PNG de las fuentes Mermaid
python generar-entregables.py        # 13 documentos DOCX y 2 matrices XLSX
./exportar-pdf.ps1                   # índices y PDF
./exportar-pdf.ps1 -Carpeta "../manual de usuario"   # PDF del manual
```

| Archivo | Función |
| --- | --- |
| `especificacion.py` | Fuente única de actores, requisitos, historias y casos de uso |
| `datos.py` | Lectura del esquema SQL, descripción de tablas y campos, y partes del esquema |
| `rutas.py` | Carpetas y nombres de archivo de los entregables |
| `requisitos.py`, `diseno.py`, `construccion.py` | Contenido de cada documento |
| `manual.py` | Manual de usuario, con las capturas de `capturas/` |
| `matrices.py` | Matriz de trazabilidad y diccionario de datos |
| `formato.py` | Formato común: portada, control, índice, tablas y figuras |
| `dibujar-casos-de-uso.py` | Dibujo de los diagramas de casos de uso |
| `generar-entidad-relacion.py` | Fuentes Mermaid del modelo entidad-relación, a partir del esquema SQL |
| `renderizar-diagramas.ps1` | Conversión de las fuentes Mermaid a SVG, PDF y PNG |
| `generar-entregables.py` | Generación de los documentos y de las matrices |
| `exportar-pdf.ps1` | Actualización de los índices y exportación a PDF |
| `restaurar-imagenes.py` | Devuelve a los PDF la resolución de los diagramas |

## Alcance

El resultado del cribado es orientativo y no constituye un diagnóstico. Los
requisitos describen la aplicación móvil y su servicio. El panel web de
seguimiento y administración, y la publicación del instalador de Android, son
herramientas de apoyo: se describen en la implementación (IMP-01) y en el manual
de usuario (MAN-01) y no generan requisitos propios.
