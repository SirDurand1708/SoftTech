# ==============================================================================
# ORACULO SUPREMO DE HARDWARE REAL - REINO DE LA PLAGA (ANTI-FRAUDE)
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
}
catch {}

$Host.UI.RawUI.WindowTitle = "ORACULO DE SILICIO SUPREMO - ARTHAS MENETHIL"
Clear-Host

# 0. Elevacion de corona (Administrador obligatorio para registros y sensores)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar. Los sensores WMI/CIM seran leidos con normalidad." -ForegroundColor DarkYellow
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       INQUISICION DE SILICIO SUPREMA: EL JUICIO DE FROSTMOURNE               " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Desgarrando las capas del sistema operativo hasta el silicio puro..." -ForegroundColor DarkGray
Write-Host ""

# 1. MODELO DE EQUIPO (DMI), PLACA BASE, BIOS Y SEGURIDAD CRIPTOGRAFICA
Write-Host "[1/8] IDENTIDAD DMI, PLACA BASE, FIRMWARE Y TPM" -ForegroundColor Yellow
$csDmi = Get-CimInstance Win32_ComputerSystem -Property Manufacturer, Model, SystemSKUNumber -ErrorAction SilentlyContinue
if ($csDmi) {
    Write-Host "  Equipo/Modelo  : $($csDmi.Manufacturer) $($csDmi.Model) (SKU: $($csDmi.SystemSKUNumber))" -ForegroundColor White
}
$board = Get-CimInstance Win32_BaseBoard -Property Manufacturer, Product, SerialNumber -ErrorAction SilentlyContinue
$bios = Get-CimInstance Win32_BIOS -Property SMBIOSBIOSVersion, ReleaseDate -ErrorAction SilentlyContinue

$secBoot = $null
try {
    $secBoot = Confirm-SecureBootUEFI 2>$null
}
catch {
    $secBoot = $null
}

# Consulta rápida de TPM vía CIM nativo (evita latencia pesada de Get-Tpm)
$tpmCim = Get-CimInstance -Namespace "Root\CIMv2\Security\MicrosoftTpm" -ClassName Win32_Tpm -ErrorAction SilentlyContinue
$tpmStatus = "Ausente o Deshabilitado en BIOS (fTPM OFF)"
$tpmColor = "DarkYellow"

if ($tpmCim) {
    $verTpm = if ($tpmCim.SpecVersion) { " (Version $($tpmCim.SpecVersion))" } else { "" }
    $tpmStatus = "Habilitado y Listo [OK]$verTpm"
    $tpmColor = "Green"
} else {
    $tpmInfo = Get-Tpm -ErrorAction SilentlyContinue
    if ($tpmInfo -and $tpmInfo.TpmPresent) {
        if ($tpmInfo.TpmEnabled) {
            $tpmStatus = "Habilitado y Listo [OK]"
            $tpmColor = "Green"
        } else {
            $tpmStatus = "Presente pero Deshabilitado en Firmware"
            $tpmColor = "Yellow"
        }
    }
}

$fechaBios = if ($bios -and $bios.ReleaseDate) { 
    if ($bios.ReleaseDate -is [System.DateTime]) {
        $bios.ReleaseDate.ToString('yyyy-MM-dd')
    } else {
        [string]$bios.ReleaseDate
    }
} else { "No disponible" }

Write-Host "  Fabricante Placa : $($board.Manufacturer)" -ForegroundColor White
Write-Host "  Modelo Real      : $($board.Product)" -ForegroundColor Cyan
Write-Host "  Serial Chasis    : $($board.SerialNumber)" -ForegroundColor Gray
Write-Host "  Version de BIOS  : $($bios.SMBIOSBIOSVersion) (Fecha: $fechaBios)" -ForegroundColor Gray
$sbStatus = if ($secBoot -eq $true) { "Habilitado [OK]" } else { "Deshabilitado / Modo Legacy" }
Write-Host "  Secure Boot      : $sbStatus" -ForegroundColor $(if ($secBoot -eq $true) { "Green" } else { "DarkYellow" })
Write-Host "  Modulo TPM       : $tpmStatus" -ForegroundColor $tpmColor
Write-Host ""

