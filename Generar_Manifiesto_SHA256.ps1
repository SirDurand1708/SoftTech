# ==============================================================================
#   SOFTTECH SOVEREIGN - GENERADOR DE MANIFIESTO CRIPTOGRAFICO SHA-256
# ==============================================================================
$root = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/')
}

$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$manifestPath = Join-Path $root "SoftTech_Manifest.json"

if (-not (Test-Path -LiteralPath $ps1Dir)) {
    Write-Error "No se encontro el directorio de scripts: $ps1Dir"
    exit 1
}

$filesMap = [ordered]@{}
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name

foreach ($s in $scripts) {
    $hash = (Get-FileHash -LiteralPath $s.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
    $filesMap[$s.Name] = $hash
}

$manifest = [ordered]@{
    version     = "4.1.1"
    generatedAt = (Get-Date).ToString("o")
    algorithm   = "SHA256"
    count       = $filesMap.Count
    files       = $filesMap
}

$json = $manifest | ConvertTo-Json -Depth 4
[System.IO.File]::WriteAllText($manifestPath, $json, [System.Text.UTF8Encoding]::new($false))
Write-Host "[OK] Manifiesto SHA-256 generado en: $manifestPath ($($filesMap.Count) edictos sellados)" -ForegroundColor Green
