# ==============================================================================
# ❄️ AUDITORÍA DE IDENTIDAD Y HARDWARE - REINO DE LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "❄️ IDENTIDAD Y MODELO DEL EQUIPO - ARTHAS ❄️"
Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 INTERROGATORIO DE IDENTIDAD Y HARDWARE - EL REY EXÁNIME ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "⚔️ Extrayendo registros DMI/SMBIOS desde los huesos del chasis..." -ForegroundColor Yellow

# 1. Extracción de las 4 fuentes sagradas de hardware
$cs    = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
$csp   = Get-CimInstance -ClassName Win32_ComputerSystemProduct -ErrorAction SilentlyContinue
$board = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction SilentlyContinue
$bios  = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue

# Función para purgar respuestas genéricas de fabricantes
function Sanitize-Text($text) {
    if (-not $text) { return $null }
    $basura = @("To Be Filled By O.E.M.", "System manufacturer", "System Product Name", "Default string", "None", "System Version", "00000000")
    if ($basura -contains $text.Trim()) { return $null }
    return $text.Trim()
}

# 2. Discernir Fabricante Real
$marca = Sanitize-Text $cs.Manufacturer
if (-not $marca) { $marca = Sanitize-Text $board.Manufacturer }
if (-not $marca) { $marca = "Ensamblado Genérico / OEM Desconocido" }

# 3. Discernir si es Laptop o Torre de Escritorio
$chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue | Select-Object -First 1
$chassisType = if ($chassis -and $chassis.ChassisTypes -and $chassis.ChassisTypes.Count -gt 0) { $chassis.ChassisTypes[0] } else { 0 }
$esLaptop = $chassisType -in @(8, 9, 10, 11, 12, 14, 30, 31, 32)
$tipoChasis = if ($esLaptop) { "Laptop / Portátil 💻" } else { "Torre / Escritorio 🖥️" }

# 4. Caza del Modelo Comercial Legítimo (Algoritmo de Prioridad)
$c1 = Sanitize-Text $csp.Name
$c2 = Sanitize-Text $cs.Model
$c3 = Sanitize-Text $csp.Version
$c4 = Sanitize-Text $cs.SystemFamily
$c5 = Sanitize-Text $board.Product

# Selección inteligente del nombre más representativo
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

# 5. Extracción de Serial y Código SKU (Para descargas de drivers oficiales)
$serial = Sanitize-Text $bios.SerialNumber
if (-not $serial) { $serial = Sanitize-Text $csp.IdentifyingNumber }
if (-not $serial) { $serial = "No disponible" }

$sku = Sanitize-Text $cs.SystemSKUNumber
if (-not $sku) { $sku = "No asignado" }

# 6. Procesador y Memoria para completar el perfil táctico
$procObj = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$cpu = if ($procObj -and $procObj.Name) { $procObj.Name.Trim() } else { "No identificado" }
$ramGB = if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }

# Desplegar veredicto imperial
Write-Host "`n👑 VEREDICTO DE IDENTIDAD DE HARDWARE:" -ForegroundColor Green
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  TIPO DE CHASIS  : $tipoChasis" -ForegroundColor Cyan
Write-Host "  FABRICANTE      : $marca" -ForegroundColor White
Write-Host "  MODELO COMERCIAL: $nombreComercial" -ForegroundColor Yellow
Write-Host "  CÓDIGO / MODELO : $(if ($cs.Model) { $cs.Model } else { 'N/A' })" -ForegroundColor Gray
Write-Host "  PLACA MADRE     : $($board.Manufacturer) $($board.Product)" -ForegroundColor Gray
Write-Host "  NÚMERO DE SERIE : $serial" -ForegroundColor DarkYellow
Write-Host "  CÓDIGO SKU/MTM  : $sku" -ForegroundColor Gray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  PROCESADOR (CPU): $cpu" -ForegroundColor White
Write-Host "  MEMORIA RAM     : $ramGB GB instalados" -ForegroundColor White
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host ""

Read-Host "Presiona Enter para cerrar el pergamino..."
