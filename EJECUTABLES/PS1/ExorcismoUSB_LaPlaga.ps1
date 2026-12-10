<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: ExorcismoUSB_LaPlaga.ps1
  PROPÓSITO: Rescate de memorias USB infectadas: aniquila virus de accesos directos
             (.lnk), aísla gusanos VBS/JS/autorun en cuarentena segura y restaura
             archivos y carpetas ocultas.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            if ([System.Console]::Title) {
                [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            }
        } catch {}
    }
} catch {}

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🦠 LA PLAGA: EXORCISMO DE MEMORIAS USB Y VIRUS LNK 🦠           " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Elimina virus de accesos directos (.lnk), aísla gusanos en cuarentena," -ForegroundColor DarkGray
Write-Host "   restaura carpetas ocultadas por malware y recupera archivos.       " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Detección de unidades extraíbles (USB)
$drives = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | 
          Where-Object { $_.DriveLetter -and $_.DriveType -eq 2 })

if (-not $drives -or $drives.Count -eq 0) {
    # Fallback a todas las unidades no-C
    $drives = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | 
              Where-Object { $_.DriveLetter -and $_.DriveLetter -ne "C:" -and $_.Capacity -gt 0 })
}

if (-not $drives -or $drives.Count -eq 0) {
    Write-Host "`n [-] No se detectaron memorias USB o unidades secundarias conectadas." -ForegroundColor Red
    pause
    exit
}

Write-Host "`n Unidades de almacenamiento detectadas:" -ForegroundColor Yellow
$driveList = @()
for ($i = 0; $i -lt $drives.Count; $i++) {
    $d = $drives[$i]
    $driveList += $d
    $freeGB = [math]::Round($d.FreeSpace / 1GB, 1)
    $totalGB = [math]::Round($d.Capacity / 1GB, 1)
    $label = if ($d.Label) { $d.Label } else { "Sin Etiqueta" }
    Write-Host "   [$($i + 1)] $($d.DriveLetter) ($label) - Libre: $freeGB GB / Total: $totalGB GB" -ForegroundColor Cyan
}

$uSel = Read-Host "`n Ingrese el número de la memoria USB a desinfectar"
$targetDrive = ""

if ($uSel -match '^\d+$') {
    $idx = [int]$uSel - 1
    if ($idx -ge 0 -and $idx -lt $driveList.Count) {
        $targetDrive = $driveList[$idx].DriveLetter
    }
}

if ([string]::IsNullOrWhiteSpace($targetDrive)) {
    Write-Host " [-] Selección inválida." -ForegroundColor Red
    pause
    exit
}

Write-Host "`n ====================================================================" -ForegroundColor Yellow
Write-Host " [*] INICIANDO EXORCISMO EN UNIDAD: $targetDrive" -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Yellow

# Paso 1: Detener procesos sospechosos corriendo desde el USB
Write-Host "`n [1/5] 🛑 Verificando y deteniendo procesos sospechosos en la memoria..." -ForegroundColor Cyan
$letraSinBarra = $targetDrive.TrimEnd('\')
Get-Process | Where-Object {
    try {
        $_.Path -and ($_.Path.StartsWith($letraSinBarra, [System.StringComparison]::OrdinalIgnoreCase))
    } catch { $false }
} | ForEach-Object {
    Write-Host "   -> Deteniendo proceso malicioso en USB: $($_.Name) (PID: $($_.Id))" -ForegroundColor Yellow
    Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
}
Write-Host "   [OK] Bloqueos de procesos de la memoria eliminados." -ForegroundColor Green

# Paso 2: Purgar accesos directos maliciosos y aislar scripts sospechosos en Cuarentena
Write-Host "`n [2/5] ☣️ Neutralizando infecciones y aislando amenazas en Cuarentena..." -ForegroundColor Cyan
$timestampCuarentena = (Get-Date).ToString("yyyyMMdd_HHmmss")
$carpetaCuarentena = Join-Path $targetDrive "_Cuarentena_SoftTech\Aislado_$timestampCuarentena"
$virusPatrones = @("autorun.inf", "*.vbs", "*.js", "*.wsf", "*.scr", "*.cmd", "*.bat")

$aislados = 0
$purgados = 0

# Purgar accesos directos falsos .lnk en la raíz (típico del malware de pendrive)
Get-ChildItem -Path "$targetDrive\" -Filter "*.lnk" -Force -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host "   -> Eliminando acceso directo engañoso: $($_.Name)" -ForegroundColor Red
    Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
    $purgados++
}

