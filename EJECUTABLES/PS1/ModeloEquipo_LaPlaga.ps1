# ==============================================================================
# AUDITORIA DE IDENTIDAD Y HARDWARE - SOFTTECH SOVEREIGN
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "IDENTIDAD Y MODELO DEL EQUIPO - SOFTTECH SOVEREIGN"
Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       INTERROGATORIO DE IDENTIDAD Y HARDWARE // REINO DE LA PLAGA            " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Extrayendo telemetria DMI/SMBIOS, placa base, procesador y almacenamiento..." -ForegroundColor DarkGray
Write-Host ""

# 1. Extraccion de las fuentes maestras de hardware (CIM)
$cs      = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
$csp     = Get-CimInstance -ClassName Win32_ComputerSystemProduct -ErrorAction SilentlyContinue
$board   = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction SilentlyContinue
$bios    = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
$os      = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
$chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue | Select-Object -First 1

# Funcion de purga de respuestas genericas de fabricantes
function Sanitize-Text($text) {
    if (-not $text) { return $null }
    $basura = @("To Be Filled By O.E.M.", "System manufacturer", "System Product Name", "Default string", "None", "System Version", "00000000")
    if ($basura -contains $text.Trim()) { return $null }
    return $text.Trim()
}

# 2. Discernir Fabricante Real
$marca = Sanitize-Text $cs.Manufacturer
if (-not $marca) { $marca = Sanitize-Text $board.Manufacturer }
if (-not $marca) { $marca = "Ensamblado Generico / OEM Desconocido" }

# 3. Discernir si es Laptop o Torre de Escritorio
$chassisType = if ($chassis -and $chassis.ChassisTypes -and $chassis.ChassisTypes.Count -gt 0) { $chassis.ChassisTypes[0] } else { 0 }
$esLaptop = $chassisType -in @(8, 9, 10, 11, 12, 14, 30, 31, 32)
$tipoChasis = if ($esLaptop) { "Laptop / Portatil" } else { "Torre / PC de Escritorio" }

# 4. Determinacion del Modelo Comercial Legatimo
$c1 = Sanitize-Text $csp.Name
$c2 = Sanitize-Text $cs.Model
$c3 = Sanitize-Text $csp.Version
$c4 = Sanitize-Text $cs.SystemFamily
$c5 = Sanitize-Text $board.Product

if ($c4 -and $c4 -ne $c2) {
    $nombreComercial = "$c4 ($c2)"
} elseif ($c1 -and $c1 -ne "System Product Name") {
    $nombreComercial = $c1
} elseif ($c2) {
    $nombreComercial = $c2
} elseif ($c5) {
    $nombreComercial = "Placa Base: $c5"
} else {
    $nombreComercial = "No identificado por firmware"
}

# 5. Numero de Serie y Codigo SKU
$serial = Sanitize-Text $bios.SerialNumber
if (-not $serial) { $serial = Sanitize-Text $csp.IdentifyingNumber }
if (-not $serial) { $serial = "No disponible / OEM Generico" }

$sku = Sanitize-Text $cs.SystemSKUNumber
if (-not $sku) { $sku = "No asignado" }

# 6. Modo de Arranque (UEFI vs Legacy)
$esUEFI = if ($env:firmware_type -eq 'UEFI') { $true } else {
    $peType = (Get-ItemProperty -Path "HKLM:\System\CurrentControlSet\Control" -Name PEFirmwareType -ErrorAction SilentlyContinue).PEFirmwareType
    ($peType -eq 2)
}
$modoBoot = if ($esUEFI) { "UEFI (Modo Moderno Seguro)" } else { "Legacy BIOS / CSM (Arcaico)" }

# 7. CPU y Topologia
$procObj = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$cpu = if ($procObj -and $procObj.Name) { $procObj.Name.Trim() -replace '\s+', ' ' } else { "No identificado" }
$cores = if ($procObj) { "$($procObj.NumberOfCores) Nucleos / $($procObj.NumberOfLogicalProcessors) Hilos" } else { "N/A" }

# 8. Memoria RAM
$ramGB = if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }
$ramSlots = Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue
$modulosRAM = if ($ramSlots) { "$($ramSlots.Count) modulo(s) instalado(s)" } else { "N/A" }

# 9. Graficos / GPU
$gpus = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue
$gpuNames = @()
foreach ($g in $gpus) {
    if ($g.Name) { $gpuNames += $g.Name.Trim() }
}
$gpuStr = if ($gpuNames.Count -gt 0) { $gpuNames -join " | " } else { "Controlador VGA Estandar" }

# 10. Disco Principal del Sistema (C:)
$diskC = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
$diskStr = if ($diskC) {
    $libreGB = [math]::Round($diskC.FreeSpace / 1GB, 1)
    $totalGB = [math]::Round($diskC.Size / 1GB, 1)
    "$libreGB GB libres de $totalGB GB"
} else { "N/A" }

# Despliegue del Veredicto
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "                VEREDICTO OFICIAL DE IDENTIDAD & HARDWARE                     " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "  TIPO DE CHASIS   : $tipoChasis" -ForegroundColor Cyan
Write-Host "  FABRICANTE       : $marca" -ForegroundColor White
Write-Host "  MODELO COMERCIAL : $nombreComercial" -ForegroundColor Yellow
Write-Host "  NUMERO DE SERIE  : $serial" -ForegroundColor White
Write-Host "  CODIGO SKU / MTM : $sku" -ForegroundColor Gray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  PLACA MADRE      : $($board.Manufacturer) $($board.Product)" -ForegroundColor Gray
Write-Host "  FIRMWARE / BIOS  : $($bios.SMBIOSBIOSVersion) ($modoBoot)" -ForegroundColor Gray
Write-Host "  SISTEMA OPERATIVO: $($os.Caption) ($($os.OSArchitecture)) Build $($os.BuildNumber)" -ForegroundColor Gray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  PROCESADOR (CPU) : $cpu ($cores)" -ForegroundColor White
Write-Host "  MEMORIA RAM      : $ramGB GB instalados ($modulosRAM)" -ForegroundColor White
Write-Host "  GRAFICOS (GPU)   : $gpuStr" -ForegroundColor White
Write-Host "  ALMACENAMIENTO C : $diskStr" -ForegroundColor White
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host ""

Read-Host "Presiona Enter para cerrar el pergamino..."
