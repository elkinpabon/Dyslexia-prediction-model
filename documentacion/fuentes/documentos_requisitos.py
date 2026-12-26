"""Documentos de requisitos: especificación (ERS-01), historias de usuario (HU-01) y casos de uso (CU-01)."""

from docx_base import AUTORES, TUTOR, Documento
from especificacion import (ACTORES, CASOS_USO, FASES_CRIBADO, GLOSARIO, HU, NIVELES, PRIORIDADES, RF, RNF,
                            RNF_POR_RF)
from rutas import DIAGRAMAS, DOCUMENTOS


def requisitos():
    d = Documento('ERS-01', 'Especificación de requisitos de software',
                  'Define qué hace DyslexiaApp y con qué condiciones: 13 requisitos funcionales y 8 no funcionales, '
                  'cada uno con sus entradas, reglas, salidas, errores y la prueba que lo verifica.')
    d.h1('1. Introducción')
    d.h2('1.1 Propósito')
    d.p('Este documento especifica los requisitos de DyslexiaApp, un sistema de cribado orientativo del riesgo de '
        'dislexia para niños de 7 a 12 años. Está dirigido a los autores, al tutor y a quien evalúe o mantenga el '
        'sistema. Cada requisito describe un comportamiento que el sistema construido cumple y que una prueba comprueba.')
    d.h2('1.2 Alcance')
    d.p('DyslexiaApp se compone de una aplicación para Android, un servicio web y un modelo de cribado. El adulto '
        'registra una cuenta, crea el perfil de cada niño y le aplica una prueba de 32 tareas; el servicio calcula '
        'con el modelo un nivel de riesgo y la aplicación lo muestra con una recomendación. La aplicación ofrece '
        'además cinco juegos de práctica y permite al docente organizar aulas y asignar actividades con un código.')
    d.tabla(['Dentro del alcance', 'Fuera del alcance'], [
        (['Cuenta del adulto, sesión y recuperación de la contraseña.', 'Perfiles de niños de 7 a 12 años.',
          'Prueba de cribado de 32 tareas con resultado orientativo.', 'Cinco juegos de práctica sin predicción.',
          'Aulas, asignación de actividades por código y seguimiento.', 'Historial, estadísticas e informe en PDF.',
          'Lectura en voz alta de instrucciones y estímulos.'],
         ['El diagnóstico de la dislexia: el resultado es una orientación.',
          'El análisis de escritura a mano o de la voz del niño: la aplicación no usa la cámara ni el micrófono.',
          'La publicación y la distribución del instalador de Android (APK) y el panel web con que se gestionan. Son '
          'herramientas que el equipo usó durante el desarrollo; no son funciones del producto y no generan requisitos.',
          'El indicador de conexión, la ayuda y el cambio de tema de la pantalla de inicio. Son ayudas de la interfaz, '
          'no requisitos funcionales.']),
    ], anchos=(8.0, 8.0), titulo='Alcance del sistema', partir=True)
    d.h2('1.3 Personal involucrado')
    d.tabla(['Nombre', 'Rol', 'Responsabilidad'], [
        (AUTORES[0], 'Autor', 'Análisis, diseño, desarrollo y pruebas del sistema.'),
        (AUTORES[1], 'Autor', 'Análisis, diseño, desarrollo y pruebas del sistema.'),
        (TUTOR, 'Tutor', 'Dirección del trabajo de titulación y revisión de los entregables.'),
    ], anchos=(6.0, 2.4, 7.6), titulo='Personal involucrado')
    d.h2('1.4 Definiciones y abreviaturas')
    d.tabla(['Término', 'Definición'], GLOSARIO + [
        ('RF / RNF', 'Requisito funcional / requisito no funcional.'),
        ('HU / CU', 'Historia de usuario / caso de uso.'),
    ], anchos=(3.6, 12.4), titulo='Definiciones y abreviaturas')
    d.h2('1.5 Referencias')
    d.tabla(['Código', 'Referencia'], [
        ('IEEE 830', 'IEEE Std 830-1998. Recommended Practice for Software Requirements Specifications.'),
        ('ISO 29148', 'ISO/IEC/IEEE 29148:2018. Systems and software engineering — Requirements engineering.'),
        ('ISO 25010', 'ISO/IEC 25010:2011. Modelos de calidad del producto de software; clasifica los requisitos no funcionales.'),
        ('HU-01', 'Historias de usuario de DyslexiaApp.'),
        ('CU-01', 'Especificación de casos de uso de DyslexiaApp.'),
        ('PRU-01', 'Plan y resultados de pruebas de DyslexiaApp.'),
    ], anchos=(2.6, 13.4), titulo='Referencias')
    d.h2('1.6 Organización del documento')
    d.p('La sección 2 describe el producto, sus usuarios, sus restricciones y sus dependencias. La sección 3 especifica '
        'las interfaces, los requisitos funcionales, los no funcionales y las reglas del resultado. La sección 4 '
        'relaciona cada requisito con su historia, su caso de uso y sus pruebas.')

    d.h1('2. Descripción general')
    d.h2('2.1 Perspectiva del producto')
    d.tabla(['Componente', 'Tecnología', 'Responsabilidad'], [
        ('Aplicación móvil', 'Flutter 3.35 para Android',
         'Presenta las tareas y los juegos, registra las respuestas, guarda el avance y muestra los resultados.'),
        ('Servicio web', 'Flask 3.0 sobre Python 3.10',
         'Autentica, valida las peticiones, calcula las variables, consulta el modelo, guarda los datos y genera la voz.'),
        ('Modelo de cribado', 'Red neuronal de scikit-learn, versión 5.0.0',
         'Estima la probabilidad de riesgo a partir de las 32 rondas y de los datos del perfil.'),
        ('Base de datos central', 'TiDB Cloud, compatible con MySQL',
         'Conserva cuentas, perfiles, aulas, asignaciones, sesiones y resultados.'),
        ('Almacenamiento del dispositivo', 'SQLite, preferencias y almacenamiento cifrado',
         'Conserva la copia local de perfiles y resultados, el avance, las pruebas en espera y la sesión.'),
    ], anchos=(3.6, 4.4, 8.0), titulo='Componentes del sistema')
    d.h2('2.2 Funciones del producto')
    d.tabla(['ID', 'Función', 'Actor', 'Prioridad'],
            [(r['id'], r['nombre'], r['actores'], r['prioridad']) for r in RF],
            anchos=(1.7, 7.8, 4.6, 1.9), alin='lllc', titulo='Funciones del producto')
    d.h2('2.3 Características de los usuarios')
    d.tabla(['Actor', 'Tipo', 'Descripción', 'Conocimientos'],
            [(n, a['tipo'], a['descripcion'], a['conocimientos']) for n, a in ACTORES.items()],
            anchos=(2.9, 2.2, 7.3, 3.6), titulo='Actores del sistema')
    d.h2('2.4 Restricciones')
    d.tabla(['Restricción', 'Detalle'], [
        ('Plataforma', 'La aplicación se entrega para Android y funciona en orientación horizontal.'),
        ('Idioma', 'La interfaz, las tareas y la voz están en español.'),
        ('Edad', 'El cribado se aplica a niños de 7 a 12 años; fuera de ese rango la prueba no se abre.'),
        ('Conexión', 'Calcular el resultado requiere conexión con el servicio. Los juegos y el avance funcionan sin ella.'),
        ('Resultado', 'El resultado es orientativo. No confirma ni descarta la dislexia.'),
        ('Modelo', 'El modelo 5.0.0 recibe exactamente 32 rondas y devuelve una probabilidad calibrada.'),
        ('Datos del niño', 'La aplicación no captura audio ni imágenes del niño; registra toques, aciertos, fallos y tiempos.'),
    ], anchos=(3.2, 12.8), titulo='Restricciones')
    d.h2('2.5 Suposiciones y dependencias')
    d.tabla(['Dependencia', 'Para qué se usa', 'Si no responde'], [
        ('Servicio web en Azure Container Apps', 'Todas las operaciones con cuentas, perfiles y resultados.',
         'La aplicación conserva el avance y las pruebas terminadas y las reenvía después.'),
        ('TiDB Cloud', 'Persistencia central.', 'El servicio responde 503 y la aplicación conserva los datos en el dispositivo.'),
        ('Servicio de correo (SMTP)', 'Envío del código de recuperación.',
         'La recuperación responde 503 «No se pudo enviar el correo. Inténtalo más tarde.»'),
        ('ElevenLabs', 'Voz de instrucciones y estímulos.',
         'La aplicación avisa y la actividad continúa; el audio puede pedirse de nuevo.'),
    ], anchos=(4.4, 4.6, 7.0), titulo='Dependencias externas')

    d.h1('3. Requisitos específicos')
    d.h2('3.1 Interfaces externas')
    d.tabla(['Interfaz', 'Especificación'], [
        ('De usuario', 'Pantallas táctiles en horizontal, con botones grandes, tipografía Lexend, tema claro u oscuro y '
                       'texto ampliable hasta 1,3. Las instrucciones se leen en voz alta.'),
        ('De hardware', 'Teléfono o tableta Android con pantalla táctil, altavoz y almacenamiento local. No usa cámara ni micrófono.'),
        ('De software', 'La aplicación consume la API del servicio en formato JSON. El servicio usa TiDB Cloud por el '
                        'protocolo de MySQL, un servidor SMTP y la API de ElevenLabs.'),
        ('De comunicación', 'HTTPS entre la aplicación y el servicio; TLS 1.2 o superior hacia la base de datos; SMTP '
                            'con STARTTLS. Cada petición lleva la cabecera `X-Api-Key` y, si trata datos de una '
                            'cuenta, `Authorization: Bearer` o `Authorization: Student`.'),
    ], anchos=(3.2, 12.8), titulo='Interfaces externas')
    d.h2('3.2 Requisitos funcionales')
    d.p('La prioridad sigue esta escala: **Alta**, ' + PRIORIDADES['Alta'][0].lower() + PRIORIDADES['Alta'][1:] +
        ' **Media**, ' + PRIORIDADES['Media'][0].lower() + PRIORIDADES['Media'][1:])
    for r in RF:
        d.h3(f"{r['id']} {r['nombre']}")
        d.ficha([
            ('Actor', r['actores']),
            ('Prioridad', r['prioridad']),
            ('Descripción', r['descripcion']),
            ('Entradas', r['entradas']),
            ('Reglas', r['reglas']),
            ('Salidas', r['salidas']),
            ('Errores', r['errores']),
            ('Verificación', ' · '.join(r['pruebas'])),
            ('Trazabilidad', f"{r['hu']} · {r['cu']} · " + ' · '.join(RNF_POR_RF[r['id']])),
        ], anchos=(2.7, 13.3), junta=False)
    d.h2('3.3 Requisitos no funcionales')
    d.tabla(['ID', 'Atributo', 'Requisito', 'Prioridad'],
            [(r['id'], r['atributo'], r['nombre'], r['prioridad']) for r in RNF],
            anchos=(1.9, 3.8, 8.4, 1.9), alin='lllc', titulo='Requisitos no funcionales')
    for r in RNF:
        d.h3(f"{r['id']} {r['nombre']}")
        d.ficha([
            ('Atributo', r['atributo']),
            ('Prioridad', r['prioridad']),
            ('Descripción', r['descripcion']),
            ('Criterios de cumplimiento', r['criterios']),
            ('Verificación', ' · '.join(r['pruebas'])),
        ], anchos=(3.2, 12.8))
    d.h2('3.4 Reglas del cribado y del resultado')
    d.tabla(['Fase', 'Tareas', 'Qué hace el niño'], FASES_CRIBADO, anchos=(4.0, 1.6, 10.4), alin='lcl',
            titulo='Fases de la prueba de cribado (32 tareas)')
    d.tabla(['Condición', 'Nivel', 'Alerta'], NIVELES, anchos=(10.2, 3.2, 2.6), alin='lcc',
            titulo='Reglas que convierten la probabilidad en nivel de riesgo (modelo 5.0.0)')
    d.p('La alerta se activa cuando la probabilidad alcanza el umbral de decisión, 0,1201. El nivel depende de las dos '
        'bandas, de modo que el nivel medio abarca probabilidades a ambos lados del umbral. Una alerta nunca pasa a no '
        'concluyente.')

    d.h1('4. Trazabilidad')
    d.tabla(['Requisito', 'Historia', 'Caso de uso', 'No funcionales', 'Verificación'],
            [(r['id'], r['hu'], r['cu'], ', '.join(RNF_POR_RF[r['id']]), ' · '.join(r['pruebas'])) for r in RF],
            anchos=(1.8, 1.7, 1.9, 3.4, 7.2), alin='lllll', tam=8.5, titulo='Trazabilidad de los requisitos funcionales')
    d.guardar(DOCUMENTOS / '01_especificacion_de_requisitos' / '01_especificacion_de_requisitos.docx')


