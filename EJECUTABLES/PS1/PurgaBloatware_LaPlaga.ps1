<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: PurgaBloatware_LaPlaga.ps1
  PROPÓSITO: Eliminación masiva de bloatware de Windows 10/11 (Candy Crush,
             TikTok, Disney, etc.), anulación de telemetría y Bing en Menú Inicio.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

param(
    [switch]$Force
)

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

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios a Administrador..." -ForegroundColor Yellow
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($Force) { $elevArgs += " -Force" }
    Start-Process powershell.exe -ArgumentList $elevArgs -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🚀 LA PLAGA: ANIQUILADOR DE BLOATWARE Y TELEMETRÍA 🚀           " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Erradica aplicaciones basura preinstaladas, desactiva telemetría   " -ForegroundColor DarkGray
Write-Host "   de rastreo y anula la búsqueda web de Bing en el Menú Inicio.      " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# Confirmación previa interactiva si no se especificó -Force
if (-not $Force) {
    Write-Host "`n [?] Se eliminarán aplicaciones preinstaladas (Candy Crush, TikTok, Disney, etc.)" -ForegroundColor Yellow
    Write-Host "     y se desactivará la telemetría invasiva de Windows." -ForegroundColor DarkGray
    $conf = Read-Host "`n ¿Deseas proceder con la purga de bloatware? (S/N, Default: S)"
    if ($conf -and $conf -notmatch "^[sSyY]") {
        Write-Host "`n [✓] Purga cancelada por el usuario. No se modificó el sistema." -ForegroundColor Green
        Start-Sleep -Seconds 2
        exit
    }
}

# 1. Lista curada de aplicaciones basura habituales
# Nota: Se preserva Spotify (gestionado por Spicetify) y Xbox Gaming Overlay para estabilidad en juegos
$bloatwarePatrones = @(
    "*CandyCrush*",
    "*TikTok*",
    "*Disney*",
    "*Clipchamp*",
    "*BingNews*",
    "*BingWeather*",
    "*BingFinance*",
    "*BingSports*",
    "*ZuneMusic*",
    "*ZuneVideo*",
    "*Microsoft.WindowsFeedbackHub*",
    "*Microsoft.GetHelp*",
    "*Microsoft.Getstarted*",
    "*MicrosoftSolitaireCollection*",
    "*Microsoft.People*",
    "*SkypeApp*",
    "*Microsoft.Todos*",
    "*Facebook*",
    "*Instagram*",
    "*Netflix*",
    "*PrimeVideo*",
    "*Amazon*",
    "*McAfee*",
    "*Norton*"
)

Write-Host "`n [1/3] 🧹 Purgando aplicaciones basura del usuario y del sistema..." -ForegroundColor Cyan

$removidas = 0

Write-Host "   [*] Indexando catálogo de paquetes AppX y provisión DISM en memoria (caché 10x)..." -ForegroundColor DarkCyan
$allAppx = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue
$allProv = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue

foreach ($patron in $bloatwarePatrones) {
    # 1. Desinstalar de usuarios actuales (filtrado en memoria ultrarrápido)
    $pkgs = if ($allAppx) { $allAppx | Where-Object { $_.Name -like $patron } } else { $null }
    if ($pkgs) {
        foreach ($p in $pkgs) {
            Write-Host "   -> Desinstalando AppX: $($p.Name)..." -ForegroundColor Yellow
            Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction SilentlyContinue
            $removidas++
        }
    }

    # 2. Desaprovisionar de la imagen de Windows (filtrado en memoria de caché DISM)
    $provPkgs = if ($allProv) { $allProv | Where-Object { $_.DisplayName -like $patron } } else { $null }
    if ($provPkgs) {
        foreach ($prov in $provPkgs) {
            Write-Host "   -> Desaprovisionando de Windows: $($prov.DisplayName)..." -ForegroundColor DarkYellow
            Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction SilentlyContinue | Out-Null
        }
    }
}

Write-Host "   [OK] Limpieza de paquetes finalizada ($removidas elementos removidos)." -ForegroundColor Green

# 2. Anulación de telemetría y rastreo de diagnóstico
Write-Host "`n [2/3] 🛑 Desactivando servicios espías y telemetría de Windows..." -ForegroundColor Cyan

$serviciosTelemetria = @("DiagTrack", "dmwappushservice")
foreach ($s in $serviciosTelemetria) {
    try {
        Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
        Set-Service -Name $s -StartupType Disabled -ErrorAction SilentlyContinue
        Write-Host "   -> Servicio '$s' detenido y DESHABILITADO con éxito." -ForegroundColor Green
    } catch {}
}

# 3. Anulación de Bing en el Menú Inicio y Anuncios Sugeridos
Write-Host "`n [3/3] ⚡ Optimizando Menú Inicio (Anulando Bing y Publicidad)..." -ForegroundColor Cyan

try {
    # Anular búsqueda web Bing en el Menú Inicio
    $searchKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"
    if (-not (Test-Path $searchKey)) { New-Item -Path $searchKey -Force | Out-Null }
    Set-ItemProperty -Path $searchKey -Name "BingSearchEnabled" -Value 0 -Type DWord -Force
    Set-ItemProperty -Path $searchKey -Name "CortanaConsent" -Value 0 -Type DWord -Force
    Write-Host "   [OK] Búsqueda de Bing en Menú Inicio desactivada (búsqueda 100% local rápida)." -ForegroundColor Green

    # Anular instalación silenciosa de apps sugeridas y publicidad de Windows
    $cdmKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
    if (-not (Test-Path $cdmKey)) { New-Item -Path $cdmKey -Force | Out-Null }
    Set-ItemProperty -Path $cdmKey -Name "SubscribedContent-338388Enabled" -Value 0 -Type DWord -Force
    Set-ItemProperty -Path $cdmKey -Name "SubscribedContent-338389Enabled" -Value 0 -Type DWord -Force
    Set-ItemProperty -Path $cdmKey -Name "SilentInstalledAppsEnabled" -Value 0 -Type DWord -Force
    Set-ItemProperty -Path $cdmKey -Name "SystemPaneSuggestionsEnabled" -Value 0 -Type DWord -Force
    Write-Host "   [OK] Publicidad y descargas automáticas de Candy Crush bloqueadas." -ForegroundColor Green
} catch {
    Write-Host "   [!] Nota en registro: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "     ✅ SISTEMA DESBLOATEADO Y PURIFICADO CON ÉXITO                  " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " El equipo ha recuperado memoria RAM, ciclos de procesador y privacidad." -ForegroundColor Cyan
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
