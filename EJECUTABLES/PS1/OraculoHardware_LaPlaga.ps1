# ==============================================================================
# ORACULO SUPREMO DE HARDWARE REAL - REINO DE LA PLAGA (ANTI-FRAUDE)
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "ORACULO DE SILICIO SUPREMO - ARTHAS MENETHIL"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "ORACULO DE SILICIO SUPREMO - ARTHAS MENETHIL" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if (-not $isUnattended) { Clear-Host }

# 0. Verificacion de privilegios
$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$currentIdentity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar. Secure Boot, TPM, sensores ACPI y SMART predictivo requieren Administrador." -ForegroundColor DarkYellow
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       INQUISICION DE SILICIO SUPREMA: EL JUICIO DE FROSTMOURNE               " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Desgarrando las capas del sistema operativo hasta el silicio puro..." -ForegroundColor DarkGray
Write-Host ""

# 1. MODELO DE EQUIPO (DMI), PLACA BASE, BIOS Y SEGURIDAD CRIPTOGRAFICA
Write-Host "[1/8] IDENTIDAD DMI, PLACA BASE, FIRMWARE Y TPM" -ForegroundColor Yellow
$csDmi = Get-CimInstance Win32_ComputerSystem -Property Manufacturer, Model, SystemSKUNumber, TotalPhysicalMemory -ErrorAction SilentlyContinue
if ($csDmi) {
    Write-Host "  Equipo/Modelo  : $($csDmi.Manufacturer) $($csDmi.Model) (SKU: $($csDmi.SystemSKUNumber))" -ForegroundColor White
}
$board = Get-CimInstance Win32_BaseBoard -Property Manufacturer, Product, SerialNumber -ErrorAction SilentlyContinue
$bios = Get-CimInstance Win32_BIOS -Property SMBIOSBIOSVersion, ReleaseDate -ErrorAction SilentlyContinue

$sbStatus = "Requiere Administrador"
$sbColor = "DarkYellow"
if ($isAdmin) {
    try {
        $secBoot = Confirm-SecureBootUEFI -ErrorAction Stop
        if ($secBoot -eq $true) {
            $sbStatus = "Habilitado [OK]"
            $sbColor = "Green"
        } else {
            $sbStatus = "Deshabilitado"
            $sbColor = "Yellow"
        }
    } catch [System.PlatformNotSupportedException] {
        $sbStatus = "No soportado / Modo Legacy"
        $sbColor = "DarkYellow"
    } catch {
        $sbStatus = "No disponible ($($_.Exception.Message))"
        $sbColor = "DarkYellow"
    }
}

