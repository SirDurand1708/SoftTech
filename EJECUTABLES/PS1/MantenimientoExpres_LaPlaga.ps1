<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: MantenimientoExpres_LaPlaga.ps1
  PROPÓSITO: Rutina desatendida en 1 solo clic: Blindaje (Punto de Restauración),
             Purga segura de Basura, Reseteo de Red, Máximo Rendimiento y DISM.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA: RUTINA DE MANTENIMIENTO EXPRÉS (1-CLIC)"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LA PLAGA: RUTINA DE MANTENIMIENTO EXPRÉS (1-CLIC)" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "MantenimientoExpres_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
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
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
            exit 2
        }
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
$sysDriveRoot = "$sysDrive\"
$huboErrores = $false

if (-not $isUnattended) { Clear-Host }
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     ⚡ LA PLAGA: RUTINA DE MANTENIMIENTO EXPRÉS (1-CLIC) ⚡         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Ejecución automática secuencial desatendida. Relájate mientras la  " -ForegroundColor DarkGray
Write-Host "   Plaga purga basura, optimiza el kernel, red y energía al 100%.     " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$inicioTiempo = Get-Date

# Helper seguro de purga sin atravesar junctions ni reparse points (incluyendo ancestros)
function Test-NoReparseAncestors {
    param([Parameter(Mandatory = $true)][string]$PathToCheck)
    try {
        $curr = (Get-Item -LiteralPath $PathToCheck -Force -ErrorAction Stop).FullName
        while ($curr) {
            $item = Get-Item -LiteralPath $curr -Force -ErrorAction Stop
            if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                return $false
            }
            $parent = [System.IO.Path]::GetDirectoryName($curr)
            if ([string]::IsNullOrEmpty($parent) -or $parent -eq $curr) { break }
            $curr = $parent
        }
        return $true
    } catch {
        return $false
    }
}

