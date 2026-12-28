# ==============================================================================
# ⚡ DESBLOQUEADOR DE MÁXIMO RENDIMIENTO (ULTIMATE PERFORMANCE) - LA PLAGA ⚡
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "⚡ MÁXIMO RENDIMIENTO Y DESATADO DE ENERGÍA - LA PLAGA ⚡"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "⚡ MÁXIMO RENDIMIENTO Y DESATADO DE ENERGÍA - LA PLAGA ⚡" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "MaximoRendimiento_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
    if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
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
if (-not $isUnattended) { Clear-Host }

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 DESATADO DE ENERGÍA Y MÁXIMO RENDIMIENTO - ARTHAS MENETHIL ⚡       " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Eliminando micro-cortes, estrangulamiento de reloj y ahorro de energía..." -ForegroundColor DarkGray
Write-Host ""

function Extract-GuidFromText {
    param([object]$Text)
    if ($null -eq $Text) { return $null }
    $joined = (@($Text) -join "`n")
    $m = [regex]::Match($joined, '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})')
    if ($m.Success) { return $m.Groups[1].Value.ToLowerInvariant() }
    return $null
}

# 2. Detección Inteligente de Factor de Forma (priorizar ChassisTypes para no confundir Desktop con UPS)
$isLaptop = $false
try {
    $chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
    $mobileChassis = @(8, 9, 10, 11, 14, 30, 31, 32)
    $knownTypes = @()
    if ($chassis -and $chassis.ChassisTypes) {
        $knownTypes = @($chassis.ChassisTypes | Where-Object { $_ -and $_ -ne 1 -and $_ -ne 2 })
    }
    if ($knownTypes.Count -gt 0) {
        if (@($knownTypes | Where-Object { $mobileChassis -contains $_ }).Count -gt 0) {
            $isLaptop = $true
        }
    } else {
        $battery = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue
        if ($battery) {
            $isLaptop = $true
        }
    }
} catch {
    Write-Verbose "No se pudo determinar chasis: $($_.Exception.Message)"
}

if ($isLaptop) {
    Write-Host "💻 [CHASIS DETECTADO]: Computadora portátil (Laptop/Notebook)" -ForegroundColor Cyan
    Write-Host "   Se calibrará un perfil de alto rendimiento térmicamente seguro." -ForegroundColor Gray
} else {
    Write-Host "🖥️ [CHASIS DETECTADO]: Estación de trabajo / PC de Escritorio" -ForegroundColor Cyan
}
Write-Host ""

# Detectar Modern Standby (S0ix) únicamente en el bloque de estados disponibles
$modernStandby = $false
try {
    $powerStates = (& powercfg.exe /a 2>$null) -join "`n"
    $availableBlock = ($powerStates -split "(?:\r?\n){2,}", 2)[0]
    if ($availableBlock -match '(?i)S0\s+Low\s+Power\s+Idle|en\s+espera\s+\(S0|Modern\s+Standby') {
        $modernStandby = $true
    }
} catch {
    Write-Verbose "No se pudo leer powercfg /a: $($_.Exception.Message)"
}

# 3. AUDITORÍA DE PLANES ACTUALES (vía CIM agnóstico de idioma)
Write-Host "🔍 [1/4] Interrogando esquemas de energía registrados..." -ForegroundColor Yellow
$esquemaUltimo = $null
$planesCim = @(Get-CimInstance -Namespace root\cimv2\power -ClassName Win32_PowerPlan -ErrorAction SilentlyContinue)
foreach ($p in $planesCim) {
    if ($p.ElementName -match 'M.ximo rendimiento|Ultimate Performance') {
        $guidCim = Extract-GuidFromText -Text $p.InstanceID
        if ($guidCim) {
            $esquemaUltimo = $guidCim
            break
        }
    }
}

# 4. DESBLOQUEAR EL ESQUEMA OCULTO DE WINDOWS (SI NO EXISTE)
Write-Host "⚡ [2/4] Desbloqueando esquema de Máximo Rendimiento (Ultimate Performance)..." -ForegroundColor Yellow
$huboErrores = $false
$planTipo = "Ultimate"

