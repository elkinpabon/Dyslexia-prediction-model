param(
    [string]$VersionName = ''
)

# Genera un APK universal firmado para publicar desde el panel.
# - Aumenta automaticamente el versionCode (numero despues de "+" en pubspec.yaml).
# - Opcionalmente cambia el versionName con -VersionName, por ejemplo: -VersionName 1.3.0
# - Guarda una copia historica en publicaciones\<version>_<fecha>\ y deja en la raiz
#   de publicaciones\ solamente el APK mas reciente, que es el que se sube al panel.

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$appDir = Join-Path $repoRoot 'v2.0\dyslexia_app'
$pubspecPath = Join-Path $appDir 'pubspec.yaml'
$keyProperties = Join-Path $appDir 'android\key.properties'
$outputsDir = Join-Path $repoRoot 'publicaciones'

# Huella publica de la firma de distribucion ya instalada en los dispositivos.
$expectedSigner = '01430a395a6f7ab286b529d394ef8c4a86483f25f6ad260f141a4f5fb50f0e53'

if (!(Test-Path -LiteralPath $keyProperties)) {
    throw "Falta v2.0\dyslexia_app\android\key.properties. Sin la firma de distribucion no se puede generar el APK."
}
if (!(Test-Path -LiteralPath $pubspecPath)) {
    throw "No se encontro $pubspecPath"
}

$originalContent = [System.IO.File]::ReadAllText($pubspecPath)
$versionMatch = [regex]::Match(
    $originalContent,
    '(?m)^version:[ \t]*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)[ \t]*\r?$'
)
if (!$versionMatch.Success) {
    throw "No se encontro una version con formato x.y.z+n en pubspec.yaml."
}
$currentName = $versionMatch.Groups[1].Value
$currentCode = [int]$versionMatch.Groups[2].Value

if ($VersionName -and $VersionName -notmatch '^[0-9]+\.[0-9]+\.[0-9]+$') {
    throw "VersionName debe tener el formato x.y.z, por ejemplo 1.3.0."
}

$newName = if ($VersionName) { $VersionName } else { $currentName }
$newCode = $currentCode + 1
$newVersion = "$newName+$newCode"
$updatedContent = $originalContent.Substring(0, $versionMatch.Index) +
    "version: $newVersion" +
    $originalContent.Substring($versionMatch.Index + $versionMatch.Length)
[System.IO.File]::WriteAllText(
    $pubspecPath,
    $updatedContent,
    (New-Object System.Text.UTF8Encoding($false))
)
Write-Host "Version: $currentName+$currentCode -> $newVersion"

Push-Location $appDir
try {
    & flutter build apk --release
    $buildExit = $LASTEXITCODE
} finally {
    Pop-Location
}

if ($buildExit -ne 0) {
    [System.IO.File]::WriteAllText(
        $pubspecPath,
        $originalContent,
        (New-Object System.Text.UTF8Encoding($false))
    )
    throw "flutter build apk --release fallo. Se restauro la version anterior en pubspec.yaml."
}

$builtApk = Join-Path $appDir 'build\app\outputs\flutter-apk\app-release.apk'
if (!(Test-Path -LiteralPath $builtApk)) {
    throw "No se encontro el APK generado en $builtApk"
}

$hasher = [System.Security.Cryptography.SHA256]::Create()
$stream = [System.IO.File]::OpenRead($builtApk)
try {
    $hashBytes = $hasher.ComputeHash($stream)
} finally {
    $stream.Dispose()
    $hasher.Dispose()
}
$sha256 = ([System.BitConverter]::ToString($hashBytes) -replace '-', '').ToLowerInvariant()

# Verificacion de firma y version con las herramientas del SDK de Android.
$toolAapt = $null
$toolApksigner = $null
$sdkCandidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\sdk')) |
    Where-Object { $_ -and (Test-Path -LiteralPath $_) }
