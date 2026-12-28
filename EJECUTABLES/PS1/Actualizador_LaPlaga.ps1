<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: Actualizador_LaPlaga.ps1
  PROPÓSITO: Centinela de Actualizaciones Dual:
             - Modo Escritorio (Instalado): actualiza vía Windows Installer (.msi)
             - Modo Portable: descarga solo SoftTech_Suite.exe y reemplaza in-place
             Con verificación obligatoria de SHA256SUMS.txt + Authenticode.
  AUTOR: La Plaga / SoftTech Solutions // SirDurand1708
================================================================================
#>
param(
    [string]$RunMode = "",
    [string]$HostExe = "",
    [int]$HostPid = 0
)

$scriptRoot = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    ""
}

$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "SOFTTECH // CENTINELA DE ACTUALIZACIONES SOBERANAS"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "SOFTTECH // CENTINELA DE ACTUALIZACIONES SOBERANAS" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function ConvertFrom-Sha256SumsText {
    param([string]$Content)
    $map = @{}
    if ([string]::IsNullOrWhiteSpace($Content)) { return $map }
    foreach ($line in ($Content -split "`r?`n")) {
        $trimmed = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith("#")) { continue }
        if ($trimmed -match '^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$') {
            $hash = $matches[1].ToUpperInvariant()
            $rawName = $matches[2].Trim() -replace '^\./', ''
            $baseName = [System.IO.Path]::GetFileName($rawName)
            if (-not [string]::IsNullOrWhiteSpace($baseName)) {
                $k = $baseName.ToLowerInvariant()
                if ($map.ContainsKey($k)) {
                    throw "Entrada duplicada en SHA256SUMS.txt para '$baseName'."
                }
                $map[$k] = $hash
            }
        }
    }
    return $map
}

function Get-SafeReleaseUrl {
    param(
        [string]$CandidateUrl,
        [string]$Owner,
        [string]$Repo
    )
    $fallback = "https://github.com/$Owner/$Repo/releases"
    if ([string]::IsNullOrWhiteSpace($CandidateUrl) -or $CandidateUrl -match '["\s\r\n\0]') { return $fallback }
    $uri = $null
    if (-not [System.Uri]::TryCreate($CandidateUrl, [System.UriKind]::Absolute, [ref]$uri)) { return $fallback }
    if ($uri.Scheme -ne 'https' -or $uri.Host -ne 'github.com') { return $fallback }
    $expectedPrefix = "/$Owner/$Repo/"
    if (-not $uri.AbsolutePath.StartsWith($expectedPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { return $fallback }
    if ($CandidateUrl -match '(?:\.\.|%2e%2e)') { return $fallback }
    return $uri.AbsoluteUri
}

function Exit-Updater {
    param(
        [int]$ExitCode = 0,
        [string]$Status = "OK",
        [hashtable]$Data = @{}
    )
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Actualizador_LaPlaga" -ExitCode $ExitCode -Status $Status -Data $Data
    }
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`n Presiona Enter para finalizar..." -ExitCode $ExitCode
    } elseif (-not $isUnattended) {
        [void](Read-Host "`n Presiona Enter para finalizar...")
    }
    exit $ExitCode
}

$currentVersion = "v4.6.0"
$manifestCandidates = @()
if ($scriptRoot) {
    $p1 = Split-Path -Parent $scriptRoot
    $p2 = if ($p1) { Split-Path -Parent $p1 } else { "" }
    if ($p2) { $manifestCandidates += (Join-Path $p2 "SoftTech_Manifest.json") }
}
$manifestCandidates += (Join-Path $env:ProgramFiles "SoftTech\SoftTech_Manifest.json")
if ($env:ProgramW6432) {
    $manifestCandidates += (Join-Path $env:ProgramW6432 "SoftTech\SoftTech_Manifest.json")
}
foreach ($mc in $manifestCandidates) {
    if ($mc -and (Test-Path -LiteralPath $mc)) {
        try {
            $mf = Get-Content -LiteralPath $mc -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($mf.version) {
                $verStr = $mf.version.ToString().Trim()
                $currentVersion = if ($verStr.StartsWith("v")) { $verStr } else { "v$verStr" }
                break
            }
        } catch {
            Write-Verbose "No se pudo leer manifiesto '$mc': $($_.Exception.Message)"
        }
    }
}

