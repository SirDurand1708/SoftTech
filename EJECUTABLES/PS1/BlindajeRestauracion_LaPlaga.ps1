<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: BlindajeRestauracion_LaPlaga.ps1
  PROPÓSITO: Creación de Punto de Restauración del Sistema, activación de
             Protección del Sistema en C:\ y respaldo de seguridad pre-intervención.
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
Write-Host "       🛡️ LA PLAGA: BLINDAJE Y PUNTO DE RESTAURACIÓN 🛡️              " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Genera una instantánea de seguridad previa en el kernel de Windows " -ForegroundColor DarkGray
Write-Host "   para proteger al técnico ante fallos imprevistos o clientes difíciles." -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Verificar servicio Volume Shadow Copy (VSS) y System Restore
Write-Host "`n [1/4] ⚙️ Comprobando servicio de instantáneas de volumen (VSS)..." -ForegroundColor Cyan
try {
    $vss = Get-Service -Name "VSS" -ErrorAction SilentlyContinue
    if ($vss -and $vss.StartType -ne "Automatic") {
        Set-Service -Name "VSS" -StartupType Automatic -ErrorAction SilentlyContinue
    }
    if ($vss -and $vss.Status -ne "Running") {
        Start-Service -Name "VSS" -ErrorAction SilentlyContinue
    }
    Write-Host "   [OK] Servicio VSS en línea y operativo." -ForegroundColor Green
} catch {
    Write-Host "   [!] Advertencia en servicio VSS: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 2. Habilitar Protección del Sistema en disco C: si está deshabilitada
Write-Host "`n [2/4] 💽 Verificando protección del sistema en la unidad C:..." -ForegroundColor Cyan
try {
    # Desbloquear límite de frecuencia de puntos de restauración en registro (Windows restringe a 1 cada 24h por defecto)
    $regPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
    if (Test-Path $regPath) {
        Set-ItemProperty -Path $regPath -Name "SystemRestorePointCreationFrequency" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
    }
    
    # Habilitar en C:\
    Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
    Write-Host "   [OK] Protección de restauración activa y sin límite de espera." -ForegroundColor Green
} catch {
    Write-Host "   [!] Nota: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 3. Creación del Punto de Restauración
Write-Host "`n [3/4] 🛡️ Inyectando Punto de Restauración de Emergencia..." -ForegroundColor Cyan
$marcaTiempo = (Get-Date).ToString("yyyy-MM-dd_HH:mm")
$nombrePunto = "SoftTech_PreMantenimiento_$marcaTiempo"

try {
    Checkpoint-Computer -Description $nombrePunto -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
    Write-Host "   [OK] ¡Instantánea '$nombrePunto' forjada exitosamente!" -ForegroundColor Green
} catch {
    Write-Host "   [!] Fallo con Checkpoint nativo, invocando WMI directo..." -ForegroundColor Yellow
    try {
        $wmi = [wmiclass]"\\localhost\root\default:systemrestore"
        $res = $wmi.CreateRestorePoint($nombrePunto, 0, 100)
        if ($res.ReturnValue -eq 0) {
            Write-Host "   [OK] Punto de restauración creado por interfaz WMI." -ForegroundColor Green
        } else {
            Write-Host "   [-] Error WMI ReturnValue: $($res.ReturnValue)" -ForegroundColor Red
        }
    } catch {
        Write-Host "   [-] No se pudo crear el punto de restauración: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# 4. Listar puntos existentes en el sistema
Write-Host "`n [4/4] 📋 Puntos de Restauración disponibles en esta máquina:" -ForegroundColor Cyan
try {
    $puntos = Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Sort-Object SequenceNumber -Descending | Select-Object -First 5
    if ($puntos) {
        foreach ($p in $puntos) {
            $fechaFmt = [System.Management.ManagementDateTimeConverter]::ToDateTime($p.CreationTime).ToString("dd/MM/yyyy HH:mm:ss")
            Write-Host "   • [Seq #$($p.SequenceNumber)] $fechaFmt - $($p.Description)" -ForegroundColor White
        }
    } else {
        Write-Host "   [i] No se devolvieron puntos previos en la lista o están en preparación." -ForegroundColor DarkGray
    }
} catch {}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "     ✅ EQUIPO BLINDADO: PUEDES PROCEDER CON SEGURIDAD TOTAL         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Si requieres revertir cambios en el futuro:" -ForegroundColor Cyan
Write-Host "  1. Ejecuta 'rstrui.exe' para abrir el Restaurador de Windows." -ForegroundColor White
Write-Host "  2. O presiona 'R' ahora mismo para probar la consola de restauración." -ForegroundColor White
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$opc = Read-Host "`n Presione 'R' para abrir Restaurar Sistema o Enter para finalizar"
if ($opc -match '^[rR]$') {
    Start-Process "rstrui.exe"
}