$tpmStatus = "Requiere Administrador"
$tpmColor = "DarkYellow"
if ($isAdmin) {
    $tpmStatus = "Ausente o Deshabilitado en BIOS (fTPM OFF)"
    $tpmCim = Get-CimInstance -Namespace "Root\CIMv2\Security\MicrosoftTpm" -ClassName Win32_Tpm -ErrorAction SilentlyContinue
    if ($tpmCim) {
        $verTpm = if ($tpmCim.SpecVersion) { " (Version $($tpmCim.SpecVersion))" } else { "" }
        if ($tpmCim.IsEnabled_InitialValue -and $tpmCim.IsActivated_InitialValue) {
            $tpmStatus = "Habilitado y Activo [OK]$verTpm"
            $tpmColor = "Green"
        } else {
            $tpmStatus = "Presente pero NO Habilitado/Activo (Enabled=$($tpmCim.IsEnabled_InitialValue), Activated=$($tpmCim.IsActivated_InitialValue))$verTpm"
            $tpmColor = "Yellow"
        }
    } else {
        $tpmInfo = Get-Tpm -ErrorAction SilentlyContinue
        if ($tpmInfo -and $tpmInfo.TpmPresent) {
            if ($tpmInfo.TpmEnabled -and $tpmInfo.TpmReady) {
                $tpmStatus = "Habilitado y Listo [OK]"
                $tpmColor = "Green"
            } elseif ($tpmInfo.TpmEnabled) {
                $tpmStatus = "Habilitado pero no inicializado/listo"
                $tpmColor = "Yellow"
            } else {
                $tpmStatus = "Presente pero Deshabilitado en Firmware"
                $tpmColor = "Yellow"
            }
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
Write-Host "  Secure Boot      : $sbStatus" -ForegroundColor $sbColor
Write-Host "  Modulo TPM       : $tpmStatus" -ForegroundColor $tpmColor
Write-Host ""

# 2. PROCESADOR (CPU REAL Y TOPOLOGIA)
Write-Host "[2/8] UNIDAD CENTRAL DE PROCESAMIENTO (CPU)" -ForegroundColor Yellow
$cpu = Get-CimInstance Win32_Processor -Property Name, ProcessorId, SocketDesignation, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed, L2CacheSize, L3CacheSize -ErrorAction SilentlyContinue | Select-Object -First 1
$cpuName = if ($cpu -and $cpu.Name) { $cpu.Name.Trim() } else { "CPU no identificada" }
$l2MB = if ($cpu -and $cpu.L2CacheSize) { [math]::Round($cpu.L2CacheSize / 1024, 1) } else { 0 }
$l3MB = if ($cpu -and $cpu.L3CacheSize) { [math]::Round($cpu.L3CacheSize / 1024, 1) } else { 0 }

Write-Host "  Procesador       : $cpuName" -ForegroundColor Cyan
Write-Host "  Identificador ID : $($cpu.ProcessorId)" -ForegroundColor DarkGray
Write-Host "  Socket / Encaje  : $($cpu.SocketDesignation)" -ForegroundColor White
Write-Host "  Topologia Real   : $($cpu.NumberOfCores) Nucleos Fisicos | $($cpu.NumberOfLogicalProcessors) Hilos Logicos" -ForegroundColor White
Write-Host "  Frecuencia Base  : $($cpu.MaxClockSpeed) MHz" -ForegroundColor Gray
Write-Host "  Cache L2 / L3    : $l2MB MB / $l3MB MB" -ForegroundColor Gray
Write-Host ""

# 3. MEMORIA RAM FISICA (GENERACION DDR, FRECUENCIA Y ANALISIS XMP)
Write-Host "[3/8] MEMORIA RAM FISICA Y ARQUITECTURA SPD" -ForegroundColor Yellow
$dimms = @(Get-CimInstance Win32_PhysicalMemory -Property Capacity, Manufacturer, SMBIOSMemoryType, MemoryType, ConfiguredClockSpeed, Speed, DeviceLocator -ErrorAction SilentlyContinue)
$totalRamGB = if ($csDmi -and $csDmi.TotalPhysicalMemory) { [math]::Round(($csDmi.TotalPhysicalMemory / 1GB), 2) } else { 0 }
Write-Host "  Memoria Utilizable : $totalRamGB GB" -ForegroundColor Cyan

function Get-DdrType {
    param(
        [object]$SmbiosType,
        [object]$LegacyType
    )
    $code = if ($SmbiosType -and [int]$SmbiosType -gt 0) { [int]$SmbiosType } elseif ($LegacyType -and [int]$LegacyType -gt 0) { [int]$LegacyType } else { 0 }
    switch ($code) {
        18 { "DDR" }
        19 { "DDR2" }
        20 { "DDR2 FB-DIMM" }
        24 { "DDR3" }
        26 { "DDR4" }
        29 { "LPDDR3" }
        30 { "LPDDR4" }
        34 { "DDR5" }
        35 { "LPDDR5" }
        default { "DDR / Desconocido ($code)" }
    }
}

$slotNum = 1
foreach ($dimm in $dimms) {
    $tamGB = if ($dimm.Capacity) { [math]::Round($dimm.Capacity / 1GB, 2) } else { 0 }
    $fab = if ($dimm.Manufacturer) { $dimm.Manufacturer.Trim() } else { "Generico" }
    $genDDR = Get-DdrType -SmbiosType $dimm.SMBIOSMemoryType -LegacyType $dimm.MemoryType
    $confSpeed = if ($dimm.ConfiguredClockSpeed) { $dimm.ConfiguredClockSpeed } else { $dimm.Speed }
    $avisoXMP = ""
    if ($dimm.Speed -and $confSpeed -and ($dimm.Speed -gt $confSpeed)) {
        $avisoXMP = " [ALERTA: Corriendo a $confSpeed MT/s por falta de XMP/DOCP]"
    }

    Write-Host "  -> Slot $slotNum ($($dimm.DeviceLocator)): $tamGB GB $genDDR | Base: $($dimm.Speed) MT/s | Fab: $fab$avisoXMP" -ForegroundColor $(if ($avisoXMP) { "Yellow" } else { "Gray" })
    $slotNum++
}
Write-Host ""

# 4. GRAFICA / GPU (VRAM REAL DE 64-BITS CON CACHE UNICA DE REGISTRO)
Write-Host "[4/8] PROCESADOR GRAFICO Y MONITORES" -ForegroundColor Yellow
$gpuClassPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}"
$gpuRegEntries = @()
Get-ChildItem -Path $gpuClassPath -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' } | ForEach-Object {
    $p = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
    if ($p) { $gpuRegEntries += $p }
}

function ConvertTo-VramBytes {
    param([object]$RawVal)
    if ($null -eq $RawVal) { return 0 }
    if ($RawVal -is [byte[]]) {
        if ($RawVal.Length -ge 8) { return [double][BitConverter]::ToUInt64($RawVal, 0) }
        if ($RawVal.Length -ge 4) { return [double][BitConverter]::ToUInt32($RawVal, 0) }
        return 0
    }
    if ($RawVal -is [int] -and $RawVal -lt 0) {
        return [double][BitConverter]::ToUInt32([BitConverter]::GetBytes($RawVal), 0)
    }
    $parsed = 0.0
    if ([double]::TryParse([string]$RawVal, [ref]$parsed) -and $parsed -gt 0) {
        return $parsed
    }
    return 0
}

$gpus = @(Get-CimInstance Win32_VideoController -Property Name, DriverVersion, DriverDate, AdapterRAM, CurrentHorizontalResolution, CurrentVerticalResolution, CurrentRefreshRate, PNPDeviceID -ErrorAction SilentlyContinue)

foreach ($g in $gpus) {
    $vramRealGB = 0
    $vramNote = ""

    # Emparejar por MatchingDeviceId contra PNPDeviceID, o DriverDesc como fallback
    $regMatch = $null
    if ($g.PNPDeviceID) {
        $regMatch = $gpuRegEntries | Where-Object {
            $_.MatchingDeviceId -and $g.PNPDeviceID.StartsWith($_.MatchingDeviceId, [System.StringComparison]::OrdinalIgnoreCase)
        } | Select-Object -First 1
    }
    if (-not $regMatch -and $g.Name) {
        $regMatch = $gpuRegEntries | Where-Object { $_.DriverDesc -eq $g.Name } | Select-Object -First 1
    }

    if ($regMatch) {
        $memBytes = ConvertTo-VramBytes -RawVal $regMatch."HardwareInformation.qwMemorySize"
        if ($memBytes -le 0) {
            $memBytes = ConvertTo-VramBytes -RawVal $regMatch."HardwareInformation.MemorySize"
        }
        if ($memBytes -gt 0) {
            $vramRealGB = [math]::Round($memBytes / 1GB, 2)
        }
    }

    if ($vramRealGB -eq 0 -and $g.AdapterRAM -and $g.AdapterRAM -gt 0) {
        $vramRealGB = [math]::Round($g.AdapterRAM / 1GB, 2)
        if ($g.AdapterRAM -ge 4293918720) {
            $vramNote = " (limite UInt32 >= 4 GB)"
        }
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
        Write-Host "  Memoria VRAM     : $vramRealGB GB dedicados$vramNote" -ForegroundColor White
    }
    if ($g.CurrentHorizontalResolution -and $g.CurrentVerticalResolution -and $g.CurrentHorizontalResolution -gt 0 -and $g.CurrentVerticalResolution -gt 0) {
        Write-Host "  Resolucion Actual: $($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution) @ $($g.CurrentRefreshRate) Hz" -ForegroundColor White
    }
    Write-Host "  Hardware ID      : $($g.PNPDeviceID)" -ForegroundColor DarkGray
    Write-Host ""
}

# 5. ALMACENAMIENTO FISICO Y SMART (una sola consulta reutilizada)
Write-Host "[5/8] DISCOS FISICOS Y SALUD OPERATIVA (SMART)" -ForegroundColor Yellow
$physDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)

