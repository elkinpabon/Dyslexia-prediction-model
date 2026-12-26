# Convierte cada fuente Mermaid de documentacion/diagramas en SVG, PDF y PNG.
# Requiere @mermaid-js/mermaid-cli (mmdc). Si Puppeteer no tiene su navegador,
# indique uno con -Navegador (por ejemplo, la ruta de chrome.exe).
# -Solo limita la conversion a los nombres indicados; admite comodines: -Solo 'Parte*','Esquema completo'.
param(
    [string]$Mmdc = "mmdc",
    [string]$Navegador = "",
    [string[]]$Solo = @()
)
$ErrorActionPreference = "Stop"
$diagramas = Join-Path (Split-Path $PSScriptRoot -Parent) "diagramas"
$opciones = @("-q", "-b", "white")
if ($Navegador -ne "") {
    $config = Join-Path $env:TEMP "puppeteer-dyslexiaapp.json"
    [IO.File]::WriteAllText($config, (@{ executablePath = $Navegador } | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
    $opciones += @("-p", $config)
}
# mmdc trabaja sobre una copia con nombre simple: los nombres finales llevan espacios y tildes.
$temporal = Join-Path $env:TEMP "diagramas-dyslexiaapp"
New-Item -ItemType Directory -Force $temporal | Out-Null
$entrada = Join-Path $temporal "diagrama.mmd"
foreach ($fuente in (Get-ChildItem $diagramas -Recurse -Filter *.mmd | Sort-Object FullName)) {
    if ($Solo.Count -gt 0 -and -not ($Solo | Where-Object { $fuente.BaseName -like $_ })) { continue }
    Copy-Item -LiteralPath $fuente.FullName -Destination $entrada -Force
    foreach ($ext in "svg", "pdf", "png") {
        $salida = Join-Path $temporal "diagrama.$ext"
        if (Test-Path $salida) { Remove-Item $salida -Force }
        if ($ext -eq "png") { & $Mmdc @opciones -i $entrada -o $salida -s 3 } else { & $Mmdc @opciones -i $entrada -o $salida }
        if (-not (Test-Path $salida)) { throw "No se pudo convertir $($fuente.Name) a $ext" }
        Move-Item -LiteralPath $salida -Destination (Join-Path $fuente.DirectoryName "$($fuente.BaseName).$ext") -Force
    }
    Write-Output "$($fuente.BaseName): svg, pdf y png"
}
