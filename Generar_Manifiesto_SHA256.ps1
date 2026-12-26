# ==============================================================================
#   SOFTTECH SOVEREIGN - GENERADOR DE MANIFIESTO CRIPTOGRAFICO SHA-256
# ==============================================================================
param(
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"

$root = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/')
}

$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$manifestPath = Join-Path $root "SoftTech_Manifest.json"
$versionPath = Join-Path $root "VERSION"

if (-not (Test-Path -LiteralPath $ps1Dir)) {
    Write-Error "No se encontro el directorio de scripts: $ps1Dir"
    exit 1
}

$version = "0.0.0"
if (Test-Path -LiteralPath $versionPath) {
    $version = (Get-Content -LiteralPath $versionPath -Raw -Encoding UTF8).Trim()
    if ($version -notmatch '^\d+\.\d+\.\d+$') {
        Write-Error "Formato de VERSION invalido: '$version' (se esperaba SemVer X.Y.Z)."
        exit 1
    }
} else {
    Write-Error "No se encontro el archivo VERSION en la raiz del repositorio."
    exit 1
}

$filesMap = [ordered]@{}
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name

foreach ($s in $scripts) {
    $hash = (Get-FileHash -LiteralPath $s.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
    $filesMap[$s.Name] = $hash
}

if ($CheckOnly) {
    if (-not (Test-Path -LiteralPath $manifestPath)) {
        Write-Error "Falta SoftTech_Manifest.json."
        exit 1
    }
    $existing = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $issues = 0
    if ($existing.version -ne $version) {
        Write-Host "[FAIL] Version de manifiesto '$($existing.version)' != VERSION '$version'." -ForegroundColor Red
        $issues++
    }
    if ($existing.count -ne $filesMap.Count) {
        Write-Host "[FAIL] Cantidad de edictos en manifiesto ($($existing.count)) != disco ($($filesMap.Count))." -ForegroundColor Red
        $issues++
    }
    foreach ($name in $filesMap.Keys) {
        $prop = $existing.files.PSObject.Properties[$name]
        if (-not $prop -or $prop.Value -ne $filesMap[$name]) {
            Write-Host "[FAIL] Hash desincronizado: $name" -ForegroundColor Red
            $issues++
        }
    }
    if ($issues -gt 0) {
        exit 1
    }
    Write-Host "[OK] SoftTech_Manifest.json verificado ($($filesMap.Count) edictos, v$version)." -ForegroundColor Green
    exit 0
}

$manifest = [ordered]@{
    version     = $version
    generatedAt = (Get-Date).ToString("o")
    algorithm   = "SHA256"
    count       = $filesMap.Count
    files       = $filesMap
}

$json = $manifest | ConvertTo-Json -Depth 4
[System.IO.File]::WriteAllText($manifestPath, $json, [System.Text.UTF8Encoding]::new($false))
Write-Host "[OK] Manifiesto SHA-256 generado en: $manifestPath ($($filesMap.Count) edictos sellados, v$version)" -ForegroundColor Green
