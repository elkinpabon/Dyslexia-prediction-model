# DyslexiaApp

DyslexiaApp reúne una aplicación móvil Flutter, una API de inferencia, un panel
web y un pipeline de aprendizaje automático para apoyar el **cribado orientativo
de señales relacionadas con la dislexia**.

> **No es un diagnóstico clínico.** La alerta no confirma ni descarta dislexia
> y no sustituye la evaluación de un profesional. Las 32 tareas de la app aún
> requieren validación prospectiva independiente con población propia.

## Funcionalidades

- **Cribado:** 32 tareas y un resultado orientativo calculado por el modelo
  `v5.3.0`, con recomendación y consulta del historial.
- **Práctica lúdica:** cinco juegos independientes de letras, sonidos, memoria,
  dictado y ortografía. Los juegos **no generan predicciones**.
- **Pruebas y juegos sin terminar:** permite retomar el cribado o una partida de práctica
  del perfil seleccionado; la ronda que quedó abierta se repite.
- **Seguimiento docente:** aulas, perfiles, asignación de actividades y acceso
  del estudiante mediante código temporal. Las rondas de un cribado asignado
  quedan guardadas si el modelo no está disponible.
- **Cuenta y configuración:** autenticación, recuperación de contraseña por
  correo, temas claro y oscuro, y actualización Android desde la app.

La app está diseñada para utilizarse en **horizontal** en celulares y tabletas.

## Arquitectura

```text
App Flutter ── HTTPS ──┐
                       ├── API Flask ── TiDB Cloud
Panel React ── HTTPS ──┘       │
                               └── Modelo de inferencia v5.3.0
```

- La app conserva datos, partidas en curso y cribados pendientes en el
  dispositivo mediante SQLite y preferencias locales.
- La API y el panel usan TiDB Cloud; el esquema escolar vigente tiene **27
  tablas en español**. Para desarrollo local, el backend puede usar SQLite.
- El modelo se entrenó con el dataset público Dytective. Sus métricas de
  validación interna no equivalen a la eficacia clínica de la app.
- El backend y el panel se despliegan en Azure Container Apps. La publicación
  del APK en el panel es un paso separado y manual.

## Estructura del repositorio

```text
.
├── .github/                 # Pruebas y despliegue automático
├── publicaciones/           # APK listo para subir e historial en subcarpetas
├── scripts/                 # Lanzadores de Windows
└── v2.0/
    ├── dataset/             # Datos Dytective
    ├── dyslexia_app/        # App Flutter
    ├── ml/                  # Entrenamiento, evaluación y pruebas del modelo
    ├── scripts/             # Inicio de servicios y generación del APK
    └── web/
        ├── backend/         # API Flask, inferencia y persistencia
        └── frontend/        # Panel React
```

## Inicio local

Requisitos: Python 3.10–3.13, Node.js, Flutter 3.35 o posterior y Dart 3.9.2 o
posterior. En Windows, desde la raíz, inicia el backend y el panel con:

```powershell
powershell -ExecutionPolicy Bypass -File .\v2.0\scripts\start-services.ps1
```

El backend queda en `http://localhost:8080` y el panel en
`http://localhost:3000`. El script no inicia la app móvil. Para ejecutarla:

```powershell
Set-Location v2.0\dyslexia_app
flutter pub get
flutter run
```

La app usa la URL de la API configurada en la compilación. Para un backend
local en Android, indícala con `--dart-define=API_URL=...`; en un dispositivo
físico usa la IP de la red local del equipo. Consulta la
[guía de la app](v2.0/dyslexia_app/README.md) para más detalles.

Los lanzadores `.bat` de `scripts/` conservan rutas relativas a su ubicación
anterior y necesitan ajustarse antes de usarse. Por ahora, utiliza el comando
PowerShell anterior.

## APK para publicación

El APK firmado más reciente se deja en la raíz de `publicaciones/`; las copias
históricas se conservan en sus subcarpetas. Para generar uno nuevo desde la
raíz de Windows, con la firma de distribución configurada localmente:

```powershell
powershell -ExecutionPolicy Bypass -File .\v2.0\scripts\generar-apk-publicacion.ps1 -VersionName 1.3.7
```

Elige una versión apropiada para la publicación. El script aumenta el
`versionCode`, verifica la firma y prepara el archivo; después se debe subir
manualmente desde **Actualizaciones Android** en el panel. No incluyas en Git
contraseñas, claves de firma ni archivos de configuración privada.

## Pruebas

Desde `v2.0/`:

```powershell
python -m pytest ml/tests web/backend/tests -q
Set-Location dyslexia_app
flutter analyze
flutter test
```

Las pruebas de integración con TiDB requieren un esquema aislado configurado
expresamente. No deben ejecutarse contra la base de producción.

## Documentación

- [Índice de entregables formales de ingeniería](<documentacion/documentos/00 Índice y control documental/00 Índice y control documental.pdf>)
- [App Flutter](v2.0/dyslexia_app/README.md)
- [Modelo de datos y diagrama](v2.0/dyslexia_app/MODELO_BASE_DE_DATOS.md)
- [Backend y API](v2.0/web/backend/README.md)
- [Configuración de TiDB y diagnóstico](v2.0/web/backend/DATABASE.md)
- [Autenticación y recuperación de cuenta](v2.0/web/backend/AUTHENTICATION.md)
- [Servicio de voz](v2.0/web/backend/SPEECH.md)
- [Panel web](v2.0/web/frontend/README.md)
- [Pipeline de ML y sus limitaciones](v2.0/ml/README.md)

## Seguridad y alcance

No incluyas datos personales de alumnos ni credenciales en el repositorio.
Configura los secretos mediante variables de entorno o el gestor de secretos
del despliegue. El consentimiento histórico del perfil no equivale a una
autorización versionada verificable; los flujos de permisos compartidos entre
centros y autorizaciones versionadas aún no se ofrecen en la app.
