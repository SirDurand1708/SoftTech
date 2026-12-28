<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: TestEstresTermico_LaPlaga.ps1
  PROPÓSITO: Banco de pruebas de estrés térmico de CPU y detección de thermal
             throttling mediante carga sostenida multihilo y monitoreo de reloj.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "BANCO DE ESTRES TERMICO CPU - SOFTTECH"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar. El test de CPU operara con normalidad." -ForegroundColor DarkYellow
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🔥 LA PLAGA: BANCO DE ESTRÉS TÉRMICO DE CPU Y THROTTLING 🔥     " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Aplica carga matemática sostenida en los núcleos lógicos de CPU   " -ForegroundColor DarkGray
Write-Host "   para evaluar estabilidad, caída de frecuencia y GPU NVIDIA (si aplica)." -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$numCores = [Environment]::ProcessorCount
$cpuInfo = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$cpuName = if ($cpuInfo -and $cpuInfo.Name) { $cpuInfo.Name.Trim() -replace '\s+', ' ' } else { "CPU Multihilo" }
$maxClockMHz = if ($cpuInfo -and $cpuInfo.MaxClockSpeed) { [double]$cpuInfo.MaxClockSpeed } else { 0 }

Write-Host "`n [i] Procesador : $cpuName" -ForegroundColor White
Write-Host " [i] Topología  : $numCores núcleos / hilos lógicos detectados" -ForegroundColor Cyan
if ($maxClockMHz -gt 0) {
    Write-Host " [i] Reloj Base : $maxClockMHz MHz" -ForegroundColor DarkGray
}

if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
    $segundosTotales = 15
    Write-Host "`n [AUTO] Modo desatendido: ejecutando prueba rápida de $segundosTotales segundos." -ForegroundColor Yellow
} else {
    Write-Host "`n Seleccione la duración del test de esfuerzo:" -ForegroundColor Yellow
    Write-Host "   [1] ⚡ Prueba Rápida (30 segundos)" -ForegroundColor Green
    Write-Host "   [2] ⏱️ Prueba Estándar de Certificación (60 segundos) [Recomendada]" -ForegroundColor Cyan
    Write-Host "   [3] 🔥 Prueba Profunda de Disipación (120 segundos)" -ForegroundColor Red
    Write-Host "   [0] 🚪 Cancelar" -ForegroundColor DarkGray

    $opcDur = (Read-Host "`n Ingrese una opción (Default: 2)").Trim()
    $segundosTotales = switch ($opcDur) {
        "1" { 30 }
        "3" { 120 }
        "0" { exit 0 }
        default { 60 }
    }
}

Write-Host "`n [!] INICIANDO BANCO DE ESFUERZO POR $segundosTotales SEGUNDOS (Ctrl+C para detener de emergencia)..." -ForegroundColor Yellow
Write-Host "     Los ventiladores comenzarán a acelerar. No apagues el equipo.`n" -ForegroundColor DarkGray

$syncState = [hashtable]::Synchronized(@{ Stop = $false })
$workerScript = {
    param($sync)
    try {
        [System.Threading.Thread]::CurrentThread.Priority = [System.Threading.ThreadPriority]::BelowNormal
    } catch {
        Write-Verbose "No se pudo ajustar prioridad de hilo: $($_.Exception.Message)"
    }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes("SoftTechScourgeStressTest2026")
        while (-not $sync.Stop) {
            $bytes = $sha.ComputeHash($bytes)
        }
    } finally {
        $sha.Dispose()
    }
}

$runspacePool = $null
$runspaces = New-Object System.Collections.Generic.List[object]
$perfCounter = $null
$hasNvidiaSmi = [bool](Get-Command "nvidia-smi.exe" -ErrorAction SilentlyContinue)
$loadSamples = New-Object System.Collections.Generic.List[double]
$clockSamples = New-Object System.Collections.Generic.List[double]
$interrupted = $false

