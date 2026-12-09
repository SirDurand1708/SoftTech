param(
    [switch]$SkipSigning
)

# ================================================================================
#   SOFTTECH - COMPILADOR A EJECUTABLE PORTABLE STANDALONE (.EXE)
# ================================================================================
#   Empaqueta el Launcher y los 44 scripts PS1 en un unico ejecutable autonomo.
#   Al ejecutarse en la maquina del cliente (USB o AnyDesk):
#   1. Extrae los scripts y el icono a %TEMP%\SoftTech\EJECUTABLES\PS1.
#   2. Abre la consola grafica en modo Administrador con icono personalizado.
#   3. Al cerrar la ventana, AUTO-ELIMINA la carpeta temporal de inmediato.
#   Cero residuos en la computadora del cliente!

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$launcherPath = Join-Path $root "SoftTech_Launcher.ps1"
$iconFile = Join-Path $root "SoftTech_Icon.ico"
$outputExe = Join-Path $root "SoftTech_Suite.exe"
$purificadorExe = Join-Path $root "EJECUTABLES\Purificador_Descargas.exe"

# Comprobar si SoftTech_Suite.exe esta en ejecucion / bloqueado
$isLocked = $false
if (Test-Path -LiteralPath $outputExe) {
    try {
        $stream = [System.IO.File]::Open($outputExe, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        $stream.Close()
    } catch {
        $isLocked = $true
    }
}

if ($isLocked) {
    Write-Host "[!] SoftTech_Suite.exe esta abierto en pantalla. Compilando como SoftTech_Suite_v4.exe..." -ForegroundColor Yellow
    $outputExe = Join-Path $root "SoftTech_Suite_v4.exe"
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       COMPILADOR DE SUITE TECNICA SOFTTECH -> EJECUTABLE UNICO               " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Localizando herramientas para incrustar..." -ForegroundColor DarkGray

if (-not (Get-Command Invoke-ps2exe -ErrorAction SilentlyContinue)) {
    Write-Host "[X] Error: El modulo PS2EXE no esta cargado en esta sesion." -ForegroundColor Red
    exit
}

# Regenerar manifiesto criptografico SHA-256 antes de empaquetar
$manifestGen = Join-Path $root "Generar_Manifiesto_SHA256.ps1"
if (Test-Path -LiteralPath $manifestGen) {
    & $manifestGen
}

# Construir mapa de archivos para incrustar en el ejecutable
$embedMap = @{}
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File
foreach ($s in $scripts) {
    $targetPath = "%TEMP%\SoftTech\EJECUTABLES\PS1\$($s.Name)"
    $embedMap[$targetPath] = $s.FullName
    Write-Host "  -> Incrustando: $($s.Name)" -ForegroundColor Gray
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

$ps2exeParams = @{
    inputFile   = $launcherPath
    outputFile  = $outputExe
    embedFiles  = $embedMap
    title       = "SoftTech Sovereign v4.2.2 - El Arsenal de la Plaga"
    description = "Suite tecnica soberana de diagnostico, kernel, optimizacion y soporte"
    company     = "SoftTech Solutions"
    product     = "SoftTech Sovereign"
    copyright   = "Copyright (c) 2026 SoftTech Solutions // SirDurand1708"
    trademark   = "SoftTech Sovereign"
    version     = "4.2.2.0"
    noConsole   = $true
    requireAdmin= $true
    supportOS   = $true
    DPIAware    = $true
}

if (Test-Path -LiteralPath $iconFile) {
    $ps2exeParams["iconFile"] = $iconFile
}

Invoke-ps2exe @ps2exeParams

if (Test-Path -LiteralPath $outputExe) {
    # Firma de Codigo Digital Authenticode Opcional/Automatizada (Mitigacion SmartScreen)
    if (-not $SkipSigning) {
        Write-Host "`n[*] Aplicando firma de codigo digital Authenticode..." -ForegroundColor Cyan
        try {
            $certSubject = "CN=SoftTech Sovereign Code Signing"
            $cert = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object { $_.Subject -eq $certSubject -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
            if (-not $cert) {
                $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $certSubject -FriendlyName "SoftTech Sovereign Enterprise Signing" -CertStoreLocation "Cert:\CurrentUser\My" -NotAfter (Get-Date).AddYears(5)
                Write-Host "  [OK] Certificado autofirmado local creado: $($cert.Thumbprint)" -ForegroundColor Green
            }
            $sig = Set-AuthenticodeSignature -FilePath $outputExe -Certificate $cert -HashAlgorithm SHA256
            Write-Host "  [OK] Firma aplicada a $(Split-Path -Leaf $outputExe): Estado = $($sig.Status)" -ForegroundColor Green
        } catch {
            Write-Host "  [!] Advertencia al firmar ejecutable: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    $tamKB = [math]::Round((Get-Item $outputExe).Length / 1KB, 1)
    Write-Host ""
    Write-Host "==============================================================================" -ForegroundColor Green
    Write-Host "  EJECUTABLE UNICO GENERADO CON EXITO: SoftTech_Suite.exe" -ForegroundColor Green
    Write-Host "==============================================================================" -ForegroundColor Green
    Write-Host "  Ruta de salida : $outputExe" -ForegroundColor White
    Write-Host "  Tamano final   : $tamKB KB (Completamente autonomo con Icono incrustado!)" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  MODO ANYDESK / REMOTO:" -ForegroundColor Yellow
    Write-Host "  1. Solo copia y pega 'SoftTech_Suite.exe' en el Escritorio del cliente." -ForegroundColor Gray
    Write-Host "  2. Haz doble clic para usar todas las herramientas." -ForegroundColor Gray
    Write-Host "  3. Al cerrar la ventana, se auto-limpian los temporales." -ForegroundColor Gray
    Write-Host "  4. Elimina 'SoftTech_Suite.exe' del Escritorio. Cero rastros!" -ForegroundColor Gray
    Write-Host "==============================================================================" -ForegroundColor Green
} else {
    Write-Host "[X] Fallo la compilacion del ejecutable." -ForegroundColor Red
}