foreach ($sdk in $sdkCandidates) {
    $buildTools = Join-Path $sdk 'build-tools'
    if (!(Test-Path -LiteralPath $buildTools)) { continue }
    $latest = Get-ChildItem -LiteralPath $buildTools -Directory |
        Sort-Object Name -Descending |
        Select-Object -First 1
    if (!$latest) { continue }
    if (!$toolAapt) {
        $candidateAapt = Join-Path $latest.FullName 'aapt.exe'
        if (Test-Path -LiteralPath $candidateAapt) { $toolAapt = $candidateAapt }
    }
    if (!$toolApksigner) {
        $candidateSigner = Join-Path $latest.FullName 'apksigner.bat'
        if (Test-Path -LiteralPath $candidateSigner) { $toolApksigner = $candidateSigner }
    }
}

if ($toolApksigner) {
    $signerOutput = & $toolApksigner verify --print-certs $builtApk 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "El APK no paso la verificacion de firma: $signerOutput"
    }
    $digestLine = $signerOutput |
        Where-Object { $_ -match 'certificate SHA-256 digest:\s*([0-9a-fA-F:]+)' } |
        Select-Object -First 1
    if (!$digestLine -or $digestLine -notmatch 'certificate SHA-256 digest:\s*([0-9a-fA-F:]+)') {
        throw "No se pudo leer la huella de la firma del APK."
    }
    $actualSigner = ($Matches[1] -replace ':', '').ToLowerInvariant()
    Write-Host "Firma SHA-256: $actualSigner"
    if ($expectedSigner -and $actualSigner -ne $expectedSigner) {
        throw "La firma del APK no coincide con la firma de distribucion instalada."
    }
} else {
    Write-Warning "No se encontro apksigner; no se pudo verificar la firma del APK."
}

if ($toolAapt) {
    $badging = & $toolAapt dump badging $builtApk 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "aapt no pudo leer el APK generado: $badging"
    }
    $packageLine = $badging |
        Where-Object { $_ -match "^package: name=" } |
        Select-Object -First 1
    if (!$packageLine -or
        $packageLine -notmatch "versionCode='$newCode'" -or
        $packageLine -notmatch ("versionName='" + [regex]::Escape($newName) + "'")) {
        throw "El APK no tiene la version esperada $newVersion. Linea: $packageLine"
    }
    Write-Host $packageLine
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$historyDir = Join-Path $outputsDir ("v{0}_{1}" -f $newVersion, $stamp)
New-Item -ItemType Directory -Force -Path $historyDir | Out-Null
New-Item -ItemType Directory -Force -Path $outputsDir | Out-Null

$apkName = "dyslexiaApp-$newVersion.apk"
$historyApk = Join-Path $historyDir $apkName
Copy-Item -LiteralPath $builtApk -Destination $historyApk -Force
$checksumContent = "$sha256  $apkName"
[System.IO.File]::WriteAllText(
    (Join-Path $historyDir "$apkName.sha256"),
    $checksumContent,
    (New-Object System.Text.UTF8Encoding($false))
)
$metadata = @(
    "Aplicacion: DyslexiaApp",
    "Version: $newName",
    "versionCode: $newCode",
    "Fecha: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
    "Archivo: $apkName",
    "SHA-256: $sha256",
    "Firma SHA-256: $expectedSigner"
) -join "`r`n"
[System.IO.File]::WriteAllText(
    (Join-Path $historyDir 'publicacion.txt'),
    $metadata + "`r`n",
    (New-Object System.Text.UTF8Encoding($false))
)

# La raiz de publicaciones conserva solo la version mas reciente para subir al panel.
Get-ChildItem -LiteralPath $outputsDir -File |
    Where-Object { $_.Extension -in '.apk', '.sha256' -or $_.Name -eq 'publicacion.txt' } |
    Remove-Item -Force
$rootApk = Join-Path $outputsDir $apkName
Copy-Item -LiteralPath $historyApk -Destination $rootApk -Force
[System.IO.File]::WriteAllText(
    (Join-Path $outputsDir "$apkName.sha256"),
    $checksumContent,
    (New-Object System.Text.UTF8Encoding($false))
)
[System.IO.File]::WriteAllText(
    (Join-Path $outputsDir 'publicacion.txt'),
    $metadata + "`r`n",
    (New-Object System.Text.UTF8Encoding($false))
)

Write-Host ''
Write-Host "APK para subir al panel:"
Write-Host "  $rootApk"
Write-Host "Copia historica:"
Write-Host "  $historyApk"
Write-Host "SHA-256: $sha256"