try {
    try {
        $perfCounter = [System.Diagnostics.PerformanceCounter]::new("Processor", "% Processor Time", "_Total")
        [void]$perfCounter.NextValue() # Warmup
    } catch {
        Write-Verbose "PerformanceCounter no disponible: $($_.Exception.Message)"
        $perfCounter = $null
    }

    $runspacePool = [runspacefactory]::CreateRunspacePool(1, $numCores)
    $runspacePool.Open()

    for ($i = 0; $i -lt $numCores; $i++) {
        $ps = [powershell]::Create()
        $ps.RunspacePool = $runspacePool
        [void]$ps.AddScript($workerScript).AddArgument($syncState)
        $asyncHandle = $ps.BeginInvoke()
        $runspaces.Add([PSCustomObject]@{
            PowerShell = $ps
            Handle     = $asyncHandle
        })
    }

    $inicio = Get-Date
    $fin = $inicio.AddSeconds($segundosTotales)
    $consoleWidth = 80
    try {
        if ([Console]::WindowWidth -gt 20) { $consoleWidth = [Console]::WindowWidth - 1 }
    } catch {
        Write-Verbose "WindowWidth no disponible: $($_.Exception.Message)"
    }

    while ((Get-Date) -lt $fin) {
        Start-Sleep -Seconds 1
        $tiempoTranscurrido = [math]::Round(((Get-Date) - $inicio).TotalSeconds, 0)
        $restante = [math]::Max(0, $segundosTotales - $tiempoTranscurrido)

        $cpuLoadText = "N/A"
        if ($perfCounter) {
            try {
                $val = [math]::Round([double]$perfCounter.NextValue(), 0)
                $val = [math]::Min(100, [math]::Max(0, $val))
                $cpuLoadText = "$val%"
                $loadSamples.Add($val)
            } catch {
                $cpuLoadText = "N/A"
            }
        } else {
            # Fallback independiente del idioma (Windows en español/otros donde PerformanceCounter localizado falla)
            try {
                $cimCpu = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction Stop
                if ($null -ne $cimCpu -and $null -ne $cimCpu.PercentProcessorTime) {
                    $val = [math]::Min(100, [math]::Max(0, [double]$cimCpu.PercentProcessorTime))
                    $cpuLoadText = "$val%"
                    $loadSamples.Add($val)
                }
            } catch {
                $cpuLoadText = "N/A"
            }
        }

        if ($maxClockMHz -gt 0 -and ($tiempoTranscurrido % 3 -eq 0)) {
            try {
                $cNow = (Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).CurrentClockSpeed
                if ($cNow -and $cNow -gt 0) { $clockSamples.Add([double]$cNow) }
            } catch {
                Write-Verbose "Error leyendo CurrentClockSpeed: $($_.Exception.Message)"
            }
        }

        $gpuTemp = "N/A"
        if ($hasNvidiaSmi) {
            try {
                $nOut = @(& nvidia-smi.exe --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>$null)
                $firstTemp = $nOut | Where-Object { $_ -and ($_.Trim() -match '^\d+$') } | Select-Object -First 1
                if ($firstTemp) { $gpuTemp = "$($firstTemp.Trim()) °C" }
            } catch {
                $gpuTemp = "N/A"
            }
        }

        $pct = [math]::Min(100, [math]::Round(($tiempoTranscurrido / $segundosTotales) * 100))
        $barLength = 25
        $filled = [math]::Round(($pct / 100) * $barLength)
        $unfilled = $barLength - $filled
        $barStr = "[" + ("=" * $filled) + (" " * $unfilled) + "]"

        $line = " $barStr $pct% | CPU: $cpuLoadText | GPU Temp: $gpuTemp | Restante: ${restante}s"
        if ($line.Length -gt $consoleWidth) {
            $line = $line.Substring(0, $consoleWidth)
        } else {
            $line = $line.PadRight($consoleWidth)
        }
        Write-Host -NoNewline "`r$line" -ForegroundColor Cyan
    }
} catch {
    $interrupted = $true
    Write-Host "`n [!] Prueba interrumpida: $($_.Exception.Message)" -ForegroundColor Yellow
} finally {
    $syncState.Stop = $true
    Write-Host "`n`n [*] Apaciguando carga y liberando núcleos..." -ForegroundColor Yellow
    foreach ($rs in $runspaces) {
        try {
            $null = $rs.Handle.AsyncWaitHandle.WaitOne(1500, $false)
        } catch {
            Write-Verbose "WaitOne omitido: $($_.Exception.Message)"
        }
        try { $rs.PowerShell.Stop() } catch { Write-Verbose $_.Exception.Message }
        try { $rs.PowerShell.Dispose() } catch { Write-Verbose $_.Exception.Message }
    }
    if ($runspacePool) {
        try { $runspacePool.Close() } catch { Write-Verbose $_.Exception.Message }
        try { $runspacePool.Dispose() } catch { Write-Verbose $_.Exception.Message }
    }
    if ($perfCounter) {
        try { $perfCounter.Dispose() } catch { Write-Verbose $_.Exception.Message }
    }
}

$avgLoad = if ($loadSamples.Count -gt 0) { [math]::Round((($loadSamples | Measure-Object -Average).Average), 1) } else { $null }
$minClock = if ($clockSamples.Count -gt 0) { [math]::Round((($clockSamples | Measure-Object -Minimum).Minimum), 0) } else { $null }
$throttling = ($maxClockMHz -gt 0 -and $null -ne $minClock -and $minClock -lt ($maxClockMHz * 0.75))

try {
    [Console]::Beep(880, 200)
    [Console]::Beep(1174, 300)
} catch {
    Write-Verbose "Beep no disponible: $($_.Exception.Message)"
}

$veredicto = if ($interrupted) {
    "INTERRUMPIDO"
} elseif ($throttling) {
    "POSIBLE THERMAL THROTTLING (reloj bajo a $minClock MHz vs base $maxClockMHz MHz)"
} else {
    "ESTABLE (Sin cuelgues ni caida severa de reloj)"
}
$verColor = if ($interrupted -or $throttling) { "Yellow" } else { "Green" }

Write-Host "`n ====================================================================" -ForegroundColor $verColor
Write-Host "     BANCO DE PRUEBAS FINALIZADO                                     " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor $verColor
Write-Host " Resultados del Test:" -ForegroundColor Cyan
Write-Host "  • Duración objetivo    : $segundosTotales segundos" -ForegroundColor White
Write-Host "  • Hilos lógicos        : $numCores" -ForegroundColor White
Write-Host "  • Carga CPU promedio   : $(if ($null -ne $avgLoad) { "$avgLoad%" } else { 'N/A' })" -ForegroundColor White
if ($null -ne $minClock -and $maxClockMHz -gt 0) {
    Write-Host "  • Reloj mínimo / base  : $minClock MHz / $maxClockMHz MHz" -ForegroundColor White
}
Write-Host "  • Veredicto            : $veredicto" -ForegroundColor $verColor
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$finalExit = if ($interrupted) { 1 } else { 0 }
$finalStatus = if ($interrupted) { "INTERRUPTED" } elseif ($throttling) { "WARN" } else { "OK" }
if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "estres_termico" -ExitCode $finalExit -Status $finalStatus -Data @{ avgLoad = $avgLoad; minClockMHz = $minClock; maxClockMHz = $maxClockMHz; throttling = $throttling }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para finalizar..."
} elseif ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected) {
    [void](Read-Host "Presiona Enter para finalizar...")
}
exit $finalExit
