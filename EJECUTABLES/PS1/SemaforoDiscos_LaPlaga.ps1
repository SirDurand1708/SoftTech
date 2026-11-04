<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: SemaforoDiscos_LaPlaga.ps1
  PROPÓSITO: Auditoría forense de salud física SMART de unidades SSD, NVMe y HDD.
             Veredicto pre-formateo para evitar trabajar en discos moribundos.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     💽 LA PLAGA: SEMÁFORO SMART DE SALUD DE DISCOS Y SSD 💽        " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Audita el estado físico de unidades SSD, NVMe y HDD mecánicos.     " -ForegroundColor DarkGray
Write-Host "   Diagnóstico previo indispensable antes de formatear o reparar.     " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n [*] Consultando sensores SMART y telemetría de almacenamiento..." -ForegroundColor Cyan

# 1. Obtener discos físicos desde subsistema de almacenamiento
$physicalDisks = @()
try {
    $physicalDisks = Get-PhysicalDisk -ErrorAction SilentlyContinue
} catch {}

# Fallback con Win32_DiskDrive
$wmiDrives = Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue

# SMART Failure Predictor
$smartPredict = @{}
try {
    $smartQuery = Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction SilentlyContinue
    foreach ($sq in $smartQuery) {
        $smartPredict[$sq.InstanceName] = $sq.PredictFailure
    }
} catch {}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "               📊 REPORTE DE SALUD FÍSICA DE UNIDADES                " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green

$indice = 1
$hayDiscoCritico = $false

if ($physicalDisks -and $physicalDisks.Count -gt 0) {
    foreach ($pd in $physicalDisks) {
        $tamGB = [math]::Round($pd.Size / 1GB, 1)
        $tamTB = [math]::Round($pd.Size / 1TB, 2)
        $tamStr = if ($tamGB -ge 1000) { "$tamTB TB" } else { "$tamGB GB" }
        
        $tipo = switch ($pd.MediaType) {
            3 { "HDD (Mecánico)" }
            4 { "SSD (SATA/NVMe)" }
            default { if ($pd.FriendlyName -match "NVMe|SSD") { "SSD" } else { "Unidad de Disco" } }
        }

        # Estado SMART
        $salud = $pd.HealthStatus # Healthy, Warning, Unhealthy
        $opStatus = ($pd.OperationalStatus -join ", ")

        $colorSalud = [ConsoleColor]::Green
        $veredicto = "🟢 SALUDABLE (100% OPERATIVO)"
        $consejo = "Disco en óptimas condiciones. Seguro proceder con optimización o formateo."

        if ($salud -eq "Warning" -or $opStatus -like "*Degraded*") {
            $colorSalud = [ConsoleColor]::Yellow
            $veredicto = "🟡 ADVERTENCIA (REVISIÓN RECOMENDADA)"
            $consejo = "El disco presenta signos de estrés o degradación. Monitorear respaldos."
        } elseif ($salud -eq "Unhealthy" -or $opStatus -like "*Error*") {
            $colorSalud = [ConsoleColor]::Red
            $veredicto = "🔴 ESTADO CRÍTICO / FALLO INMINENTE"
            $consejo = "¡PELIGRO! El disco tiene daño físico. NO FORMATEAR; clonar datos y cambiar a SSD."
            $hayDiscoCritico = $true
        }

        Write-Host "`n [UNIDAD #$indice] $($pd.FriendlyName)" -ForegroundColor White
        Write-Host "   • Tipo de Medio : $tipo" -ForegroundColor Cyan
        Write-Host "   • Capacidad     : $tamStr" -ForegroundColor White
        Write-Host "   • Veredicto     : " -NoNewline -ForegroundColor DarkGray
        Write-Host "$veredicto" -ForegroundColor $colorSalud
        Write-Host "   • Estado Op.    : $opStatus" -ForegroundColor DarkGray
        Write-Host "   • Consejo       : $consejo" -ForegroundColor DarkYellow
        $indice++
    }
} else {
    # Fallback con WMI Drive
    foreach ($wd in $wmiDrives) {
        $tamGB = [math]::Round($wd.Size / 1GB, 1)
        $status = $wd.Status # OK, Degraded, Pred Fail
        
        $colorSalud = if ($status -eq "OK") { [ConsoleColor]::Green } else { [ConsoleColor]::Red }
        $veredicto = if ($status -eq "OK") { "🟢 SALUDABLE (OK)" } else { "🔴 ALERTA DE FALLO ($status)" }
        
        Write-Host "`n [UNIDAD #$indice] $($wd.Model)" -ForegroundColor White
        Write-Host "   • Capacidad     : $tamGB GB" -ForegroundColor White
        Write-Host "   • Veredicto     : " -NoNewline -ForegroundColor DarkGray
        Write-Host "$veredicto" -ForegroundColor $colorSalud
        $indice++
    }
}

Write-Host "`n --------------------------------------------------------------------" -ForegroundColor DarkCyan
if ($hayDiscoCritico) {
    Write-Host " ⚠️ ALERTA TÉCNICA URGENTE:" -ForegroundColor Red
    Write-Host "   Se detectó al menos un disco con FALLO FÍSICO INMINENTE." -ForegroundColor Yellow
    Write-Host "   Recomendación: No formatees el equipo. Informa al cliente que el disco" -ForegroundColor White
    Write-Host "   debe ser reemplazado por una unidad de estado sólido (SSD) nueva." -ForegroundColor White
} else {
    Write-Host " ✅ RESUMEN: Todos los discos superaron la auditoría física SMART con éxito." -ForegroundColor Green
}
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
