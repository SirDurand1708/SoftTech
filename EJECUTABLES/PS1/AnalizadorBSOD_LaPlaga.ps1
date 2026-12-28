<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: AnalizadorBSOD_LaPlaga.ps1
  PROPÓSITO: Análisis forense de pantallas azules (BSOD), lectura acotada de
             minidumps, código BugCheck, driver causante y reporte al técnico.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA: FORENSE DE PANTALLAS AZULES (BSOD)"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LA PLAGA: FORENSE DE PANTALLAS AZULES (BSOD)" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $isUnattended) { Clear-Host }
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "       🔍 LA PLAGA: FORENSE DE PANTALLAS AZULES (BSOD) 🔍            " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Diagnostica reinicios repentinos, códigos STOP, drivers fallidos   " -ForegroundColor DarkGray
Write-Host "   (Nvidia, AMD, Wi-Fi, Realtek) y estado de memorias RAM o discos.   " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

if (-not $isAdmin) {
    Write-Host "  [AVISO]: La lectura de $env:windir\Minidump normalmente requiere privilegios de Administrador." -ForegroundColor Yellow
    if (-not $isUnattended) {
        $elevar = Read-Host "  ¿Deseas elevar a Administrador para analizar los volcados físicos? (S/N)"
        if ($elevar -match '^[sSyY]') {
            $selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
            if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
                [void](Assert-SoftTechAdmin -ScriptPath $selfPath)
            } else {
                try {
                    $hostExe = (Get-Process -Id $PID).Path
                    $pElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
                    exit $(if ($pElev) { $pElev.ExitCode } else { 2 })
                } catch {
                    Write-Host "  [!] Elevación cancelada; continuando con permisos estándar." -ForegroundColor DarkYellow
                }
            }
        }
    }
}

# Diccionario de Códigos de Parada Comunes (prefijo 0x en minúscula, cuerpo hex en mayúscula)
$tablaBugChecks = @{
    "0x0000000A" = @{ Nombre = "IRQL_NOT_LESS_OR_EQUAL"; Causa = "Conflicto de driver con memoria o hardware inestable (RAM/Driver)." }
    "0x0000001E" = @{ Nombre = "KMODE_EXCEPTION_NOT_HANDLED"; Causa = "Controlador defectuoso o software de bajo nivel incompatible." }
    "0x0000003B" = @{ Nombre = "SYSTEM_SERVICE_EXCEPTION"; Causa = "Fallo en driver gráfico, antivirus o archivos de sistema corruptos." }
    "0x00000050" = @{ Nombre = "PAGE_FAULT_IN_NONPAGED_AREA"; Causa = "Memoria RAM defectuosa, caché dañada o controlador corrupto." }
    "0x0000007E" = @{ Nombre = "SYSTEM_THREAD_EXCEPTION_NOT_HANDLED"; Causa = "Incompatibilidad de driver o BIOS desactualizada." }
    "0x0000007B" = @{ Nombre = "INACCESSIBLE_BOOT_DEVICE"; Causa = "Controlador SATA/AHCI/NVMe incompatible o disco dañado." }
    "0x0000009F" = @{ Nombre = "DRIVER_POWER_STATE_FAILURE"; Causa = "Driver que no responde al suspender/hibernar (Gráfica/Wi-Fi)." }
    "0x000000D1" = @{ Nombre = "DRIVER_IRQL_NOT_LESS_OR_EQUAL"; Causa = "Driver accediendo a memoria indebida (típico en Wi-Fi/Red/Audio)." }
    "0x00000116" = @{ Nombre = "VIDEO_TDR_FAILURE"; Causa = "La tarjeta de video (GPU) dejó de responder y el driver falló al recuperarse." }
    "0x00000119" = @{ Nombre = "VIDEO_SCHEDULER_INTERNAL_ERROR"; Causa = "Fallo del planificador gráfico o memoria VRAM." }
    "0x00000124" = @{ Nombre = "WHEA_UNCORRECTABLE_ERROR"; Causa = "FALLO FÍSICO DE HARDWARE: Sobrecalentamiento, voltaje o procesador (CPU)." }
    "0x00000133" = @{ Nombre = "DPC_WATCHDOG_VIOLATION"; Causa = "SSD NVMe con firmware obsoleto o controlador SATA conflictivo." }
    "0x00000139" = @{ Nombre = "KERNEL_SECURITY_CHECK_FAILURE"; Causa = "Corrupción de memoria o conflicto grave de antivirus/controlador." }
    "0x000000EF" = @{ Nombre = "CRITICAL_PROCESS_DIED"; Causa = "Proceso crítico de Windows colapsó (fallo en disco o archivos del sistema)." }
    "0x000000C2" = @{ Nombre = "BAD_POOL_CALLER"; Causa = "Fallo en reserva de memoria por parte de un driver defectuoso." }
}