$repoOwner = "SirDurand1708"
$repoName = "SoftTech"
$apiUrl = "https://api.github.com/repos/$repoOwner/$repoName/releases/latest"
$expectedThumb = "D260F3272A8F3F35ADA246F52D3D2780293D5387"

if (-not $isUnattended) { Clear-Host }

# Resolver modo de ejecucion: Installed | Portable | Standalone
if ([string]::IsNullOrWhiteSpace($RunMode) -and $env:SOFTTECH_RUN_MODE) { $RunMode = $env:SOFTTECH_RUN_MODE }
if ([string]::IsNullOrWhiteSpace($HostExe) -and $env:SOFTTECH_HOST_EXE) { $HostExe = $env:SOFTTECH_HOST_EXE }
if ($HostPid -le 0 -and ($env:SOFTTECH_HOST_PID -match '^\d+$')) { $HostPid = [int]$env:SOFTTECH_HOST_PID }

if ([string]::IsNullOrWhiteSpace($RunMode)) {
    $pfList = @($env:ProgramFiles, $env:ProgramW6432) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $inPf = $false
    foreach ($pf in $pfList) {
        if ($scriptRoot -and $scriptRoot.StartsWith($pf, [System.StringComparison]::OrdinalIgnoreCase)) { $inPf = $true; break }
    }
    if ($inPf) {
        $RunMode = "Installed"
    } elseif ($HostExe -and ($HostExe -match '\.exe$') -and ($HostExe -notmatch '\\(powershell|pwsh)\.exe$')) {
        $RunMode = "Portable"
    } else {
        $RunMode = "Standalone"
    }
}

