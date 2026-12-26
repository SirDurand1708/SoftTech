<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: Actualizador_LaPlaga.ps1
  PROPÓSITO: Centinela de Actualizaciones Dual:
             - Modo Escritorio (Instalado): actualiza vía Windows Installer (.msi)
             - Modo Portable: descarga solo SoftTech_Suite.exe y reemplaza in-place
  AUTOR: La Plaga / SoftTech Solutions // SirDurand1708
================================================================================
#>
param(
    [string]$RunMode = "",
    [string]$HostExe = "",
    [int]$HostPid = 0
)

try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        } catch {}
    }
} catch {}

$scriptRoot = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    ""
}
$currentVersion = "v4.5.0"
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
        } catch {}
    }
}

$repoOwner = "SirDurand1708"
$repoName = "SoftTech"
$apiUrl = "https://api.github.com/repos/$repoOwner/$repoName/releases/latest"
$expectedThumb = "E13C760131EA3DE19F7182AF5582148ABCA3211E"

$Host.UI.RawUI.WindowTitle = "SOFTTECH // CENTINELA DE ACTUALIZACIONES SOBERANAS"
Clear-Host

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

$canInPlacePortable = ($RunMode -eq "Portable" -and $HostExe -and ($HostExe -match '\.exe$') -and ($HostExe -notmatch '\\(powershell|pwsh)\.exe$') -and (Test-Path -LiteralPath $HostExe))
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🔄 LA PLAGA: CENTINELA DE ACTUALIZACIONES & SINCRONIZACIÓN 🔄   " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Consulta oficial de releases en GitHub para verificar novedades,   " -ForegroundColor DarkGray
Write-Host "   parches del kernel y actualizar según tu edición instalada.       " -ForegroundColor DarkGray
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
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
    try { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]12288 } catch {}
    $headers = @{ "User-Agent" = "SoftTech-Sovereign-Updater" }
    if ($ghToken) { $headers["Authorization"] = "Bearer $ghToken" }
    $release = Invoke-RestMethod -Uri $apiUrl -Headers $headers -TimeoutSec 10 -ErrorAction Stop
} catch {
    $apiErr = $_.Exception.Message
    $ghCmd = Get-Command gh.exe -ErrorAction SilentlyContinue
    if ($ghCmd) {
        try {
            $ghJson = & $ghCmd.Source api "repos/$repoOwner/$repoName/releases/latest" 2>$null
            if ($LASTEXITCODE -eq 0 -and $ghJson) {
                $release = $ghJson | ConvertFrom-Json
                $script:UseGhCli = $true
            }
        } catch {}
    }
    if (-not $release) {
        Write-Host ""
        Write-Host " [-] Advertencia de Conexión: No se pudo consultar el release en GitHub." -ForegroundColor Red
        Write-Host "     Detalle API: $apiErr" -ForegroundColor DarkYellow
        if ($apiErr -match "403|404") {
            Write-Host "     NOTA: Si el repositorio '$repoOwner/$repoName' es PRIVADO, GitHub devuelve 403/404 sin autenticacion." -ForegroundColor Yellow
            Write-Host "     Solucion: Haz el repositorio publico en GitHub o inicia sesion en este equipo con 'gh auth login'." -ForegroundColor Cyan
        }
        Write-Host "     URL Releases: https://github.com/$repoOwner/$repoName/releases" -ForegroundColor Gray
        Write-Host ""
        if (-not [Console]::IsInputRedirected) { Read-Host " Presiona Enter para continuar..." }
        exit
    }
}

$latestTag = if ($release.tag_name) { $release.tag_name.Trim() } else { $currentVersion }
$releaseTitle = if ($release.name) { $release.name } else { "SoftTech Sovereign Release" }
$releaseUrl = if ($release.html_url) { $release.html_url } else { "https://github.com/$repoOwner/$repoName/releases" }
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