$coreDriversExclude = @(
    "ntfs.sys", "fltmgr.sys", "wdf01000.sys", "ndis.sys", "tcpip.sys",
    "ntoskrnl.exe", "hal.dll", "pci.sys", "acpi.sys", "storport.sys",
    "volmgr.sys", "partmgr.sys", "ci.dll", "win32k.sys", "win32kbase.sys", "win32kfull.sys"
)

function Format-BugCheckHex {
    param([string]$RawCode)
    if ([string]::IsNullOrWhiteSpace($RawCode)) { return "Desconocido" }
    $clean = $RawCode.Trim()
    if ($clean -match '^0[xX]([0-9a-fA-F]+)$') {
        $hexBody = $matches[1].ToUpperInvariant().PadLeft(8, '0')
        if ($hexBody.Length -gt 8) { $hexBody = $hexBody.Substring($hexBody.Length - 8) }
        return "0x" + $hexBody
    }
    return $clean
}

function Get-SuspiciousDriverFromDump {
    param([string]$DumpPath)
    $maxBytes = 4 * 1024 * 1024 # Tope estricto de 4 MB
    $fs = $null
    try {
        $fs = New-Object System.IO.FileStream($DumpPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $toRead = [int][math]::Min($maxBytes, $fs.Length)
        if ($toRead -le 0) { return $null }
        $buffer = New-Object byte[] $toRead
        $totalRead = 0
        while ($totalRead -lt $toRead) {
            $n = $fs.Read($buffer, $totalRead, ($toRead - $totalRead))
            if ($n -le 0) { break }
            $totalRead += $n
        }

        $sysCount = @{}
        $asciiText = [System.Text.Encoding]::ASCII.GetString($buffer, 0, $totalRead)
        $utf16Text = [System.Text.Encoding]::Unicode.GetString($buffer, 0, $totalRead - ($totalRead % 2))

        foreach ($txt in @($asciiText, $utf16Text)) {
            $matchesSys = [regex]::Matches($txt, '([a-zA-Z0-9_\-]{3,25}\.sys)\b', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
            foreach ($m in $matchesSys) {
                $name = $m.Groups[1].Value.ToLowerInvariant()
                if ($coreDriversExclude -notcontains $name) {
                    if (-not $sysCount.ContainsKey($name)) { $sysCount[$name] = 0 }
                    $sysCount[$name]++
                }
            }
        }

        $topSys = $sysCount.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
        if ($topSys) { return $topSys.Key }
        return $null
    } catch [System.UnauthorizedAccessException] {
        throw
    } catch {
        Write-Verbose "No se pudo leer dump '$DumpPath': $($_.Exception.Message)"
        return $null
    } finally {
        if ($fs) { $fs.Dispose() }
    }
}

$colapsos = @()
$dumpAccessDenied = $false

# 1. Búsqueda en el Visor de Eventos (filtrada por proveedor WER-SystemErrorReporting e ID 1001)
Write-Host "`n [*] Consultando eventos de BSOD (Microsoft-Windows-WER-SystemErrorReporting, ID 1001)..." -ForegroundColor Cyan
try {
    $eventos = @(Get-WinEvent -FilterHashtable @{
        LogName      = 'System'
        ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'
        Id           = 1001
    } -MaxEvents 15 -ErrorAction SilentlyContinue)

    foreach ($ev in $eventos) {
        $codigoHex = "Desconocido"
        $dumpRef = ""

        # Extracción agnóstica de idioma vía XML / Properties
        try {
            if ($ev.Properties -and $ev.Properties.Count -ge 1) {
                $p0 = [string]$ev.Properties[0].Value
                if ($p0 -match '(0[xX][0-9a-fA-F]{1,16})') {
                    $codigoHex = Format-BugCheckHex -RawCode $matches[1]
                }
            }
            if ($ev.Properties -and $ev.Properties.Count -ge 2) {
                $p1 = [string]$ev.Properties[1].Value
                if ($p1 -match '\.dmp') { $dumpRef = $p1.Trim() }
            }
            if ($codigoHex -eq "Desconocido" -or [string]::IsNullOrWhiteSpace($dumpRef)) {
                [xml]$evXml = $ev.ToXml()
                $dataNodes = @($evXml.Event.EventData.Data)
                foreach ($dn in $dataNodes) {
                    $val = [string]$dn.'#text'
                    if ($codigoHex -eq "Desconocido" -and $val -match '(0[xX][0-9a-fA-F]{1,16})') {
                        $codigoHex = Format-BugCheckHex -RawCode $matches[1]
                    }
                    if ([string]::IsNullOrWhiteSpace($dumpRef) -and $val -match '\.dmp') {
                        $dumpRef = $val.Trim()
                    }
                }
            }
        } catch {
            Write-Verbose "Fallo parseo estructurado de evento 1001: $($_.Exception.Message)"
        }

        $msg = [string]$ev.Message
        if ($codigoHex -eq "Desconocido" -and $msg -match '(0[xX][0-9a-fA-F]{6,16})') {
            $codigoHex = Format-BugCheckHex -RawCode $matches[1]
        }

        $nombreBsod = if ($tablaBugChecks.ContainsKey($codigoHex)) { $tablaBugChecks[$codigoHex].Nombre } else { "STOP $codigoHex" }
        $causaDiag  = if ($tablaBugChecks.ContainsKey($codigoHex)) { $tablaBugChecks[$codigoHex].Causa } else { "Consultar código STOP." }

        $modulo = "Kernel / NTOSKRNL"
        if ($msg -match '([a-zA-Z0-9_\-]+\.sys)\b') {
            $cand = $matches[1].ToLowerInvariant()
            if ($coreDriversExclude -notcontains $cand) {
                $modulo = $cand
            }
        }

        $dumpFileName = ""
        if ($dumpRef) {
            try {
                $dumpFileName = [System.IO.Path]::GetFileName($dumpRef)
            } catch {
                if ($dumpRef -match '([^\\/:*?"<>|\r\n]+\.dmp)') {
                    $dumpFileName = $matches[1]
                }
            }
        }

        $colapsos += [PSCustomObject]@{
            "FechaObj"    = [datetime]$ev.TimeCreated
            "Fecha"       = $ev.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
            "Codigo"      = $codigoHex
            "Nombre"      = $nombreBsod
            "Modulo"      = $modulo
            "Diagnostico" = $causaDiag
            "Origen"      = "Registro de Eventos"
            "DumpFile"    = $dumpFileName
        }
    }
} catch {
    Write-Verbose "Fallo consulta Visor de Eventos: $($_.Exception.Message)"
}

# 2. Análisis de archivos Minidump en C:\Windows\Minidump (ENRIQUECE eventos existentes)
$minidumpDir = Join-Path $env:windir "Minidump"
if (Test-Path -LiteralPath $minidumpDir) {
    Write-Host " [*] Analizando volcados físicos en $minidumpDir (máx. 4 MB por archivo)..." -ForegroundColor Cyan
    try {
        $dumps = @(Get-ChildItem -LiteralPath $minidumpDir -Filter "*.dmp" -ErrorAction Stop | Sort-Object LastWriteTime -Descending | Select-Object -First 5)
        foreach ($d in $dumps) {
            $driverSospechoso = $null
            try {
                $driverSospechoso = Get-SuspiciousDriverFromDump -DumpPath $d.FullName
            } catch [System.UnauthorizedAccessException] {
                $dumpAccessDenied = $true
                continue
            }

            $coincidencia = $colapsos | Where-Object {
                ($_.DumpFile -and $_.DumpFile -ieq $d.Name) -or
                ([math]::Abs(($_.FechaObj - $d.LastWriteTime).TotalMinutes) -lt 3)
            } | Select-Object -First 1

            if ($coincidencia) {
                # Enriquecer la entrada del Evento 1001 existente con el driver detectado en el .dmp
                if ($driverSospechoso -and $coincidencia.Modulo -eq "Kernel / NTOSKRNL") {
                    $coincidencia.Modulo = $driverSospechoso
                }
                if (-not $coincidencia.DumpFile) {
                    $coincidencia.DumpFile = $d.Name
                }
                if ($coincidencia.Origen -notmatch 'Minidump') {
                    $coincidencia.Origen = "Evento 1001 + Minidump"
                }
            } else {
                $colapsos += [PSCustomObject]@{
                    "FechaObj"    = [datetime]$d.LastWriteTime
                    "Fecha"       = $d.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
                    "Codigo"      = "Volcado Minidump"
                    "Nombre"      = $d.Name
                    "Modulo"      = if ($driverSospechoso) { $driverSospechoso } else { "ntoskrnl.exe" }
                    "Diagnostico" = "Archivo de memoria física (.dmp) registrado."
                    "Origen"      = "Minidump"
                    "DumpFile"    = $d.Name
                }
            }
        }
    } catch [System.UnauthorizedAccessException] {
        $dumpAccessDenied = $true
        Write-Host "  [!] Acceso denegado a $minidumpDir. Ejecuta como Administrador para inspeccionar minidumps." -ForegroundColor Yellow
    } catch {
        Write-Verbose "Error enumerando minidumps: $($_.Exception.Message)"
    }
}

# Ordenar siempre por [datetime] real descendente antes de seleccionar el último colapso
$colapsos = @($colapsos | Sort-Object -Property FechaObj -Descending)

# 3. Presentación de Resultados
Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "       📊 REPORTE DE INCIDENCIAS BSOD Y COLAPSOS DEL KERNEL         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green

if ($dumpAccessDenied) {
    Write-Host "`n  [AVISO]: Algunos o todos los volcados en $minidumpDir no pudieron leerse por falta de permisos de Administrador." -ForegroundColor Yellow
}

if ($colapsos.Count -gt 0) {
    $colapsos | Format-Table Fecha, Codigo, Nombre, Modulo, Origen -AutoSize

    Write-Host "`n [!] DIAGNÓSTICO DETALLADO DEL ÚLTIMO COLAPSO:" -ForegroundColor Yellow
    $ult = $colapsos[0]
    Write-Host "   • Fecha y Hora    : $($ult.Fecha)" -ForegroundColor White
    Write-Host "   • Error STOP      : $($ult.Nombre) ($($ult.Codigo))" -ForegroundColor Red
    Write-Host "   • Driver Culpable : $($ult.Modulo)" -ForegroundColor Cyan
    Write-Host "   • Origen          : $($ult.Origen)" -ForegroundColor Gray
    Write-Host "   • Diagnóstico     : $($ult.Diagnostico)" -ForegroundColor DarkYellow

    Write-Host "`n [💡] RECOMENDACIÓN TÉCNICA:" -ForegroundColor Green
    if ($ult.Modulo -match "nvlddmkm|amdkmdag|atikmdag|igdkmd|dxgkrnl") {
        Write-Host "   -> El fallo apunta al CONTROLADOR GRÁFICO (GPU)." -ForegroundColor Yellow
        Write-Host "      Acción sugerida: Usar DDU (Display Driver Uninstaller) en Modo Seguro e instalar el driver limpio del fabricante." -ForegroundColor Gray
    } elseif ($ult.Modulo -match "rtwlan|netwtw|tcpip|ndis|bth|athw") {
        Write-Host "   -> El fallo apunta al ADAPTADOR DE RED, WI-FI O BLUETOOTH." -ForegroundColor Yellow
        Write-Host "      Acción sugerida: Reinstalar el controlador oficial de red del fabricante o deshabilitar ahorro de energía del chip." -ForegroundColor Gray
    } elseif ($ult.Codigo -match "0x00000050|0x0000000A|0x00000139|PAGE_FAULT") {
        Write-Host "   -> El fallo apunta a MEMORIA RAM DEFECTUOSA O CORRUPCIÓN DE CONTROLADOR." -ForegroundColor Yellow
        Write-Host "      Acción sugerida: Probar módulos RAM individualmente o ejecutar 'mdsched.exe' (Diagnóstico de memoria de Windows)." -ForegroundColor Gray
    } elseif ($ult.Codigo -match "0x00000124|WHEA") {
        Write-Host "   -> ERROR CRÍTICO DE HARDWARE (WHEA) - CPU / TEMPERATURA / VOLTAJE." -ForegroundColor Red
        Write-Host "      Acción sugerida: Verificar temperaturas de la CPU, limpiar pasta térmica y comprobar estabilidad de la fuente de poder." -ForegroundColor Gray
    } else {
        Write-Host "   -> Ejecutar 'RepararWindows_LaPlaga.ps1' (SFC / DISM) y verificar la salud SMART con 'OraculoHardware_LaPlaga.ps1'." -ForegroundColor Gray
    }
} else {
    Write-Host "`n ✨ Estado Impoluto: No se encontraron registros de pantallas azules recientes en este equipo." -ForegroundColor Green
}

if ($colapsos.Count -gt 0 -and -not $isUnattended) {
    Write-Host "`n --------------------------------------------------------------------" -ForegroundColor DarkCyan
    $exportar = Read-Host " ¿Deseas exportar este informe a un archivo TXT en el Escritorio? (S/N)"
    if ($exportar -match '^[sSyY]') {
        $desktopDir = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
            Get-SoftTechFolder -Name "Desktop"
        } else {
            [Environment]::GetFolderPath("Desktop")
        }
        $rutaTxt = Join-Path $desktopDir "Reporte_BSOD_LaPlaga.txt"
        $lineas = @(
            "==============================================================================",
            "        REPORTE FORENSE DE PANTALLAS AZULES (BSOD) - LA PLAGA",
            "        Equipo: $env:COMPUTERNAME | Fecha: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
            "==============================================================================",
            ""
        )
        foreach ($c in $colapsos) {
            $lineas += "Fecha       : $($c.Fecha)"
            $lineas += "Error       : $($c.Nombre) ($($c.Codigo))"
            $lineas += "Modulo      : $($c.Modulo)"
            $lineas += "Origen      : $($c.Origen)"
            $lineas += "Diagnostico : $($c.Diagnostico)"
            $lineas += "------------------------------------------------------------------------------"
        }
        $lineas | Out-File -FilePath $rutaTxt -Encoding UTF8
        Write-Host " [OK] Informe exportado en: $rutaTxt" -ForegroundColor Green
    }
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "AnalizadorBSOD_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
        isAdmin          = $isAdmin
        crashCount       = $colapsos.Count
        dumpAccessDenied = $dumpAccessDenied
        latestCode       = if ($colapsos.Count -gt 0) { $colapsos[0].Codigo } else { $null }
    }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "`n Presiona Enter para finalizar..." -ExitCode 0
} elseif (-not $isUnattended) {
    [void](Read-Host "`n Presiona Enter para finalizar...")
}

exit 0
