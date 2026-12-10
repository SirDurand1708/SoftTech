<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: Actualizador_LaPlaga.ps1
  PROPÓSITO: Centinela de Actualizaciones: verifica si existe una versión más
             reciente en GitHub Releases y permite descargarla en 1 solo clic.
  AUTOR: La Plaga / SoftTech Solutions // SirDurand1708
================================================================================
#>

# Forzar consola UTF-8
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            if ([System.Console]::Title) {
                [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            }
        } catch {}
    }
} catch {}

$currentVersion = "v4.3.1"
$repoOwner = "SirDurand1708"
$repoName = "SoftTech"
$apiUrl = "https://api.github.com/repos/$repoOwner/$repoName/releases/latest"

$Host.UI.RawUI.WindowTitle = "SOFTTECH // CENTINELA DE ACTUALIZACIONES SOBERANAS"
Clear-Host

Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🔄 LA PLAGA: CENTINELA DE ACTUALIZACIONES & SINCRONIZACIÓN 🔄   " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Consulta oficial de releases en GitHub para verificar novedades,   " -ForegroundColor DarkGray
Write-Host "   parches del kernel y descargar la edición más reciente.           " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host ""
Write-Host " [*] Versión local en ejecución: $currentVersion" -ForegroundColor White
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
        Read-Host " Presiona Enter para continuar..."
        exit
    }
}

$latestTag = if ($release.tag_name) { $release.tag_name.Trim() } else { "v4.1.0" }
$releaseTitle = if ($release.name) { $release.name } else { "SoftTech Sovereign Release" }
$releaseUrl = if ($release.html_url) { $release.html_url } else { "https://github.com/$repoOwner/$repoName/releases" }
$releaseBody = if ($release.body) { $release.body.Trim() } else { "Sin notas de versión disponibles." }

# Localizar assets descargables
$portableAsset = $release.assets | Where-Object { $_.name -match "SoftTech_Suite.*\.exe$" } | Select-Object -First 1
$setupAsset    = $release.assets | Where-Object { $_.name -match "SoftTech_Setup.*\.exe$" } | Select-Object -First 1

# Comparación de versión
$isNewer = $false
try {
    $cleanLocal = [version]($currentVersion -replace '^v', '')
    $cleanRemote = [version]($latestTag -replace '^v', '')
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

Write-Host "`n ====================================================================" -ForegroundColor Cyan
Write-Host "                         OPCIONES DE DESCARGA                         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   [1] ⚡ Descargar Edición Portable Standalone (SoftTech_Suite.exe)" -ForegroundColor Green
Write-Host "   [2] 📦 Descargar Instalador Oficial para Windows (SoftTech_Setup.exe)" -ForegroundColor Cyan
Write-Host "   [3] 🌐 Abrir página oficial de Releases en el navegador" -ForegroundColor White
Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray

$opc = Read-Host "`n Ingrese una opción (1 / 2 / 3 / 0)"

function Download-Asset {
    param (
        [string]$Url,
        [string]$FileName
    )
    
    $downloadsFolder = Join-Path $env:USERPROFILE "Downloads"
    if (-not (Test-Path $downloadsFolder)) { $downloadsFolder = [Environment]::GetFolderPath("Desktop") }
    $destPath = Join-Path $downloadsFolder $FileName
    
    Write-Host "`n [*] Descargando $FileName..." -ForegroundColor Cyan
    Write-Host "     Destino: $destPath" -ForegroundColor DarkGray
    
    try {
        if ($script:UseGhCli) {
            $ghCmd = Get-Command gh.exe -ErrorAction Stop
            & $ghCmd.Source release download $latestTag --repo "$repoOwner/$repoName" --pattern $FileName --dir $downloadsFolder --clobber
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $destPath)) {
                throw "gh release download retorno codigo $LASTEXITCODE."
            }
        } else {
            $wc = New-Object System.Net.WebClient
            $wc.Headers.Add("User-Agent", "SoftTech-Downloader")
            if ($ghToken) { $wc.Headers.Add("Authorization", "Bearer $ghToken") }
            $wc.DownloadFile($Url, $destPath)
        }
        
        $sizeMB = [math]::Round((Get-Item $destPath).Length / 1MB, 2)
        Write-Host "`n [OK] Descarga completada con éxito ($sizeMB MB)." -ForegroundColor Green

        $sig = Get-AuthenticodeSignature -FilePath $destPath -ErrorAction SilentlyContinue
        $validStates = @("Valid", "UnknownError")
        $expectedThumb = "E13C760131EA3DE19F7182AF5582148ABCA3211E"
        if (-not $sig -or ($validStates -notcontains $sig.Status) -or -not $sig.SignerCertificate -or ($sig.SignerCertificate.Thumbprint -ne $expectedThumb)) {
            Write-Host " [ALERTA DE SEGURIDAD]: El binario descargado no supera la verificacion Authenticode ($($sig.Status)). Ejecucion abortada." -ForegroundColor Red
            Remove-Item -LiteralPath $destPath -Force -ErrorAction SilentlyContinue
            return
        }
        Write-Host " [OK] Firma Authenticode verificada ($($sig.SignerCertificate.Thumbprint))." -ForegroundColor DarkCyan

        $launch = Read-Host "`n ¿Deseas ejecutar el archivo descargado ahora mismo? (S/N, Default: S)"
        if ([string]::IsNullOrWhiteSpace($launch) -or $launch -match '^[sSyY]') {
            Start-Process -FilePath $destPath
        }
    } catch {
        Write-Host "`n [-] Error durante la descarga: $($_.Exception.Message)" -ForegroundColor Red
    }
}

switch ($opc) {
    "1" {
        $downUrl = if ($portableAsset) { $portableAsset.browser_download_url } else { "https://github.com/$repoOwner/$repoName/releases/download/$latestTag/SoftTech_Suite.exe" }
        Download-Asset -Url $downUrl -FileName "SoftTech_Suite.exe"
    }
    "2" {
        $downUrl = if ($setupAsset) { $setupAsset.browser_download_url } else { "https://github.com/$repoOwner/$repoName/releases/download/$latestTag/SoftTech_Setup.exe" }
        Download-Asset -Url $downUrl -FileName "SoftTech_Setup.exe"
    }
    "3" {
        Start-Process $releaseUrl
    }
    default {
        Write-Host "`n Cerrando centinela de actualizaciones..." -ForegroundColor DarkGray
    }
}

if (-not [Console]::IsInputRedirected) {
    Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}