# Para scripts sospechosos en la raíz, mover a carpeta de cuarentena para no destruir scripts válidos por error
foreach ($patron in $virusPatrones) {
    Get-ChildItem -Path "$targetDrive\" -Filter $patron -Force -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -notmatch "SoftTech") {
            if (-not (Test-Path -LiteralPath $carpetaCuarentena)) {
                New-Item -ItemType Directory -Path $carpetaCuarentena -Force | Out-Null
            }
            Write-Host "   -> Aislando script sospechoso en cuarentena: $($_.Name)" -ForegroundColor Yellow
            Move-Item -LiteralPath $_.FullName -Destination (Join-Path $carpetaCuarentena $_.Name) -Force -ErrorAction SilentlyContinue
            $aislados++
        }
    }
}

if ($aislados -gt 0) {
    Write-Host "   [OK] $aislados archivo(s) sospechosos preservados en: $carpetaCuarentena" -ForegroundColor Green
}
Write-Host "   [OK] $purgados accesos directos engañosos erradicados." -ForegroundColor Green

# Paso 3: Cirugía de atributos masiva (attrib -h -r -s)
Write-Host "`n [3/5] 🔓 Restaurando atributos ocultos y de sistema de carpetas y archivos..." -ForegroundColor Cyan
Write-Host "     Ejecutando desocultamiento profundo (attrib -h -r -s /s /d)..." -ForegroundColor DarkGray

& attrib.exe -h -r -s /s /d "$targetDrive\*.*"

Write-Host "   [OK] Atributos de archivos y carpetas devueltos al estado visible." -ForegroundColor Green

# Paso 4: Revisar carpetas contenedor donde el virus suele esconder los datos
Write-Host "`n [4/5] 📦 Inspeccionando carpetas nido habituales del malware..." -ForegroundColor Cyan
$nidosComunes = @("_", "Drive", "1", "Archivos", "USB")
foreach ($nido in $nidosComunes) {
    $rutaNido = Join-Path $targetDrive $nido
    if (Test-Path -LiteralPath $rutaNido) {
        Write-Host "   [!] Se detectó carpeta nido '$nido' donde el virus ocultó los datos originales." -ForegroundColor Yellow
        Write-Host "       Tus archivos originales están a salvo dentro de: $rutaNido" -ForegroundColor White
    }
}
Write-Host "   [OK] Inspección de estructura completada." -ForegroundColor Green

# Paso 5: Vacunar la unidad contra autoarranque
Write-Host "`n [5/5] 🛡️ Inyectando escudo de inmunización en la raíz..." -ForegroundColor Cyan
$vacunaDir = Join-Path $targetDrive "autorun.inf"
if (-not (Test-Path -LiteralPath $vacunaDir)) {
    try {
        # Crear carpeta de solo lectura 'autorun.inf' para impedir que virus creen el archivo
        New-Item -ItemType Directory -Path $vacunaDir -Force | Out-Null
        & attrib.exe +h +r +s "$vacunaDir"
        Write-Host "   [OK] Vacuna contra autoarranque inyectada con éxito." -ForegroundColor Green
    } catch {}
} else {
    Write-Host "   [OK] Inmunización previamente establecida." -ForegroundColor Green
}

# Resumen
Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "     ✅ EXORCISMO COMPLETADO: MEMORIA USB RESCATADA Y SEGURA         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Todos los archivos ocultos por el virus ahora son plenamente visibles." -ForegroundColor Cyan
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host " Abriendo unidad $targetDrive en el explorador..." -ForegroundColor Yellow
Start-Process explorer.exe -ArgumentList "$targetDrive"

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
