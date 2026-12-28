param(
    [switch]$SkipSigning,
    [switch]$FailIfLocked,
    [string]$CertificateThumbprint = $env:SOFTTECH_CERT_THUMBPRINT,
    [string]$TimestampServer = $env:SOFTTECH_TIMESTAMP_SERVER
)

# ==============================================================================
#   COMPILADOR DE INSTALADOR OFICIAL: SoftTech_Setup.exe
# ==============================================================================

$ErrorActionPreference = "Stop"

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
. (Join-Path $root "Build_Helpers.ps1")

$appVersion = Get-SoftTechVersion -RootPath $root
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$installerScript = Join-Path $root "Instalar_SoftTech.ps1"
$iconFile = Join-Path $root "SoftTech_Icon.ico"
$outputSetupExe = Join-Path $root "SoftTech_Setup.exe"

# Comprobar si SoftTech_Setup.exe esta en ejecucion / bloqueado
if (Test-FileLocked -FilePath $outputSetupExe) {
    if ($FailIfLocked) {
        Write-Host "[X] SoftTech_Setup.exe esta bloqueado o en ejecucion. Cierrelo antes de empaquetar un release." -ForegroundColor Red
        exit 1
    }
    Write-Host "[!] SoftTech_Setup.exe esta en ejecucion o bloqueado. Compilando como SoftTech_Setup_pending.exe..." -ForegroundColor Yellow
    $outputSetupExe = Join-Path $root "SoftTech_Setup_pending.exe"
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "    COMPILADOR DE INSTALADOR DE SISTEMA v$appVersion -> SoftTech_Setup.exe    " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

if (-not (Get-Command Invoke-ps2exe -ErrorAction SilentlyContinue)) {
    Write-Host "[X] Error: El modulo PS2EXE no esta cargado en esta sesion." -ForegroundColor Red
    exit 1
}

# Construir mapa de archivos para incrustar en el instalador
$embedMap = @{}

# Archivos base obligatorios desde Build_Helpers.ps1
$baseFiles = Get-SoftTechBaseFiles -IncludeInstallerExtras
foreach ($bf in $baseFiles) {
    $src = Join-Path $root $bf
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Host "[X] Archivo base obligatorio faltante para Setup: $bf" -ForegroundColor Red
        exit 1
    }
    $embedMap["%TEMP%\SoftTech_Setup\$bf"] = $src
    Write-Host "  -> Incrustando: $bf" -ForegroundColor Gray
}

# Incrustar los modulos PS1
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name
foreach ($s in $scripts) {
    $embedMap["%TEMP%\SoftTech_Setup\EJECUTABLES\PS1\$($s.Name)"] = $s.FullName
}
Write-Host "  -> Incrustando $($scripts.Count) modulos en EJECUTABLES\PS1" -ForegroundColor Gray

# Incrustar librerias compartidas en EJECUTABLES\LIB
$libDir = Join-Path $root "EJECUTABLES\LIB"
if (Test-Path -LiteralPath $libDir) {
    $libs = Get-ChildItem -Path "$libDir\*.psm1" -File | Sort-Object Name
    foreach ($lib in $libs) {
        $embedMap["%TEMP%\SoftTech_Setup\EJECUTABLES\LIB\$($lib.Name)"] = $lib.FullName
        Write-Host "  -> Incrustando libreria: $($lib.Name)" -ForegroundColor Cyan
    }
}

# Incrustar Purificador_Descargas.exe
$purificadorExe = Join-Path $root "EJECUTABLES\Purificador_Descargas.exe"
if (Test-Path -LiteralPath $purificadorExe) {
    $embedMap["%TEMP%\SoftTech_Setup\EJECUTABLES\Purificador_Descargas.exe"] = $purificadorExe
    Write-Host "  -> Incrustando: Purificador_Descargas.exe" -ForegroundColor Cyan
}

$ps2exeParams = @{
    inputFile    = $installerScript
    outputFile   = $outputSetupExe
    embedFiles   = $embedMap
    title        = "SoftTech Sovereign Suite v$appVersion - Instalador de Sistema"
    description  = "Instalador oficial de SoftTech Sovereign Suite para Windows"
    company      = "SoftTech Solutions"
    product      = "SoftTech Sovereign"
    copyright    = "Copyright (c) 2026 SoftTech Solutions // SirDurand1708"
    trademark    = "SoftTech Sovereign"
    version      = "$appVersion.0"
    noConsole    = $false
    requireAdmin = $true
    supportOS    = $true
}

if (Test-Path -LiteralPath $iconFile) {
    $ps2exeParams["iconFile"] = $iconFile
}

Write-Host "`n[*] Compilando SoftTech_Setup.exe con PS2EXE..." -ForegroundColor Cyan
$buildStart = Get-Date
Invoke-ps2exe @ps2exeParams

if (-not (Test-Path -LiteralPath $outputSetupExe) -or ((Get-Item -LiteralPath $outputSetupExe).LastWriteTime -lt $buildStart.AddSeconds(-2))) {
    Write-Host "[X] Fallo la compilacion del instalador (no se genero un binario actualizado)." -ForegroundColor Red
    exit 1
}

if (-not $SkipSigning) {
    Write-Host "`n[*] Aplicando firma de codigo digital Authenticode al instalador..." -ForegroundColor Cyan
    try {
        Invoke-SoftTechAuthenticodeSign -FilePath $outputSetupExe -CertificateThumbprint $CertificateThumbprint -TimestampServer $TimestampServer | Out-Null
    } catch {
        Write-Host "[X] Error critico al firmar instalador: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

$tamKB = [math]::Round((Get-Item -LiteralPath $outputSetupExe).Length / 1KB, 1)
Write-Host "`n==============================================================================" -ForegroundColor Green
Write-Host "  INSTALADOR GENERADO CON EXITO: $(Split-Path -Leaf $outputSetupExe) (v$appVersion)" -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "  Ruta de salida : $outputSetupExe" -ForegroundColor White
Write-Host "  Tamano final   : $tamKB KB" -ForegroundColor White
Write-Host "==============================================================================" -ForegroundColor Green
