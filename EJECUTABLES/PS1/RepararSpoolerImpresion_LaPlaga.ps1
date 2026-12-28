<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // DESATASCADOR DE COLA DE IMPRESIÓN [LA PLAGA] ⚔️
================================================================================
  Resurrector del Subsistema Spooler de Windows y Aniquilador de Trabajos Trabados.
  Erradica documentos congelados en estado 'Eliminando...', purga colas corrompidas
  en C:\Windows\System32\spool\PRINTERS y reanima el servicio de forma verificada.
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "SOFTTECH // RESURRECTOR DE COLA DE IMPRESIÓN"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "SOFTTECH // RESURRECTOR DE COLA DE IMPRESIÓN" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "RepararSpoolerImpresion_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $isAdminFallback = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdminFallback) {
        if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
            Write-Warning "Se requieren privilegios de Administrador."
            exit 2
        }
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $procElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
            exit $(if ($procElev) { $procElev.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada o denegada: $($_.Exception.Message)"
            exit 2
        }
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // DESATASCADOR DE COLA DE IMPRESIÓN ⚔️        ║
║            Purga de Archivos .SPL/.SHD y Resurrección del Spooler            ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    if (-not $isUnattended) { Clear-Host }
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Purgar-ColaImpresion {
    Write-Host "  [*] Iniciando protocolo de desbloqueo de cola de impresión..." -ForegroundColor Cyan
    $spoolStopped = $false
    $spoolRunning = $false
    $eliminados = 0
    $fallidos = 0
    $errDetalle = ""

    # 1. Detener servicio Spooler con espera verificada hasta 10s y fallback spoolsv
    Write-Host "    -> Deteniendo servicio de Cola de Impresión (Spooler)..." -NoNewline
    try {
        Stop-Service -Name "Spooler" -Force -ErrorAction Stop
    } catch {
        Write-Verbose "Stop-Service Spooler aviso: $($_.Exception.Message)"
    }

    for ($i = 0; $i -lt 20; $i++) {
        $svcCheck = Get-Service -Name "Spooler" -ErrorAction SilentlyContinue
        if (-not $svcCheck -or $svcCheck.Status -eq "Stopped") {
            $spoolStopped = $true
            break
        }
        Start-Sleep -Milliseconds 500
    }

    if (-not $spoolStopped) {
        Stop-Process -Name "spoolsv" -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 800
        $svcCheck = Get-Service -Name "Spooler" -ErrorAction SilentlyContinue
        $spoolStopped = (-not $svcCheck -or $svcCheck.Status -eq "Stopped")
    }

    if ($spoolStopped) {
        Write-Host " [DETENIDO]" -ForegroundColor Yellow
    } else {
        Write-Host " [AVISO: SIGUE ACTIVO]" -ForegroundColor Red
    }

    # 2. Vaciar carpeta de archivos temporales de impresión (.spl, .shd) con conteo honesto
    $spoolPath = Join-Path $env:SystemRoot "System32\spool\PRINTERS"
    $enumError = ""
    if (Test-Path -LiteralPath $spoolPath) {
        $archivos = @()
        try {
            $archivos = @(Get-ChildItem -LiteralPath $spoolPath -File -Force -ErrorAction Stop)
        } catch {
            $enumError = $_.Exception.Message
            $errDetalle = "Error enumerando $spoolPath`: $enumError"
        }
        foreach ($f in $archivos) {
            try {
                Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop
                $eliminados++
            } catch {
                $fallidos++
                Write-Verbose "No se pudo eliminar '$($f.FullName)': $($_.Exception.Message)"
            }
        }
    }
    Write-Host "    -> Purgando archivos trabados en $spoolPath..." -NoNewline
    if ($enumError) {
        Write-Host " [ERROR DE LECTURA: $enumError]" -ForegroundColor Red
    } elseif ($fallidos -eq 0) {
        Write-Host " [$eliminados eliminados, $fallidos fallidos]" -ForegroundColor Green
    } else {
        Write-Host " [$eliminados eliminados, $fallidos fallidos]" -ForegroundColor Yellow
    }

    # 3. Reiniciar y verificar servicio Spooler
    Write-Host "    -> Reactivando servicio Spooler..." -NoNewline
    try {
        Set-Service -Name "Spooler" -StartupType Automatic -ErrorAction SilentlyContinue
        Start-Service -Name "Spooler" -ErrorAction Stop
        Start-Sleep -Milliseconds 500
        $svcPost = Get-Service -Name "Spooler" -ErrorAction Stop
        if ($svcPost.Status -eq "Running") {
            $spoolRunning = $true
            Write-Host " [REANIMADO]" -ForegroundColor Green
        } else {
            $errDetalle = "Estado final del Spooler: $($svcPost.Status)"
            Write-Host " [ERROR: $($svcPost.Status)]" -ForegroundColor Red
        }
    } catch {
        $errDetalle = $_.Exception.Message
        Write-Host " [ERROR]" -ForegroundColor Red
        Write-Host "       Detalle: $errDetalle" -ForegroundColor DarkRed
    }

    $exito = ($spoolRunning -and $fallidos -eq 0 -and -not $enumError)
    if ($exito) {
        Write-Host "`n  [✓] ¡Cola de impresión desatascada y reanimada con éxito!" -ForegroundColor Green
        Write-Host "      Todas las impresoras del sistema están libres para recibir trabajos." -ForegroundColor Yellow
    } elseif ($spoolRunning -and $enumError) {
        Write-Host "`n  [!] Spooler en ejecución, pero no se pudo leer $spoolPath ($enumError)." -ForegroundColor Yellow
    } elseif ($spoolRunning) {
        Write-Host "`n  [!] Spooler en ejecución, pero $fallidos archivo(s) no pudieron eliminarse." -ForegroundColor Yellow
    } else {
        Write-Host "`n  [-] No se pudo confirmar el arranque del servicio Spooler." -ForegroundColor Red
    }

    return [PSCustomObject]@{
        Success = $exito
        Running = $spoolRunning
        Deleted = $eliminados
        Failed  = $fallidos
        Error   = $errDetalle
    }
}

function Listar-Impresoras {
    Write-Host "  [*] Consultando impresoras, puertos y trabajos pendientes..." -ForegroundColor Cyan
    try {
        $impresoras = @(Get-CimInstance -ClassName Win32_Printer -ErrorAction Stop)
        $jobs = @(Get-CimInstance -ClassName Win32_PrintJob -ErrorAction SilentlyContinue)
        $jobCountByPrinter = @{}
        foreach ($j in $jobs) {
            if ($j.Name) {
                $pName = ($j.Name -replace ',\s*\d+$', '').Trim()
                if (-not $jobCountByPrinter.ContainsKey($pName)) { $jobCountByPrinter[$pName] = 0 }
                $jobCountByPrinter[$pName]++
            }
        }

        if ($impresoras.Count -gt 0) {
            Write-Host "`n  Total de impresoras detectadas: $($impresoras.Count) | Trabajos en cola total: $($jobs.Count)`n" -ForegroundColor Yellow
            $impresoras | Select-Object `
                Name, `
                DriverName, `
                PortName, `
                @{ Name = "Trabajos"; Expression = { if ($jobCountByPrinter.ContainsKey($_.Name)) { $jobCountByPrinter[$_.Name] } else { 0 } } }, `
                @{ Name = "Estado"; Expression = { if ($_.WorkOffline) { "Desconectada (Offline)" } else { "En Línea (Online)" } } }, `
                Default | Format-Table -AutoSize
        } else {
            Write-Host "  [!] No se encontraron impresoras instaladas en este equipo." -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "  [!] Error al consultar impresoras: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Modo desatendido: ejecutar directamente purga y salir con código real
if ($isUnattended) {
    Mostrar-Banner
    $res = Purgar-ColaImpresion
    $rc = if ($res.Success) { 0 } else { 1 }
    $st = if ($res.Success) { "OK" } else { "ERROR" }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "RepararSpoolerImpresion_LaPlaga" -ExitCode $rc -Status $st -Data @{
            deleted = $res.Deleted
            failed  = $res.Failed
            running = $res.Running
            error   = $res.Error
        }
    }
    exit $rc
}

$lastExit = 0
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
            $res = Purgar-ColaImpresion
            $lastExit = if ($res.Success) { 0 } else { 1 }
            if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
                Wait-SoftTechExit -Prompt "`n  Presiona Enter para continuar..."
            } else {
                [void](Read-Host "`n  Presiona Enter para continuar...")
            }
        }

        "2" {
            Mostrar-Banner
            Listar-Impresoras
            if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
                Wait-SoftTechExit -Prompt "`n  Presiona Enter para continuar..."
            } else {
                [void](Read-Host "`n  Presiona Enter para continuar...")
            }
        }

        "3" {
            Mostrar-Banner
            Write-Host "  [*] Abriendo Panel Clásico de Dispositivos e Impresoras..." -ForegroundColor Cyan
            Start-Process -FilePath "explorer.exe" -ArgumentList "shell:::{A8A91A66-3A7D-4424-8D24-04E180695C7A}"
        }
    }
} while ($opcion -ne "0")

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "RepararSpoolerImpresion_LaPlaga" -ExitCode $lastExit -Status $(if ($lastExit -eq 0) { "OK" } else { "ERROR" }) -Data @{}
}
exit $lastExit