function Clear-SafeTempDir {
    param([Parameter(Mandatory = $true)][string]$DirPath)
    $deleted = 0
    if (-not (Test-Path -LiteralPath $DirPath -PathType Container)) { return 0 }
    if (-not (Test-NoReparseAncestors -PathToCheck $DirPath)) { return 0 }
    try {
        $children = @(Get-ChildItem -LiteralPath $DirPath -Force -ErrorAction Stop)
    } catch {
        return 0
    }
    foreach ($child in $children) {
        if ($child.Name -ieq 'SoftTech') { continue }
        if (($child.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
        if ($child.PSIsContainer) {
            $deleted += Clear-SafeTempDir -DirPath $child.FullName
            try {
                if (@(Get-ChildItem -LiteralPath $child.FullName -Force -ErrorAction Stop).Count -eq 0) {
                    Remove-Item -LiteralPath $child.FullName -Force -ErrorAction Stop
                    $deleted++
                }
            } catch {
                Write-Verbose "Carpeta ocupada '$($child.FullName)': $($_.Exception.Message)"
            }
        } else {
            try {
                Remove-Item -LiteralPath $child.FullName -Force -ErrorAction Stop
                $deleted++
            } catch {
                Write-Verbose "Archivo ocupado '$($child.FullName)': $($_.Exception.Message)"
            }
        }
    }
    return $deleted
}

# ETAPA 1: BLINDAJE PREVIO (CIM + restauración de frecuencia en finally)
Write-Host "`n [1/5] 🛡️ Creando Punto de Restauración de Seguridad en $sysDriveRoot..." -ForegroundColor Cyan
$regRestore = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
$freqExisted = $false
$freqPrev = $null
$rpCreated = $false
try {
    if (Test-Path -LiteralPath $regRestore) {
        $regVal = Get-ItemProperty -LiteralPath $regRestore -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
        if ($null -ne $regVal -and $null -ne $regVal.SystemRestorePointCreationFrequency) {
            $freqExisted = $true
            $freqPrev = $regVal.SystemRestorePointCreationFrequency
        }
        Set-ItemProperty -LiteralPath $regRestore -Name "SystemRestorePointCreationFrequency" -Value 0 -Type DWord -Force -ErrorAction Stop
    }

    $rpName = "SoftTech_AutoExpres_" + (Get-Date).ToString("yyyyMMdd_HHmm")
    try {
        [void](Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "Enable" -Arguments @{ Drive = $sysDriveRoot } -ErrorAction Stop)
        $rpRes = Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "CreateRestorePoint" -Arguments @{
            Description      = $rpName
            RestorePointType = [uint32]0
            EventType        = [uint32]100
        } -ErrorAction Stop
        if ($rpRes -and $rpRes.ReturnValue -eq 0) {
            $rpCreated = $true
            Write-Host "   [OK] Instantánea '$rpName' forjada con éxito." -ForegroundColor Green
        } else {
            Write-Host "   [!] Punto de restauración retornó código $($rpRes.ReturnValue)." -ForegroundColor DarkYellow
        }
    } catch {
        if ((Get-Command Enable-ComputerRestore -ErrorAction SilentlyContinue) -and (Get-Command Checkpoint-Computer -ErrorAction SilentlyContinue)) {
            Enable-ComputerRestore -Drive $sysDriveRoot -ErrorAction Stop
            Checkpoint-Computer -Description $rpName -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
            $rpCreated = $true
            Write-Host "   [OK] Instantánea '$rpName' forjada con éxito." -ForegroundColor Green
        } else {
            Write-Host "   [!] Punto de restauración omitido: $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }
} catch {
    Write-Host "   [!] Punto de restauración omitido o no soportado: $($_.Exception.Message)" -ForegroundColor DarkYellow
} finally {
    if (Test-Path -LiteralPath $regRestore) {
        try {
            if ($freqExisted) {
                Set-ItemProperty -LiteralPath $regRestore -Name "SystemRestorePointCreationFrequency" -Value $freqPrev -Type DWord -Force -ErrorAction SilentlyContinue
            } else {
                Remove-ItemProperty -LiteralPath $regRestore -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
            }
        } catch {
            Write-Verbose "No se pudo restaurar frecuencia de puntos: $($_.Exception.Message)"
        }
    }
}

# ETAPA 2: PURGA SEGURA DE ALMACENAMIENTO (sin atravesar junctions)
Write-Host "`n [2/5] 🧹 Purgando archivos temporales, cachés de GPU y volcados..." -ForegroundColor Cyan
$rutasLimpieza = @(
    [System.IO.Path]::GetTempPath().TrimEnd('\', '/'),
    (Join-Path $env:SystemRoot "Temp"),
    (Join-Path $env:LOCALAPPDATA "D3DSCache"),
    (Join-Path $env:LOCALAPPDATA "NVIDIA\DXCache"),
    (Join-Path $env:LOCALAPPDATA "AMD\DxCache"),
    (Join-Path $env:LOCALAPPDATA "CrashDumps"),
    (Join-Path $env:ALLUSERSPROFILE "Microsoft\Windows\WER"),
    (Join-Path $env:SystemRoot "SoftwareDistribution\Download")
)

$archivosBorrados = 0
foreach ($ruta in $rutasLimpieza) {
    if (-not [string]::IsNullOrWhiteSpace($ruta)) {
        $archivosBorrados += Clear-SafeTempDir -DirPath $ruta
    }
}

try {
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
} catch {
    Write-Verbose "Papelera omitida: $($_.Exception.Message)"
}
Write-Host "   [OK] Limpieza profunda ejecutada ($archivosBorrados elementos realmente purgados)." -ForegroundColor Green

# ETAPA 3: RESTABLECIMIENTO Y CALIBRACIÓN DE RED
Write-Host "`n [3/5] 🌐 Optimizando pila de red TCP/IP y vaciando caché DNS..." -ForegroundColor Cyan
$ipResetLog = Join-Path ([System.IO.Path]::GetTempPath()) ("softtech_expres_ipreset_" + [guid]::NewGuid().ToString("N") + ".log")
$winsockRc = -1
$ipResetRc = -1
try {
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    & netsh.exe winsock reset | Out-Null
    $winsockRc = $LASTEXITCODE
    & netsh.exe int ip reset "$ipResetLog" | Out-Null
    $ipResetRc = $LASTEXITCODE
    & arp.exe -d * 2>$null | Out-Null
    if ($winsockRc -eq 0 -and $ipResetRc -eq 0) {
        Write-Host "   [OK] Pila de red y resolución DNS purificadas." -ForegroundColor Green
    } else {
        Write-Host "   [!] Red restablecida con avisos (winsock=$winsockRc, ipreset=$ipResetRc)." -ForegroundColor DarkYellow
    }
} catch {
    Write-Host "   [!] Advertencia en red: $($_.Exception.Message)" -ForegroundColor DarkYellow
} finally {
    if (Test-Path -LiteralPath $ipResetLog) {
        Remove-Item -LiteralPath $ipResetLog -Force -ErrorAction SilentlyContinue
    }
}

# ETAPA 4: CALIBRACIÓN DE ENERGÍA Y RENDIMIENTO TÉRMICO
Write-Host "`n [4/5] ⚡ Inyectando plan de energía óptimo según chasis..." -ForegroundColor Cyan
try {
    $isLaptop = $false
    $chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
    $mobileChassis = @(8, 9, 10, 11, 14, 30, 31, 32)
    $knownTypes = if ($chassis -and $chassis.ChassisTypes) { @($chassis.ChassisTypes | Where-Object { $_ -and $_ -ne 1 -and $_ -ne 2 }) } else { @() }
    if ($knownTypes.Count -gt 0) {
        $isLaptop = (@($knownTypes | Where-Object { $mobileChassis -contains $_ }).Count -gt 0)
    } else {
        $isLaptop = [bool](Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
    }

    # Reutilizar Ultimate Performance existente vía CIM antes de duplicar
    $guidUlt = $null
    $planesCim = @(Get-CimInstance -Namespace root\cimv2\power -ClassName Win32_PowerPlan -ErrorAction SilentlyContinue)
    foreach ($p in $planesCim) {
        if ($p.ElementName -match 'M.ximo rendimiento|Ultimate Performance') {
            if ($p.InstanceID -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
                $guidUlt = $matches[1].ToLowerInvariant()
                break
            }
        }
    }

    if (-not $guidUlt) {
        $outScheme = (& powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1) -join "`n"
        if ($LASTEXITCODE -eq 0 -and $outScheme -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
            $guidUlt = $matches[1].ToLowerInvariant()
        }
    }

    if ($guidUlt) {
        & powercfg.exe -setactive $guidUlt | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "   [OK] Plan 'Ultimate Performance' activo ($guidUlt)." -ForegroundColor Green
        } else {
            Write-Host "   [!] El firmware rechazó activar Ultimate Performance (código $LASTEXITCODE; posible Modern Standby S0ix)." -ForegroundColor DarkYellow
        }
    } else {
        & powercfg.exe -setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "   [OK] Plan de Alto Rendimiento asegurado." -ForegroundColor Green
        } else {
            Write-Host "   [!] No se pudo activar Alto Rendimiento (posible Modern Standby S0ix)." -ForegroundColor DarkYellow
        }
    }

    $cpuMin = if ($isLaptop) { 5 } else { 100 }
    & powercfg.exe -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN $cpuMin 2>$null | Out-Null
    $rcCpu = $LASTEXITCODE
    # GUID oficial de suspensión selectiva USB: 48e6b7a6-50f5-4782-a5d4-53bb8f07e226
    & powercfg.exe -setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null | Out-Null
    $rcUsb = $LASTEXITCODE
    & powercfg.exe -setactive SCHEME_CURRENT 2>$null | Out-Null

    if ($rcCpu -eq 0 -and $rcUsb -eq 0) {
        if ($isLaptop) {
            Write-Host "   [OK] Calibración laptop: 100% en carga con estados C (mín. $cpuMin%)." -ForegroundColor Green
        } else {
            Write-Host "   [OK] Calibración desktop: CPU fijada a 100% continuo y USB sin suspensión." -ForegroundColor Green
        }
    } else {
        Write-Host "   [!] Ajustes de energía aplicados parcialmente (CPU=$rcCpu, USB=$rcUsb)." -ForegroundColor DarkYellow
    }
} catch {
    Write-Host "   [!] Advertencia en energía: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# ETAPA 5: SANACIÓN RÁPIDA DE COMPONENTES DEL KERNEL
Write-Host "`n [5/5] 🛡️ Verificando almacén de componentes de Windows (DISM CheckHealth)..." -ForegroundColor Cyan
$dismRc = -1
try {
    $dismExe = Join-Path $env:SystemRoot "System32\dism.exe"
    $procDism = Start-Process -FilePath $dismExe -ArgumentList "/Online /Cleanup-Image /CheckHealth" -Wait -NoNewWindow -PassThru -ErrorAction Stop
    $dismRc = if ($procDism) { $procDism.ExitCode } else { -1 }
    if ($dismRc -eq 0) {
        Write-Host "   [OK] Integridad del almacén de Windows confirmada." -ForegroundColor Green
    } else {
        $huboErrores = $true
        Write-Host "   [!] DISM CheckHealth finalizó con código $dismRc." -ForegroundColor Red
    }
} catch {
    $huboErrores = $true
    Write-Host "   [-] Error ejecutando DISM: $($_.Exception.Message)" -ForegroundColor Red
}

$duracionSeg = [math]::Round(((Get-Date) - $inicioTiempo).TotalSeconds, 1)

if (-not $isUnattended) {
    try {
        [Console]::Beep(523, 150)
        [Console]::Beep(659, 150)
        [Console]::Beep(784, 150)
        [Console]::Beep(1046, 300)
    } catch {
        Write-Verbose "Beep omitido: $($_.Exception.Message)"
    }
}

$finalExit = if ($huboErrores) { 1 } else { 0 }
$finalStatus = if ($finalExit -eq 0) { "OK" } else { "ERROR" }

Write-Host "`n ====================================================================" -ForegroundColor $(if ($finalExit -eq 0) { "Green" } else { "Yellow" })
Write-Host "     $(if ($finalExit -eq 0) { '✅ MANTENIMIENTO EXPRÉS COMPLETADO' } else { '⚠️ MANTENIMIENTO EXPRÉS CON AVISOS' }) EN $duracionSeg SEGUNDOS" -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor $(if ($finalExit -eq 0) { "Green" } else { "Yellow" })

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "MantenimientoExpres_LaPlaga" -ExitCode $finalExit -Status $finalStatus -Data @{
        restorePointCreated = $rpCreated
        deletedItems        = $archivosBorrados
        dismExit            = $dismRc
        durationSec         = $duracionSeg
    }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "`n Presiona Enter para finalizar..." -ExitCode $finalExit
} elseif (-not $isUnattended) {
    [void](Read-Host "`n Presiona Enter para finalizar...")
}

exit $finalExit
