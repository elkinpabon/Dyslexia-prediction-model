# Convierte cada fuente Mermaid de documentacion/diagramas en SVG, PDF y PNG.
# Requiere @mermaid-js/mermaid-cli (mmdc). Si Puppeteer no tiene su navegador,
# indique uno con -Navegador (por ejemplo, la ruta de chrome.exe).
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
$fuentes = Get-ChildItem $diagramas -Recurse -Filter *.mmd | Sort-Object FullName
foreach ($fuente in $fuentes) {
    if ($Solo.Count -gt 0 -and $Solo -notcontains $fuente.BaseName) { continue }
    $base = Join-Path $fuente.DirectoryName $fuente.BaseName
    & $Mmdc @opciones -i $fuente.FullName -o "$base.svg"
    & $Mmdc @opciones -i $fuente.FullName -o "$base.pdf"
    & $Mmdc @opciones -i $fuente.FullName -o "$base.png" -s 3
    foreach ($ext in "svg", "pdf", "png") {
        if (-not (Test-Path "$base.$ext")) { throw "No se generó $base.$ext" }
    }
    Write-Output "$($fuente.BaseName): svg, pdf y png"
}
