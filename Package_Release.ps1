# ==============================================================================
#   SOFTTECH SOVEREIGN - ENTERPRISE RELEASE PACKAGER & CODE SIGNING PIPELINE
# ==============================================================================
$root = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/')
}

function Invoke-BuildStep {
    param([string]$ScriptName)
    $full = Join-Path $root $ScriptName
    $global:LASTEXITCODE = 0
    & $full
    if (-not $? -or ($LASTEXITCODE -and $LASTEXITCODE -ne 0)) {
        Write-Host "[X] Fallo en paso '$ScriptName' (codigo $LASTEXITCODE). Pipeline abortado." -ForegroundColor Red
        exit 1
    }
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "     SOFTTECH SOVEREIGN // ENTERPRISE RELEASE PACKAGER & CODE SIGNING         " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

# 1. Generar Manifiesto Criptografico SHA-256
Write-Host "`n[PASO 1/4] Sellando manifiesto criptografico SHA-256..." -ForegroundColor Yellow
Invoke-BuildStep "Generar_Manifiesto_SHA256.ps1"

# 2. Compilar y Firmar SoftTech_Suite.exe
Write-Host "`n[PASO 2/4] Compilando y firmando SoftTech_Suite.exe..." -ForegroundColor Yellow
Invoke-BuildStep "Compilar_SoftTech_Exe.ps1"

# 3. Compilar y Firmar SoftTech_Setup.exe + SoftTech_Setup.msi
Write-Host "`n[PASO 3/4] Compilando y firmando instaladores (EXE + MSI nativo Windows)..." -ForegroundColor Yellow
Invoke-BuildStep "Compilar_SoftTech_Setup.ps1"
Invoke-BuildStep "Compilar_SoftTech_Msi.ps1"

# 4. Verificacion de Firmas Digitales Authenticode
Write-Host "`n[PASO 4/4] Verificando firmas digitales Authenticode..." -ForegroundColor Yellow
$bins = @(
    (Join-Path $root "SoftTech_Suite.exe"),
    (Join-Path $root "SoftTech_Setup.exe"),
    (Join-Path $root "SoftTech_Setup.msi")
)

$validStates = @("Valid", "UnknownError")
foreach ($bin in $bins) {
    if (-not (Test-Path -LiteralPath $bin)) {
        Write-Host "  [X] Binario faltante: $bin" -ForegroundColor Red
        exit 1
    }
    $sig = Get-AuthenticodeSignature -FilePath $bin
    $name = Split-Path -Leaf $bin
    $thumb = if ($sig.SignerCertificate) { $sig.SignerCertificate.Thumbprint } else { "N/A" }
    Write-Host "  -> $name : Status=$($sig.Status) | Thumbprint=$thumb" -ForegroundColor Cyan
    if (-not $sig -or ($validStates -notcontains $sig.Status) -or -not $sig.SignerCertificate) {
        Write-Host "  [X] Firma Authenticode invalida en $name" -ForegroundColor Red
        exit 1
    }
}

Write-Host "`n[OK] Pipeline Enterprise completado." -ForegroundColor Green