function Get-VerifiedAsset {
    param (
        [string]$Url,
        [string]$FileName,
        [string]$DestPath
    )

    Write-Host "`n [*] Descargando $FileName..." -ForegroundColor Cyan
    Write-Host "     Destino: $DestPath" -ForegroundColor DarkGray

    if ($script:UseGhCli) {
        $ghCmd = Get-Command gh.exe -ErrorAction Stop
        $destDir = Split-Path -Parent $DestPath
        & $ghCmd.Source release download $latestTag --repo "$repoOwner/$repoName" --pattern $FileName --dir $destDir --clobber
        $dlOrig = Join-Path $destDir $FileName
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dlOrig)) {
            throw "gh release download retorno codigo $LASTEXITCODE."
        }
        if ($dlOrig -ne $DestPath) {
            Move-Item -LiteralPath $dlOrig -Destination $DestPath -Force
        }
    } else {
        $wc = New-Object System.Net.WebClient
        try {
            $wc.Headers.Add("User-Agent", "SoftTech-Downloader")
            # No reenviar Authorization a browser_download_url para evitar fuga de token en redirecciones CDN
            $wc.DownloadFile($Url, $DestPath)
        } finally {
            $wc.Dispose()
        }
    }

    $sizeMB = [math]::Round((Get-Item -LiteralPath $DestPath).Length / 1MB, 2)
    Write-Host " [OK] Descarga completada con éxito ($sizeMB MB)." -ForegroundColor Green

    $sig = Get-AuthenticodeSignature -FilePath $DestPath -ErrorAction SilentlyContinue
    $validStates = @("Valid", "UnknownError")
    if (-not $sig -or ($validStates -notcontains $sig.Status) -or -not $sig.SignerCertificate -or ($sig.SignerCertificate.Thumbprint -ne $expectedThumb)) {
        Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
        throw "El binario descargado no supera la verificacion Authenticode ($($sig.Status)). Ejecucion abortada."
    }
    Write-Host " [OK] Firma Authenticode verificada ($($sig.SignerCertificate.Thumbprint))." -ForegroundColor DarkCyan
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
        $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -RunMode Installed -HostExe `"$HostExe`" -HostPid $HostPid"
        Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
        exit 0
    }

    if ($msiAsset) {
        $msiUrl = $msiAsset.browser_download_url
        $msiName = $msiAsset.name
        $tmpMsi = Join-Path $env:TEMP "SoftTech_Setup_$latestTag.msi"
        Get-VerifiedAsset -Url $msiUrl -FileName $msiName -DestPath $tmpMsi

        Write-Host "`n [*] Cerrando instancias activas de SoftTech para actualizar sin bloqueos..." -ForegroundColor Yellow
        Get-Process -Name "SoftTech_Suite", "Purificador_Descargas" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 800

        Write-Host " [*] Ejecutando Windows Installer (msiexec /i)..." -ForegroundColor Cyan
        $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$tmpMsi`" /qb" -Wait -PassThru
        Remove-Item -LiteralPath $tmpMsi -Force -ErrorAction SilentlyContinue

        $installedExe = Get-InstalledSuiteExePath
        if ($proc.ExitCode -eq 0) {
            Write-Host " [OK] Actualización vía Windows Installer completada." -ForegroundColor Green
            if ($installedExe) { Start-Process -FilePath $installedExe }
        } elseif ($proc.ExitCode -eq 3010) {
            Write-Host " [!] Actualización completada (código 3010: se recomienda reiniciar Windows)." -ForegroundColor Yellow
            if ($installedExe) { Start-Process -FilePath $installedExe }
        } elseif ($proc.ExitCode -eq 1602) {
            Write-Host " [!] Actualización cancelada por el usuario." -ForegroundColor Yellow
            if ($installedExe) { Start-Process -FilePath $installedExe }
        } else {
            Write-Host " [-] Windows Installer finalizó con código $($proc.ExitCode)." -ForegroundColor Red
        }
    } elseif ($setupExeAsset) {
        Write-Host "`n [!] Este release aún no incluye .msi; usando instalador EXE de respaldo..." -ForegroundColor Yellow
        $tmpExe = Join-Path $env:TEMP $setupExeAsset.name
        Get-VerifiedAsset -Url $setupExeAsset.browser_download_url -FileName $setupExeAsset.name -DestPath $tmpExe
        Start-Process -FilePath $tmpExe -Verb RunAs -Wait
        Remove-Item -LiteralPath $tmpExe -Force -ErrorAction SilentlyContinue
    } else {
        throw "No se encontró instalador en el release $latestTag."
    }
}