def historias():
    d = Documento('HU-01', 'Historias de usuario',
                  'Expresa cada requisito funcional desde el punto de vista de quien usa el sistema, con criterios de '
                  'aceptación comprobables y las pruebas que los verifican.')
    d.h1('1. Formato')
    d.p('Cada historia sigue la forma «Como *actor*, quiero *acción* para *beneficio*». Los criterios de aceptación '
        'usan la forma «Dado… cuando… entonces…» y citan entre comillas el texto que la aplicación muestra. Hay una '
        'historia por requisito funcional y un caso de uso por historia.')
    d.tabla(['Elemento', 'Contenido'], [
        ('Historia', 'Quién quiere qué y para qué.'),
        ('Prioridad', 'Alta o Media, la misma del requisito del que deriva.'),
        ('Criterios de aceptación', 'Situaciones concretas con su resultado esperado.'),
        ('Verificación', 'Pruebas automatizadas y recorridos de extremo a extremo que comprueban la historia.'),
        ('Estado', 'Todas las historias están implementadas en la aplicación 1.3.14 y verificadas.'),
    ], anchos=(4.0, 12.0), titulo='Contenido de cada historia')
    d.h2('1.1 Definición de terminado')
    d.lista(['El comportamiento está implementado en la aplicación y en el servicio.',
             'Sus pruebas automatizadas se ejecutan y aprueban en cada cambio de la rama principal.',
             'El análisis estático de la aplicación no reporta observaciones.',
             'Los textos que ve el usuario están en español y coinciden con los criterios de aceptación.'])
    d.h1('2. Mapa de historias')
    d.tabla(['ID', 'Historia', 'Actor', 'Prioridad', 'Requisito', 'Caso de uso'],
            [(h['id'], h['titulo'], h['actor'], h['prioridad'], ', '.join(h['rf']), h['cu']) for h in HU],
            anchos=(1.4, 5.5, 3.1, 1.9, 2.0, 2.1), alin='lllccc', titulo='Historias de usuario')
    d.h1('3. Historias')
    for h in HU:
        d.h2(f"{h['id']} {h['titulo']}")
        d.ficha([
            ('Historia', f"Como **{h['actor'].lower()}**, quiero {h['quiero']} para {h['para']}."),
            ('Prioridad', h['prioridad']),
            ('Criterios de aceptación', [f'{i}. {c}' for i, c in enumerate(h['criterios'], 1)]),
            ('Verificación', ' · '.join(h['pruebas'])),
            ('Trazabilidad', f"{', '.join(h['rf'])} · {h['cu']}"),
            ('Estado', 'Implementada y verificada.'),
        ], anchos=(3.0, 13.0), junta=False)
    d.guardar(DOCUMENTOS / '02_historias_de_usuario' / '02_historias_de_usuario.docx')


