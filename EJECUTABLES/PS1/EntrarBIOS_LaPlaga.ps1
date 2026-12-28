# ==============================================================================
# ACCESO DIRECTO AL FIRMWARE UEFI / BIOS - REINO DE LA PLAGA
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "PORTAL A LA BIOS - EL REY EXANIME"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "PORTAL A LA BIOS - EL REY EXANIME" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if ($isUnattended) {
    Write-Warning "[ABORTADO] EntrarBIOS_LaPlaga no puede ejecutarse en modo desatendido o no interactivo (evita reinicio accidental)."
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "EntrarBIOS_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "UnattendedNotAllowed" }
    }
    exit 2
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "EntrarBIOS_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
    if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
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

Clear-Host
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       APERTURA DEL FIRMWARE UEFI / BIOS: ARTHAS MENETHIL                     " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Inspeccionando arquitectura de arranque y registros de la placa base..." -ForegroundColor DarkGray
Write-Host ""

# 2. Diagnostico certero de compatibilidad UEFI (sin falsos positivos por discos secundarios ni C:\EFI)
$esUEFI = $null
$metodoDeteccion = "Indeterminado"

if ($env:firmware_type -eq 'UEFI') {
    $esUEFI = $true
    $metodoDeteccion = "firmware_type=UEFI"
} elseif ($env:firmware_type -eq 'Legacy') {
    $esUEFI = $false
    $metodoDeteccion = "firmware_type=Legacy"
}

if ($null -eq $esUEFI) {
    $peType = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control" -Name "PEFirmwareType" -ErrorAction SilentlyContinue).PEFirmwareType
    if ($peType -eq 2) {
        $esUEFI = $true
        $metodoDeteccion = "PEFirmwareType=2"
    } elseif ($peType -eq 1) {
        $esUEFI = $false
        $metodoDeteccion = "PEFirmwareType=1"
    }
}

if ($null -eq $esUEFI) {
    try {
        $null = Confirm-SecureBootUEFI -ErrorAction Stop
        $esUEFI = $true
        $metodoDeteccion = "Confirm-SecureBootUEFI"
    } catch [System.PlatformNotSupportedException] {
        $esUEFI = $false
        $metodoDeteccion = "PlatformNotSupportedException"
    } catch {
        # UnauthorizedAccessException u otro error -> continuar a verificacion de arranque
        Write-Verbose "Confirm-SecureBootUEFI no concluyente: $($_.Exception.Message)"
    }
}

if ($null -eq $esUEFI) {
    $bootGpt = @(Get-Disk -ErrorAction SilentlyContinue | Where-Object { ($_.IsSystem -or $_.IsBoot) -and $_.PartitionStyle -eq "GPT" })
    if ($bootGpt.Count -gt 0) {
        $esUEFI = $true
        $metodoDeteccion = "BootDiskGPT"
    } else {
        $bcdOut = (& bcdedit.exe /enum '{current}' 2>$null) -join "`n"
        if ($bcdOut -match 'winload\.efi') {
            $esUEFI = $true
            $metodoDeteccion = "bcdedit:winload.efi"
        } else {
            $esUEFI = $false
            $metodoDeteccion = "FallbackLegacy"
        }
    }
}

if (-not $esUEFI) {
    Write-Host "[CONDENA]: El equipo opera bajo modo Legacy / MBR ($metodoDeteccion)." -ForegroundColor Red
    Write-Host "   El firmware CSM carece de registros NVRAM para aceptar redireccion por software." -ForegroundColor DarkYellow
    Write-Host "   Debes reiniciar manualmente y pulsar F2, F10, Esc o Supr durante el encendido." -ForegroundColor Gray
    Write-Host ""
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "EntrarBIOS_LaPlaga" -ExitCode 1 -Status "ERROR" -Data @{ isUefi = $false; detection = $metodoDeteccion }
    }
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "Presiona Enter para retirarte..." -ExitCode 1
    } else {
        [void](Read-Host "Presiona Enter para retirarte...")
    }
    exit 1
}

Write-Host "  Plataforma UEFI validada con exito ($metodoDeteccion)." -ForegroundColor Green
Write-Host "  La sentencia hacia la BIOS esta lista para ser ejecutada." -ForegroundColor Yellow
Write-Host ""
Write-Host "  [ADVERTENCIA]: El reinicio forzado (/f /t 0) cerrara TODAS las aplicaciones" -ForegroundColor Red
Write-Host "                 abiertas inmediatamente SIN guardar cambios pendientes." -ForegroundColor Red
Write-Host ""

$confirmacion = Read-Host "Deseas ejecutar el reinicio forzado a la BIOS en este instante? (S/N)"

if ($confirmacion -match '^(?i)(?:s|si|sí|y|yes)$') {
    Write-Host ""
    Write-Host "  [1/1] Inyectando bandera en la NVRAM y ordenando reinicio inmediato..." -ForegroundColor Cyan
    Start-Sleep -Milliseconds 800

    $procesoReinicio = Start-Process -FilePath "shutdown.exe" -ArgumentList "/r /fw /f /t 0" -NoNewWindow -PassThru -Wait
    $fwExit = if ($procesoReinicio) { $procesoReinicio.ExitCode } else { -1 }

    if ($fwExit -ne 0) {
        Write-Host ""
        Write-Host "  [FALLO DE FIRMWARE OEM]: La placa madre rechazo la bandera directa /fw (codigo: $fwExit)." -ForegroundColor Red
        Write-Host "  Intentando desvio hacia el Menu de Recuperacion Avanzada (/r /o /f /t 0)..." -ForegroundColor Yellow
        Start-Sleep -Seconds 1
        & shutdown.exe /r /o /f /t 0
        $advExit = $LASTEXITCODE
        if ($advExit -ne 0) {
            Write-Host ""
            Write-Host "  [ERROR CRITICO]: Tampoco se pudo iniciar el Menu de Recuperacion Avanzada (codigo: $advExit)." -ForegroundColor Red
            Write-Host "  Instrucciones manuales:" -ForegroundColor Yellow
            Write-Host "    1. Guarda tu trabajo y reinicia manualmente." -ForegroundColor Gray
            Write-Host "    2. Durante el arranque pulsa repetidamente F2, Supr/Del, F10 o Esc (segun fabricante)." -ForegroundColor Gray
            Write-Host "    3. Alternativa: Configuracion > Sistema > Recuperacion > Inicio avanzado > Reiniciar ahora." -ForegroundColor Gray
            Write-Host ""
            if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
                Write-SoftTechModuleResult -ModuleId "EntrarBIOS_LaPlaga" -ExitCode 1 -Status "ERROR" -Data @{
                    isUefi    = $true
                    detection = $metodoDeteccion
                    fwExit    = $fwExit
                    advExit   = $advExit
                }
            }
            if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
                Wait-SoftTechExit -Prompt "Presiona Enter para cerrar la consola..." -ExitCode 1
            } else {
                [void](Read-Host "Presiona Enter para cerrar la consola...")
            }
            exit 1
        }
    }

    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "EntrarBIOS_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
            isUefi    = $true
            detection = $metodoDeteccion
            fwExit    = $fwExit
        }
    }
    exit 0
} else {
    Write-Host ""
    Write-Host "Operacion cancelada. Tu sistema permanece en el plano de los vivos." -ForegroundColor DarkGray
    Write-Host ""
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "EntrarBIOS_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "UserCancelled" }
    }
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "Presiona Enter para cerrar la consola..." -ExitCode 2
    } else {
        [void](Read-Host "Presiona Enter para cerrar la consola...")
    }
    exit 2
}
