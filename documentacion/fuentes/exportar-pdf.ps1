# Abre cada documento en Word, actualiza el índice y los números de página,
# guarda el DOCX y lo exporta a PDF en la misma carpeta. Requiere Microsoft Word.
param([string]$Carpeta = "")
$ErrorActionPreference = "Stop"
if ($Carpeta -eq "") { $Carpeta = Join-Path (Split-Path $PSScriptRoot -Parent) "documentos" }
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
try {
    foreach ($archivo in (Get-ChildItem $Carpeta -Recurse -Filter *.docx | Sort-Object FullName)) {
        if ($archivo.Name.StartsWith("~")) { continue }
        $doc = $word.Documents.Open($archivo.FullName, $false, $false, $false)
        foreach ($indice in $doc.TablesOfContents) { $indice.Update() }
        $doc.Fields.Update() | Out-Null
        foreach ($seccion in $doc.Sections) {
            foreach ($pie in $seccion.Footers) { if ($pie.Exists) { $pie.Range.Fields.Update() | Out-Null } }
        }
        $doc.Repaginate()
        foreach ($indice in $doc.TablesOfContents) { $indice.UpdatePageNumbers() }
        $paginas = $doc.ComputeStatistics(2)
        $doc.Save()
        $doc.ExportAsFixedFormat([IO.Path]::ChangeExtension($archivo.FullName, ".pdf"), 17)
        $doc.Close($false)
        Write-Output "$($archivo.BaseName): $paginas páginas"
    }
} finally {
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
}
# Word reduce las imágenes a 220 ppp al exportar; se restituyen las del DOCX.
python -X utf8 (Join-Path $PSScriptRoot "restaurar-imagenes.py") $Carpeta
if ($LASTEXITCODE -ne 0) { throw "No se pudieron restituir las imágenes de los PDF." }
