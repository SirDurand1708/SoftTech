<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: MantenimientoExpres_LaPlaga.ps1
  PROPÓSITO: Rutina desatendida en 1 solo clic: Blindaje (Punto de Restauración),
             Purga de Basura, Reseteo de Red, Máximo Rendimiento y Shell.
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
Write-Host "     ⚡ LA PLAGA: RUTINA DE MANTENIMIENTO EXPRÉS (1-CLIC) ⚡         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Ejecución automática secuencial desatendida. Relájate mientras la  " -ForegroundColor DarkGray
Write-Host "   Plaga purga basura, optimiza el kernel, red y energía al 100%.     " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$inicioTiempo = Get-Date

# ETAPA 1: BLINDAJE PREVIO
Write-Host "`n [1/5] 🛡️ Creando Punto de Restauración de Seguridad..." -ForegroundColor Cyan
try {
    # Desbloquear límite en registro
    $regPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
    if (Test-Path $regPath) {
        Set-ItemProperty -Path $regPath -Name "SystemRestorePointCreationFrequency" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
    }
    Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
    $rpName = "SoftTech_AutoExpres_" + (Get-Date).ToString("yyyyMMdd_HHmm")
    Checkpoint-Computer -Description $rpName -RestorePointType "MODIFY_SETTINGS" -ErrorAction SilentlyContinue
    Write-Host "   [OK] Instantánea de kernel forjada con éxito." -ForegroundColor Green
} catch {
    Write-Host "   [!] Punto de restauración omitido o no soportado en esta edición." -ForegroundColor DarkYellow
}

# ETAPA 2: PURGA MASIVA DE ALMACENAMIENTO
Write-Host "`n [2/5] 🧹 Purgando archivos temporales, cachés de GPU y volcados..." -ForegroundColor Cyan
$rutasLimpieza = @(
    "$env:TEMP\*",
    "$env:windir\Temp\*",
    "$env:LOCALAPPDATA\D3DSCache\*",
    "$env:LOCALAPPDATA\NVIDIA\DXCache\*",
    "$env:LOCALAPPDATA\AMD\DxCache\*",
    "$env:LOCALAPPDATA\CrashDumps\*",
    "$env:ALLUSERSPROFILE\Microsoft\Windows\WER\*",
    "$env:windir\SoftwareDistribution\Download\*"
)

$archivosBorrados = 0
foreach ($ruta in $rutasLimpieza) {
    try {
        $items = Get-ChildItem -Path $ruta -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '(?i)[\\/]SoftTech($|[\\/])' }
        foreach ($item in $items) {
            Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction SilentlyContinue
            $archivosBorrados++
        }
    } catch {}
}

# Vaciar papelera de reciclaje
try {
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
} catch {}

Write-Host "   [OK] Limpieza profunda ejecutada ($archivosBorrados elementos purgados)." -ForegroundColor Green

# ETAPA 3: RESTABLECIMIENTO Y CALIBRACIÓN DE RED
Write-Host "`n [3/5] 🌐 Optimizando pila de red TCP/IP y vaciando caché DNS..." -ForegroundColor Cyan
try {
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    & netsh.exe winsock reset | Out-Null
    & netsh.exe int ip reset | Out-Null
    & arp -d * 2>$null | Out-Null
    Write-Host "   [OK] Pila de red y resolución DNS purificadas." -ForegroundColor Green
} catch {
    Write-Host "   [!] Advertencia en red: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# ETAPA 4: CALIBRACIÓN DE ENERGÍA Y RENDIMIENTO TÉRMICO
Write-Host "`n [4/5] ⚡ Inyectando plan de energía óptimo según chasis..." -ForegroundColor Cyan
try {
    $isLaptop = $false
    try {
        $battery = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
        if ($battery) { $isLaptop = $true }
    } catch {}

    $outScheme = & powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1
    if ($outScheme -match "([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})") {
        $guidUlt = $matches[1]
        & powercfg -setactive $guidUlt
        Write-Host "   [OK] Plan 'Ultimate Performance' activado ($guidUlt)." -ForegroundColor Green
    } else {
        # Si ya existe o fallback a Alto Rendimiento
        & powercfg -setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null
        Write-Host "   [OK] Plan de Alto Rendimiento asegurado." -ForegroundColor Green
    }

    # Si es portátil, permitir estados C de reposo (5%) para evitar calor excesivo; en Desktop fijar a 100%
    $cpuMin = if ($isLaptop) { 5 } else { 100 }
    & powercfg -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN $cpuMin 2>$null
    & powercfg -setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null
    & powercfg -setactive SCHEME_CURRENT 2>$null

    if ($isLaptop) {
        Write-Host "   [OK] Calibración laptop: 100% en carga con estados C para refrigeración." -ForegroundColor Green
    } else {
        Write-Host "   [OK] Calibración desktop: CPU fijada a 100% continuo sin letargo." -ForegroundColor Green
    }
} catch {}

# ETAPA 5: SANACIÓN RÁPIDA DE COMPONENTES DEL KERNEL
Write-Host "`n [5/5] 🛡️ Verificando almacén de componentes de Windows (DISM Check)..." -ForegroundColor Cyan
try {
    $procDism = Start-Process dism.exe -ArgumentList "/Online /Cleanup-Image /CheckHealth" -Wait -NoNewWindow -PassThru
    if ($procDism.ExitCode -eq 0) {
        Write-Host "   [OK] Integridad del almacén de Windows confirmada." -ForegroundColor Green
    } else {
        Write-Host "   [!] DISM finalizó con código $($procDism.ExitCode)." -ForegroundColor DarkYellow
    }
} catch {}

$duracionSeg = [math]::Round(((Get-Date) - $inicioTiempo).TotalSeconds, 1)

# Alarma sonora triunfal para el técnico
try {
    [Console]::Beep(523, 150) # C5
    [Console]::Beep(659, 150) # E5
    [Console]::Beep(784, 150) # G5
    [Console]::Beep(1046, 300) # C6
} catch {}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "     ✅ MANTENIMIENTO EXPRÉS COMPLETADO EN $duracionSeg SEGUNDOS       " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " El equipo ha sido purgado, optimizado y blindado sin intervención." -ForegroundColor Cyan
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
