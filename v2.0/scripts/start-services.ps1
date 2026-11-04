param(
    [switch]$NoBrowser,
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $project 'web\backend'
$frontend = Join-Path $project 'web\frontend'
$runtime = Join-Path $project '.runtime'
$api = 'http://localhost:8080'
$panel = 'http://localhost:3000'
$apiKey = 'dyslexia-dev-key'
if ($env:API_KEY) { $apiKey = $env:API_KEY }
elseif ($env:REACT_APP_API_KEY) { $apiKey = $env:REACT_APP_API_KEY }

function Get-Json($Url, $Headers = @{}) {
    try { return Invoke-RestMethod -Uri $Url -Headers $Headers -TimeoutSec 3 }
    catch { return $null }
}

function Port-IsBusy($Port) {
    return [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

function Wait-Ready($Url, $Seconds) {
    $until = (Get-Date).AddSeconds($Seconds)
    do {
        try {
            $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 3
            if ($response.StatusCode -eq 200) { return }
        } catch { }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $until)
    throw "No respondio $Url. Revisa los logs en $runtime."
}

function Prepare-Backend {
    $python = Join-Path $backend '.venv\Scripts\python.exe'
    if (!(Test-Path -LiteralPath $python)) {
        Write-Host '[1/4] Creando entorno Python del backend...'
        $basePython = $null
        if (Get-Command py -ErrorAction SilentlyContinue) {
            $registered = (& py -0p 2>$null) -join "`n"
            foreach ($version in @('3.11', '3.10', '3.12', '3.13')) {
                if ($registered -notmatch [regex]::Escape($version)) { continue }
                $candidate = & py "-$version" -c 'import sys; print(sys.executable)' 2>$null
                if ($LASTEXITCODE -eq 0) { $basePython = [string]$candidate; break }
            }
        }
        if (!$basePython) { throw 'Instala Python 3.10, 3.11, 3.12 o 3.13 y vuelve a ejecutar este archivo.' }
        & $basePython -m venv (Join-Path $backend '.venv')
        if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el entorno virtual.' }
    }
    $requirements = Join-Path $backend 'requirements.txt'
    $hash = (Get-FileHash -LiteralPath $requirements -Algorithm SHA256).Hash
    $stamp = Join-Path $backend '.venv\.requirements.sha256'
    if (!(Test-Path -LiteralPath $stamp) -or [System.IO.File]::ReadAllText($stamp).Trim() -ne $hash) {
        Write-Host '[1/4] Instalando dependencias del backend (solo cuando cambian)...'
        & $python -m pip install --disable-pip-version-check -r $requirements | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Fallo la instalacion de dependencias Python.' }
        [System.IO.File]::WriteAllText($stamp, $hash)
    }
    return $python
}

try {
    if (!(Test-Path -LiteralPath $backend) -or !(Test-Path -LiteralPath $frontend)) {
        throw 'No se encontro v2.0\web. Conserva el .bat junto a la carpeta v2.0.'
    }
    if (!$CheckOnly -and !(Test-Path -LiteralPath $runtime)) {
        New-Item -ItemType Directory -Path $runtime | Out-Null
    }
    Write-Host ''
    Write-Host 'DyslexiaApp - Backend y panel web' -ForegroundColor Cyan
    Write-Host 'La app movil se inicia manualmente.'
    Write-Host ''

    $health = Get-Json "$api/api/health"
    if (!$health) {
        if ($CheckOnly) { throw 'El backend no esta activo.' }
        if (Port-IsBusy 8080) { throw 'El puerto 8080 esta ocupado por otro servidor. Detenlo antes de continuar.' }
        $python = Prepare-Backend
        Write-Host '[2/4] Iniciando backend en el puerto 8080...'
        $process = Start-Process -FilePath $python -WorkingDirectory $backend -ArgumentList '-u', 'run.py' `
          -RedirectStandardOutput (Join-Path $runtime 'backend.stdout.log') `
          -RedirectStandardError (Join-Path $runtime 'backend.stderr.log') -WindowStyle Hidden -PassThru
        [System.IO.File]::WriteAllText((Join-Path $runtime 'backend.pid'), [string]$process.Id)
        Wait-Ready "$api/api/health" 90
        $health = Get-Json "$api/api/health"
    } else {
        Write-Host '[2/4] Backend existente detectado.'
    }
    if (!$health.data.model_loaded) { throw 'El backend responde, pero el modelo ML no esta cargado. Revisa el log del backend.' }
    Write-Host "      Modelo $($health.data.model_version) cargado." -ForegroundColor Green
    if ($health.data.database_connected) {
        Write-Host "      Base de datos conectada ($($health.data.database_driver))." -ForegroundColor Green
    }
    $speech = Get-Json "$api/api/speech/status" @{'X-Api-Key' = $apiKey}
    if (!$speech) { throw 'El backend es una version anterior o la API key no coincide. Reinicia el backend con el codigo actualizado.' }
    if ($speech.data.configured) {
        Write-Host "      Voz $($speech.data.voice_name) configurada. El acceso depende del plan de ElevenLabs."
    } else {
        Write-Host '      ElevenLabs no esta configurado. El panel y el modelo pueden funcionar sin voz.' -ForegroundColor Yellow
    }

    if (!(Port-IsBusy 3000)) {
        if ($CheckOnly) { throw 'El panel web no esta activo.' }
        $node = (Get-Command node -ErrorAction Stop).Source
        $npm = (Get-Command npm.cmd -ErrorAction Stop).Source
        $entry = Join-Path $frontend 'node_modules\react-scripts\scripts\start.js'
        if (!(Test-Path -LiteralPath $entry)) {
            Write-Host '[3/4] Instalando dependencias del panel...'
            Push-Location -LiteralPath $frontend
            try {
                & $npm ci
                if ($LASTEXITCODE -ne 0) { throw 'Fallo npm ci.' }
            } finally { Pop-Location }
        }
        $env:REACT_APP_API_URL = $api
        $env:REACT_APP_API_KEY = $apiKey
        $env:PORT = '3000'
        $env:BROWSER = 'none'
        Write-Host '[3/4] Iniciando panel web en el puerto 3000...'
        $process = Start-Process -FilePath $node -WorkingDirectory $frontend `
          -ArgumentList 'node_modules/react-scripts/scripts/start.js' `
          -RedirectStandardOutput (Join-Path $runtime 'frontend.stdout.log') `
          -RedirectStandardError (Join-Path $runtime 'frontend.stderr.log') -WindowStyle Hidden -PassThru
        [System.IO.File]::WriteAllText((Join-Path $runtime 'frontend.pid'), [string]$process.Id)
    } else {
        Write-Host '[3/4] Panel existente detectado.'
    }
    Wait-Ready $panel 120
    Write-Host '[4/4] Servicios listos.' -ForegroundColor Green
    Write-Host "      Backend: $api"
    Write-Host "      Panel:   $panel"
    Write-Host "      Logs:    $runtime"
    Write-Host '      No se genero audio ni se consumieron creditos para iniciar los servicios.'
    if (!$NoBrowser -and !$CheckOnly) { Start-Process "$panel/login" }
    exit 0
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