if ($physDisks.Count -gt 0) {
    foreach ($d in $physDisks) {
        $tamGB = [math]::Round($d.Size / 1GB, 2)
        $saludColor = if ($d.HealthStatus -eq "Healthy") { "Green" } else { "Red" }
        Write-Host "  Disco $($d.DeviceId): $($d.FriendlyName)" -ForegroundColor White
        Write-Host "    Tipo / Bus     : $($d.MediaType) ($($d.BusType))" -ForegroundColor Gray
        Write-Host "    Capacidad Real : $tamGB GB" -ForegroundColor Gray
        Write-Host "    Salud Fisica   : $($d.HealthStatus)" -ForegroundColor $saludColor
        Write-Host "    Estado Operat. : $($d.OperationalStatus)" -ForegroundColor Gray
    }
} else {
    $drives = @(Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue)
    foreach ($dr in $drives) {
        $tamGB = [math]::Round($dr.Size / 1GB, 2)
        Write-Host "  Disco $($dr.Index): $($dr.Model) ($tamGB GB) - Estado: $($dr.Status)" -ForegroundColor White
    }
}
Write-Host ""

# VOLUMENES LOGICOS (protegido contra volumenes bloqueados por BitLocker)
Write-Host "  VOLUMENES LOGICOS (ESPACIO DISPONIBLE)" -ForegroundColor Yellow
$volumes = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -Property DeviceID, VolumeName, Size, FreeSpace -ErrorAction SilentlyContinue)
foreach ($vol in $volumes) {
    if ($null -eq $vol.Size -or $vol.Size -le 0) {
        Write-Host "    Unidad $($vol.DeviceID) [$($vol.VolumeName)] -> Tamanio no disponible (posible bloqueo BitLocker o sin montar)" -ForegroundColor DarkYellow
        continue
    }
    $total = [math]::Round($vol.Size / 1GB, 2)
    $libreRaw = if ($null -ne $vol.FreeSpace) { [double]$vol.FreeSpace } else { 0.0 }
    $libre = [math]::Round($libreRaw / 1GB, 2)
    $usado = [math]::Round([math]::Max(0, $total - $libre), 2)
    $porcentajeLibre = if ($total -gt 0) { [math]::Round(($libre / $total) * 100, 1) } else { 0 }

    $colorEspacio = if ($porcentajeLibre -lt 15) { "Red" } else { "Green" }
    Write-Host "    Unidad $($vol.DeviceID) [$($vol.VolumeName)]" -ForegroundColor Cyan
    Write-Host "      Total: $total GB | Usado: $usado GB | Libre: $libre GB ($porcentajeLibre% libre)" -ForegroundColor $colorEspacio
}
Write-Host ""

