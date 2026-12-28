<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: BlindajeRestauracion_LaPlaga.ps1
  PROPÓSITO: Creación de Punto de Restauración del Sistema, activación de
             Protección del Sistema en unidad del sistema y respaldo preventivo.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA: BLINDAJE Y PUNTO DE RESTAURACIÓN"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LA PLAGA: BLINDAJE Y PUNTO DE RESTAURACIÓN" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "BlindajeRestauracion_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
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
$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
$sysDriveRoot = "$sysDrive\"

if (-not $isUnattended) { Clear-Host }
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "       🛡️ LA PLAGA: BLINDAJE Y PUNTO DE RESTAURACIÓN 🛡️              " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Genera una instantánea de seguridad previa en el kernel de Windows " -ForegroundColor DarkGray
Write-Host "   para proteger al técnico ante fallos imprevistos o clientes difíciles." -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Verificar servicio Volume Shadow Copy (VSS)
Write-Host "`n [1/4] ⚙️ Comprobando servicio de instantáneas de volumen (VSS)..." -ForegroundColor Cyan
$vssReady = $false
try {
    $vss = Get-Service -Name "VSS" -ErrorAction Stop
    if ($vss.StartType -eq "Disabled") {
        Set-Service -Name "VSS" -StartupType Manual -ErrorAction Stop
    }
    if ($vss.Status -ne "Running") {
        Start-Service -Name "VSS" -ErrorAction Stop
    }
    $vssPost = Get-Service -Name "VSS" -ErrorAction Stop
    if ($vssPost.Status -eq "Running") {
        $vssReady = $true
        Write-Host "   [OK] Servicio VSS en línea y operativo." -ForegroundColor Green
    } else {
        Write-Host "   [!] El servicio VSS no alcanzó estado Running (Estado actual: $($vssPost.Status))." -ForegroundColor Yellow
    }
} catch {
    Write-Host "   [!] Advertencia en servicio VSS: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 2. Habilitar Protección del Sistema en unidad del sistema y guardar frecuencia previa
$regPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
$freqExisted = $false
$freqPrevValue = $null
$restorePointCreated = $false
$createErrorMsg = ""

$marcaTiempo = (Get-Date).ToString("yyyy-MM-dd_HH:mm")
$nombrePunto = "SoftTech_PreMantenimiento_$marcaTiempo"

try {
    Write-Host "`n [2/4] 💽 Verificando protección del sistema en la unidad $sysDrive..." -ForegroundColor Cyan
    if (Test-Path -LiteralPath $regPath) {
        $regItem = Get-ItemProperty -LiteralPath $regPath -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
        if ($null -ne $regItem -and $null -ne $regItem.SystemRestorePointCreationFrequency) {
            $freqExisted = $true
            $freqPrevValue = $regItem.SystemRestorePointCreationFrequency
        }
        Set-ItemProperty -LiteralPath $regPath -Name "SystemRestorePointCreationFrequency" -Value 0 -Type DWord -Force -ErrorAction Stop
    }

    $enableOk = $false
    try {
        $enableRes = Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "Enable" -Arguments @{ Drive = $sysDriveRoot } -ErrorAction Stop
        if ($null -eq $enableRes.ReturnValue -or $enableRes.ReturnValue -eq 0) {
            $enableOk = $true
        } else {
            Write-Host "   [!] CIM Enable devolvió ReturnValue: $($enableRes.ReturnValue)" -ForegroundColor DarkYellow
        }
    } catch {
        if (Get-Command Enable-ComputerRestore -ErrorAction SilentlyContinue) {
            try {
                Enable-ComputerRestore -Drive $sysDriveRoot -ErrorAction Stop
                $enableOk = $true
            } catch {
                Write-Host "   [!] No se pudo habilitar protección vía Enable-ComputerRestore: $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        } else {
            Write-Host "   [!] No se pudo habilitar protección vía CIM: $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }

    if ($enableOk) {
        Write-Host "   [OK] Protección de restauración activa en $sysDriveRoot y límite temporal omitido." -ForegroundColor Green
    }

    # 3. Creación del Punto de Restauración vía CIM (compatible PS 5.1 y PS 7+)
    Write-Host "`n [3/4] 🛡️ Inyectando Punto de Restauración de Emergencia..." -ForegroundColor Cyan
    try {
        $createRes = Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "CreateRestorePoint" -Arguments @{
            Description      = $nombrePunto
            RestorePointType = [uint32]0
            EventType        = [uint32]100
        } -ErrorAction Stop

        if ($null -ne $createRes -and $createRes.ReturnValue -eq 0) {
            $restorePointCreated = $true
            Write-Host "   [OK] ¡Instantánea '$nombrePunto' forjada exitosamente!" -ForegroundColor Green
        } else {
            $rv = if ($null -ne $createRes) { $createRes.ReturnValue } else { "null" }
            $createErrorMsg = "CIM ReturnValue=$rv"
            Write-Host "   [-] Error CIM al crear punto de restauración (ReturnValue: $rv)." -ForegroundColor Red
        }
    } catch {
        $cimErr = $_.Exception.Message
        if (Get-Command Checkpoint-Computer -ErrorAction SilentlyContinue) {
            Write-Host "   [!] Fallo CIM ($cimErr), intentando Checkpoint-Computer..." -ForegroundColor Yellow
            try {
                Checkpoint-Computer -Description $nombrePunto -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
                $restorePointCreated = $true
                Write-Host "   [OK] ¡Instantánea '$nombrePunto' forjada vía Checkpoint-Computer!" -ForegroundColor Green
            } catch {
                $createErrorMsg = $_.Exception.Message
                Write-Host "   [-] No se pudo crear el punto de restauración: $createErrorMsg" -ForegroundColor Red
            }
        } else {
            $createErrorMsg = $cimErr
            Write-Host "   [-] No se pudo crear el punto de restauración: $createErrorMsg" -ForegroundColor Red
        }
    }
} finally {
    # Restaurar el valor previo de SystemRestorePointCreationFrequency en registro
    if (Test-Path -LiteralPath $regPath) {
        try {
            if ($freqExisted) {
                Set-ItemProperty -LiteralPath $regPath -Name "SystemRestorePointCreationFrequency" -Value $freqPrevValue -Type DWord -Force -ErrorAction SilentlyContinue
            } else {
                Remove-ItemProperty -LiteralPath $regPath -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
            }
        } catch {
            Write-Verbose "No se pudo restaurar SystemRestorePointCreationFrequency: $($_.Exception.Message)"
        }
    }
}

# 4. Listar puntos existentes en el sistema vía CIM
Write-Host "`n [4/4] 📋 Puntos de Restauración disponibles en esta máquina:" -ForegroundColor Cyan
try {
    $puntos = @(Get-CimInstance -Namespace "root/default" -ClassName "SystemRestore" -ErrorAction Stop | Sort-Object SequenceNumber -Descending | Select-Object -First 5)
    if ($puntos.Count -gt 0) {
        foreach ($p in $puntos) {
            $fechaFmt = if ($p.CreationTime -is [datetime]) {
                $p.CreationTime.ToString("dd/MM/yyyy HH:mm:ss")
            } else {
                try {
                    [System.Management.ManagementDateTimeConverter]::ToDateTime([string]$p.CreationTime).ToString("dd/MM/yyyy HH:mm:ss")
                } catch {
                    [string]$p.CreationTime
                }
            }
            Write-Host "   • [Seq #$($p.SequenceNumber)] $fechaFmt - $($p.Description)" -ForegroundColor White
        }
    } else {
        Write-Host "   [i] No se devolvieron puntos previos en la lista o están en preparación." -ForegroundColor DarkGray
    }
} catch {
    Write-Host "   [i] No se pudieron enumerar los puntos existentes: $($_.Exception.Message)" -ForegroundColor DarkGray
}

$finalExit = if ($restorePointCreated) { 0 } else { 1 }
$finalStatus = if ($restorePointCreated) { "OK" } else { "ERROR" }

if ($restorePointCreated) {
    Write-Host "`n ====================================================================" -ForegroundColor Green
    Write-Host "     ✅ EQUIPO BLINDADO: PUEDES PROCEDER CON SEGURIDAD TOTAL         " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Green
    Write-Host " Si requieres revertir cambios en el futuro:" -ForegroundColor Cyan
    Write-Host "  1. Ejecuta 'rstrui.exe' para abrir el Restaurador de Windows." -ForegroundColor White
    Write-Host "  2. O presiona 'R' ahora mismo para probar la consola de restauración." -ForegroundColor White
} else {
    Write-Host "`n ====================================================================" -ForegroundColor Red
    Write-Host "     ❌ FALLO AL BLINDAR EL EQUIPO (NO SE CREÓ LA INSTANTÁNEA)       " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Red
    if ($createErrorMsg) {
        Write-Host " Motivo: $createErrorMsg" -ForegroundColor DarkRed
    }
    Write-Host " Revisa que Protección del Sistema esté habilitada en $sysDrive y espacio libre suficiente." -ForegroundColor Yellow
}
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "BlindajeRestauracion_LaPlaga" -ExitCode $finalExit -Status $finalStatus -Data @{
        drive               = $sysDriveRoot
        vssReady            = $vssReady
        restorePointCreated = $restorePointCreated
        restorePointName    = $nombrePunto
        error               = $createErrorMsg
    }
}

if (-not $isUnattended) {
    $opc = Read-Host "`n Presione 'R' para abrir Restaurar Sistema o Enter para finalizar"
    if ($opc -match '^[rR]$') {
        Start-Process "rstrui.exe"
    }
}

exit $finalExit