# 2. PROCESADOR (CPU REAL Y TOPOLOGIA)
Write-Host "[2/8] UNIDAD CENTRAL DE PROCESAMIENTO (CPU)" -ForegroundColor Yellow
$cpu = Get-CimInstance Win32_Processor -Property Name, ProcessorId, SocketDesignation, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed, L2CacheSize, L3CacheSize -ErrorAction SilentlyContinue | Select-Object -First 1
$cpuName = if ($cpu -and $cpu.Name) { $cpu.Name.Trim() } else { "CPU no identificada" }
$l2MB = if ($cpu.L2CacheSize) { [math]::Round($cpu.L2CacheSize / 1024, 1) } else { 0 }
$l3MB = if ($cpu.L3CacheSize) { [math]::Round($cpu.L3CacheSize / 1024, 1) } else { 0 }

Write-Host "  Procesador       : $cpuName" -ForegroundColor Cyan
Write-Host "  Identificador ID : $($cpu.ProcessorId)" -ForegroundColor DarkGray
Write-Host "  Socket / Encaje  : $($cpu.SocketDesignation)" -ForegroundColor White
Write-Host "  Topologia Real   : $($cpu.NumberOfCores) Nucleos Fisicos | $($cpu.NumberOfLogicalProcessors) Hilos Logicos" -ForegroundColor White
Write-Host "  Frecuencia Base  : $($cpu.MaxClockSpeed) MHz" -ForegroundColor Gray
Write-Host "  Cache L2 / L3    : $l2MB MB / $l3MB MB" -ForegroundColor Gray
Write-Host ""

# 3. MEMORIA RAM FISICA (GENERACION DDR, FRECUENCIA Y ANALISIS XMP)
Write-Host "[3/8] MEMORIA RAM FISICA Y ARQUITECTURA SPD" -ForegroundColor Yellow
$dimms = Get-CimInstance Win32_PhysicalMemory -Property Capacity, Manufacturer, SMBIOSMemoryType, ConfiguredClockSpeed, Speed, DeviceLocator -ErrorAction SilentlyContinue
$csInfo = Get-CimInstance Win32_ComputerSystem -Property TotalPhysicalMemory -ErrorAction SilentlyContinue
$totalRamGB = if ($csInfo.TotalPhysicalMemory) { [math]::Round(($csInfo.TotalPhysicalMemory / 1GB), 2) } else { 0 }
Write-Host "  Memoria Utilizable : $totalRamGB GB" -ForegroundColor Cyan

function Get-DdrType($type) {
    switch ($type) {
        20 { "DDR2" }
        21 { "DDR2 FB-DIMM" }
        24 { "DDR3" }
        26 { "DDR4" }
        34 { "DDR5" }
        default { "DDR / Desconocido ($type)" }
    }
}

$slotNum = 1
foreach ($dimm in $dimms) {
    $tamGB = if ($dimm.Capacity) { [math]::Round($dimm.Capacity / 1GB, 2) } else { 0 }
    $fab = if ($dimm.Manufacturer) { $dimm.Manufacturer.Trim() } else { "Generico" }
    $genDDR = Get-DdrType $dimm.SMBIOSMemoryType
    $confSpeed = if ($dimm.ConfiguredClockSpeed) { $dimm.ConfiguredClockSpeed } else { $dimm.Speed }
    $avisoXMP = ""
    if ($dimm.Speed -and $confSpeed -and ($dimm.Speed -gt $confSpeed)) {
        $avisoXMP = " [ALERTA: Corriendo a $confSpeed MT/s por falta de XMP/DOCP]"
    }

    Write-Host "  -> Slot $slotNum ($($dimm.DeviceLocator)): $tamGB GB $genDDR | Base: $($dimm.Speed) MT/s | Fab: $fab$avisoXMP" -ForegroundColor $(if ($avisoXMP) { "Yellow" } else { "Gray" })
    $slotNum++
}
Write-Host ""

# 4. GRAFICA / GPU (VRAM REAL DE 64-BITS)
Write-Host "[4/8] PROCESADOR GRAFICO Y MONITORES" -ForegroundColor Yellow
$gpus = Get-CimInstance Win32_VideoController -Property Name, DriverVersion, DriverDate, AdapterRAM, CurrentHorizontalResolution, CurrentVerticalResolution, CurrentRefreshRate, PNPDeviceID -ErrorAction SilentlyContinue

