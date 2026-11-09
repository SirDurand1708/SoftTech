# ==============================================================================
# SEMAFORO SMART DE SALUD DE DISCOS Y SSD - SOFTTECH SOVEREIGN
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "SEMAFORO SMART DE DISCOS Y SSD - SOFTTECH SOVEREIGN"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [AVISO]: Ejecutando en modo estandar. Algunos atributos SMART avanzados podrian requerir Administrador." -ForegroundColor DarkYellow
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "         SEMAFORO SMART DE SALUD DE DISCOS Y SSD // LA PLAGA         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Audita el estado fisico de unidades SSD, NVMe y HDD mecanicos.     " -ForegroundColor DarkGray
Write-Host "   Diagnostico previo indispensable antes de formatear o reparar.     " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n [*] Consultando sensores SMART y telemetria de almacenamiento..." -ForegroundColor Cyan

# 1. Obtener discos fisicos desde subsistema de almacenamiento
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
Write-Host "               REPORTE DE SALUD FISICA DE UNIDADES                   " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green

$indice = 1
$hayDiscoCritico = $false

if ($physicalDisks -and $physicalDisks.Count -gt 0) {
    foreach ($pd in $physicalDisks) {
        $tamGB = [math]::Round($pd.Size / 1GB, 1)
        $tamTB = [math]::Round($pd.Size / 1TB, 2)
        $tamStr = if ($tamGB -ge 1000) { "$tamTB TB" } else { "$tamGB GB" }
        
        $tipo = switch ($pd.MediaType) {
            3 { "HDD (Mecanico)" }
            4 { "SSD (SATA/NVMe)" }
            default { if ($pd.FriendlyName -match "NVMe|SSD") { "SSD" } else { "Unidad de Disco" } }
        }

        # Estado SMART
        $salud = $pd.HealthStatus # Healthy, Warning, Unhealthy
        $opStatus = ($pd.OperationalStatus -join ", ")

        # Comprobar predicción SMART WMI si coincide con este disco
        $prediccionFallo = $false
        foreach ($inst in $smartPredict.Keys) {
            if ($smartPredict[$inst] -eq $true) {
                $matchingWmi = $wmiDrives | Where-Object { $inst -like "*$($_.PNPDeviceID)*" -or $_.PNPDeviceID -like "*$inst*" }
                if ($matchingWmi -and ($matchingWmi.Model -like "*$($pd.FriendlyName)*" -or $pd.FriendlyName -like "*$($matchingWmi.Model)*")) {
                    $prediccionFallo = $true
                } elseif ($physicalDisks.Count -eq 1 -or $wmiDrives.Count -eq 1) {
                    $prediccionFallo = $true
                }
            }
        }

        $colorSalud = [ConsoleColor]::Green
        $veredicto = "[SALUDABLE] (100% OPERATIVO)"
        $consejo = "Disco en optimas condiciones. Seguro proceder con optimizacion o formateo."

        if ($prediccionFallo) {
            $colorSalud = [ConsoleColor]::Red
            $veredicto = "[ESTADO CRITICO] (PREDICCION SMART DE FALLO INMINENTE)"
            $consejo = "PELIGRO! El sensor SMART reporta fallo inminente. NO FORMATEAR; clonar y cambiar a SSD."
            $hayDiscoCritico = $true
        } elseif ($salud -eq "Warning" -or $opStatus -like "*Degraded*") {
            $colorSalud = [ConsoleColor]::Yellow
            $veredicto = "[ADVERTENCIA] (REVISION RECOMENDADA)"
            $consejo = "El disco presenta signos de estres o degradacion. Monitorear respaldos."
        } elseif ($salud -eq "Unhealthy" -or $opStatus -like "*Error*") {
            $colorSalud = [ConsoleColor]::Red
            $veredicto = "[ESTADO CRITICO] (FALLO INMINENTE)"
            $consejo = "PELIGRO! El disco tiene dano fisico. NO FORMATEAR; clonar datos y cambiar a SSD."
            $hayDiscoCritico = $true
        }

        Write-Host "`n [UNIDAD #$indice] $($pd.FriendlyName)" -ForegroundColor White
        Write-Host "   * Tipo de Medio : $tipo" -ForegroundColor Cyan
        Write-Host "   * Capacidad     : $tamStr" -ForegroundColor White
        Write-Host "   * Veredicto     : " -NoNewline -ForegroundColor DarkGray
        Write-Host "$veredicto" -ForegroundColor $colorSalud
        Write-Host "   * Estado Op.    : $opStatus" -ForegroundColor DarkGray
        Write-Host "   * Consejo       : $consejo" -ForegroundColor DarkYellow
        $indice++
    }
} else {
    # Fallback con WMI Drive
    foreach ($wd in $wmiDrives) {
        $tamGB = [math]::Round($wd.Size / 1GB, 1)
        $status = $wd.Status # OK, Degraded, Pred Fail
        
        $prediccionFallo = $false
        foreach ($inst in $smartPredict.Keys) {
            if ($smartPredict[$inst] -eq $true -and ($inst -like "*$($wd.PNPDeviceID)*" -or $wd.PNPDeviceID -like "*$inst*")) {
                $prediccionFallo = $true
            }
        }

        $colorSalud = if (-not $prediccionFallo -and $status -eq "OK") { [ConsoleColor]::Green } else { [ConsoleColor]::Red }
        $veredicto = if ($prediccionFallo) { 
            "[ESTADO CRITICO] (FALLO SMART PREDICHO)" 
        } elseif ($status -eq "OK") { 
            "[SALUDABLE] (OK)" 
        } else { 
            "[ALERTA DE FALLO] ($status)" 
        }
        
        if ($prediccionFallo -or $status -ne "OK") { $hayDiscoCritico = $true }

        Write-Host "`n [UNIDAD #$indice] $($wd.Model)" -ForegroundColor White
        Write-Host "   * Capacidad     : $tamGB GB" -ForegroundColor White
        Write-Host "   * Veredicto     : " -NoNewline -ForegroundColor DarkGray
        Write-Host "$veredicto" -ForegroundColor $colorSalud
        $indice++
    }
}

Write-Host "`n --------------------------------------------------------------------" -ForegroundColor DarkCyan
if ($hayDiscoCritico) {
    Write-Host " [!] ALERTA TECNICA URGENTE:" -ForegroundColor Red
    Write-Host "   Se detecto al menos un disco con FALLO FISICO INMINENTE." -ForegroundColor Yellow
    Write-Host "   Recomendacion: No formatees el equipo. Informa al cliente que el disco" -ForegroundColor White
    Write-Host "   debe ser reemplazado por una unidad de estado solido (SSD) nueva." -ForegroundColor White
} else {
    Write-Host " [OK] RESUMEN: Todos los discos superaron la auditoria fisica SMART con exito." -ForegroundColor Green
}
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`nPresiona Enter para finalizar..." -ForegroundColor Gray
try { $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown") } catch { Read-Host }
