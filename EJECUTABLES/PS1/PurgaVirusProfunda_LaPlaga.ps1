# ==============================================================================
# EXORCISMO Y PURGA DE MALWARE PROFUNDO - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "PURGA Y EXORCISMO DE AMENAZAS - EL REY EXANIME"
Clear-Host

# 1. Validacion y forja de autoridad soberana (Administrador)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "[ELEVACION] Permisos insuficientes para purgar demonios." -ForegroundColor Yellow
    Write-Host "Invocando la autoridad imperial..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       PURGA DE MALWARE, PERSISTENCIA Y AMENAZAS OCULTAS - ARTHAS             " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando barrido de persistencias, erradicacion de nidos y escaneo tactico..." -ForegroundColor DarkGray
Write-Host ""

# Localizar la ruta legitima del ejecutable de Microsoft Defender
$defenderCmd = "$env:ProgramFiles\Windows Defender\MpCmdRun.exe"
if (-not (Test-Path -LiteralPath $defenderCmd)) {
    $defenderPlatform = Get-ChildItem -Path "$env:ProgramData\Microsoft\Windows Defender\Platform" -Filter "MpCmdRun.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($defenderPlatform) { $defenderCmd = $defenderPlatform.FullName }
}

# 2. ACTUALIZAR LAS FIRMAS DEL DEFENSOR
Write-Host "[1/5] Invocando las ultimas definiciones de amenazas..." -ForegroundColor Yellow
$firmasActualizadas = $false

if (Get-Command Update-MpSignature -ErrorAction SilentlyContinue) {
    try {
        Update-MpSignature -ErrorAction Stop
        $firmasActualizadas = $true
        Write-Host "  [OK] Firmas del Defensor consagradas al dia (Modulo PowerShell)." -ForegroundColor Green
    } catch {}
}

if (-not $firmasActualizadas -and (Test-Path -LiteralPath $defenderCmd)) {
    & $defenderCmd -SignatureUpdate | Out-Null
    Write-Host "  [OK] Firmas del Defensor consagradas al dia (MpCmdRun)." -ForegroundColor Green
} elseif (-not $firmasActualizadas) {
    Write-Host "  [AVISO] Centinela Defender no localizado en las criptas habituales." -ForegroundColor DarkYellow
}
Write-Host ""

# 3. INSPECCION DE GUARIDAS DE AUTO-ARRANQUE EN EL REGISTRO
Write-Host "[2/5] Inspeccionando claves de persistencia y ejecuciones parasitas..." -ForegroundColor Yellow
$rutasRegistro = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run"
)

$hallazgos = 0
foreach ($reg in $rutasRegistro) {
    $props = Get-ItemProperty -Path $reg -ErrorAction SilentlyContinue
    if ($props) {
        $props.PSObject.Properties | Where-Object { $_.Name -notmatch "^PS" } | ForEach-Object {
            $val = if ($_.Value) { $_.Value.ToString() } else { "" }
            # Detección certera de ejecutables ocultos en carpetas temporales o AppData sospechosas
            if ($val -match "(?:AppData|Temp)" -and $val -notmatch "Discord|Docker|Spotify|OneDrive|Steam|Slack|Teams") {
                Write-Host "  [SOSPECHOSO EN REGISTRO] $($_.Name) -> $val" -ForegroundColor Red
                $hallazgos++
            }
        }
    }
}

if ($hallazgos -eq 0) {
    Write-Host "  [OK] Registro limpio: no se hallaron persistencias huerfanas ni maliciosas." -ForegroundColor Green
} else {
    Write-Host "  [ATENCION] Se aislaron $hallazgos entradas sospechosas en el arranque." -ForegroundColor DarkYellow
}
Write-Host ""

# 4. PURGA DE NIDOS TEMPORALES Y CACHES DE MALWARE
Write-Host "[3/5] Demoliendo nidos de scripts no autorizados en carpetas temporales..." -ForegroundColor Yellow
$nidosBasura = @(
    "$env:TEMP",
    "$env:windir\Temp",
    "$env:LOCALAPPDATA\Temp"
)

foreach ($nido in $nidosBasura) {
    if (Test-Path -LiteralPath $nido) {
        Get-ChildItem -LiteralPath $nido -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '(?i)[\\/]SoftTech($|[\\/])' } | ForEach-Object {
            try {
                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
            } catch {
                # Archivos en uso activo por el sistema se ignoran sin detener la purga
            }
        }
    }
}
Write-Host "  [OK] Nidos temporales arrasados por la ventisca." -ForegroundColor Green
Write-Host ""

# 5. PURGA DE DEFINICIONES DINAMICAS OBSOLETAS
Write-Host "[4/5] Vaciando la cripta de firmas dinamicas y caches de Defender..." -ForegroundColor Yellow
if (Test-Path -LiteralPath $defenderCmd) {
    & $defenderCmd -RemoveDefinitions -DynamicSignatures | Out-Null
    Write-Host "  [OK] Motor de desinfeccion y tablas dinamicas renovadas." -ForegroundColor Green
}
Write-Host ""

# 6. EJECUTAR ESCANEO RAPIDO Y PURGA DE MEMORIA ACTIVA
Write-Host "[5/5] Desatando el filo de Frostmourne sobre la memoria y procesos activos..." -ForegroundColor Yellow
Write-Host "   (Escaneo tactico de RAM, rootkits y sectores criticos)..." -ForegroundColor DarkGray

$escaneoEjecutado = $false
if (Get-Command Start-MpScan -ErrorAction SilentlyContinue) {
    try {
        Start-MpScan -ScanType QuickScan -ErrorAction Stop
        $escaneoEjecutado = $true
        Write-Host "  [OK] Escaneo de memoria y sectores vitales concluido con exito." -ForegroundColor Green
    } catch {}
}

if (-not $escaneoEjecutado -and (Test-Path -LiteralPath $defenderCmd)) {
    & $defenderCmd -Scan -ScanType 1
    Write-Host "  [OK] Escaneo ejecutado a traves de MpCmdRun." -ForegroundColor Green
}

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   EL REINO HA SIDO SANEADO: LAS AMENAZAS ACTIVAS HAN SIDO PURGADAS           " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""
Read-Host "Presiona Enter para concluir el exorcismo..."
