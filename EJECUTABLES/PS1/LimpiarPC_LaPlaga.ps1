# ==============================================================================
# ❄️ PURGA Y EXTERMINIO DE ARCHIVOS BASURA - REINO DE LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "❄️ LIMPIEZA PROFUNDA DE ALMACENAMIENTO - EL REY EXÁNIME ❄️"
Clear-Host

# 1. Comprobación y elevación de soberanía (Administrador)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "⚔️ [ELEVACIÓN] Se requieren privilegios imperiales para purgar las criptas de Windows." -ForegroundColor Yellow
    Write-Host "   Invocando la corona del Administrador..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 PURIFICACIÓN Y ANIQUILACIÓN DE BASURA EN DISCO - ARTHAS ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# 2. CALCULAR ESPACIO INICIAL
$discoC = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
$espacioLibreInicial = if ($discoC) { $discoC.FreeSpace } else { 0 }

# 3. DETENER TEMPORALMENTE GUARDIANES DE ARCHIVOS EN USO
Write-Host "⚔️ [1/5] Adormeciendo servicios que retienen archivos basura..." -ForegroundColor Yellow
$serviciosAdormecer = @("wuauserv", "bits", "Spooler")
$serviciosDetenidos = @()

foreach ($srv in $serviciosAdormecer) {
    $s = Get-Service -Name $srv -ErrorAction SilentlyContinue
    if ($s -and $s.Status -eq "Running") {
        Stop-Service -Name $srv -Force -ErrorAction SilentlyContinue
        $serviciosDetenidos += $srv
    }
}
Write-Host "  [OK] Servicios de actualización e impresión contenidos." -ForegroundColor Green
Write-Host ""

# Función de Purga de Alto Caudal (.NET Nativo Directo sin Pipeline)
function Purge-DirectoryFast([string]$dirPath) {
    if (-not (Test-Path -LiteralPath $dirPath)) { return }
    try {
        $entries = [System.IO.Directory]::EnumerateFileSystemEntries($dirPath)
        foreach ($entry in $entries) {
            # Blindaje soberano: jamás purgar la suite SoftTech activa ni sus scripts temporales
            if ($entry -match '(?i)[\\/]SoftTech($|[\\/])') { continue }
            try {
                if ([System.IO.Directory]::Exists($entry)) {
                    [System.IO.Directory]::Delete($entry, $true)
                } else {
                    [System.IO.File]::Delete($entry)
                }
            } catch {
                # Archivos en uso por procesos activos del kernel se omiten limpiamente
            }
        }
    } catch {
        Get-ChildItem -LiteralPath $dirPath -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '(?i)[\\/]SoftTech($|[\\/])' } |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# 4. PURGA DE LOS TEMPORALES DEL SISTEMA Y USUARIO (Motor BCL de Alto Rendimiento)
Write-Host "🧹 [2/5] Demoliendo criptas de archivos temporales (motor I/O nativo)..." -ForegroundColor Yellow
$criptas = @(
    "$env:TEMP",
    "$env:windir\Temp",
    "$env:LOCALAPPDATA\Temp",
    "$env:windir\SoftwareDistribution\Download",
    "$env:windir\SoftwareDistribution\DeliveryOptimization",
    "$env:LOCALAPPDATA\Microsoft\Windows\INetCache",
    "$env:LOCALAPPDATA\CrashDumps",
    "$env:windir\Minidump",
    "$env:ProgramData\Microsoft\Windows\WER\ReportArchive",
    "$env:ProgramData\Microsoft\Windows\WER\ReportQueue",
    "$env:windir\System32\spool\PRINTERS"
)

foreach ($c in $criptas) {
    Purge-DirectoryFast $c
}
Write-Host "  [OK] Criptas temporales arrasadas." -ForegroundColor Green
Write-Host ""

# 5. PURGA DE SOMBREADORES DIRECTX Y LOGS DE ERROR
Write-Host "⚡ [3/5] Evaporando cachés de DirectX y registros fúnebres..." -ForegroundColor Yellow
$shaderCaches = @(
    "$env:LOCALAPPDATA\D3DSCache",
    "$env:LOCALAPPDATA\NVIDIA\DXCache",
    "$env:LOCALAPPDATA\AMD\DxCache"
)
foreach ($sc in $shaderCaches) {
    Purge-DirectoryFast $sc
}
Write-Host "  [OK] Cachés de renderizado aniquiladas." -ForegroundColor Green
Write-Host ""

# 6. RESUCITAR SERVICIOS CRÍTICOS
Write-Host "🔄 [4/5] Despertando de nuevo los servicios del sistema..." -ForegroundColor Yellow
foreach ($srv in $serviciosDetenidos) {
    Start-Service -Name $srv -ErrorAction SilentlyContinue
}
Write-Host "  [OK] Servicios reanimados." -ForegroundColor Green
Write-Host ""

# 7. SENTENCIA FINAL: PAPELERA Y CACHÉ DNS
Write-Host "🗑️ [5/5] Vaciando la Papelera de Reciclaje y purgando registros DNS..." -ForegroundColor Yellow
Clear-RecycleBin -Force -ErrorAction SilentlyContinue
Clear-DnsClientCache
Write-Host "  [OK] Papelera purificada y resolución de nombres reiniciada." -ForegroundColor Green
Write-Host ""

# 8. VEREDICTO DE ESPACIO RESCATADO
$discoCFinal = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
$espacioLibreFinal = if ($discoCFinal) { $discoCFinal.FreeSpace } else { 0 }
$espacioRecuperado = $espacioLibreFinal - $espacioLibreInicial

if ($espacioRecuperado -lt 0) { $espacioRecuperado = 0 }
$espacioMB = [math]::Round($espacioRecuperado / 1MB, 2)
$espacioGB = [math]::Round($espacioRecuperado / 1GB, 2)

Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "   ❄️ JUICIO CONCLUIDO: LA PODREDUMBRE HA SIDO EXTIRPADA ❄️" -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
if ($espacioGB -ge 1) {
    Write-Host "  👑 ESPACIO RECLAMADO A LA MUERTE: $espacioGB GB devueltos a la vida." -ForegroundColor Cyan
} else {
    Write-Host "  👑 ESPACIO RECLAMADO A LA MUERTE: $espacioMB MB devueltos a la vida." -ForegroundColor Cyan
}
Write-Host ""
Read-Host "Presiona Enter para cerrar el portal..."