# 6. ESTADO TERMICO (SENSORES ACPI, NVIDIA Y AMD)
Write-Host "[6/8] TERMOMETRIA Y REFRIGERACION" -ForegroundColor Yellow
$sensoresDetectados = $false

# Intento 1: Sensores genericos ACPI (requiere Admin)
if ($isAdmin) {
    $thermal = @(Get-CimInstance -Namespace "root/wmi" -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue)
    foreach ($zone in $thermal) {
        $tempC = [math]::Round(($zone.CurrentTemperature / 10) - 273.15, 1)
        if ($tempC -gt 0 -and $tempC -lt 125) {
            $colorTemp = if ($tempC -ge 85) { "Red" } elseif ($tempC -ge 70) { "Yellow" } else { "Green" }
            Write-Host "  Zona ACPI ($($zone.InstanceName)): $tempC °C" -ForegroundColor $colorTemp
            $sensoresDetectados = $true
        }
    }
} else {
    Write-Host "  Zona ACPI: Requiere Administrador" -ForegroundColor DarkYellow
}

# Intento 2: NVIDIA GPUs
$nvidiaSmi = if (Test-Path "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe") {
    "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe"
} elseif (Get-Command "nvidia-smi" -ErrorAction SilentlyContinue) {
    "nvidia-smi"
} else { $null }

if ($nvidiaSmi) {
    try {
        $nvTemp = & $nvidiaSmi --query-gpu=temperature.gpu,name --format=csv,noheader,nounits 2>$null
        if ($nvTemp) {
            foreach ($line in @($nvTemp)) {
                $parts = $line -split ','
                if ($parts.Count -ge 2) {
                    $tVal = 0
                    if ([int]::TryParse($parts[0].Trim(), [ref]$tVal)) {
                        $gName = $parts[1].Trim()
                        $colorNv = if ($tVal -ge 85) { "Red" } elseif ($tVal -ge 70) { "Yellow" } else { "Green" }
                        Write-Host "  GPU NVIDIA ($gName) : $tVal °C" -ForegroundColor $colorNv
                        $sensoresDetectados = $true
                    }
                }
            }
        }
    } catch {
        Write-Verbose "Fallo lectura nvidia-smi: $($_.Exception.Message)"
    }
}

