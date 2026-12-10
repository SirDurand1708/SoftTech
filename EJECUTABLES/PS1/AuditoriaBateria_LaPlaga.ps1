# ==============================================================================
# AUDITORIA Y SENTENCIA DE ENERGIA Y BATERIA - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "REPORTE DE SALUD DE BATERIA - EL REY EXANIME"
Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       JUICIO Y DESGASTE DE BATERIA DE LAPTOP - ARTHAS MENETHIL               " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Interrogando microcontrolador ACPI, celdas quimicas y telemetria de carga..." -ForegroundColor DarkGray
Write-Host ""

# 1. Comprobacion fisica de hardware
$bateriaWmi = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1

if (-not $bateriaWmi) {
    Write-Host "[SENTENCIA]: Este equipo es una torre de escritorio o carece de bateria reconocida." -ForegroundColor Red
    Write-Host "   Frostmourne no puede juzgar la energia de un espectro encadenado a un enchufe de pared." -ForegroundColor DarkYellow
    Write-Host ""
    Read-Host "Presiona Enter para disolver el oraculo..."
    exit
}

# 2. Telemetria en tiempo real (Win32_Battery)
Write-Host "[1/2] TELEMETRIA EN VIVO DEL SISTEMA" -ForegroundColor Yellow

$estadoCarga = switch ($bateriaWmi.BatteryStatus) {
    1 { "Descargando (Operando con bateria)" }
    2 { "Conectado a la CA (Cargando)" }
    3 { "Totalmente Cargado (Flotacion CA)" }
    4 { "Bateria Baja" }
    5 { "Bateria Critica" }
    6 { "Cargando / Descargando" }
    default { "Desconocido / CA Conectada" }
}

$quimica = switch ($bateriaWmi.Chemistry) {
    1 { "Otra" }
    2 { "Desconocida" }
    3 { "Plomo-Acido" }
    4 { "Niquel-Cadmio" }
    5 { "Niquel-Metal Hidruro" }
    6 { "Iones de Litio (Li-Ion)" }
    7 { "Polimero de Litio (Li-Po)" }
    default { "Iones de Litio" }
}

$voltajeActual = if ($bateriaWmi.DesignVoltage -and $bateriaWmi.DesignVoltage -gt 0) {
    [math]::Round($bateriaWmi.DesignVoltage / 1000, 2)
} else { "N/A" }

$fabricante = if ($bateriaWmi.Manufacturer) { $bateriaWmi.Manufacturer.Trim() } else { "Generico/OEM" }
$nombreDispositivo = if ($bateriaWmi.DeviceID) { $bateriaWmi.DeviceID.Trim() } else { "Bateria Principal" }

Write-Host "  Identificador     : $nombreDispositivo" -ForegroundColor White
Write-Host "  Fabricante Celdas : $fabricante" -ForegroundColor Cyan
Write-Host "  Tecnologia / Tipo : $quimica" -ForegroundColor Gray
Write-Host "  Voltaje de Diseno : $voltajeActual V" -ForegroundColor Gray
Write-Host "  Carga Actual      : $($bateriaWmi.EstimatedChargeRemaining)% [Nivel Reportado]" -ForegroundColor $(if ($bateriaWmi.EstimatedChargeRemaining -ge 30) { "Green" } else { "Red" })
Write-Host "  Estado Operativo  : $estadoCarga" -ForegroundColor White
Write-Host ""

# 3. Extraccion profunda de degradacion de celdas (powercfg /batteryreport)
Write-Host "[2/2] DEGRADACION Y CICLOS QUIMICOS" -ForegroundColor Yellow

$reportePath = "$env:TEMP\battery-report-plaga.html"
$null = powercfg /batteryreport /output $reportePath /duration 1 2>&1

if (Test-Path -LiteralPath $reportePath) {
    $htmlContent = Get-Content -Path $reportePath -Raw -Encoding UTF8

    # Extraer Capacidad de Fabrica (Inglés / Español)
    $designCapacity = 0
    if ($htmlContent -match '(?:DESIGN CAPACITY|Capacidad de dise.o).*?(\d[\d\s,\.]*)\s*mWh') {
        $designCapacity = [int]($matches[1] -replace '[^\d]', '')
    }

    # Extraer Capacidad a Plena Carga (Inglés / Español)
    $fullCapacity = 0
    if ($htmlContent -match '(?:FULL CHARGE CAPACITY|Capacidad de carga completa).*?(\d[\d\s,\.]*)\s*mWh') {
        $fullCapacity = [int]($matches[1] -replace '[^\d]', '')
    }

    # Extraer Conteo de Ciclos (Inglés / Español)
    $cycleCount = "No reportado por el chip"
    if ($htmlContent -match '(?:CYCLE COUNT|Recuento de ciclos).*?(\d+)') {
        $cycleCount = $matches[1]
    }

    if ($designCapacity -gt 0 -and $fullCapacity -gt 0) {
        $saludPorcentaje = [math]::Round(($fullCapacity / $designCapacity) * 100, 2)
        $desgaste = [math]::Max(0, [math]::Round(100 - $saludPorcentaje, 2))

        Write-Host ("  Capacidad Original : {0:N0} mWh (Fabrica)" -f $designCapacity) -ForegroundColor Gray
        Write-Host ("  Capacidad Retenida : {0:N0} mWh (Carga Completa Actual)" -f $fullCapacity) -ForegroundColor Gray
        Write-Host ("  Ciclos Consumidos  : {0}" -f $cycleCount) -ForegroundColor White
        Write-Host ("  Desgaste Quimico   : {0}% de perdida irreversible" -f $desgaste) -ForegroundColor Yellow

        # Sentencia de la Plaga
        if ($saludPorcentaje -ge 80) {
            Write-Host ("  Veredicto de Salud : {0}% [OPTIMA / CONDICION EXCELENTE]" -f $saludPorcentaje) -ForegroundColor Green
        } elseif ($saludPorcentaje -ge 50) {
            Write-Host ("  Veredicto de Salud : {0}% [DEGRADADA / AUTONOMIA REDUCIDA]" -f $saludPorcentaje) -ForegroundColor Yellow
        } else {
            Write-Host ("  Veredicto de Salud : {0}% [AGONIZANTE / CAMBIO OBLIGATORIO]" -f $saludPorcentaje) -ForegroundColor Red
            Write-Host ""
            Write-Host "  [ALERTA DE SEGURIDAD FISICA]:" -ForegroundColor Red
            Write-Host "  Celdas severamente degradadas corren riesgo de hinchazon (abombamiento)." -ForegroundColor DarkYellow
            Write-Host "  Verifica que el teclado, touchpad o chasis inferior no muestren deformaciones." -ForegroundColor DarkYellow
        }
    } else {
        Write-Host "  [AVISO]: El controlador ACPI no expuso las tablas mWh en el informe." -ForegroundColor DarkYellow
    }

    Write-Host ""
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor Cyan
    $abrir = Read-Host "¿Deseas desplegar el historial grafico completo en el navegador? (S/N)"
    if ($abrir -match "^[sS]") {
        Start-Process $reportePath
    } else {
        Remove-Item -LiteralPath $reportePath -Force -ErrorAction SilentlyContinue
    }
} else {
    Write-Host "Error critico: Windows denego la invocacion del informe de energia." -ForegroundColor Red
}

Write-Host ""
Write-Host "Juicio concluido. La energia del vacio ha sido calculada." -ForegroundColor Cyan
Read-Host "Presiona Enter para cerrar el oraculo..."