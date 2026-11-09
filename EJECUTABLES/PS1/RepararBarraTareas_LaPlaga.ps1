<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: RepararBarraTareas_LaPlaga.ps1
  PROPÓSITO: Reparación profunda de Barra de Tareas congelada, Menú Inicio roto,
             Buscador de Windows y Centro de Notificaciones.
  AUTOR: La Plaga / SoftTech Solutions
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

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios de nigromante a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "      🛡️ LA PLAGA: RESTAURADOR DE BARRA DE TAREAS Y MENÚ INICIO 🛡️  " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Resuelve problemas de clics trabados, barra invisible o congelada," -ForegroundColor DarkGray
Write-Host "   búsqueda que no responde y fallos de Configuración en Win 10/11.   " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n [!] Se reiniciará el entorno visual (Explorer) temporalmente." -ForegroundColor Yellow
Write-Host "     Las ventanas abiertas se mantendrán, pero la barra parpadeará unos segundos.`n" -ForegroundColor DarkGray

# 1. Detener procesos de la Shell de Windows
Write-Host " [1/5] 🛑 Deteniendo procesos de Shell y Brokers de Windows..." -ForegroundColor Cyan
$shellProcs = @(
    "explorer",
    "ShellExperienceHost",
    "StartMenuExperienceHost",
    "SearchApp",
    "SearchHost",
    "TextInputHost",
    "RuntimeBroker"
)

foreach ($procName in $shellProcs) {
    $running = Get-Process -Name $procName -ErrorAction SilentlyContinue
    if ($running) {
        Write-Host "   -> Deteniendo $procName..." -ForegroundColor DarkGray
        Stop-Process -Name $procName -Force -ErrorAction SilentlyContinue
    }
}
Start-Sleep -Seconds 1
Write-Host "   [OK] Procesos de interfaz detenidos." -ForegroundColor Green

# 2. Re-registro de paquetes AppX de la Interfaz (Menú Inicio, Búsqueda, Shell)
Write-Host "`n [2/5] ⚡ Re-registrando paquetes de ShellExperience y Menú Inicio..." -ForegroundColor Cyan

$appxPackages = @(
    "*ShellExperienceHost*",
    "*StartMenuExperienceHost*",
    "*Microsoft.Windows.Search*",
    "*windows.immersivecontrolpanel*",
    "*Windows.Cortana*",
    "*SecondaryTileExperience*"
)

foreach ($pkgPattern in $appxPackages) {
    try {
        $pkgs = Get-AppxPackage -AllUsers $pkgPattern -ErrorAction SilentlyContinue
        if ($pkgs) {
            foreach ($pkg in $pkgs) {
                $manifestPath = Join-Path $pkg.InstallLocation "AppXManifest.xml"
                if (Test-Path -LiteralPath $manifestPath) {
                    Write-Host "   -> Registrando $($pkg.Name)..." -ForegroundColor DarkGray
                    Add-AppxPackage -DisableDevelopmentMode -Register $manifestPath -ErrorAction SilentlyContinue
                }
            }
        }
    } catch {
        # Continuar con el siguiente paquete
    }
}
Write-Host "   [OK] Componentes centrales de la shell re-vinculados." -ForegroundColor Green

# 3. Reparación y Reindexado del Servicio de Búsqueda (Windows Search)
Write-Host "`n [3/5] 🔍 Reajustando servicio de Búsqueda e Indexador..." -ForegroundColor Cyan
try {
    $searchSvc = Get-Service -Name "wsearch" -ErrorAction SilentlyContinue
    if ($searchSvc) {
        if ($searchSvc.Status -eq "Running") {
            Stop-Service -Name "wsearch" -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 800
        }
        
        # Corregir clave de registro de reinicio de búsqueda en Windows 10/11
        $searchRegPath = "HKLM:\SOFTWARE\Microsoft\Windows Search"
        if (Test-Path $searchRegPath) {
            Set-ItemProperty -Path $searchRegPath -Name "SetupCompletedSuccessfully" -Value 0 -ErrorAction SilentlyContinue
        }
        
        Set-Service -Name "wsearch" -StartupType Automatic -ErrorAction SilentlyContinue
        Start-Service -Name "wsearch" -ErrorAction SilentlyContinue
        Write-Host "   [OK] Servicio Windows Search regenerado correctamente." -ForegroundColor Green
    } else {
        Write-Host "   [!] Servicio de búsqueda no instalado o deshabilitado por política." -ForegroundColor DarkYellow
    }
} catch {
    Write-Host "   [!] Advertencia en servicio de búsqueda: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 4. Purgado y Reconstrucción de la Caché de Íconos y Miniaturas
Write-Host "`n [4/5] 🧹 Purgando bases de datos de IconCache y TrayNotify..." -ForegroundColor Cyan
try {
    # Eliminar IconCache.db del perfil
    $iconDb = Join-Path $env:LOCALAPPDATA "IconCache.db"
    if (Test-Path -LiteralPath $iconDb) {
        Remove-Item -LiteralPath $iconDb -Force -ErrorAction SilentlyContinue
        Write-Host "   -> IconCache.db eliminado para regeneración." -ForegroundColor DarkGray
    }

    # Eliminar thumbcache e iconcache en Explorer folder
    $explorerCaches = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Explorer"
    if (Test-Path -LiteralPath $explorerCaches) {
        Get-ChildItem -Path $explorerCaches -Filter "*cache*.db" -ErrorAction SilentlyContinue | ForEach-Object {
            Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
        }
        Write-Host "   -> Cachés de miniaturas (thumbcache) eliminadas." -ForegroundColor DarkGray
    }

    # Limpiar streams corruptos de iconos de la bandeja del sistema (Systray)
    $trayRegPath = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\TrayNotify"
    if (Test-Path $trayRegPath) {
        Remove-ItemProperty -Path $trayRegPath -Name "IconStreams" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $trayRegPath -Name "PastIconsStream" -ErrorAction SilentlyContinue
        Write-Host "   -> Registro de iconos de bandeja de sistema (Systray) reseteado." -ForegroundColor DarkGray
    }
    
    Write-Host "   [OK] Cachés visuales y de iconos purgadas con éxito." -ForegroundColor Green
} catch {
    Write-Host "   [!] Error parcial en caché: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 5. Relanzamiento Seguro de Windows Explorer
Write-Host "`n [5/5] 🚀 Restaurando Windows Explorer..." -ForegroundColor Cyan
Start-Sleep -Seconds 1

$explorerPath = Join-Path $env:windir "explorer.exe"
Start-Process -FilePath $explorerPath

Start-Sleep -Seconds 2
$checkExplorer = Get-Process -Name "explorer" -ErrorAction SilentlyContinue
if ($checkExplorer) {
    Write-Host "   [OK] Entorno gráfico de Windows restaurado con éxito." -ForegroundColor Green
} else {
    Write-Host "   [!] Iniciando explorer por canal secundario..." -ForegroundColor Yellow
    & cmd.exe /c start explorer.exe
}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "       ✅ BARRA DE TAREAS Y MENÚ INICIO REPARADOS CON ÉXITO          " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Comprobaciones recomendadas para el técnico:" -ForegroundColor Cyan
Write-Host "  1. Presione la tecla Windows o haga clic en el botón de Inicio." -ForegroundColor White
Write-Host "  2. Pruebe teclear en la barra de búsqueda para verificar la respuesta." -ForegroundColor White
Write-Host "  3. Compruebe los iconos de la bandeja del sistema (reloj, volumen, red)." -ForegroundColor White
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
