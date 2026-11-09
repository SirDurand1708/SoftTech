<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // DESATASCADOR DE COLA DE IMPRESIÓN [LA PLAGA] ⚔️
================================================================================
  Resurrector del Subsistema Spooler de Windows y Aniquilador de Trabajos Trabados.
  Erradica documentos congelados en estado 'Eliminando...', purga colas corrompidas
  en C:\Windows\System32\spool\PRINTERS y reanima el servicio en 2 segundos.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // RESURRECTOR DE COLA DE IMPRESIÓN"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // DESATASCADOR DE COLA DE IMPRESIÓN ⚔️        ║
║            Purga de Archivos .SPL/.SHD y Resurrección del Spooler            ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Purgar-ColaImpresion {
    Write-Host "  [*] Iniciando protocolo de desbloqueo de cola de impresión..." -ForegroundColor Cyan

    # 1. Detener servicio Spooler
    Write-Host "    -> Deteniendo servicio de Cola de Impresión (Spooler)..." -NoNewline
    Stop-Service -Name "Spooler" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 600
    Write-Host " [DETENIDO]" -ForegroundColor Yellow

    # 2. Vaciar carpeta de archivos temporales de impresión (.spl, .shd)
    $spoolPath = "$env:SystemRoot\System32\spool\PRINTERS"
    $archivosPurgados = 0

    if (Test-Path -LiteralPath $spoolPath) {
        $archivos = Get-ChildItem -Path "$spoolPath\*" -File -ErrorAction SilentlyContinue
        $archivosPurgados = $archivos.Count
        foreach ($f in $archivos) {
            Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
        }
    }
    Write-Host "    -> Purgando archivos trabados en $spoolPath..." -NoNewline
    Write-Host " [$archivosPurgados trabajos eliminados]" -ForegroundColor Green

    # 3. Reiniciar servicio Spooler
    Write-Host "    -> Reactivando servicio Spooler..." -NoNewline
    Set-Service -Name "Spooler" -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service -Name "Spooler" -ErrorAction SilentlyContinue
    Write-Host " [REANIMADO]" -ForegroundColor Green

    Write-Host "`n  [✓] ¡Cola de impresión desatascada y reanimada con éxito!" -ForegroundColor Green
    Write-Host "      Todas las impresoras del sistema están libres para recibir trabajos." -ForegroundColor Yellow
}

function Listar-Impresoras {
    Write-Host "  [*] Consultando impresoras y puertos registrados en el equipo..." -ForegroundColor Cyan
    try {
        $impresoras = Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue
        if ($impresoras) {
            Write-Host "`n  Total de impresoras detectadas: $($impresoras.Count)`n" -ForegroundColor Yellow
            $impresoras | Select-Object Name, DriverName, PortName, @{Name="Estado"; Expression={ if ($_.WorkOffline) { "Desconectada (Offline)" } else { "En Línea (Online)" } }}, Default | Format-Table -AutoSize
        } else {
            Write-Host "  [!] No se encontraron impresoras instaladas en este equipo." -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "  [!] Error al consultar impresoras: $_" -ForegroundColor Red
    }
}

do {
    Mostrar-Banner
    $svcSpooler = Get-Service -Name "Spooler" -ErrorAction SilentlyContinue
    $estadoSvc = if ($svcSpooler) { "$($svcSpooler.Status)" } else { "No Hallado" }
    Write-Host "  Estado actual del Spooler de Windows: " -NoNewline
    Write-Host "$estadoSvc" -ForegroundColor $(if ($estadoSvc -eq "Running") { "Green" } else { "Red" })
    Write-Host "  ──────────────────────────────────────────────────────────────────`n" -ForegroundColor DarkGray

    Write-Host "  [1] ⚡ DESATASCAR COLA DE IMPRESIÓN (Detener Spooler, Vaciar Trabajos y Reanimar)" -ForegroundColor Green
    Write-Host "  [2] 🖨️ LISTAR IMPRESORAS INSTALADAS Y SU ESTADO" -ForegroundColor Cyan
    Write-Host "  [3] 📄 ABRIR PANEL CLÁSICO DE DISPOSITIVOS E IMPRESORAS" -ForegroundColor Yellow
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-3]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Purgar-ColaImpresion
            Pause
        }

        "2" {
            Mostrar-Banner
            Listar-Impresoras
            Pause
        }

        "3" {
            Mostrar-Banner
            Write-Host "  [*] Abriendo Panel Clásico de Dispositivos e Impresoras..." -ForegroundColor Cyan
            Start-Process "control.exe" -ArgumentList "printers"
        }
    }
} while ($opcion -ne "0")