# Intento 3: AMD / Radeon usando cache de subclaves de GPU ya cargada
foreach ($k in $gpuRegEntries) {
    $curTemp = $k.Thermal_CurrentTemp
    if ($curTemp -and $curTemp -gt 0) {
        $tempGpuC = [math]::Round($curTemp / 1000, 1)
        $colorGpu = if ($tempGpuC -ge 85) { "Red" } elseif ($tempGpuC -ge 70) { "Yellow" } else { "Green" }
        Write-Host "  Diodo Termico GPU (Radeon) : $tempGpuC °C" -ForegroundColor $colorGpu
        $sensoresDetectados = $true
    }
}

if (-not $sensoresDetectados) {
    Write-Host "  [BLOQUEO DE FIRMWARE]: Los diodos termicos de la placa y CPU operan en Ring-0." -ForegroundColor DarkYellow
    Write-Host "  Para monitoreo de nucleos bajo estres, se sugiere HWiNFO o CoreTemp." -ForegroundColor DarkGray
}
Write-Host ""

# 7. ENERGIA Y DESGASTE DE BATERIA (SOPORTE MULTI-BATERIA)
Write-Host "[7/8] ENERGIA Y SALUD DE BATERIA" -ForegroundColor Yellow
$batLiveList = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
$batStaticList = @(Get-CimInstance -Namespace "root/wmi" -ClassName BatteryStaticData -ErrorAction SilentlyContinue)
$batFullList = @(Get-CimInstance -Namespace "root/wmi" -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue)

if ($batLiveList.Count -gt 0) {
    Write-Host "  Dispositivo      : Portatil / $($batLiveList.Count) bateria(s) detectada(s)" -ForegroundColor White
    $idxBat = 1
    foreach ($bl in $batLiveList) {
        $chg = $bl.EstimatedChargeRemaining
        $chgCol = if ($null -ne $chg -and $chg -lt 20) { "Red" } else { "Green" }
        Write-Host "  Bateria #$idxBat Carga : $chg%" -ForegroundColor $chgCol
        $idxBat++
    }

    $wmiMatched = $false
    foreach ($bs in $batStaticList) {
        $bf = $batFullList | Where-Object { $_.InstanceName -eq $bs.InstanceName } | Select-Object -First 1
        if ($bf -and $bs.DesignedCapacity -gt 0 -and $bf.FullChargedCapacity -gt 0) {
            $wmiMatched = $true
            $saludReal = [math]::Round(($bf.FullChargedCapacity / $bs.DesignedCapacity) * 100, 1)
            $desgaste = [math]::Max(0, [math]::Round(100 - $saludReal, 1))
            $colorBat = if ($saludReal -ge 80) { "Green" } elseif ($saludReal -ge 50) { "Yellow" } else { "Red" }
            Write-Host "  [$($bs.InstanceName)] Diseno: $($bs.DesignedCapacity) mWh | Max Actual: $($bf.FullChargedCapacity) mWh | Salud: $saludReal% (Desgaste: $desgaste%)" -ForegroundColor $colorBat
        }
    }

    if (-not $wmiMatched) {
        $batRep = Join-Path ([System.IO.Path]::GetTempPath()) "softtech_bat_$([guid]::NewGuid().ToString('N')).html"
        try {
            $null = & powercfg.exe /batteryreport /output "$batRep" /duration 1 2>&1
            if (Test-Path -LiteralPath $batRep) {
                $bHtml = Get-Content -LiteralPath $batRep -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
                $dCap = if ($bHtml -match '(?si)(?:DESIGN CAPACITY|Capacidad de dise.o)\s*(?:</span>)?\s*</td>\s*<td[^>]*>\s*([\d\s,\.\u00A0]+)\s*mWh') { [int]($matches[1] -replace '[^\d]', '') } else { 0 }
                $fCap = if ($bHtml -match '(?si)(?:FULL CHARGE CAPACITY|Capacidad de carga completa)\s*(?:</span>)?\s*</td>\s*<td[^>]*>\s*([\d\s,\.\u00A0]+)\s*mWh') { [int]($matches[1] -replace '[^\d]', '') } else { 0 }
                $cyc  = if ($bHtml -match '(?si)(?:CYCLE COUNT|Recuento de ciclos)\s*(?:</span>)?\s*</td>\s*<td[^>]*>\s*(\d+)') { $matches[1] } else { "N/A" }
                if ($dCap -gt 0 -and $fCap -gt 0) {
                    $sPct = [math]::Round(($fCap / $dCap) * 100, 1)
                    Write-Host "  Capacidad Diseno : $dCap mWh | Carga Max: $fCap mWh | Ciclos: $cyc | Salud: $sPct%" -ForegroundColor Cyan
                }
            }
        } finally {
            if (Test-Path -LiteralPath $batRep) {
                Remove-Item -LiteralPath $batRep -Force -ErrorAction SilentlyContinue
            }
        }
    }
} else {
    Write-Host "  Dispositivo      : Sistema de Escritorio / Sin Bateria de ion de litio" -ForegroundColor Gray
}
Write-Host ""

