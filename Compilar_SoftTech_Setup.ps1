param(
    [switch]$SkipSigning
)

# ==============================================================================
#   COMPILADOR DE INSTALADOR OFICIAL: SoftTech_Setup.exe
# ==============================================================================

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$installerScript = Join-Path $root "Instalar_SoftTech.ps1"
$iconFile = Join-Path $root "SoftTech_Icon.ico"
$outputSetupExe = Join-Path $root "SoftTech_Setup.exe"

# Comprobar si SoftTech_Setup.exe esta en ejecucion / bloqueado
$isLocked = $false
if (Test-Path -LiteralPath $outputSetupExe) {
    try {
        $stream = [System.IO.File]::Open($outputSetupExe, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        $stream.Close()
    } catch {
        $isLocked = $true
    }
}

if ($isLocked) {
    Write-Host "[!] SoftTech_Setup.exe esta en ejecucion o bloqueado. Compilando como SoftTech_Setup_v4.exe..." -ForegroundColor Yellow
    $outputSetupExe = Join-Path $root "SoftTech_Setup_v4.exe"
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       COMPILADOR DE INSTALADOR DE SISTEMA -> SoftTech_Setup.exe              " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

if (-not (Get-Command Invoke-ps2exe -ErrorAction SilentlyContinue)) {
    Write-Host "[X] Error: El modulo PS2EXE no esta cargado en esta sesion." -ForegroundColor Red
    exit
}

# Construir mapa de archivos para incrustar en el instalador
$embedMap = @{}

# Archivos base
$baseFiles = @(
    "SoftTech_Suite.exe",
    "SoftTech_Launcher.ps1",
    "SoftTech_Launcher.bat",
    "SoftTech_Icon.ico",
    "SoftTech_Manifest.json",
    "Compilar_SoftTech_Exe.ps1",
    "Desinstalar_SoftTech.ps1",
    "README.md"
)

foreach ($bf in $baseFiles) {
    $src = Join-Path $root $bf
    if (Test-Path -LiteralPath $src) {
        $embedMap["%TEMP%\SoftTech_Setup\$bf"] = $src
        Write-Host "  -> Incrustando: $bf" -ForegroundColor Gray
    }
}

# Incrustar los 44 scripts
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File
foreach ($s in $scripts) {
    $embedMap["%TEMP%\SoftTech_Setup\EJECUTABLES\PS1\$($s.Name)"] = $s.FullName
}
Write-Host "  -> Incrustando 44 scripts en EJECUTABLES\PS1" -ForegroundColor Gray

# Incrustar Purificador_Descargas.exe
$purificadorExe = Join-Path $root "EJECUTABLES\Purificador_Descargas.exe"
if (Test-Path -LiteralPath $purificadorExe) {
    $embedMap["%TEMP%\SoftTech_Setup\EJECUTABLES\Purificador_Descargas.exe"] = $purificadorExe
    Write-Host "  -> Incrustando: Purificador_Descargas.exe" -ForegroundColor Cyan
}

$ps2exeParams = @{
    inputFile   = $installerScript
    outputFile  = $outputSetupExe
    embedFiles  = $embedMap
    title       = "SoftTech Sovereign Suite v4.3.1 - Instalador de Sistema"
    description = "Instalador oficial de SoftTech Sovereign Suite para Windows"
    company     = "SoftTech Solutions"
    product     = "SoftTech Sovereign"
    copyright   = "Copyright (c) 2026 SoftTech Solutions // SirDurand1708"
    trademark   = "SoftTech Sovereign"
    version     = "4.3.1.0"
    noConsole   = $false
    requireAdmin= $true
    supportOS   = $true
}

if (Test-Path -LiteralPath $iconFile) {
    $ps2exeParams["iconFile"] = $iconFile
}

Write-Host "`n[*] Compilando SoftTech_Setup.exe con PS2EXE..." -ForegroundColor Cyan
Invoke-ps2exe @ps2exeParams

if (Test-Path -LiteralPath $outputSetupExe) {
    # Firma de Codigo Digital Authenticode Opcional/Automatizada (Mitigacion SmartScreen)
    if (-not $SkipSigning) {
        Write-Host "`n[*] Aplicando firma de codigo digital Authenticode al instalador..." -ForegroundColor Cyan
        try {
            $certSubject = "CN=SoftTech Sovereign Code Signing"
            $cert = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object { $_.Subject -eq $certSubject -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
            if (-not $cert) {
                $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $certSubject -FriendlyName "SoftTech Sovereign Enterprise Signing" -CertStoreLocation "Cert:\CurrentUser\My" -NotAfter (Get-Date).AddYears(5)
                Write-Host "  [OK] Certificado autofirmado local creado: $($cert.Thumbprint)" -ForegroundColor Green
            }
            $sig = Set-AuthenticodeSignature -FilePath $outputSetupExe -Certificate $cert -HashAlgorithm SHA256
            Write-Host "  [OK] Firma aplicada a $(Split-Path -Leaf $outputSetupExe): Estado = $($sig.Status)" -ForegroundColor Green
        } catch {
            Write-Host "  [!] Advertencia al firmar instalador: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    $tamKB = [math]::Round((Get-Item $outputSetupExe).Length / 1KB, 1)
    Write-Host "`n==============================================================================" -ForegroundColor Green
    Write-Host "  INSTALADOR GENERADO CON EXITO: SoftTech_Setup.exe" -ForegroundColor Green
    Write-Host "==============================================================================" -ForegroundColor Green
    Write-Host "  Ruta de salida : $outputSetupExe" -ForegroundColor White
    Write-Host "  Tamano final   : $tamKB KB" -ForegroundColor White
    Write-Host "==============================================================================" -ForegroundColor Green
}
