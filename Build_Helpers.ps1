# ==============================================================================
#   SOFTTECH SOVEREIGN - HELPERS COMPARTIDOS DE BUILD, VERSION Y FIRMA
# ==============================================================================

function Get-SoftTechVersion {
    param(
        [Parameter(Mandatory = $true)][string]$RootPath
    )
    $versionFile = Join-Path $RootPath "VERSION"
    if (-not (Test-Path -LiteralPath $versionFile)) {
        throw "No se encontro el archivo VERSION en '$RootPath'."
    }
    $ver = (Get-Content -LiteralPath $versionFile -Raw -Encoding UTF8).Trim()
    if ($ver -notmatch '^\d+\.\d+\.\d+$') {
        throw "Formato SemVer invalido en VERSION: '$ver' (se esperaba X.Y.Z)."
    }
    return $ver
}

function Get-SoftTechBaseFiles {
    param(
        [switch]$IncludeInstallerExtras
    )
    $files = @(
        "SoftTech_Suite.exe",
        "SoftTech_Launcher.ps1",
        "SoftTech_Launcher.bat",
        "SoftTech_Icon.ico",
        "SoftTech_Manifest.json",
        "VERSION",
        "README.md"
    )
    if ($IncludeInstallerExtras) {
        $files += @(
            "Build_Helpers.ps1",
            "Compilar_SoftTech_Exe.ps1",
            "Desinstalar_SoftTech.ps1"
        )
    }
    return $files
}

function Test-FileLocked {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath
    )
    if (-not (Test-Path -LiteralPath $FilePath)) {
        return $false
    }
    try {
        $stream = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        $stream.Close()
        return $false
    } catch {
        return $true
    }
}

function Invoke-SoftTechAuthenticodeSign {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string]$CertificateThumbprint = $env:SOFTTECH_CERT_THUMBPRINT,
        [string]$CertSubject = "CN=SoftTech Sovereign Code Signing",
        [string]$TimestampServer = $env:SOFTTECH_TIMESTAMP_SERVER
    )

    if (-not (Test-Path -LiteralPath $FilePath)) {
        throw "Archivo no encontrado para firma: '$FilePath'."
    }

    $cert = $null
    if (-not [string]::IsNullOrWhiteSpace($CertificateThumbprint)) {
        $thumb = $CertificateThumbprint.Trim().ToUpperInvariant()
        $cert = Get-ChildItem -Path Cert:\CurrentUser\My, Cert:\LocalMachine\My -CodeSigningCert -ErrorAction SilentlyContinue |
            Where-Object { $_.Thumbprint -eq $thumb -and $_.NotAfter -gt (Get-Date) } |
            Select-Object -First 1
        if (-not $cert) {
            throw "No se encontro el certificado especificado (SOFTTECH_CERT_THUMBPRINT=$thumb) o ha expirado."
        }
    } else {
        # Nota: Un certificado autofirmado solo provee integridad local/pinning,
        # NO elimina advertencias de SmartScreen en equipos externos sin CA confiable.
        $cert = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert -ErrorAction SilentlyContinue |
            Where-Object { $_.Subject -eq $CertSubject -and $_.NotAfter -gt (Get-Date) } |
            Select-Object -First 1
        if (-not $cert) {
            $cert = New-SelfSignedCertificate `
                -Type CodeSigningCert `
                -Subject $CertSubject `
                -FriendlyName "SoftTech Sovereign Enterprise Signing" `
                -CertStoreLocation "Cert:\CurrentUser\My" `
                -NotAfter (Get-Date).AddYears(5)
            Write-Host "  [OK] Certificado autofirmado local creado: $($cert.Thumbprint)" -ForegroundColor Green
        }
    }

    $signParams = @{
        FilePath      = $FilePath
        Certificate   = $cert
        HashAlgorithm = "SHA256"
    }
    if (-not [string]::IsNullOrWhiteSpace($TimestampServer)) {
        $signParams["TimestampServer"] = $TimestampServer.Trim()
    }

    $sig = Set-AuthenticodeSignature @signParams
    if (-not $sig -or ($sig.Status -notin @("Valid", "UnknownError")) -or -not $sig.SignerCertificate) {
        $statusText = if ($sig) { $sig.Status } else { "NULL" }
        throw "Estado de firma Authenticode invalido en '$(Split-Path -Leaf $FilePath)': $statusText"
    }

    $modeLabel = if ($sig.Status -eq "Valid") { "CA confiable" } else { "autofirmada (sin reputacion SmartScreen externa)" }
    Write-Host "  [OK] Firma aplicada a $(Split-Path -Leaf $FilePath): Status=$($sig.Status) [$modeLabel] | Thumbprint=$($sig.SignerCertificate.Thumbprint)" -ForegroundColor Green
    return $sig
}