$canInPlacePortable = ($RunMode -eq "Portable" -and $HostExe -and ($HostExe -notmatch '["\r\n\0]') -and (-not $HostExe.EndsWith('\')) -and ($HostExe -match '\.exe$') -and ($HostExe -notmatch '\\(powershell|pwsh)\.exe$') -and (Test-Path -LiteralPath $HostExe))

Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🔄 LA PLAGA: CENTINELA DE ACTUALIZACIONES & SINCRONIZACIÓN 🔄   " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Consulta oficial de releases en GitHub con verificación SHA-256   " -ForegroundColor DarkGray
Write-Host "   obligatoria (SHA256SUMS.txt) y firma Authenticode.                " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host ""
Write-Host " [*] Versión local en ejecución : $currentVersion" -ForegroundColor White
switch ($RunMode) {
    "Installed"  { Write-Host " [*] Edición detectada          : ESCRITORIO (Windows Installer .msi)" -ForegroundColor Green }
    "Portable"   { Write-Host " [*] Edición detectada          : PORTABLE ($HostExe)" -ForegroundColor Cyan }
    default      { Write-Host " [*] Edición detectada          : MODO MANUAL / DESARROLLO" -ForegroundColor Yellow }
}
Write-Host " [*] Conectando con los servidores de GitHub..." -ForegroundColor Cyan

$release = $null
$script:UseGhCli = $false
$ghToken = if ($env:GITHUB_TOKEN) { $env:GITHUB_TOKEN } elseif ($env:GH_TOKEN) { $env:GH_TOKEN } else { $null }

try {
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12
    $headers = @{ "User-Agent" = "SoftTech-Sovereign-Updater" }
    if ($ghToken) { $headers["Authorization"] = "Bearer $ghToken" }
    $release = Invoke-RestMethod -Uri $apiUrl -Headers $headers -TimeoutSec 10 -MaximumRedirection 0 -ErrorAction Stop
} catch {
    $apiErr = $_.Exception.Message
    $ghCmd = Get-Command gh.exe -ErrorAction SilentlyContinue
    if ($ghCmd) {
        try {
            $ghJson = & $ghCmd.Source api "repos/$repoOwner/$repoName/releases/latest" 2>$null
            if ($LASTEXITCODE -eq 0 -and $ghJson) {
                $release = ($ghJson -join "`n") | ConvertFrom-Json
                $script:UseGhCli = $true
            }
        } catch {
            Write-Verbose "Fallo fallback gh cli: $($_.Exception.Message)"
        }
    }
    if (-not $release) {
        Write-Host ""
        Write-Host " [-] Advertencia de Conexión: No se pudo consultar el release en GitHub." -ForegroundColor Red
        Write-Host "     Detalle API: $apiErr" -ForegroundColor DarkYellow
        if ($apiErr -match "403|404") {
            Write-Host "     NOTA: Si el repositorio '$repoOwner/$repoName' es PRIVADO, GitHub devuelve 403/404 sin autenticacion." -ForegroundColor Yellow
            Write-Host "     Solucion: Haz el repositorio publico en GitHub o inicia sesion con 'gh auth login'." -ForegroundColor Cyan
        }
        Write-Host "     URL Releases: https://github.com/$repoOwner/$repoName/releases" -ForegroundColor Gray
        Exit-Updater -ExitCode 1 -Status "ERROR" -Data @{ localVersion = $currentVersion; error = $apiErr; runMode = $RunMode }
    }
}

$latestTag = if ($release.tag_name) { $release.tag_name.Trim() } else { $currentVersion }
$releaseTitle = if ($release.name) { $release.name } else { "SoftTech Sovereign Release" }
$releaseUrl = Get-SafeReleaseUrl -CandidateUrl ([string]$release.html_url) -Owner $repoOwner -Repo $repoName
$releaseBody = if ($release.body) { $release.body.Trim() } else { "Sin notas de versión disponibles." }

# Localizar assets descargables
$portableAsset = $release.assets | Where-Object { $_.name -match "SoftTech_Suite.*\.exe$" } | Select-Object -First 1
$msiAsset      = $release.assets | Where-Object { $_.name -match "SoftTech_Setup.*\.msi$" } | Select-Object -First 1
$setupExeAsset = $release.assets | Where-Object { $_.name -match "SoftTech_Setup.*\.exe$" } | Select-Object -First 1

# Comparación de versión
$isNewer = $false
try {
    $cleanLocal = [version]($currentVersion -replace '^v', '' -replace '-.*$', '')
    $cleanRemote = [version]($latestTag -replace '^v', '' -replace '-.*$', '')
    if ($cleanRemote -gt $cleanLocal) { $isNewer = $true }
} catch {
    if ($latestTag -ne $currentVersion) { $isNewer = $true }
}

Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host "                    ESTADO DE LA VERSIÓN SOBERANA                     " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green

if ($isNewer) {
    Write-Host " 🚀 ¡NUEVA ACTUALIZACIÓN DISPONIBLE EN GITHUB!" -ForegroundColor Yellow
    Write-Host "    • Versión instalada : $currentVersion" -ForegroundColor DarkGray
    Write-Host "    • Última versión    : $latestTag ($releaseTitle)" -ForegroundColor Green
} else {
    Write-Host " ✅ TU SUITE SOFTTECH ESTÁ 100% AL DÍA" -ForegroundColor Green
    Write-Host "    • Tienes instalada la versión soberana más reciente ($currentVersion)." -ForegroundColor White
    Write-Host "    • Estado del repositorio oficial: Sincronizado." -ForegroundColor Cyan
}

Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host "`n Resumen del Release ($latestTag):" -ForegroundColor White
$previewLines = ($releaseBody -split "`r?`n") | Select-Object -First 8
foreach ($line in $previewLines) {
    Write-Host "   $line" -ForegroundColor Gray
}

if ($isUnattended) {
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Actualizador_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
            localVersion = $currentVersion
            latestTag    = $latestTag
            isNewer      = $isNewer
            runMode      = $RunMode
        }
    }
    exit 0
}

function Set-PrivateDirAcl {
    param([Parameter(Mandatory = $true)][string]$DirPath)
    try {
        $acl = Get-Acl -LiteralPath $DirPath -ErrorAction Stop
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($existingRule in @($acl.Access)) {
            [void]$acl.RemoveAccessRule($existingRule)
        }
        $meSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
        $sysSid = [System.Security.Principal.SecurityIdentifier]::new("S-1-5-18")
        $admSid = [System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-544")
        foreach ($sid in @($meSid, $sysSid, $admSid)) {
            $rule = [System.Security.AccessControl.FileSystemAccessRule]::new($sid, "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")
            $acl.AddAccessRule($rule)
        }
        Set-Acl -LiteralPath $DirPath -AclObject $acl -ErrorAction Stop
    } catch {
        Write-Verbose "No se pudo endurecer ACL de '$DirPath': $($_.Exception.Message)"
    }
}

function New-UpdaterWorkDir {
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) ("SoftTech_Upd_" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop | Out-Null
    Set-PrivateDirAcl -DirPath $dir
    return $dir
}

function Download-ReleaseFile {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$FileName,
        [Parameter(Mandatory = $true)][string]$DestPath
    )
    if ($FileName -notmatch '^[A-Za-z0-9._-]+$') {
        throw "Nombre de asset no valido: '$FileName'."
    }
    if ($script:UseGhCli) {
        if ($latestTag -notmatch '^v?\d+\.\d+\.\d+(?:-[A-Za-z0-9._-]+)?$') {
            throw "Tag de release no valido para gh cli: '$latestTag'."
        }
        $ghCmd = Get-Command gh.exe -ErrorAction Stop
        $destDir = Split-Path -Parent $DestPath
        & $ghCmd.Source release download $latestTag --repo "$repoOwner/$repoName" --pattern $FileName --dir $destDir --clobber
        $dlOrig = Join-Path $destDir $FileName
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dlOrig)) {
            throw "gh release download retornó código $LASTEXITCODE para '$FileName'."
        }
        if ($dlOrig -ne $DestPath) {
            Move-Item -LiteralPath $dlOrig -Destination $DestPath -Force
        }
    } else {
        $uri = $null
        if (-not [System.Uri]::TryCreate($Url, [System.UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https' -or ($uri.Host -notin @('github.com', 'objects.githubusercontent.com', 'release-assets.githubusercontent.com'))) {
            throw "URL de descarga no permitida (se exige HTTPS en GitHub): $Url"
        }
        $wc = New-Object System.Net.WebClient
        try {
            $wc.Headers.Add("User-Agent", "SoftTech-Downloader")
            # No reenviar Authorization a browser_download_url para evitar fuga de token en redirecciones CDN
            $wc.DownloadFile($Url, $DestPath)
        } finally {
            $wc.Dispose()
        }
    }
}

function Get-ReleaseSha256Map {
    param([Parameter(Mandatory = $true)][string]$WorkDir)
    $sumsAsset = $release.assets | Where-Object { $_.name -eq "SHA256SUMS.txt" } | Select-Object -First 1
    if (-not $sumsAsset) {
        throw "El release '$latestTag' no incluye SHA256SUMS.txt. Actualización abortada por política de integridad."
    }
    $sumsPath = Join-Path $WorkDir "SHA256SUMS.txt"
    Download-ReleaseFile -Url ([string]$sumsAsset.browser_download_url) -FileName "SHA256SUMS.txt" -DestPath $sumsPath
    $content = Get-Content -LiteralPath $sumsPath -Raw -Encoding UTF8 -ErrorAction Stop
    $map = ConvertFrom-Sha256SumsText -Content $content
    if ($map.Count -eq 0) {
        throw "SHA256SUMS.txt descargado está vacío o tiene formato inválido. Actualización abortada."
    }
    return $map
}

function Get-VerifiedAsset {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$FileName,
        [Parameter(Mandatory = $true)][string]$DestPath,
        [Parameter(Mandatory = $true)][hashtable]$Sha256Map
    )

    $lookupKey = $FileName.ToLowerInvariant()
    if (-not $Sha256Map.ContainsKey($lookupKey)) {
        throw "El archivo '$FileName' no figura en SHA256SUMS.txt del release '$latestTag'. Actualización abortada."
    }
    $expectedHash = $Sha256Map[$lookupKey]

    Write-Host "`n [*] Descargando $FileName..." -ForegroundColor Cyan
    Write-Host "     Destino: $DestPath" -ForegroundColor DarkGray

    Download-ReleaseFile -Url $Url -FileName $FileName -DestPath $DestPath

    $sizeMB = [math]::Round((Get-Item -LiteralPath $DestPath).Length / 1MB, 2)
    Write-Host " [OK] Descarga completada ($sizeMB MB). Verificando SHA-256..." -ForegroundColor Green

    # 1. Verificación criptográfica SHA-256 obligatoria
    $actualHash = (Get-FileHash -LiteralPath $DestPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToUpperInvariant()
    if ($actualHash -ne $expectedHash) {
        Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
        throw "SHA-256 NO coincide para '$FileName'. Esperado: $expectedHash | Obtenido: $actualHash. Ejecución abortada."
    }
    Write-Host " [OK] Hash SHA-256 verificado contra SHA256SUMS.txt ($actualHash)." -ForegroundColor DarkCyan

    # 2. Verificación Authenticode endurecida
    $sig = Get-AuthenticodeSignature -FilePath $DestPath -ErrorAction SilentlyContinue
    if (-not $sig) {
        Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
        throw "No se pudo consultar la firma Authenticode de '$FileName'. Ejecución abortada."
    }

    switch ([string]$sig.Status) {
        "HashMismatch" {
            Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
            throw "Firma Authenticode alterada (HashMismatch) en '$FileName'. Ejecución abortada."
        }
        "NotTrusted" {
            Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
            throw "Firma Authenticode no confiable (NotTrusted) en '$FileName'. Ejecución abortada."
        }
        "Valid" {
            $now = Get-Date
            $cert = $sig.SignerCertificate
            if (-not $cert -or $cert.NotBefore -gt $now -or $cert.NotAfter -le $now -or ($cert.Thumbprint -ne $expectedThumb -and $cert.Subject -notmatch '^CN=SoftTech Sovereign Code Signing(?:,|\z)')) {
                Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
                throw "Firma Authenticode valida pero NO coincide con el publicador esperado en '$FileName'. Ejecución abortada."
            }
            Write-Host " [OK] Firma Authenticode válida y verificada ($($cert.Thumbprint))." -ForegroundColor DarkCyan
        }
        "UnknownError" {
            if (-not $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint -ne $expectedThumb -or $sig.SignerCertificate.NotAfter -le (Get-Date)) {
                Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
                throw "Firma autofirmada expirada o con thumbprint inesperado en '$FileName'. Ejecución abortada."
            }
            Write-Host " [OK] Firma autofirmada del proyecto verificada ($expectedThumb)." -ForegroundColor DarkCyan
        }
        "NotSigned" {
            Write-Host " [AVISO] Binario SIN firma Authenticode (integridad verificada por SHA256SUMS.txt oficial)." -ForegroundColor Yellow
            $confUnsigned = Read-Host " ¿Confirmas continuar con este binario sin firma digital? (S/N)"
            if ($confUnsigned -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
                Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
                throw "Ejecución cancelada por el usuario (binario sin firma Authenticode)."
            }
        }
        default {
            Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
            throw "Estado de firma Authenticode no permitido ('$($sig.Status)') en '$FileName'. Ejecución abortada."
        }
    }
}

function Get-InstalledSuiteExePath {
    $candidates = @(
        (Join-Path $env:ProgramFiles "SoftTech\SoftTech_Suite.exe")
    )
    if ($env:ProgramW6432) {
        $candidates += (Join-Path $env:ProgramW6432 "SoftTech\SoftTech_Suite.exe")
    }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
    return $null
}

function Invoke-InstalledMsiUpgrade {
    if (-not $isAdmin) {
        Write-Host "`n [*] Se requieren privilegios de Administrador para actualizar vía Windows Installer..." -ForegroundColor Yellow
        $selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        $passArgs = @("-RunMode", "Installed")
        if ($HostExe -and ($HostExe -notmatch '["\r\n\0]') -and (-not $HostExe.EndsWith('\'))) {
            $passArgs += @("-HostExe", $HostExe)
        }
        if ($HostPid -gt 0) {
            $passArgs += @("-HostPid", [string]$HostPid)
        }
        if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
            [void](Assert-SoftTechAdmin -ScriptPath $selfPath -PassThruArgs $passArgs)
        } else {
            $hostExec = (Get-Process -Id $PID).Path
            $quotedPass = foreach ($a in $passArgs) {
                if ($a -match '[\s"]') { "`"$($a.Replace('"', '\"'))`"" } else { $a }
            }
            $elevArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") + @($quotedPass)
            $pElev = Start-Process -FilePath $hostExec -ArgumentList $elevArgs -Verb RunAs -Wait -PassThru
            exit $(if ($pElev) { $pElev.ExitCode } else { 2 })
        }
    }

    $workDir = New-UpdaterWorkDir
    try {
        $shaMap = Get-ReleaseSha256Map -WorkDir $workDir
        if ($msiAsset) {
            $msiUrl = [string]$msiAsset.browser_download_url
            $msiName = [string]$msiAsset.name
            $tmpMsi = Join-Path $workDir $msiName
            Get-VerifiedAsset -Url $msiUrl -FileName $msiName -DestPath $tmpMsi -Sha256Map $shaMap

            Write-Host "`n [*] Cerrando instancias activas de SoftTech para actualizar sin bloqueos..." -ForegroundColor Yellow
            Get-Process -Name "SoftTech_Suite", "Purificador_Descargas" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 800

            Write-Host " [*] Ejecutando Windows Installer (msiexec /i)..." -ForegroundColor Cyan
            $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$tmpMsi`" /qb" -Wait -PassThru

            $installedExe = Get-InstalledSuiteExePath
            if ($proc -and $proc.ExitCode -eq 0) {
                Write-Host " [OK] Actualización vía Windows Installer completada." -ForegroundColor Green
                if ($installedExe) { Start-Process -FilePath $installedExe }
            } elseif ($proc -and $proc.ExitCode -eq 3010) {
                Write-Host " [!] Actualización completada (código 3010: se recomienda reiniciar Windows)." -ForegroundColor Yellow
                if ($installedExe) { Start-Process -FilePath $installedExe }
            } elseif ($proc -and $proc.ExitCode -eq 1602) {
                Write-Host " [!] Actualización cancelada por el usuario." -ForegroundColor Yellow
                if ($installedExe) { Start-Process -FilePath $installedExe }
                $script:UpgradeAborted = $true
            } else {
                $rc = if ($proc) { $proc.ExitCode } else { -1 }
                throw "Windows Installer finalizó con código $rc."
            }
        } elseif ($setupExeAsset) {
            Write-Host "`n [!] Este release no incluye .msi; usando instalador EXE de respaldo..." -ForegroundColor Yellow
            $exeName = [string]$setupExeAsset.name
            $tmpExe = Join-Path $workDir $exeName
            Get-VerifiedAsset -Url ([string]$setupExeAsset.browser_download_url) -FileName $exeName -DestPath $tmpExe -Sha256Map $shaMap
            $pSetup = Start-Process -FilePath $tmpExe -Verb RunAs -Wait -PassThru
            $rcSetup = if ($pSetup) { $pSetup.ExitCode } else { -1 }
            if ($rcSetup -eq 0 -or $rcSetup -eq 3010) {
                Write-Host " [OK] Instalador EXE completado (código $rcSetup)." -ForegroundColor Green
            } elseif ($rcSetup -eq 1602) {
                Write-Host " [!] Instalación cancelada por el usuario." -ForegroundColor Yellow
                $script:UpgradeAborted = $true
            } else {
                throw "El instalador EXE finalizó con código $rcSetup."
            }
        } else {
            throw "No se encontró instalador en el release $latestTag."
        }
    } finally {
        if (Test-Path -LiteralPath $workDir) {
            Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-PortableInPlaceUpgrade {
    $workDir = New-UpdaterWorkDir
    $cleanupHere = $true
    try {
        $shaMap = Get-ReleaseSha256Map -WorkDir $workDir
        $assetName = if ($portableAsset) { [string]$portableAsset.name } else { "SoftTech_Suite.exe" }
        $downUrl = if ($portableAsset) { [string]$portableAsset.browser_download_url } else { "https://github.com/$repoOwner/$repoName/releases/download/$latestTag/SoftTech_Suite.exe" }
        $tmpNew = Join-Path $workDir $assetName
        Get-VerifiedAsset -Url $downUrl -FileName $assetName -DestPath $tmpNew -Sha256Map $shaMap

        if ($canInPlacePortable) {
            Write-Host "`n [*] Preparando reemplazo seguro de versión portable..." -ForegroundColor Cyan
            Write-Host "     Objetivo: $HostExe" -ForegroundColor DarkGray
            $expectedNewHash = $shaMap[$assetName.ToLowerInvariant()]
            $helperScript = Join-Path $workDir "SoftTech_PortableSwap.ps1"
            $helperBody = @"
param([int]`$TargetPid, [string]`$NewFile, [string]`$TargetFile, [string]`$WorkDir, [string]`$ExpectedSha256)
Add-Type -AssemblyName PresentationFramework -ErrorAction SilentlyContinue
`$actualSwapHash = (Get-FileHash -LiteralPath `$NewFile -Algorithm SHA256).Hash.ToUpperInvariant()
if (`$actualSwapHash -ne `$ExpectedSha256.ToUpperInvariant()) {
    throw "Verificacion SHA-256 fallida antes del reemplazo portable."
}
if (`$TargetPid -gt 0) {
    try {
        `$p = Get-Process -Id `$TargetPid -ErrorAction SilentlyContinue
        if (`$p -and `$p.ProcessName -like "SoftTech_Suite*") {
            Stop-Process -Id `$TargetPid -Force -ErrorAction SilentlyContinue
        }
    } catch {}
}
Get-Process -Name "SoftTech_Suite" -ErrorAction SilentlyContinue | Where-Object {
    try { `$_.MainModule.FileName -eq `$TargetFile } catch { `$false }
} | Stop-Process -Force -ErrorAction SilentlyContinue

`$bakFile = "`$TargetFile.bak"
`$swapped = `$false
`$lastErr = ""
for (`$i = 0; `$i -lt 30; `$i++) {
    try {
        if (Test-Path -LiteralPath `$TargetFile) {
            Move-Item -LiteralPath `$TargetFile -Destination `$bakFile -Force -ErrorAction Stop
        }
        Copy-Item -LiteralPath `$NewFile -Destination `$TargetFile -Force -ErrorAction Stop
        if (-not (Test-Path -LiteralPath `$TargetFile)) {
            throw "El archivo destino no se escribio correctamente."
        }
        Remove-Item -LiteralPath `$bakFile -Force -ErrorAction SilentlyContinue
        `$swapped = `$true
        Start-Process -FilePath `$TargetFile
        break
    } catch {
        `$lastErr = `$_.Exception.Message
        if ((-not (Test-Path -LiteralPath `$TargetFile)) -and (Test-Path -LiteralPath `$bakFile)) {
            try { Move-Item -LiteralPath `$bakFile -Destination `$TargetFile -Force -ErrorAction SilentlyContinue } catch {}
        }
        Start-Sleep -Milliseconds 400
    }
}
if (`$swapped) {
    if (`$WorkDir -and (Test-Path -LiteralPath `$WorkDir)) {
        Remove-Item -LiteralPath `$WorkDir -Recurse -Force -ErrorAction SilentlyContinue
    }
} else {
    try {
        [System.Windows.MessageBox]::Show(
            "No se pudo reemplazar el ejecutable portable tras 12 segundos:`n`$lastErr`n`nLa nueva version verificada quedo guardada en:`n`$NewFile",
            "SoftTech Actualizador Portable",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Warning
        ) | Out-Null
    } catch {}
}
"@
            [System.IO.File]::WriteAllText($helperScript, $helperBody, [System.Text.UTF8Encoding]::new($true))
            $hostPsExe = (Get-Process -Id $PID).Path
            $argStr = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$helperScript`" -TargetPid $HostPid -NewFile `"$tmpNew`" -TargetFile `"$HostExe`" -WorkDir `"$workDir`" -ExpectedSha256 `"$expectedNewHash`""
            Start-Process -FilePath $hostPsExe -ArgumentList $argStr -WindowStyle Hidden
            $cleanupHere = $false
            Write-Host " [OK] Reemplazo en curso. SoftTech Sovereign se reiniciará en segundos..." -ForegroundColor Green
            Start-Sleep -Seconds 1
            exit 0
        } else {
            $downloadsFolder = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
                Get-SoftTechFolder -Name "Downloads"
            } else {
                Join-Path $env:USERPROFILE "Downloads"
            }
            if (-not $downloadsFolder -or -not (Test-Path -LiteralPath $downloadsFolder)) {
                $downloadsFolder = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
                    Get-SoftTechFolder -Name "Desktop"
                } else {
                    [Environment]::GetFolderPath("Desktop")
                }
            }
            $destPath = Join-Path $downloadsFolder "SoftTech_Suite.exe"
            Move-Item -LiteralPath $tmpNew -Destination $destPath -Force
            Write-Host " [OK] Guardado en: $destPath" -ForegroundColor Green
            $launch = Read-Host "`n ¿Deseas ejecutar el archivo descargado ahora mismo? (S/N, Default: S)"
            if ([string]::IsNullOrWhiteSpace($launch) -or $launch -match '^(?i)(?:s|si|sí|y|yes)$') {
                Start-Process -FilePath $destPath
            }
        }
    } finally {
        if ($cleanupHere -and (Test-Path -LiteralPath $workDir)) {
            Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Write-Host "`n ====================================================================" -ForegroundColor Cyan
Write-Host "                         OPCIONES DE ACTUALIZACIÓN                    " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan

$exitCode = 0
$status = "OK"
$script:UpgradeAborted = $false

if ($RunMode -eq "Installed") {
    Write-Host "   [1] 🔄 Actualizar edición de Escritorio ahora (Windows Installer .msi)" -ForegroundColor Green
    Write-Host "   [2] 🌐 Abrir página oficial de Releases en el navegador" -ForegroundColor White
    Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray
    $opc = Read-Host "`n Ingrese una opción (1 / 2 / 0)"
    try {
        switch ($opc) {
            "1" { Invoke-InstalledMsiUpgrade }
            "2" { Start-Process $releaseUrl }
            default { Write-Host "`n Cerrando centinela de actualizaciones..." -ForegroundColor DarkGray }
        }
    } catch {
        $exitCode = 1
        $status = "ERROR"
        Write-Host "`n [-] Error durante la actualización: $($_.Exception.Message)" -ForegroundColor Red
    }
} elseif ($RunMode -eq "Portable") {
    $accionTxt = if ($canInPlacePortable) { "Actualizar y reemplazar esta versión Portable ahora" } else { "Descargar Edición Portable (SoftTech_Suite.exe)" }
    Write-Host "   [1] ⚡ $accionTxt" -ForegroundColor Green
    Write-Host "   [2] 🌐 Abrir página oficial de Releases en el navegador" -ForegroundColor White
    Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray
    $opc = Read-Host "`n Ingrese una opción (1 / 2 / 0)"
    try {
        switch ($opc) {
            "1" { Invoke-PortableInPlaceUpgrade }
            "2" { Start-Process $releaseUrl }
            default { Write-Host "`n Cerrando centinela de actualizaciones..." -ForegroundColor DarkGray }
        }
    } catch {
        $exitCode = 1
        $status = "ERROR"
        Write-Host "`n [-] Error durante la actualización: $($_.Exception.Message)" -ForegroundColor Red
    }
} else {
    Write-Host "   [1] ⚡ Descargar Edición Portable Standalone (SoftTech_Suite.exe)" -ForegroundColor Green
    Write-Host "   [2] 📦 Descargar e Instalar vía Windows Installer (SoftTech_Setup.msi)" -ForegroundColor Cyan
    Write-Host "   [3] 🌐 Abrir página oficial de Releases en el navegador" -ForegroundColor White
    Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray
    $opc = Read-Host "`n Ingrese una opción (1 / 2 / 3 / 0)"
    try {
        switch ($opc) {
            "1" { Invoke-PortableInPlaceUpgrade }
            "2" { Invoke-InstalledMsiUpgrade }
            "3" { Start-Process $releaseUrl }
            default { Write-Host "`n Cerrando centinela de actualizaciones..." -ForegroundColor DarkGray }
        }
    } catch {
        $exitCode = 1
        $status = "ERROR"
        Write-Host "`n [-] Error durante la actualización: $($_.Exception.Message)" -ForegroundColor Red
    }
}

if ($script:UpgradeAborted -and $exitCode -eq 0) {
    $exitCode = 2
    $status = "ABORTED"
}

Exit-Updater -ExitCode $exitCode -Status $status -Data @{
    localVersion = $currentVersion
    latestTag    = $latestTag
    isNewer      = $isNewer
    runMode      = $RunMode
}