if (-not $esquemaUltimo) {
    $salidaDup = & powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1
    if ($LASTEXITCODE -eq 0) {
        $esquemaUltimo = Extract-GuidFromText -Text $salidaDup
    }
    if (-not $esquemaUltimo) {
        # Re-consultar CIM por si la salida no contuvo GUID legible
        $planesPost = @(Get-CimInstance -Namespace root\cimv2\power -ClassName Win32_PowerPlan -ErrorAction SilentlyContinue)
        $hit = $planesPost | Where-Object { $_.ElementName -match 'M.ximo rendimiento|Ultimate Performance' } | Select-Object -First 1
        if ($hit) { $esquemaUltimo = Extract-GuidFromText -Text $hit.InstanceID }
    }

    if ($esquemaUltimo) {
        Write-Host "  [DESBLOQUEADO]: Esquema importado con éxito ($esquemaUltimo)." -ForegroundColor Green
    } else {
        # Fallback a Alto Rendimiento
        $planTipo = "High"
        $salidaHigh = & powercfg.exe -duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>&1
        if ($LASTEXITCODE -eq 0) {
            $esquemaUltimo = Extract-GuidFromText -Text $salidaHigh
        }
        if ($esquemaUltimo) {
            Write-Host "  [ALTO RENDIMIENTO]: Esquema clonado como alternativa ($esquemaUltimo)." -ForegroundColor Cyan
        } else {
            $existingHigh = $planesCim | Where-Object { $_.ElementName -match 'Alto rendimiento|High performance' } | Select-Object -First 1
            if ($existingHigh) {
                $esquemaUltimo = Extract-GuidFromText -Text $existingHigh.InstanceID
            }
        }
        if (-not $esquemaUltimo) {
            $huboErrores = $true
            if ($modernStandby) {
                Write-Host "  [AVISO S0ix] El equipo usa Modern Standby (S0ix); el firmware restringe la creación de esquemas clásicos." -ForegroundColor Yellow
            } else {
                Write-Host "  [ERROR] No se pudo desbloquear ni encontrar un esquema de Alto/Máximo Rendimiento." -ForegroundColor Red
            }
        }
    }
} else {
    Write-Host "  [OK] El esquema de Máximo Rendimiento ya yacía en el sistema ($esquemaUltimo)." -ForegroundColor Green
}

# 5. ACTIVAR EL ESQUEMA EN EL KERNEL
Write-Host "👑 [3/4] Coronando el esquema activo en Windows..." -ForegroundColor Yellow
$planActivado = $false
if ($esquemaUltimo) {
    & powercfg.exe /setactive $esquemaUltimo | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $planActivado = $true
        Write-Host "  [OK] Plan activado y establecido como dominante ($esquemaUltimo)." -ForegroundColor Green
    } else {
        $huboErrores = $true
        if ($modernStandby) {
            Write-Host "  [AVISO S0ix] El firmware Modern Standby rechazó activar el plan $esquemaUltimo (código $LASTEXITCODE)." -ForegroundColor Yellow
        } else {
            Write-Host "  [ERROR] powercfg /setactive falló con código $LASTEXITCODE." -ForegroundColor Red
        }
    }
} else {
    Write-Host "  [AVISO] Se mantendrá el esquema actual para aplicar los ajustes de CA." -ForegroundColor DarkYellow
}
Write-Host ""

# 6. AJUSTES FINOS DE CIRUGÍA (USB, CPU Y PCIE)
Write-Host "🔧 [4/4] Aplicando cirugías anti-stuttering en corriente alterna (CA)..." -ForegroundColor Yellow
$ajustesFallidos = @()

# A. Desactivar suspensión selectiva de USB (GUID oficial de subgrupo USB: 2a737441-1930-4402-8d77-b2bebba308a3)
& powercfg.exe /setacvalueindex scheme_current 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "  [OK] Suspensión selectiva de puertos USB erradicada." -ForegroundColor Green
} else {
    $ajustesFallidos += "USB_SelectiveSuspend"
    Write-Host "  [AVISO] No se pudo ajustar suspensión selectiva USB (código $LASTEXITCODE$(if ($modernStandby) { ' - Modern Standby S0ix' }))." -ForegroundColor Yellow
}

