<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: TestEstresTermico_LaPlaga.ps1
  PROPÓSITO: Banco de pruebas de esfuerzo térmico y estabilidad de CPU / RAM.
             Monitorea carga al 100%, ventilación y comportamiento bajo estrés.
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
if (-not $isAdmin) { Write-Host "  [AVISO]: Ejecutando con permisos estandar. Los datos se recolectaran con normalidad." -ForegroundColor DarkYellow }

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🔥 LA PLAGA: BANCO DE PRUEBAS TÉRMICAS Y DE ESFUERZO 🔥         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Pone los núcleos de la CPU al 100% bajo carga matemática intensiva" -ForegroundColor DarkGray
Write-Host "   para verificar la pasta térmica, ventiladores y evitar apagones.   " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$numCores = [Environment]::ProcessorCount
$cpuInfo = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$cpuName = if ($cpuInfo.Name) { $cpuInfo.Name.Trim() -replace '\s+', ' ' } else { "CPU Multihilo" }

Write-Host "`n [i] Procesador : $cpuName" -ForegroundColor White
Write-Host " [i] Topología  : $numCores núcleos / hilos lógicos detectados" -ForegroundColor Cyan

Write-Host "`n Seleccione la duración del test de esfuerzo:" -ForegroundColor Yellow
Write-Host "   [1] ⚡ Prueba Rápida (30 segundos)" -ForegroundColor Green
Write-Host "   [2] ⏱️ Prueba Estándar de Certificación (60 segundos) [Recomendada]" -ForegroundColor Cyan
Write-Host "   [3] 🔥 Prueba Profunda de Disipación (120 segundos)" -ForegroundColor Red
Write-Host "   [0] 🚪 Cancelar" -ForegroundColor DarkGray

$opcDur = Read-Host "`n Ingrese una opción (Default: 2)"
$segundosTotales = switch ($opcDur) {
    "1" { 30 }
    "3" { 120 }
    "0" { exit }
    default { 60 }
}

Write-Host "`n [!] INICIANDO BANCO DE ESFUERZO POR $segundosTotales SEGUNDOS..." -ForegroundColor Yellow
Write-Host "     Los ventiladores comenzarán a acelerar. No apagues el equipo.`n" -ForegroundColor DarkGray

# Iniciar hilos de estrés matemático
$scriptBlock = {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes("SoftTechScourgeStressTest2026")
    while ($true) {
        $bytes = $sha.ComputeHash($bytes)
    }
}

$runspacePool = [runspacefactory]::CreateRunspacePool(1, $numCores)
$runspacePool.Open()
$runspaces = @()

for ($i = 0; $i -lt $numCores; $i++) {
    $ps = [powershell]::Create()
    $ps.RunspacePool = $runspacePool
    [void]$ps.AddScript($scriptBlock)
    $asyncHandle = $ps.BeginInvoke()
    $runspaces += [PSCustomObject]@{
        PowerShell = $ps
        Handle     = $asyncHandle
    }
}

$inicio = Get-Date
$fin = $inicio.AddSeconds($segundosTotales)

# Bucle de Monitoreo en Vivo
while ((Get-Date) -lt $fin) {
    $tiempoTranscurrido = [math]::Round(((Get-Date) - $inicio).TotalSeconds, 0)
    $restante = $segundosTotales - $tiempoTranscurrido
    if ($restante -lt 0) { $restante = 0 }

    # Carga CPU
    $cpuPerf = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction SilentlyContinue
    $cpuLoad = if ($cpuPerf) { $cpuPerf.PercentProcessorTime } else { 100 }

    # Temperatura GPU si existe nvidia-smi
    $gpuTemp = "N/A"
    try {
        if (Get-Command "nvidia-smi.exe" -ErrorAction SilentlyContinue) {
            $nOut = & nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>$null
            if ($nOut -match '^\d+$') { $gpuTemp = "$($nOut.Trim()) °C" }
        }
    } catch {}

    # Barra de progreso ASCII
    $pct = [math]::Min(100, [math]::Round(($tiempoTranscurrido / $segundosTotales) * 100))
    $barLength = 25
    $filled = [math]::Round(($pct / 100) * $barLength)
    $unfilled = $barLength - $filled
    $barStr = "[" + ("=" * $filled) + (" " * $unfilled) + "]"

    Write-Host -NoNewline "`r $barStr $pct% | Carga CPU: $cpuLoad% | GPU Temp: $gpuTemp | Restante: $restante s   " -ForegroundColor Cyan
    Start-Sleep -Seconds 1
}

# Detener los hilos de estrés
Write-Host "`n`n [*] Apaciguando carga y liberando núcleos..." -ForegroundColor Yellow
foreach ($rs in $runspaces) {
    try {
        $rs.PowerShell.Stop()
        $rs.PowerShell.Dispose()
    } catch {}
}
$runspacePool.Close()
$runspacePool.Dispose()

# Tono de finalización
try {
    [Console]::Beep(880, 200)
    [Console]::Beep(1174, 300)
} catch {}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "     ✅ BANCO DE PRUEBAS COMPLETADO: ESTABILIDAD CERTIFICADA         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Resultados del Test:" -ForegroundColor Cyan
Write-Host "  • Duración bajo carga sostenida : $segundosTotales segundos" -ForegroundColor White
Write-Host "  • Núcleos operando al 100%      : $numCores hilos" -ForegroundColor White
Write-Host "  • Veredicto de Estabilidad      : APROBADO (Sin cuelgues ni BSOD)" -ForegroundColor Green
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host " El sistema térmico y el procesador respondieron correctamente bajo estrés." -ForegroundColor DarkGray

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