# 7B. SEMAFORO SMART FISICO DE DISCOS (multi-disco, sin bloqueo de unidad unica)
Write-Host "[SMART] VEREDICTO FISICO DE UNIDADES" -ForegroundColor Yellow
if (-not $isAdmin) {
    Write-Host "  [AVISO]: PredictFailure SMART (root\wmi) requiere Administrador; se muestra HealthStatus y contadores disponibles." -ForegroundColor DarkYellow
}

$smartPredictList = @()
$diskPnpByIndex = @{}
if ($isAdmin) {
    $smartPredictList = @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction SilentlyContinue)
    @(Get-CimInstance -ClassName Win32_DiskDrive -Property Index, PNPDeviceID, Model -ErrorAction SilentlyContinue) | ForEach-Object {
        if ($null -ne $_.Index -and $_.PNPDeviceID) {
            $diskPnpByIndex[[string]$_.Index] = $_.PNPDeviceID
        }
    }
}

$failingInstances = @($smartPredictList | Where-Object { $_.PredictFailure -eq $true })
foreach ($pd in $physDisks) {
    $failDisk = $false
    if ($smartPredictList.Count -gt 0) {
        $pnpId = if ($null -ne $pd.DeviceId -and $diskPnpByIndex.ContainsKey([string]$pd.DeviceId)) { $diskPnpByIndex[[string]$pd.DeviceId] } else { "" }
        $matchPredict = @()
        if ($pnpId) {
            $escPnp = [System.Management.Automation.WildcardPattern]::Escape($pnpId)
            $matchPredict = @($smartPredictList | Where-Object { $_.InstanceName -like "$escPnp*" })
        }
        if ($matchPredict.Count -eq 0 -and $pd.FriendlyName) {
            $escModel = [System.Management.Automation.WildcardPattern]::Escape($pd.FriendlyName.Trim())
            $matchPredict = @($smartPredictList | Where-Object { $_.InstanceName -like "*$escModel*" })
        }
        if ($matchPredict.Count -gt 0) {
            $failDisk = (@($matchPredict | Where-Object { $_.PredictFailure -eq $true }).Count -gt 0)
        }
    }

    $rel = $null
    try {
        $rel = Get-StorageReliabilityCounter -PhysicalDisk $pd -ErrorAction SilentlyContinue
    } catch {
        Write-Verbose "Sin contadores de fiabilidad para $($pd.FriendlyName): $($_.Exception.Message)"
    }

    $salud = $pd.HealthStatus
    $col = if ($failDisk -or $salud -eq "Unhealthy") { "Red" } elseif ($salud -eq "Warning") { "Yellow" } else { "Green" }
    $extra = ""
    if ($rel) {
        $partsRel = @()
        if ($null -ne $rel.Temperature -and $rel.Temperature -gt 0) { $partsRel += "Temp: $($rel.Temperature)°C" }
        if ($null -ne $rel.Wear) { $partsRel += "Desgaste: $($rel.Wear)%" }
        if ($null -ne $rel.ReadErrorsTotal) { $partsRel += "ErrLect: $($rel.ReadErrorsTotal)" }
        if ($partsRel.Count -gt 0) { $extra = " | " + ($partsRel -join ", ") }
    }
    Write-Host "  * $($pd.FriendlyName) [$([math]::Round($pd.Size/1GB,1)) GB] -> Estado SMART: $salud$(if ($failDisk) { ' (FALLO PREDICHO)' })$extra" -ForegroundColor $col
}

if ($failingInstances.Count -gt 0) {
    Write-Host "  [ALERTA SMART CRITICA] Instancias con fallo inminente predicho por el firmware:" -ForegroundColor Red
    foreach ($fi in $failingInstances) {
        Write-Host "    - $($fi.InstanceName)" -ForegroundColor Red
    }
}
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

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "OraculoHardware_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
        isAdmin     = $isAdmin
        diskCount   = $physDisks.Count
        gpuCount    = $gpus.Count
        smartAlerts = $failingInstances.Count
    }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para disolver el oraculo..." -ExitCode 0
} elseif (-not $isUnattended) {
    [void](Read-Host "Presiona Enter para disolver el oraculo...")
}

exit 0
