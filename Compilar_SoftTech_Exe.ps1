param(
    [switch]$SkipSigning,
    [switch]$SkipManifestRegen,
    [switch]$FailIfLocked,
    [string]$CertificateThumbprint = $env:SOFTTECH_CERT_THUMBPRINT,
    [string]$TimestampServer = $env:SOFTTECH_TIMESTAMP_SERVER
)

# ================================================================================
#   SOFTTECH - COMPILADOR A EJECUTABLE PORTABLE STANDALONE (.EXE)
# ================================================================================
#   Empaqueta el Launcher y los modulos PS1 en un unico ejecutable autonomo.
#   Al ejecutarse en la maquina del cliente (USB o AnyDesk):
#   1. Extrae los scripts y el icono a %TEMP%\SoftTech\EJECUTABLES\PS1.
#   2. Abre la consola grafica en modo Administrador con icono personalizado.
#   3. Al cerrar la ventana, AUTO-ELIMINA la carpeta temporal de inmediato.

$ErrorActionPreference = "Stop"

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
. (Join-Path $root "Build_Helpers.ps1")

$appVersion = Get-SoftTechVersion -RootPath $root
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$launcherPath = Join-Path $root "SoftTech_Launcher.ps1"
$iconFile = Join-Path $root "SoftTech_Icon.ico"
$outputExe = Join-Path $root "SoftTech_Suite.exe"
$purificadorExe = Join-Path $root "EJECUTABLES\Purificador_Descargas.exe"

# Comprobar si SoftTech_Suite.exe esta en ejecucion / bloqueado
if (Test-FileLocked -FilePath $outputExe) {
    if ($FailIfLocked) {
        Write-Host "[X] SoftTech_Suite.exe esta bloqueado o en ejecucion. Cierrelo antes de empaquetar un release." -ForegroundColor Red
        exit 1
    }
    Write-Host "[!] SoftTech_Suite.exe esta abierto o bloqueado. Compilando como SoftTech_Suite_pending.exe..." -ForegroundColor Yellow
    $outputExe = Join-Path $root "SoftTech_Suite_pending.exe"
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   COMPILADOR DE SUITE TECNICA SOFTTECH v$appVersion -> EJECUTABLE UNICO      " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Localizando herramientas para incrustar..." -ForegroundColor DarkGray

if (-not (Get-Command Invoke-ps2exe -ErrorAction SilentlyContinue)) {
    Write-Host "[X] Error: El modulo PS2EXE no esta cargado en esta sesion." -ForegroundColor Red
    exit 1
}

# Regenerar manifiesto criptografico SHA-256 antes de empaquetar (si no fue generado por el caller)
if (-not $SkipManifestRegen) {
    $manifestGen = Join-Path $root "Generar_Manifiesto_SHA256.ps1"
    if (Test-Path -LiteralPath $manifestGen) {
        & $manifestGen
        if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
            Write-Host "[X] Error al regenerar el manifiesto SHA-256." -ForegroundColor Red
            exit 1
        }
    }
}

# Construir mapa de archivos para incrustar en el ejecutable
$embedMap = @{}
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name
foreach ($s in $scripts) {
    $targetPath = "%TEMP%\SoftTech\EJECUTABLES\PS1\$($s.Name)"
    $embedMap[$targetPath] = $s.FullName
    Write-Host "  -> Incrustando: $($s.Name)" -ForegroundColor Gray
}
Write-Host "  -> Total de modulos incrustados: $($scripts.Count)" -ForegroundColor Cyan

# Incrustar librerias compartidas en EJECUTABLES\LIB
$libDir = Join-Path $root "EJECUTABLES\LIB"
if (Test-Path -LiteralPath $libDir) {
    $libs = Get-ChildItem -Path "$libDir\*.psm1" -File | Sort-Object Name
    foreach ($lib in $libs) {
        $embedMap["%TEMP%\SoftTech\EJECUTABLES\LIB\$($lib.Name)"] = $lib.FullName
        Write-Host "  -> Incrustando Libreria: $($lib.Name)" -ForegroundColor Cyan
    }
}

# Incrustar el Manifiesto SHA-256 si existe
$manifestFile = Join-Path $root "SoftTech_Manifest.json"
if (Test-Path -LiteralPath $manifestFile) {
    $embedMap["%TEMP%\SoftTech\SoftTech_Manifest.json"] = $manifestFile
    Write-Host "  -> Incrustando Manifiesto SHA-256: SoftTech_Manifest.json" -ForegroundColor Cyan
}

# Incrustar el Icono Soberano si existe
if (Test-Path -LiteralPath $iconFile) {
    $embedMap["%TEMP%\SoftTech\SoftTech_Icon.ico"] = $iconFile
    Write-Host "  -> Incrustando Icono Soberano: SoftTech_Icon.ico" -ForegroundColor Cyan
}

# Incrustar el ejecutable auxiliar Purificador de Descargas si existe
if (Test-Path -LiteralPath $purificadorExe) {
    $embedMap["%TEMP%\SoftTech\EJECUTABLES\Purificador_Descargas.exe"] = $purificadorExe
    Write-Host "  -> Incrustando Binario Centinela: Purificador_Descargas.exe" -ForegroundColor Cyan
}

Write-Host "`n[*] Invocando PS2EXE para generar ejecutable con icono y privilegios..." -ForegroundColor Cyan
$buildStart = Get-Date

$ps2exeParams = @{
    inputFile    = $launcherPath
    outputFile   = $outputExe
    embedFiles   = $embedMap
    title        = "SoftTech Sovereign v$appVersion - El Arsenal de la Plaga"
    description  = "Suite tecnica soberana de diagnostico, kernel, optimizacion y soporte"
    company      = "SoftTech Solutions"
    product      = "SoftTech Sovereign"
    copyright    = "Copyright (c) 2026 SoftTech Solutions // SirDurand1708"
    trademark    = "SoftTech Sovereign"
    version      = "$appVersion.0"
    noConsole    = $true
    requireAdmin = $true
    supportOS    = $true
    DPIAware     = $true
}

if (Test-Path -LiteralPath $iconFile) {
    $ps2exeParams["iconFile"] = $iconFile
}

Invoke-ps2exe @ps2exeParams

if (-not (Test-Path -LiteralPath $outputExe) -or ((Get-Item -LiteralPath $outputExe).LastWriteTime -lt $buildStart.AddSeconds(-2))) {
    Write-Host "[X] Fallo la compilacion del ejecutable (no se genero un binario actualizado)." -ForegroundColor Red
    exit 1
}

if (-not $SkipSigning) {
    Write-Host "`n[*] Aplicando firma de codigo digital Authenticode..." -ForegroundColor Cyan
    try {
        Invoke-SoftTechAuthenticodeSign -FilePath $outputExe -CertificateThumbprint $CertificateThumbprint -TimestampServer $TimestampServer | Out-Null
    } catch {
        Write-Host "[X] Error critico al firmar ejecutable: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

$tamKB = [math]::Round((Get-Item -LiteralPath $outputExe).Length / 1KB, 1)
Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "  EJECUTABLE UNICO GENERADO CON EXITO: $(Split-Path -Leaf $outputExe)" -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "  Version        : v$appVersion" -ForegroundColor White
Write-Host "  Ruta de salida : $outputExe" -ForegroundColor White
Write-Host "  Tamano final   : $tamKB KB" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Green
