# ==============================================================================
#   SOFTTECH SOVEREIGN - ENTERPRISE RELEASE PACKAGER & CODE SIGNING PIPELINE
# ==============================================================================
param(
    [switch]$SkipSigning,
    [switch]$SkipMsi,
    [switch]$RequireTrustedCert,
    [string]$CertificateThumbprint = $env:SOFTTECH_CERT_THUMBPRINT,
    [string]$TimestampServer = $env:SOFTTECH_TIMESTAMP_SERVER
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
$appVersion = Get-SoftTechVersion -RootPath $root

function Invoke-BuildStep {
    param(
        [string]$ScriptName,
        [hashtable]$Arguments = @{}
    )
    $full = Join-Path $root $ScriptName
    $global:LASTEXITCODE = 0
    & $full @Arguments
    if (-not $? -or ($LASTEXITCODE -and $LASTEXITCODE -ne 0)) {
        Write-Host "[X] Fallo en paso '$ScriptName' (codigo $LASTEXITCODE). Pipeline abortado." -ForegroundColor Red
        exit 1
    }
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   SOFTTECH SOVEREIGN v$appVersion // ENTERPRISE RELEASE PACKAGER & SIGNING   " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

$commonBuildArgs = @{ FailIfLocked = $true }
if ($SkipSigning) { $commonBuildArgs["SkipSigning"] = $true }
if (-not [string]::IsNullOrWhiteSpace($CertificateThumbprint)) { $commonBuildArgs["CertificateThumbprint"] = $CertificateThumbprint }
if (-not [string]::IsNullOrWhiteSpace($TimestampServer)) { $commonBuildArgs["TimestampServer"] = $TimestampServer }

# 1. Generar Manifiesto Criptografico SHA-256 (una sola vez)
Write-Host "`n[PASO 1/4] Sellando manifiesto criptografico SHA-256..." -ForegroundColor Yellow
Invoke-BuildStep "Generar_Manifiesto_SHA256.ps1"

# 2. Compilar y Firmar SoftTech_Suite.exe
Write-Host "`n[PASO 2/4] Compilando y firmando SoftTech_Suite.exe..." -ForegroundColor Yellow
$exeArgs = $commonBuildArgs.Clone()
$exeArgs["SkipManifestRegen"] = $true
Invoke-BuildStep "Compilar_SoftTech_Exe.ps1" -Arguments $exeArgs

# 3. Compilar y Firmar SoftTech_Setup.exe + SoftTech_Setup.msi
Write-Host "`n[PASO 3/4] Compilando y firmando instaladores..." -ForegroundColor Yellow
Invoke-BuildStep "Compilar_SoftTech_Setup.ps1" -Arguments $commonBuildArgs
if (-not $SkipMsi) {
    Invoke-BuildStep "Compilar_SoftTech_Msi.ps1" -Arguments $commonBuildArgs
} else {
    Write-Host "  [SKIP] Compilacion MSI omitida (-SkipMsi)." -ForegroundColor DarkYellow
}

# 4. Verificacion de Firmas Digitales Authenticode y Checksums de Release
Write-Host "`n[PASO 4/4] Verificando firmas Authenticode y generando SHA256SUMS.txt..." -ForegroundColor Yellow
$bins = @(
    (Join-Path $root "SoftTech_Suite.exe"),
    (Join-Path $root "SoftTech_Setup.exe")
)
if (-not $SkipMsi) {
    $bins += (Join-Path $root "SoftTech_Setup.msi")
}

$validStates = if ($RequireTrustedCert) { @("Valid") } else { @("Valid", "UnknownError") }
$checksumLines = New-Object System.Collections.Generic.List[string]
foreach ($bin in $bins) {
    if (-not (Test-Path -LiteralPath $bin)) {
        Write-Host "  [X] Binario faltante: $bin" -ForegroundColor Red
        exit 1
    }
    $name = Split-Path -Leaf $bin
    $hash = (Get-FileHash -LiteralPath $bin -Algorithm SHA256).Hash.ToUpperInvariant()
    $checksumLines.Add("$hash  $name")

    if ($SkipSigning) {
        Write-Host "  -> $name : firma omitida (-SkipSigning) | SHA256=$hash" -ForegroundColor DarkGray
        continue
    }
    $sig = Get-AuthenticodeSignature -FilePath $bin
    $thumb = if ($sig.SignerCertificate) { $sig.SignerCertificate.Thumbprint } else { "N/A" }
    Write-Host "  -> $name : Status=$($sig.Status) | Thumbprint=$thumb" -ForegroundColor Cyan
    if (-not $sig -or ($validStates -notcontains $sig.Status) -or -not $sig.SignerCertificate) {
        Write-Host "  [X] Firma Authenticode invalida en $name (se esperaba: $($validStates -join '/'))" -ForegroundColor Red
        exit 1
    }
    if ($sig.Status -eq "UnknownError") {
        Write-Host "  [!] Nota: firma autofirmada (no elimina SmartScreen en equipos externos)." -ForegroundColor Yellow
    }
}

$sumsPath = Join-Path $root "SHA256SUMS.txt"
[System.IO.File]::WriteAllText($sumsPath, ($checksumLines -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
Write-Host "  [OK] Checksums escritos en: $sumsPath" -ForegroundColor Green

Write-Host "`n[OK] Pipeline Enterprise v$appVersion completado." -ForegroundColor Green
