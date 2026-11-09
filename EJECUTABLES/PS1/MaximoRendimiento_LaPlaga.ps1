# ==============================================================================
# ⚡ DESBLOQUEADOR DE MÁXIMO RENDIMIENTO (ULTIMATE PERFORMANCE) - LA PLAGA ⚡
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "⚡ MÁXIMO RENDIMIENTO Y DESATADO DE ENERGÍA - LA PLAGA ⚡"
Clear-Host

# 1. Elevación de Privilegios
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "⚔️ [ELEVACIÓN] Se requieren privilegios de Administrador para reescribir directivas de energía." -ForegroundColor Yellow
    Write-Host "   Invocando la autoridad de Frostmourne..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSScriptRoot) { Join-Path $PSScriptRoot "MaximoRendimiento_LaPlaga.ps1" } else { $MyInvocation.MyCommand.Definition }
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 DESATADO DE ENERGÍA Y MÁXIMO RENDIMIENTO - ARTHAS MENETHIL ⚡       " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Eliminando micro-cortes, estrangulamiento de reloj y ahorro de energía..." -ForegroundColor DarkGray
Write-Host ""

# 2. Detección Inteligente de Factor de Forma (Laptop vs Desktop)
$isLaptop = $false
try {
    $battery = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    $chassis = Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue
    $mobileChassis = @(8, 9, 10, 11, 12, 14, 30, 31, 32)
    if ($battery -or ($chassis -and ($chassis.ChassisTypes | Where-Object { $mobileChassis -contains $_ }))) {
        $isLaptop = $true
    }
} catch {}

if ($isLaptop) {
    Write-Host "💻 [CHASIS DETECTADO]: Computadora portátil (Laptop/Notebook)" -ForegroundColor Cyan
    Write-Host "   Se calibrará un perfil de alto rendimiento térmicamente seguro." -ForegroundColor Gray
} else {
    Write-Host "🖥️ [CHASIS DETECTADO]: Estación de trabajo / PC de Escritorio" -ForegroundColor Cyan
}
Write-Host ""

# 3. AUDITORÍA DE PLANES ACTUALES
Write-Host "🔍 [1/4] Interrogando esquemas de energía registrados..." -ForegroundColor Yellow
$planes = powercfg /list
$esquemaUltimo = $null

$lineasPlanes = $planes | Select-String "GUID de combinaci|Power Scheme GUID"
foreach ($linea in $lineasPlanes) {
    if ($linea -match 'GUID:\s*([a-f0-9\-]+)\s*\((.+)\)') {
        $guid = $matches[1].Trim()
        $nombre = $matches[2].Trim()
        if ($nombre -match "M.ximo rendimiento|Ultimate Performance") {
            $esquemaUltimo = $guid
            break
        }
    }
}

# 4. DESBLOQUEAR EL ESQUEMA OCULTO DE WINDOWS (SI NO EXISTE)
Write-Host "⚡ [2/4] Desbloqueando esquema de Máximo Rendimiento (Ultimate Performance)..." -ForegroundColor Yellow

if (-not $esquemaUltimo) {
    $salidaDup = powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61
    if ($salidaDup -match 'GUID:\s*([a-f0-9\-]+)') {
        $esquemaUltimo = $matches[1].Trim()
        Write-Host "  [DESBLOQUEADO]: Esquema importado con éxito ($esquemaUltimo)." -ForegroundColor Green
    } else {
        # Fallback a Alto Rendimiento
        $salidaDup = powercfg -duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c
        if ($salidaDup -match 'GUID:\s*([a-f0-9\-]+)') {
            $esquemaUltimo = $matches[1].Trim()
            Write-Host "  [ALTO RENDIMIENTO]: Esquema clonado como alternativa ($esquemaUltimo)." -ForegroundColor Cyan
        }
    }
} else {
    Write-Host "  [OK] El esquema de Máximo Rendimiento ya yacía en el sistema." -ForegroundColor Green
}

# 5. ACTIVAR EL ESQUEMA EN EL KERNEL
Write-Host "👑 [3/4] Coronando el esquema activo en Windows..." -ForegroundColor Yellow
if ($esquemaUltimo) {
    powercfg /setactive $esquemaUltimo
    Write-Host "  [OK] Plan activado y establecido como dominante." -ForegroundColor Green
}
Write-Host ""

# 6. AJUSTES FINOS DE CIRUGÍA (USB, CPU Y PCIE)
Write-Host "🔧 [4/4] Aplicando cirugías anti-stuttering en corriente alterna (CA)..." -ForegroundColor Yellow

# A. Desactivar suspensión selectiva de USB
powercfg /setacvalueindex scheme_current sub_usb 48e6b7a6-50f5-4760-a54b-ebc0d4f137e4 0 2>$null
Write-Host "  [OK] Suspensión selectiva de puertos USB erradicada." -ForegroundColor Green

# B. CPU: Si es laptop, mantener estados C (mínimo 5%) para evitar degradación de batería y calor extremo
$cpuMinVal = if ($isLaptop) { 5 } else { 100 }
powercfg /setacvalueindex scheme_current sub_processor 893dee8e-2bef-41e0-89c6-b55d0929964c $cpuMinVal 2>$null # Mínimo
powercfg /setacvalueindex scheme_current sub_processor bc5038f7-23e0-4960-96da-33abaf5935d3 100 2>$null       # Máximo 100%

if ($isLaptop) {
    Write-Host "  [OK] CPU configurada al 100% en carga con estados C preservados para disipación térmica." -ForegroundColor Green
} else {
    Write-Host "  [OK] Procesador fijado a máxima frecuencia continua (100% sin fluctuaciones)." -ForegroundColor Green
}

# C. Desactivar ahorro de energía en enlace PCI Express
powercfg /setacvalueindex scheme_current sub_pciexpress ee12f506-d17c-4803-b52c-1d10bed52561 0 2>$null
Write-Host "  [OK] Rieles PCI-Express y GPU operando sin restricción de enlace." -ForegroundColor Green

# Reafirmar configuración activa
powercfg /setactive scheme_current

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "   ⚡ SOSTENIMIENTO Y MÁXIMO RENDIMIENTO ESTABLECIDOS CON ÉXITO ⚡            " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "El procesador y la gráfica ahora tienen vía libre sin límites de letargo." -ForegroundColor Cyan
Write-Host ""
Read-Host "Presiona Enter para cerrar la consola..."
