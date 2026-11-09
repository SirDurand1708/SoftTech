<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: AnalizadorBSOD_LaPlaga.ps1
  PROPÓSITO: Análisis forense de pantallas azules (BSOD), lectura de minidumps,
             código de BugCheck, driver causante y reporte al técnico.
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
Write-Host "       🔍 LA PLAGA: FORENSE DE PANTALLAS AZULES (BSOD) 🔍            " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Diagnostica reinicios repentinos, códigos STOP, drivers fallidos   " -ForegroundColor DarkGray
Write-Host "   (Nvidia, AMD, Wi-Fi, Realtek) y estado de memorias RAM o discos.   " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# Diccionario de Códigos de Parada Comunes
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

$colapsos = @()

# 1. Búsqueda en el Visor de Eventos del Sistema (ID 1001 - BugCheck)
Write-Host "`n [*] Consultando el historial de eventos críticos de Windows (Event ID 1001)..." -ForegroundColor Cyan
try {
    $eventos = Get-WinEvent -FilterHashtable @{LogName='System'; Id=1001} -MaxEvents 10 -ErrorAction SilentlyContinue |
               Where-Object { $_.Message -match "0x[0-9a-fA-F]{8}" -or $_.Message -match "comprobación de errores" -or $_.Message -match "bugcheck" }

    foreach ($ev in $eventos) {
        $msg = $ev.Message
        $codigoHex = "Desconocido"
        if ($msg -match "(0x[0-9a-fA-F]{8})") {
            $codigoHex = $matches[1].ToUpper()
        }
        
        $nombreBsod = if ($tablaBugChecks.ContainsKey($codigoHex)) { $tablaBugChecks[$codigoHex].Nombre } else { "STOP $codigoHex" }
        $causaDiag  = if ($tablaBugChecks.ContainsKey($codigoHex)) { $tablaBugChecks[$codigoHex].Causa } else { "Consultar código STOP." }
        
        # Buscar driver culpable en el mensaje
        $modulo = "Kernel / NTOSKRNL"
        if ($msg -match "([a-zA-Z0-9_\-]+\.sys)") {
            $modulo = $matches[1].ToLower()
        }

        $colapsos += [PSCustomObject]@{
            "Fecha"       = $ev.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
            "Codigo"      = $codigoHex
            "Nombre"      = $nombreBsod
            "Modulo"      = $modulo
            "Diagnostico" = $causaDiag
            "Origen"      = "Registro de Eventos"
        }
    }
} catch {
    # Continuar con Minidumps
}

# 2. Búsqueda de archivos Minidump en C:\Windows\Minidump
$minidumpDir = "$env:windir\Minidump"
if (Test-Path -LiteralPath $minidumpDir) {
    Write-Host " [*] Analizando volcados físicos en $minidumpDir..." -ForegroundColor Cyan
    $dumps = Get-ChildItem -Path $minidumpDir -Filter "*.dmp" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 5
    
    foreach ($d in $dumps) {
        $yaEsta = $colapsos | Where-Object { [math]::Abs(((Get-Date $_.Fecha) - $d.LastWriteTime).TotalMinutes) -lt 3 }
        if (-not $yaEsta) {
            # Extraer strings del dump para buscar drivers .sys sospechosos
            $driverSospechoso = "ntoskrnl.exe"
            try {
                $rawBytes = [System.IO.File]::ReadAllBytes($d.FullName)
                $ascii = [System.Text.Encoding]::ASCII.GetString($rawBytes)
                $matchesSys = [regex]::Matches($ascii, "([a-zA-Z0-9_\-]{3,25}\.sys)")
                $sysCount = @{}
                foreach ($m in $matchesSys) {
                    $name = $m.Groups[1].Value.ToLower()
                    if ($name -notmatch "ntfs\.sys|fltmgr\.sys|wdf01000\.sys") {
                        if (-not $sysCount.ContainsKey($name)) { $sysCount[$name] = 0 }
                        $sysCount[$name]++
                    }
                }
                $topSys = $sysCount.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
                if ($topSys) { $driverSospechoso = $topSys.Key }
            } catch {}

            $colapsos += [PSCustomObject]@{
                "Fecha"       = $d.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
                "Codigo"      = "Volcado Minidump"
                "Nombre"      = $d.Name
                "Modulo"      = $driverSospechoso
                "Diagnostico" = "Archivo de memoria física (.dmp) registrado."
                "Origen"      = "Minidump"
            }
        }
    }
}

# 3. Presentación de Resultados
Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "       📊 REPORTE DE INCIDENCIAS BSOD Y COLAPSOS DEL KERNEL         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green

if ($colapsos.Count -gt 0) {
    $colapsos | Format-Table Fecha, Codigo, Nombre, Modulo -AutoSize

    Write-Host "`n [!] DIAGNÓSTICO DETALLADO DEL ÚLTIMO COLAPSO:" -ForegroundColor Yellow
    $ult = $colapsos[0]
    Write-Host "   • Fecha y Hora : $($ult.Fecha)" -ForegroundColor White
    Write-Host "   • Error STOP   : $($ult.Nombre) ($($ult.Codigo))" -ForegroundColor Red
    Write-Host "   • Driver Culpable : $($ult.Modulo)" -ForegroundColor Cyan
    Write-Host "   • Diagnóstico  : $($ult.Diagnostico)" -ForegroundColor DarkYellow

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

Write-Host "`n --------------------------------------------------------------------" -ForegroundColor DarkCyan
$exportar = Read-Host " ¿Deseas exportar este informe a un archivo TXT en el Escritorio? (S/N)"
if ($exportar -match "^[sSyY]") {
    $rutaTxt = Join-Path ([Environment]::GetFolderPath("Desktop")) "Reporte_BSOD_LaPlaga.txt"
    $lineas = @(
        "==============================================================================",
        "        REPORTE FORENSE DE PANTALLAS AZULES (BSOD) - LA PLAGA",
        "        Equipo: $env:COMPUTERNAME | Fecha: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
        "==============================================================================",
        ""
    )
    foreach ($c in $colapsos) {
        $lineas += "Fecha    : $($c.Fecha)"
        $lineas += "Error    : $($c.Nombre) ($($c.Codigo))"
        $lineas += "Modulo   : $($c.Modulo)"
        $lineas += "Diagnostico : $($c.Diagnostico)"
        $lineas += "------------------------------------------------------------------------------"
    }
    $lineas | Out-File -FilePath $rutaTxt -Encoding UTF8
    Write-Host " [OK] Informe exportado en: $rutaTxt" -ForegroundColor Green
}

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
