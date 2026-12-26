# PRU-02 · Informe de ejecución de pruebas

[PDF](<Informe de ejecución de pruebas.pdf>) · [Word](<Informe de ejecución de pruebas.docx>) · [Registro individual](resultados.json)

Campaña del 26/12/2026 sobre `a91569a`. El plan PRU-01 se conserva como antecedente.
De los 409 casos del registro, 405 se aprobaron y cuatro se omitieron por falta del
esquema TiDB de pruebas. En la integración Android se aprobó la sesión y falló la
descarga de voz por falta de configuración del proveedor. Total: **406 aprobados,
1 fallido y 4 omitidos**. La variante local de voz se informa aparte.

## Evidencias

- `codigo/`: salida detallada de Jest sin rutas personales, extractos de las dos
  ejecuciones nativas y capturas de 14 bloques de código. `fuentes.json` indica
  archivo y líneas en `v2.0/`. Los valores de ejemplo pertenecen a las pruebas.
- `interfaz/`: 14 capturas del panel en Chrome y dos de Android 15 con la API
  local y datos ficticios. El informe también cita capturas anteriores de `../capturas/app/`.
- `registro/`: vista paginada de `resultados.json`. Los identificadores siguen
  el orden registrado en esta campaña; para comparar corridas, usar archivo y
  nombre de prueba. Los tiempos corresponden a un equipo compartido con otras
  ejecuciones y compilaciones.

## Regenerar el documento conservado

Desde la raíz, con las dependencias del generador documental y Microsoft Word:

```powershell
python -X utf8 documentacion/fuentes/informe_pruebas.py
powershell -NoProfile -ExecutionPolicy Bypass -File documentacion/fuentes/exportar-pdf.ps1 -Carpeta (Resolve-Path documentacion/pruebas).Path
```

Para reconstruir las imágenes de registro y código se necesitan Node.js,
Puppeteer, highlight.js y Chrome. Con `CHROME_BIN` apuntando al ejecutable,
ejecutar `node documentacion/fuentes/capturar-registro.cjs` y
`node documentacion/fuentes/capturar-codigo.cjs` antes de generar el Word.

## Repetir las pruebas

Trabajar en una copia aislada de la revisión indicada. Con las dependencias
instaladas, crear un directorio temporal y guardar allí las salidas siguientes.
Sustituir `RUTA` por la ruta absoluta de ese directorio.

| Carpeta bajo `v2.0/` | Comando |
| --- | --- |
| `dyslexia_app` | `flutter analyze --no-pub` |
| `dyslexia_app` | `cmd /c "flutter test --no-pub --reporter json > RUTA\qa-app.jsonl"` |
| `web/frontend` | Con `CI=true`, `npm.cmd test -- --watchAll=false --runInBand --verbose --colors=false --json --outputFile=RUTA\qa-jest.json` |
| raíz de `v2.0` | `web/backend/.venv/Scripts/python.exe -X utf8 -m pytest ml/tests web/backend/tests -q -rs --junitxml=RUTA\qa-py.xml` |
| raíz de `v2.0` | `web/backend/.venv/Scripts/python.exe -X utf8 ml/tesis/medir_api.py . RUTA\qa-api.json` |

En la copia, desde la raíz del repositorio, `python -X utf8 documentacion/fuentes/registro_pruebas.py RUTA`
extrae las cuatro salidas estructuradas. Antes de emitir otro informe, actualizar
la fecha, revisión, referencias por identificador, evidencias visuales, resultados
nativos y dictamen. El generador documenta esta campaña específica.

Para las dos integraciones, usar una copia de la app con `applicationId` terminado
en `.qa`, un emulador API 35 y una instancia local de la API con SQLite aislada.
Desde `dyslexia_app`, ejecutar
`flutter test integration_test -d emulator-5554 --no-pub --dart-define=API_URL=http://10.0.2.2:8080/api --reporter expanded`.
La prueba de voz remota puede generar cargos si se habilita el proveedor. En esta
campaña se dejó deshabilitado. La comprobación adicional usó una copia temporal
de `eva_voice_test.dart` con `InstructionSpeechClient()` en lugar del cliente
autenticado inyectado. Sus resultados no sustituyen el ensayo remoto.