foreach ($g in $gpus) {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}"
    $vramRealGB = 0
    $subclaves = Get-ChildItem -Path $regPath -ErrorAction SilentlyContinue

    foreach ($sk in $subclaves) {
        $prop = Get-ItemProperty -Path $sk.PSPath -ErrorAction SilentlyContinue
        if ($prop.DriverDesc -eq $g.Name) {
            $qwMem = $prop."HardwareInformation.qwMemorySize"
            if ($qwMem) {
                $memBytes = if ($qwMem -is [byte[]]) {
                    if ($qwMem.Length -ge 8) { [BitConverter]::ToUInt64($qwMem, 0) }
                    elseif ($qwMem.Length -ge 4) { [BitConverter]::ToUInt32($qwMem, 0) }
                    else { 0 }
                } else {
                    [double]$qwMem
                }
                if ($memBytes -gt 0) {
                    $vramRealGB = [math]::Round($memBytes / 1GB, 2)
                    break
                }
            }
        }
    }

    if ($vramRealGB -eq 0 -and $g.AdapterRAM -gt 0) {
        $vramRealGB = [math]::Round($g.AdapterRAM / 1GB, 2)
    }

    $fechaDriver = if ($g.DriverDate) {
        if ($g.DriverDate -is [System.DateTime]) {
            $g.DriverDate.ToString('yyyy-MM-dd')
        } else {
            [string]$g.DriverDate
        }
    } else { "N/A" }

    Write-Host "  Adaptador        : $($g.Name)" -ForegroundColor Cyan
    Write-Host "  Controlador Ver. : $($g.DriverVersion) (Fecha: $fechaDriver)" -ForegroundColor Gray
    if ($vramRealGB -gt 0) {
        Write-Host "  Memoria VRAM     : $vramRealGB GB dedicados" -ForegroundColor White
    }
    Write-Host "  Resolucion Actual: $($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution) @ $($g.CurrentRefreshRate) Hz" -ForegroundColor White
    Write-Host "  Hardware ID      : $($g.PNPDeviceID)" -ForegroundColor DarkGray
    Write-Host ""
}

# 5. ALMACENAMIENTO FISICO Y SMART
Write-Host "[5/8] DISCOS FISICOS Y SALUD OPERATIVA (SMART)" -ForegroundColor Yellow
$physDisks = Get-PhysicalDisk -ErrorAction SilentlyContinue

if ($physDisks) {
    foreach ($d in $physDisks) {
        $tamGB = [math]::Round($d.Size / 1GB, 2)
        $saludColor = if ($d.HealthStatus -eq "Healthy") { "Green" } else { "Red" }
        Write-Host "  Disco $($d.DeviceId): $($d.FriendlyName)" -ForegroundColor White
        Write-Host "    Tipo / Bus     : $($d.MediaType) ($($d.BusType))" -ForegroundColor Gray
        Write-Host "    Capacidad Real : $tamGB GB" -ForegroundColor Gray
        Write-Host "    Salud Fisica   : $($d.HealthStatus)" -ForegroundColor $saludColor
        Write-Host "    Estado Operat. : $($d.OperationalStatus)" -ForegroundColor Gray
    }
}
else {
    $drives = Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue
    foreach ($dr in $drives) {
        $tamGB = [math]::Round($dr.Size / 1GB, 2)
        Write-Host "  Disco $($dr.Index): $($dr.Model) ($tamGB GB) - Estado: $($dr.Status)" -ForegroundColor White
    }
}
Write-Host ""

# VOLUMENES LOGICOS
Write-Host "  VOLUMENES LOGICOS (ESPACIO DISPONIBLE)" -ForegroundColor Yellow
$volumes = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -Property DeviceID, VolumeName, Size, FreeSpace -ErrorAction SilentlyContinue
foreach ($vol in $volumes) {
    $total = [math]::Round($vol.Size / 1GB, 2)
    $libre = [math]::Round($vol.FreeSpace / 1GB, 2)
    $usado = [math]::Round($total - $libre, 2)
    $porcentajeLibre = if ($total -gt 0) { [math]::Round(($libre / $total) * 100, 1) } else { 0 }
    
    $colorEspacio = if ($porcentajeLibre -lt 15) { "Red" } else { "Green" }
    Write-Host "    Unidad $($vol.DeviceID) [$($vol.VolumeName)]" -ForegroundColor Cyan
    Write-Host "      Total: $total GB | Usado: $usado GB | Libre: $libre GB ($porcentajeLibre% libre)" -ForegroundColor $colorEspacio
}
Write-Host ""

