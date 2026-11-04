<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // AUDITOR DE CONEXIONES OCULTAS [LA PLAGA] ⚔️
================================================================================
  Radar Forense de Red y Caza de Telemetría / Conexiones Clandestinas.
  Interroga sockets TCP/UDP activos, asocia direcciones IP remotas con procesos
  reales en disco, detecta backdoors escuchando y permite aniquilar procesos.
================================================================================
#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "SOFTTECH // RADAR FORENSE DE CONEXIONES OCULTAS"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // RADAR FORENSE DE RED (NETSTAT HUNTER) ⚔️    ║
║             Auditoría de Sockets Activos, Tráfico Remoto y Procesos          ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Obtener-ConexionesCompletas {
    param([string]$FiltroEstado = "Established")

    $resultados = @()
    $conns = Get-NetTCPConnection -ErrorAction SilentlyContinue

    if ($FiltroEstado -ne "Todos") {
        $conns = $conns | Where-Object { $_.State -eq $FiltroEstado }
    }

    # Caché de procesos para no consultar repetidamente
    $procCache = @{}
    Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
        $procCache[$_.Id] = $_
    }

    foreach ($c in $conns) {
        # Omitir loopback si es Established
        if ($c.RemoteAddress -eq "127.0.0.1" -or $c.RemoteAddress -eq "::1" -or $c.RemoteAddress -eq "0.0.0.0") {
            if ($FiltroEstado -eq "Established") { continue }
        }

        $p = $procCache[$c.OwningProcess]
        $procName = if ($p) { $p.ProcessName } else { "Sistema / Kernel" }
        $procPath = if ($p -and $p.Path) { $p.Path } else { "N/A" }
        $company  = if ($p -and $p.Company) { $p.Company } else { "Desconocido" }

        # Detección de sospecha
        $esSospechoso = $false
        if ($company -ne "Microsoft Corporation" -and $company -ne "Google LLC" -and $company -ne "Mozilla Corporation" -and $c.State -eq "Established") {
            $esSospechoso = $true
        }

        $resultados += [PSCustomObject]@{
            PID            = $c.OwningProcess
            Proceso        = $procName
            Compania       = $company
            DireccionLocal = "$($c.LocalAddress):$($c.LocalPort)"
            DireccionRemota= "$($c.RemoteAddress):$($c.RemotePort)"
            Estado         = $c.State
            Ruta           = $procPath
            Sospechoso     = $esSospechoso
        }
    }

    return $resultados
}

do {
    Mostrar-Banner
    Write-Host "  [1] 🌐 Escaneo de Conexiones Activas (Tráfico Remoto Establecido)" -ForegroundColor Cyan
    Write-Host "  [2] 🚪 Escaneo de Puertos a la Escucha (Listen - Posibles Puertas Abiertas)" -ForegroundColor Yellow
    Write-Host "  [3] 🕵️ Filtro Cazador: Mostrar Solo Conexiones No-Microsoft (Sospechosas)" -ForegroundColor Magenta
    Write-Host "  [4] 💥 Aniquilar Proceso por PID (Terminar Conexión Inmediata)" -ForegroundColor Red
    Write-Host "  [5] 📋 Exportar Reporte Forense a Archivo de Texto" -ForegroundColor Green
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-5]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Write-Host "  [*] Escaneando sockets TCP en estado ESTABLISHED..." -ForegroundColor Cyan
            $conns = Obtener-ConexionesCompletas -FiltroEstado "Established"
            
            Write-Host "`n  Total de conexiones activas detectadas: $($conns.Count)`n" -ForegroundColor Yellow
            $conns | Select-Object PID, Proceso, DireccionLocal, DireccionRemota, Compania | Format-Table -AutoSize
            Pause
        }

        "2" {
            Mostrar-Banner
            Write-Host "  [*] Escaneando puertos locales en estado LISTEN (Escucha)..." -ForegroundColor Cyan
            $conns = Obtener-ConexionesCompletas -FiltroEstado "Listen"
            
            Write-Host "`n  Total de puertos escuchando: $($conns.Count)`n" -ForegroundColor Yellow
            $conns | Select-Object PID, Proceso, DireccionLocal, Compania | Format-Table -AutoSize
            Pause
        }

        "3" {
            Mostrar-Banner
            Write-Host "  [*] Filtrando conexiones de terceros (posible telemetría o malware)..." -ForegroundColor Magenta
            $conns = Obtener-ConexionesCompletas -FiltroEstado "Established" | Where-Object { $_.Sospechoso -eq $true }
            
            if ($conns.Count -eq 0) {
                Write-Host "`n  [✓] No se detectaron conexiones de procesos desconocidos en este momento." -ForegroundColor Green
            } else {
                Write-Host "`n  ⚠️ ALERTA: Conexiones de terceros activas:" -ForegroundColor Red
                $conns | Select-Object PID, Proceso, DireccionRemota, Compania, Ruta | Format-Table -AutoSize
            }
            Pause
        }

        "4" {
            Mostrar-Banner
            $pidMatar = Read-Host "  Ingresa el PID del proceso que deseas aniquilar"
            if ($pidMatar -match "^\d+$") {
                try {
                    $p = Get-Process -Id $pidMatar -ErrorAction Stop
                    Write-Host "  [*] Terminando proceso $($p.ProcessName) (PID: $pidMatar)..." -ForegroundColor Yellow
                    Stop-Process -Id $pidMatar -Force
                    Write-Host "  [✓] Proceso erradicado con éxito. Conexión cerrada." -ForegroundColor Green
                } catch {
                    Write-Host "  [!] No se pudo terminar el proceso: $_" -ForegroundColor Red
                }
            } else {
                Write-Host "  [!] PID inválido." -ForegroundColor Yellow
            }
            Pause
        }

        "5" {
            Mostrar-Banner
            $fecha = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
            $rutaReporte = "$env:USERPROFILE\Desktop\Auditoria_Red_Forense_$fecha.txt"
            
            Write-Host "  [*] Compilando reporte forense completo..." -ForegroundColor Cyan
            $conns = Obtener-ConexionesCompletas -FiltroEstado "Todos"

            $lineas = @(
                "================================================================================",
                "  SOFTTECH SOVEREIGN // REPORTE FORENSE DE CONEXIONES DE RED",
                "================================================================================",
                "  Fecha: $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')",
                "  Host : $env:COMPUTERNAME",
                "  Total de sockets analizados: $($conns.Count)",
                "--------------------------------------------------------------------------------",
                ($conns | Format-Table PID, Proceso, Estado, DireccionLocal, DireccionRemota, Compania -AutoSize | Out-String),
                "================================================================================"
            )

            $utf8 = New-Object System.Text.UTF8Encoding($true)
            [System.IO.File]::WriteAllLines($rutaReporte, $lineas, $utf8)

            Write-Host "  [✓] Reporte exportado al Escritorio:" -ForegroundColor Green
            Write-Host "      $rutaReporte" -ForegroundColor Yellow
            Start-Process explorer.exe -ArgumentList "/select,`"$rutaReporte`""
            Pause
        }
    }
} while ($opcion -ne "0")