def casos_uso():
    d = Documento('CU-01', 'Especificación de casos de uso',
                  'Describe la interacción de cada actor con el sistema: un diagrama general, un diagrama por caso de '
                  'uso y su flujo principal con los flujos alternos.')
    d.h1('1. Actores')
    d.tabla(['Actor', 'Tipo', 'Descripción'], [(n, a['tipo'], a['descripcion']) for n, a in ACTORES.items()],
            anchos=(3.2, 2.5, 10.3), titulo='Actores')
    d.p('El docente es un adulto responsable con el modo docente activado: hereda todos sus casos de uso y añade los '
        'de aulas y asignaciones. El estudiante participa en el cribado y en los juegos con el perfil que abre el '
        'adulto, y entra por su cuenta solo con un código.')
    d.h1('2. Diagrama general')
    d.figura(DIAGRAMAS / '03_casos_uso' / 'CU-00_general.png', 'Diagrama general de casos de uso', ancho=15.2)
    d.tabla(['ID', 'Caso de uso', 'Actores', 'Propósito', 'Requisito'],
            [(c['id'], c['nombre'], ', '.join(c['actores'] + [a for a, _ in c['apoyo']]), c['proposito'], c['rf'])
             for c in CASOS_USO],
            anchos=(1.4, 3.7, 3.4, 5.5, 2.0), alin='llllc', tam=8.5, titulo='Catálogo de casos de uso')
    d.h1('3. Especificación de los casos de uso')
    d.p('En cada diagrama, la elipse sombreada es el caso de uso. Una flecha «include» apunta a un comportamiento que '
        'siempre ocurre; una flecha «extend» sale de un comportamiento que solo ocurre bajo la condición indicada en '
        'la ficha.')
    for c in CASOS_USO:
        d.salto()
        d.h2(f"{c['id']} {c['nombre']}")
        d.figura(DIAGRAMAS / '03_casos_uso' / f"{c['id']}_{c['archivo']}.png",
                 f"Diagrama del caso de uso {c['id']}", ancho=14.2, alto_max=7.6)
        pares = [
            ('Actores', ', '.join(c['actores'] + [a for a, _ in c['apoyo']])),
            ('Propósito', c['proposito']),
            ('Precondiciones', c['precondiciones']),
            ('Disparador', c['disparador']),
            ('Flujo principal', [f'{i}. {p}' for i, p in enumerate(c['flujo'], 1)]),
            ('Flujos alternos', [f'{k}. {t}' for k, t in sorted(c['alternos'])]),
        ]
        if c['extiende']:
            pares.append(('Extensiones', [f'{n}: {cond}.' for n, cond in c['extiende']]))
        pares += [('Postcondiciones', c['postcondiciones']), ('Trazabilidad', f"{c['rf']} · {c['hu']}")]
        d.ficha(pares, anchos=(3.0, 13.0), junta=False)
    d.guardar(DOCUMENTOS / '03_casos_de_uso' / '03_casos_de_uso.docx')