# 6. ESTADO TERMICO (SENSORES ACPI, NVIDIA Y AMD)
Write-Host "[6/8] TERMOMETRIA Y REFRIGERACION" -ForegroundColor Yellow

$sensoresDetectados = $false

# Intento 1: Sensores genericos ACPI
$thermal = Get-CimInstance -Namespace "root/wmi" -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue
if ($thermal) {
    foreach ($zone in $thermal) {
        $tempC = [math]::Round(($zone.CurrentTemperature / 10) - 273.15, 1)
        if ($tempC -gt 0 -and $tempC -lt 125) {
            $colorTemp = if ($tempC -ge 85) { "Red" } elseif ($tempC -ge 70) { "Yellow" } else { "Green" }
            Write-Host "  Zona ACPI ($($zone.InstanceName)): $tempC °C" -ForegroundColor $colorTemp
            $sensoresDetectados = $true
        }
    }
}

# Intento 2: Detección rápida para NVIDIA GPUs (ruta directa antes de búsqueda PATH)
$nvidiaSmi = if (Test-Path "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe") {
    "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe"
} elseif (Get-Command "nvidia-smi" -ErrorAction SilentlyContinue) {
    "nvidia-smi"
} else { $null }
if ($nvidiaSmi) {
    try {
        $nvTemp = & $nvidiaSmi --query-gpu=temperature.gpu,name --format=csv,noheader,nounits 2>$null
        if ($nvTemp) {
            foreach ($line in $nvTemp) {
                $parts = $line -split ','
                if ($parts.Count -ge 2) {
                    $tVal = [int]($parts[0].Trim())
                    $gName = $parts[1].Trim()
                    $colorNv = if ($tVal -ge 85) { "Red" } elseif ($tVal -ge 70) { "Yellow" } else { "Green" }
                    Write-Host "  GPU NVIDIA ($gName) : $tVal °C" -ForegroundColor $colorNv
                    $sensoresDetectados = $true
                }
            }
        }
    } catch {}
}

# Intento 3: Consulta de registro térmico AMD / Radeon
$amdTempPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}"
$gpuKeys = Get-ChildItem -Path $amdTempPath -ErrorAction SilentlyContinue
foreach ($k in $gpuKeys) {
    $curTemp = (Get-ItemProperty -Path $k.PSPath -Name "Thermal_CurrentTemp" -ErrorAction SilentlyContinue)."Thermal_CurrentTemp"
    if ($curTemp -and $curTemp -gt 0) {
        $tempGpuC = [math]::Round($curTemp / 1000, 1)
        $colorGpu = if ($tempGpuC -ge 85) { "Red" } elseif ($tempGpuC -ge 70) { "Yellow" } else { "Green" }
        Write-Host "  Diodo Termico GPU (Radeon) : $tempGpuC °C" -ForegroundColor $colorGpu
        $sensoresDetectados = $true
    }
}

if (-not $sensoresDetectados) {
    Write-Host "  [BLOQUEO DE FIRMWARE]: Los diodos termicos de la placa y CPU operan en Ring-0." -ForegroundColor DarkYellow
    Write-Host "  El bus SMBus/MSR no expone WMI directo en muchas placas modernas por seguridad OEM." -ForegroundColor DarkGray
    Write-Host "  Para monitoreo de nucleos bajo estres, se sugiere herramienta de bajo nivel (HWiNFO / CoreTemp)." -ForegroundColor DarkGray
}
Write-Host ""

# 7. ENERGIA Y DESGASTE DE BATERIA (WEAR LEVEL REAL)
Write-Host "[7/8] ENERGIA Y SALUD DE BATERIA" -ForegroundColor Yellow
$batStatic = Get-CimInstance -Namespace "root/wmi" -ClassName BatteryStaticData -ErrorAction SilentlyContinue
$batFull = Get-CimInstance -Namespace "root/wmi" -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue
$batLive = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue

