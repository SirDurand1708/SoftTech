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

. (Join-Path $root "Build_Helpers.ps1")

$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$libDir = Join-Path $root "EJECUTABLES\LIB"
$manifestPath = Join-Path $root "SoftTech_Manifest.json"

if (-not (Test-Path -LiteralPath $ps1Dir)) {
    Write-Error "No se encontro el directorio de scripts: $ps1Dir"
    exit 1
}

try {
    $version = Get-SoftTechVersion -RootPath $root
} catch {
    Write-Error $_.Exception.Message
    exit 1
}

$filesMap = [ordered]@{}
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name

foreach ($s in $scripts) {
    $hash = (Get-FileHash -LiteralPath $s.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
    $filesMap[$s.Name] = $hash
}

$libsMap = [ordered]@{}
if (Test-Path -LiteralPath $libDir) {
    $libs = Get-ChildItem -Path "$libDir\*.psm1" -File | Sort-Object Name
    foreach ($lib in $libs) {
        $libHash = (Get-FileHash -LiteralPath $lib.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
        $libsMap[$lib.Name] = $libHash
    }
}

if ($CheckOnly) {
    if (-not (Test-Path -LiteralPath $manifestPath)) {
        Write-Host "[FAIL] Falta SoftTech_Manifest.json." -ForegroundColor Red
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
            Write-Host "[FAIL] Hash desincronizado o faltante: $name" -ForegroundColor Red
            $issues++
        }
    }
    # Detectar claves huerfanas en el manifiesto que ya no existen en disco
    foreach ($prop in $existing.files.PSObject.Properties) {
        if (-not $filesMap.Contains($prop.Name)) {
            Write-Host "[FAIL] Clave huerfana en manifiesto (no existe en disco): $($prop.Name)" -ForegroundColor Red
            $issues++
        }
    }
    # Validar librerias compartidas en EJECUTABLES\LIB\*.psm1
    if ($libsMap.Count -gt 0 -and -not $existing.libraries) {
        Write-Host "[FAIL] Falta la seccion 'libraries' en SoftTech_Manifest.json." -ForegroundColor Red
        $issues++
    } elseif ($existing.libraries) {
        foreach ($libName in $libsMap.Keys) {
            $libProp = $existing.libraries.PSObject.Properties[$libName]
            if (-not $libProp -or $libProp.Value -ne $libsMap[$libName]) {
                Write-Host "[FAIL] Hash de libreria desincronizado o faltante: $libName" -ForegroundColor Red
                $issues++
            }
        }
        foreach ($libProp in $existing.libraries.PSObject.Properties) {
            if (-not $libsMap.Contains($libProp.Name)) {
                Write-Host "[FAIL] Clave huerfana de libreria en manifiesto: $($libProp.Name)" -ForegroundColor Red
                $issues++
            }
        }
    }
    if ($issues -gt 0) {
        exit 1
    }
    Write-Host "[OK] SoftTech_Manifest.json verificado ($($filesMap.Count) edictos, $($libsMap.Count) libreria(s), v$version)." -ForegroundColor Green
    exit 0
}

$manifest = [ordered]@{
    version     = $version
    generatedAt = (Get-Date).ToString("o")
    algorithm   = "SHA256"
    count       = $filesMap.Count
    files       = $filesMap
    libraries   = $libsMap
}

$json = $manifest | ConvertTo-Json -Depth 4
[System.IO.File]::WriteAllText($manifestPath, $json, [System.Text.UTF8Encoding]::new($false))
Write-Host "[OK] Manifiesto SHA-256 generado en: $manifestPath ($($filesMap.Count) edictos, $($libsMap.Count) libreria(s) selladas, v$version)" -ForegroundColor Green
