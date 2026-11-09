<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // CONGELADOR DE WINDOWS UPDATE [LA PLAGA] ⚔️
================================================================================
  Módulo de Control Absoluto de Actualizaciones Forzadas de Windows.
  Pausa Windows Update hasta el año 2099, bloquea reinicios sorpresivos en plena
  jornada de trabajo y anula la sobreescritura de drivers de video/impresoras.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // CONGELADOR DE WINDOWS UPDATE"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // CONGELADOR DE WINDOWS UPDATE ⚔️             ║
║            Inmunización contra Reinicios Forzados y Updates Intrusivos       ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Obtener-EstadoUpdate {
    $auPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    $uxPath = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
    $drvPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"

    $noAuto = (Get-ItemProperty -Path $auPath -Name "NoAutoUpdate" -ErrorAction SilentlyContinue).NoAutoUpdate
    $pauseEnd = (Get-ItemProperty -Path $uxPath -Name "PauseUpdatesExpiryTime" -ErrorAction SilentlyContinue).PauseUpdatesExpiryTime
    $exclDrv = (Get-ItemProperty -Path $drvPath -Name "ExcludeWUDriversInQualityUpdate" -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
    $svc = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue

    $estado = "DESCONOCIDO / POR DEFECTO"
    if ($noAuto -eq 1 -or ($pauseEnd -and $pauseEnd -like "*2099*")) {
        $estado = "🧊 TOTALMENTE CONGELADO (Hasta 2099)"
    } elseif ($pauseEnd) {
        $estado = "⏸️ PAUSADO TEMPORALMENTE (Hasta $pauseEnd)"
    } else {
        $estado = "▶️ ACTIVO / NORMAL (Windows actualiza automáticamente)"
    }

    return [PSCustomObject]@{
        EstadoTexto    = $estado
        ServicioEstado = if ($svc) { "$($svc.Status) ($($svc.StartType))" } else { "No encontrado" }
        BloqueoDrivers = if ($exclDrv -eq 1) { "ACTIVADO (Drivers protegidos)" } else { "Desactivado (Windows puede cambiar drivers)" }
        PausaExpiracion = if ($pauseEnd) { $pauseEnd } else { "Ninguna" }
    }
}

function Congelar-Totalmente {
    Write-Host "  [*] Aplicando directivas de congelación profunda hasta 2099..." -ForegroundColor Cyan

    $paths = @(
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate",
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU",
        "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
    )
    foreach ($p in $paths) {
        if (-not (Test-Path -LiteralPath $p)) {
            New-Item -Path $p -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }

    # Directivas de Políticas AU
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" -Name "NoAutoUpdate" -Value 1 -Type DWord -Force
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" -Name "AUOptions" -Value 2 -Type DWord -Force # Solo notificar
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" -Name "ExcludeWUDriversInQualityUpdate" -Value 1 -Type DWord -Force

    # Pausa de Actualizaciones UX hasta el año 2099
    $startTime = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssZ")
    $endTime   = "2099-12-31T23:59:59Z"

    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" -Name "PauseFeatureUpdatesStartTime" -Value $startTime -Type String -Force
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" -Name "PauseFeatureUpdatesEndTime" -Value $endTime -Type String -Force
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" -Name "PauseQualityUpdatesStartTime" -Value $startTime -Type String -Force
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" -Name "PauseQualityUpdatesEndTime" -Value $endTime -Type String -Force
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" -Name "PauseUpdatesExpiryTime" -Value $endTime -Type String -Force

    # Desactivar servicio wuauserv de fondo
    Stop-Service -Name "wuauserv" -Force -ErrorAction SilentlyContinue
    Set-Service -Name "wuauserv" -StartupType Disabled -ErrorAction SilentlyContinue

    Write-Host "  [✓] ¡Windows Update congelado exitosamente hasta el año 2099!" -ForegroundColor Green
    Write-Host "      Cero reinicios sorpresivos. Cero sobreescritura de drivers." -ForegroundColor Yellow
}

function Descongelar-Restaurar {
    Write-Host "  [*] Descongelando Windows Update y restaurando valores estándar..." -ForegroundColor Cyan

    # Limpiar fechas de pausa
    $uxPath = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
    $propiedadesPausa = @("PauseFeatureUpdatesStartTime", "PauseFeatureUpdatesEndTime", "PauseQualityUpdatesStartTime", "PauseQualityUpdatesEndTime", "PauseUpdatesExpiryTime")
    foreach ($pr in $propiedadesPausa) {
        Remove-ItemProperty -Path $uxPath -Name $pr -ErrorAction SilentlyContinue
    }

    # Restaurar políticas AU
    $auPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    Set-ItemProperty -Path $auPath -Name "NoAutoUpdate" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path $auPath -Name "AUOptions" -ErrorAction SilentlyContinue

    # Reactivar servicio
    Set-Service -Name "wuauserv" -StartupType Manual -ErrorAction SilentlyContinue
    Start-Service -Name "wuauserv" -ErrorAction SilentlyContinue

    Write-Host "  [✓] Windows Update descongelado. El servicio vuelve a su estado normal." -ForegroundColor Green
}

function Bloquear-SoloDrivers {
    Write-Host "  [*] Configurando protección exclusiva contra reemplazo de drivers..." -ForegroundColor Cyan

    $drvPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
    if (-not (Test-Path -LiteralPath $drvPath)) {
        New-Item -Path $drvPath -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Set-ItemProperty -Path $drvPath -Name "ExcludeWUDriversInQualityUpdate" -Value 1 -Type DWord -Force

    # Desactivar descarga de drivers en propiedades de hardware
    $srchPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching"
    if (Test-Path -LiteralPath $srchPath) {
        Set-ItemProperty -Path $srchPath -Name "SearchOrderConfig" -Value 0 -Type DWord -Force
    }

    Write-Host "  [✓] Bloqueo de drivers activado." -ForegroundColor Green
    Write-Host "      Windows Update instalará parches de seguridad pero NO tocará tus drivers de GPU o impresoras." -ForegroundColor Yellow
}

do {
    Mostrar-Banner
    $estadoActual = Obtener-EstadoUpdate
    Write-Host "  ╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor DarkCyan
    Write-Host "  ║                ESTADO ACTUAL DE WINDOWS UPDATE                 ║" -ForegroundColor DarkCyan
    Write-Host "  ╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor DarkCyan
    Write-Host "    Estado Global      : $($estadoActual.EstadoTexto)" -ForegroundColor White
    Write-Host "    Servicio wuauserv  : $($estadoActual.ServicioEstado)" -ForegroundColor Gray
    Write-Host "    Protección Drivers : $($estadoActual.BloqueoDrivers)" -ForegroundColor Gray
    Write-Host "    Fecha Límite Pausa : $($estadoActual.PausaExpiracion)" -ForegroundColor Yellow
    Write-Host "  ──────────────────────────────────────────────────────────────────`n" -ForegroundColor DarkGray

    Write-Host "  [1] 🧊 CONGELAR WINDOWS UPDATE (Pausar hasta el año 2099)" -ForegroundColor Cyan
    Write-Host "  [2] 🔥 DESCONGELAR WINDOWS UPDATE (Restaurar comportamiento normal)" -ForegroundColor Green
    Write-Host "  [3] 🛡️ BLOQUEAR SOLO DRIVERS (Permitir seguridad pero proteger GPU/WiFi)" -ForegroundColor Yellow
    Write-Host "  [4] 🔄 Refrescar Estado en Pantalla" -ForegroundColor Magenta
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-4]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Congelar-Totalmente
            Pause
        }
        "2" {
            Mostrar-Banner
            Descongelar-Restaurar
            Pause
        }
        "3" {
            Mostrar-Banner
            Bloquear-SoloDrivers
            Pause
        }
        "4" {
            # Refresca en la siguiente iteración
        }
    }
} while ($opcion -ne "0")