# B. CPU: Si es laptop, mantener estados C (mínimo 5%) para evitar degradación de batería y calor extremo
$cpuMinVal = if ($isLaptop) { 5 } else { 100 }
& powercfg.exe /setacvalueindex scheme_current sub_processor 893dee8e-2bef-41e0-89c6-b55d0929964c $cpuMinVal 2>$null
$rcCpuMin = $LASTEXITCODE
& powercfg.exe /setacvalueindex scheme_current sub_processor bc5038f7-23e0-4960-96da-33abaf5935d3 100 2>$null
$rcCpuMax = $LASTEXITCODE

if ($rcCpuMin -eq 0 -and $rcCpuMax -eq 0) {
    if ($isLaptop) {
        Write-Host "  [OK] CPU configurada al 100% en carga con estados C preservados (mín. $cpuMinVal%)." -ForegroundColor Green
    } else {
        Write-Host "  [OK] Procesador fijado a máxima frecuencia continua (100% sin fluctuaciones)." -ForegroundColor Green
    }
} else {
    $ajustesFallidos += "CPU_Throttle"
    Write-Host "  [AVISO] No se pudo aplicar ajuste de CPU (mín: $rcCpuMin, máx: $rcCpuMax$(if ($modernStandby) { ' - Modern Standby S0ix' }))." -ForegroundColor Yellow
}

# C. Desactivar ahorro de energía en enlace PCI Express
& powercfg.exe /setacvalueindex scheme_current sub_pciexpress ee12f506-d17c-4803-b52c-1d10bed52561 0 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "  [OK] Rieles PCI-Express y GPU operando sin restricción de enlace." -ForegroundColor Green
} else {
    $ajustesFallidos += "PCIe_ASPM"
    Write-Host "  [AVISO] No se pudo ajustar ahorro de enlace PCI-Express (código $LASTEXITCODE$(if ($modernStandby) { ' - Modern Standby S0ix' }))." -ForegroundColor Yellow
}

# Reafirmar configuración activa
& powercfg.exe /setactive scheme_current 2>$null
if ($LASTEXITCODE -ne 0) {
    $ajustesFallidos += "Reapply_Scheme"
}

if ($ajustesFallidos.Count -gt 0 -and -not $planActivado) {
    $huboErrores = $true
}

$finalExit = if ($huboErrores) { 1 } else { 0 }
$finalStatus = if ($finalExit -eq 0) { "OK" } else { "ERROR" }

Write-Host ""
if ($finalExit -eq 0 -and $ajustesFallidos.Count -eq 0) {
    Write-Host "==============================================================================" -ForegroundColor Green
    Write-Host "   ⚡ SOSTENIMIENTO Y MÁXIMO RENDIMIENTO ESTABLECIDOS CON ÉXITO ⚡            " -ForegroundColor Green
    Write-Host "==============================================================================" -ForegroundColor Green
    Write-Host "El procesador y la gráfica ahora tienen vía libre sin límites de letargo." -ForegroundColor Cyan
} elseif ($finalExit -eq 0) {
    Write-Host "==============================================================================" -ForegroundColor Yellow
    Write-Host "   ⚡ PERFIL APLICADO CON LIMITACIONES DE FIRMWARE (S0ix/DIRECTIVAS) ⚡       " -ForegroundColor Yellow
    Write-Host "==============================================================================" -ForegroundColor Yellow
    Write-Host "Ajustes rechazados por el sistema: $($ajustesFallidos -join ', ')" -ForegroundColor DarkYellow
} else {
    Write-Host "==============================================================================" -ForegroundColor Red
    Write-Host "   [ERROR] NO SE PUDO COMPLETAR LA ACTIVACIÓN DEL PLAN DE ENERGÍA             " -ForegroundColor Red
    Write-Host "==============================================================================" -ForegroundColor Red
    if ($modernStandby) {
        Write-Host "Este equipo usa Modern Standby (S0ix); usa el selector de modo de energía en Configuración > Sistema > Energía." -ForegroundColor Yellow
    }
}
Write-Host ""

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "MaximoRendimiento_LaPlaga" -ExitCode $finalExit -Status $finalStatus -Data @{
        isLaptop        = $isLaptop
        modernStandby   = $modernStandby
        planGuid        = $esquemaUltimo
        planType        = $planTipo
        planActivated   = $planActivado
        failedSettings  = $ajustesFallidos
    }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para cerrar la consola..." -ExitCode $finalExit
} elseif (-not $isUnattended) {
    [void](Read-Host "Presiona Enter para cerrar la consola...")
}

exit $finalExit
