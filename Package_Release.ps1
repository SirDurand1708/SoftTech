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

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "     SOFTTECH SOVEREIGN // ENTERPRISE RELEASE PACKAGER & CODE SIGNING         " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

# 1. Generar Manifiesto Criptografico SHA-256
Write-Host "`n[PASO 1/4] Sellando manifiesto criptografico SHA-256..." -ForegroundColor Yellow
& (Join-Path $root "Generar_Manifiesto_SHA256.ps1")

# 2. Compilar y Firmar SoftTech_Suite.exe
Write-Host "`n[PASO 2/4] Compilando y firmando SoftTech_Suite.exe..." -ForegroundColor Yellow
& (Join-Path $root "Compilar_SoftTech_Exe.ps1")

# 3. Compilar y Firmar SoftTech_Setup.exe
Write-Host "`n[PASO 3/4] Compilando y firmando SoftTech_Setup.exe..." -ForegroundColor Yellow
& (Join-Path $root "Compilar_SoftTech_Setup.ps1")

# 4. Verificacion de Firmas Digitales Authenticode
Write-Host "`n[PASO 4/4] Verificando firmas digitales Authenticode..." -ForegroundColor Yellow
$bins = @(
    (Join-Path $root "SoftTech_Suite.exe"),
    (Join-Path $root "SoftTech_Setup.exe")
)

foreach ($bin in $bins) {
    if (Test-Path -LiteralPath $bin) {
        $sig = Get-AuthenticodeSignature -FilePath $bin
        $name = Split-Path -Leaf $bin
        $thumb = if ($sig.SignerCertificate) { $sig.SignerCertificate.Thumbprint } else { "N/A" }
        Write-Host "  -> $name : Status=$($sig.Status) | Thumbprint=$thumb" -ForegroundColor Cyan
    }
}

Write-Host "`n[OK] Pipeline Enterprise completado." -ForegroundColor Green