if ($batLive) {
    Write-Host "  Dispositivo      : Portatil / Bateria Presente" -ForegroundColor White
    Write-Host "  Carga Actual     : $($batLive.EstimatedChargeRemaining)%" -ForegroundColor $(if ($batLive.EstimatedChargeRemaining -lt 20) { "Red" } else { "Green" })
    
    if ($batStatic -and $batFull -and $batStatic.DesignedCapacity -gt 0) {
        $saludReal = [math]::Round(($batFull.FullChargedCapacity / $batStatic.DesignedCapacity) * 100, 1)
        $desgaste = [math]::Max(0, [math]::Round(100 - $saludReal, 1))
        $colorBat = if ($saludReal -ge 80) { "Green" } elseif ($saludReal -ge 50) { "Yellow" } else { "Red" }
        Write-Host "  Capacidad Diseno : $($batStatic.DesignedCapacity) mWh" -ForegroundColor Gray
        Write-Host "  Carga Max Actual : $($batFull.FullChargedCapacity) mWh" -ForegroundColor Gray
        Write-Host "  Salud Real Celdas: $saludReal% (Desgaste: $desgaste%)" -ForegroundColor $colorBat
    } else {
        $batRep = Join-Path $env:TEMP "softtech_bat_rep.html"
        $null = powercfg /batteryreport /output $batRep /duration 1 2>&1
        if (Test-Path -LiteralPath $batRep) {
            $bHtml = Get-Content -LiteralPath $batRep -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
            $dCap = if ($bHtml -match '(?:DESIGN CAPACITY|Capacidad de dise.o).*?(\d[\d\s,\.]*)\s*mWh') { [int]($matches[1] -replace '[^\d]', '') } else { 0 }
            $fCap = if ($bHtml -match '(?:FULL CHARGE CAPACITY|Capacidad de carga completa).*?(\d[\d\s,\.]*)\s*mWh') { [int]($matches[1] -replace '[^\d]', '') } else { 0 }
            $cyc  = if ($bHtml -match '(?:CYCLE COUNT|Recuento de ciclos).*?(\d+)') { $matches[1] } else { "N/A" }
            if ($dCap -gt 0 -and $fCap -gt 0) {
                $sPct = [math]::Round(($fCap / $dCap) * 100, 1)
                Write-Host "  Capacidad Diseno : $dCap mWh | Carga Max: $fCap mWh | Ciclos: $cyc | Salud: $sPct%" -ForegroundColor Cyan
            }
            Remove-Item -LiteralPath $batRep -Force -ErrorAction SilentlyContinue
        }
    }
}
else {
    Write-Host "  Dispositivo      : Sistema de Escritorio / Sin Bateria de ion de litio" -ForegroundColor Gray
}
Write-Host ""

# 7B. SEMAFORO SMART FISICO DE DISCOS
Write-Host "[SMART] VEREDICTO FISICO DE UNIDADES" -ForegroundColor Yellow
try {
    $smartPredict = @{}
    Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction SilentlyContinue | ForEach-Object {
        $smartPredict[$_.InstanceName] = $_.PredictFailure
    }
    $pDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    foreach ($pd in $pDisks) {
        $fail = ($smartPredict.Values -contains $true) -and ($pDisks.Count -eq 1)
        $salud = $pd.HealthStatus
        $col = if ($fail -or $salud -eq "Unhealthy") { "Red" } elseif ($salud -eq "Warning") { "Yellow" } else { "Green" }
        Write-Host "  * $($pd.FriendlyName) [$([math]::Round($pd.Size/1GB,1)) GB] -> Estado SMART: $salud $(if ($fail) { '(FALLO PREDICHO)' })" -ForegroundColor $col
    }
} catch {}
Write-Host ""

# 8. LA REALIDAD DE LA FUENTE DE PODER (PSU)
Write-Host "[8/8] FUENTE DE ALIMENTACION (PSU)" -ForegroundColor Yellow
Write-Host "  [VEREDICTO FISICO]: Las fuentes ATX estandar carecen de bus de telemetria digital." -ForegroundColor DarkYellow
Write-Host "  Para constatar el vatiaje nominal (Watts), rieles de 12V y certificacion 80 Plus," -ForegroundColor DarkGray
Write-Host "  se debe verificar la etiqueta del fabricante adherida al chasis." -ForegroundColor DarkGray
Write-Host ""

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "     EL VEREDICTO DE LA PLAGA ES INAPELABLE. JUICIO CONCLUIDO.                " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""
Read-Host "Presiona Enter para disolver el oraculo..."