function Invoke-PortableInPlaceUpgrade {
    $assetName = if ($portableAsset) { $portableAsset.name } else { "SoftTech_Suite.exe" }
    $downUrl = if ($portableAsset) { $portableAsset.browser_download_url } else { "https://github.com/$repoOwner/$repoName/releases/download/$latestTag/SoftTech_Suite.exe" }
    $tmpNew = Join-Path $env:TEMP "SoftTech_Suite_Update_$latestTag.exe"
    Get-VerifiedAsset -Url $downUrl -FileName $assetName -DestPath $tmpNew

    if ($canInPlacePortable) {
        Write-Host "`n [*] Preparando reemplazo seguro de versión portable..." -ForegroundColor Cyan
        Write-Host "     Objetivo: $HostExe" -ForegroundColor DarkGray
        $helperScript = Join-Path $env:TEMP "SoftTech_PortableSwap.ps1"
        $helperBody = @"
param([int]`$TargetPid, [string]`$NewFile, [string]`$TargetFile)
Add-Type -AssemblyName PresentationFramework -ErrorAction SilentlyContinue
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
        Remove-Item -LiteralPath `$NewFile -Force -ErrorAction SilentlyContinue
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
if (-not `$swapped) {
    try {
        [System.Windows.MessageBox]::Show(
            "No se pudo reemplazar el ejecutable portable tras 12 segundos:`n`$lastErr`n`nLa nueva version verificada quedo guardada en:`n`$NewFile",
            "SoftTech Actualizador Portable",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Warning
        ) | Out-Null
    } catch {}
}
Remove-Item -LiteralPath `$PSCommandPath -Force -ErrorAction SilentlyContinue
"@
        [System.IO.File]::WriteAllText($helperScript, $helperBody, [System.Text.UTF8Encoding]::new($false))
        $argStr = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$helperScript`" -TargetPid $HostPid -NewFile `"$tmpNew`" -TargetFile `"$HostExe`""
        Start-Process -FilePath "powershell.exe" -ArgumentList $argStr -WindowStyle Hidden
        Write-Host " [OK] Reemplazo en curso. SoftTech Sovereign se reiniciará en segundos..." -ForegroundColor Green
        Start-Sleep -Seconds 1
        exit 0
    } else {
        $downloadsFolder = Join-Path $env:USERPROFILE "Downloads"
        if (-not (Test-Path $downloadsFolder)) { $downloadsFolder = [Environment]::GetFolderPath("Desktop") }
        $destPath = Join-Path $downloadsFolder "SoftTech_Suite.exe"
        Move-Item -LiteralPath $tmpNew -Destination $destPath -Force
        Write-Host " [OK] Guardado en: $destPath" -ForegroundColor Green
        $launch = if (-not [Console]::IsInputRedirected) { Read-Host "`n ¿Deseas ejecutar el archivo descargado ahora mismo? (S/N, Default: S)" } else { "N" }
        if ([string]::IsNullOrWhiteSpace($launch) -or $launch -match '^[sSyY]') {
            Start-Process -FilePath $destPath
        }
    }
}

Write-Host "`n ====================================================================" -ForegroundColor Cyan
Write-Host "                         OPCIONES DE ACTUALIZACIÓN                    " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan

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
        Write-Host "`n [-] Error durante la actualización: $($_.Exception.Message)" -ForegroundColor Red
    }
}

if (-not [Console]::IsInputRedirected) {
    Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}
