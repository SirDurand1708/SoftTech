<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: CopiaRescate_LaPlaga.ps1
  PROPÓSITO: Rescate exprés de perfil de usuario (Escritorio, Documentos, Fotos,
             Descargas, Marcadores Chrome/Edge/Firefox y claves Wi-Fi).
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
if (-not $isAdmin) { Write-Host "  [AVISO]: Ejecutando con permisos estandar. Los datos se recolectaran con normalidad." -ForegroundColor DarkYellow }

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "       💀 LA PLAGA: RESCATE EXPRÉS DE PERFILES DE USUARIO 💀         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Respaldo ultrarrápido de documentos personales, fotos, descargas, " -ForegroundColor DarkGray
Write-Host "   marcadores de Chrome/Edge/Firefox y contraseñas de redes Wi-Fi.    " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Detección de perfiles de usuario en C:\Users
$usersPath = "C:\Users"
$excluded = @("All Users", "Default", "Default User", "desktop.ini", "Public")
$userFolders = @(Get-ChildItem -Path $usersPath -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin $excluded })

if (-not $userFolders -or $userFolders.Count -eq 0) {
    Write-Host " [-] No se detectaron perfiles de usuario en C:\Users." -ForegroundColor Red
    pause
    exit
}

Write-Host "`n [?] Selecciona el perfil de usuario a rescatar:" -ForegroundColor Yellow
for ($i = 0; $i -lt $userFolders.Count; $i++) {
    Write-Host "   [$($i + 1)] $($userFolders[$i].Name)" -ForegroundColor Cyan
}

$userChoice = Read-Host "`n Ingrese el número del usuario (Default: 1)"
if ([string]::IsNullOrWhiteSpace($userChoice)) { $userChoice = 1 }
$userIndex = [int]$userChoice - 1
if ($userIndex -lt 0 -or $userIndex -ge $userFolders.Count) { $userIndex = 0 }

$selectedUser = $userFolders[$userIndex].Name
$sourceUserPath = Join-Path $usersPath $selectedUser
Write-Host " [+] Perfil origen seleccionado: $sourceUserPath" -ForegroundColor Green

# 2. Detección y selección de destino de respaldo (USB o Disco)
Write-Host "`n [?] Buscando unidades de almacenamiento disponibles para el respaldo..." -ForegroundColor Yellow

$volumes = Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveLetter -ne "C:" -and $_.Capacity -gt 0 }
$destOptions = @()

foreach ($vol in $volumes) {
    $freeGB = [math]::Round($vol.FreeSpace / 1GB, 1)
    $totalGB = [math]::Round($vol.Capacity / 1GB, 1)
    $driveTypeStr = switch ($vol.DriveType) {
        2 { "USB / Extraíble" }
        3 { "Disco Local" }
        default { "Unidad" }
    }
    $destOptions += [PSCustomObject]@{
        DriveLetter = $vol.DriveLetter
        Label       = if ($vol.Label) { $vol.Label } else { "Sin Nombre" }
        Type        = $driveTypeStr
        FreeGB      = $freeGB
        TotalGB     = $totalGB
    }
}

$destBase = ""
if ($destOptions.Count -gt 0) {
    Write-Host " Unidades encontradas:" -ForegroundColor DarkGray
    for ($i = 0; $i -lt $destOptions.Count; $i++) {
        $opt = $destOptions[$i]
        Write-Host "   [$($i + 1)] $($opt.DriveLetter) ($($opt.Type) - '$($opt.Label)') - Libre: $($opt.FreeGB) GB / Total: $($opt.TotalGB) GB" -ForegroundColor Cyan
    }
    Write-Host "   [M] Escribir una ruta manual personalizada" -ForegroundColor DarkYellow
    $driveChoice = Read-Host "`n Ingrese el número de unidad destino (o 'M')"
    
    if ($driveChoice -match '^\d+$') {
        $dIdx = [int]$driveChoice - 1
        if ($dIdx -ge 0 -and $dIdx -lt $destOptions.Count) {
            $destBase = $destOptions[$dIdx].DriveLetter
        }
    }
}

if ([string]::IsNullOrWhiteSpace($destBase)) {
    $manualPath = Read-Host "`n Ingrese la letra o ruta de respaldo (ej. D:\ o E:\Backup)"
    if ([string]::IsNullOrWhiteSpace($manualPath)) {
        $destBase = "C:\Respaldo_Emergencia"
    } else {
        $destBase = $manualPath.TrimEnd('\')
    }
}

$timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
$targetBackupDir = Join-Path $destBase "Rescate_${selectedUser}_$timestamp"

Write-Host " [+] Directorio de respaldo destino: $targetBackupDir" -ForegroundColor Green
if (-not (Test-Path -LiteralPath $targetBackupDir)) {
    New-Item -ItemType Directory -Path $targetBackupDir -Force | Out-Null
}

# 3. Exportación Forense de Claves Wi-Fi
Write-Host "`n [1/7] 📶 Extrayendo perfiles y contraseñas de Wi-Fi..." -ForegroundColor Cyan
$wifiTargetDir = Join-Path $targetBackupDir "WiFi_Perfiles"
New-Item -ItemType Directory -Path $wifiTargetDir -Force | Out-Null

try {
    netsh wlan export profile folder="$wifiTargetDir" key=clear | Out-Null
    $wifiFiles = Get-ChildItem -Path $wifiTargetDir -Filter "*.xml" -ErrorAction SilentlyContinue
    
    $wifiReport = @()
    $wifiReport += "=========================================================="
    $wifiReport += " REPORTE DE REDES WI-FI EXTRAIDAS - LA PLAGA RESCATE"
    $wifiReport += " Fecha: $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')"
    $wifiReport += "=========================================================="
    $wifiReport += ""
    
    foreach ($wf in $wifiFiles) {
        try {
            [xml]$xmlContent = Get-Content -LiteralPath $wf.FullName
            $ssid = $xmlContent.WLANProfile.SSIDConfig.SSID.name
            $pass = $xmlContent.WLANProfile.MSM.security.sharedKey.keyMaterial
            if (-not $pass) { $pass = "[Sin contraseña / Red abierta / WPA Enterprise]" }
            $wifiReport += " SSID: $ssid"
            $wifiReport += " CLAVE: $pass"
            $wifiReport += " ----------------------------------------------------------"
        } catch {}
    }
    
    $reportPath = Join-Path $targetBackupDir "CLAVES_WIFI_LEER_AQUI.txt"
    $wifiReport | Out-File -FilePath $reportPath -Encoding UTF8
    Write-Host "   [OK] $($wifiFiles.Count) redes Wi-Fi guardadas en 'CLAVES_WIFI_LEER_AQUI.txt'." -ForegroundColor Green
} catch {
    Write-Host "   [!] No se pudieron extraer redes Wi-Fi: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 4. Exportación de Marcadores de Navegadores (Chrome, Edge, Brave, Firefox)
Write-Host "`n [2/7] 🌐 Extrayendo marcadores y favoritos web..." -ForegroundColor Cyan
$navDir = Join-Path $targetBackupDir "Navegadores_Favoritos"
New-Item -ItemType Directory -Path $navDir -Force | Out-Null

# Chrome
$chromeBookmark = Join-Path $sourceUserPath "AppData\Local\Google\Chrome\User Data\Default\Bookmarks"
if (Test-Path -LiteralPath $chromeBookmark) {
    Copy-Item -LiteralPath $chromeBookmark -Destination (Join-Path $navDir "Chrome_Bookmarks.json") -Force
    Write-Host "   [OK] Marcadores de Google Chrome respaldados." -ForegroundColor Green
}

# Edge
$edgeBookmark = Join-Path $sourceUserPath "AppData\Local\Microsoft\Edge\User Data\Default\Bookmarks"
if (Test-Path -LiteralPath $edgeBookmark) {
    Copy-Item -LiteralPath $edgeBookmark -Destination (Join-Path $navDir "Edge_Bookmarks.json") -Force
    Write-Host "   [OK] Marcadores de Microsoft Edge respaldados." -ForegroundColor Green
}

# Brave
$braveBookmark = Join-Path $sourceUserPath "AppData\Local\BraveSoftware\Brave-Browser\User Data\Default\Bookmarks"
if (Test-Path -LiteralPath $braveBookmark) {
    Copy-Item -LiteralPath $braveBookmark -Destination (Join-Path $navDir "Brave_Bookmarks.json") -Force
    Write-Host "   [OK] Marcadores de Brave Browser respaldados." -ForegroundColor Green
}

# Firefox
$firefoxProfiles = Join-Path $sourceUserPath "AppData\Roaming\Mozilla\Firefox\Profiles"
if (Test-Path -LiteralPath $firefoxProfiles) {
    $ffDbs = Get-ChildItem -Path $firefoxProfiles -Filter "places.sqlite" -Recurse -ErrorAction SilentlyContinue
    foreach ($db in $ffDbs) {
        Copy-Item -LiteralPath $db.FullName -Destination (Join-Path $navDir "Firefox_places.sqlite") -Force
        Write-Host "   [OK] Historial y marcadores de Firefox respaldados." -ForegroundColor Green
        break
    }
}

# 5. Función de Respaldo Ultrarrápido con Robocopy
function Invoke-FastBackup {
    param (
        [string]$Nombre,
        [string]$SourceSubPath,
        [string]$DestSubName
    )
    
    $src = Join-Path $sourceUserPath $SourceSubPath
    $dst = Join-Path $targetBackupDir $DestSubName
    
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Host "   [-] $Nombre no encontrado o vacío ($src)." -ForegroundColor DarkGray
        return
    }
    
    Write-Host "   [>] Respaldando $Nombre..." -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $dst)) { New-Item -ItemType Directory -Path $dst -Force | Out-Null }
    
    $robocopyArgs = @(
        "`"$src`"",
        "`"$dst`"",
        "/E",
        "/R:1",
        "/W:1",
        "/COPY:DAT",
        "/XJ",
        "/MT:8",
        "/NFL",
        "/NDL",
        "/NP"
    )
    
    $proc = Start-Process robocopy.exe -ArgumentList $robocopyArgs -Wait -NoNewWindow -PassThru
    if ($proc.ExitCode -lt 8) {
        Write-Host "   [OK] $Nombre respaldado con éxito." -ForegroundColor Green
    } else {
        Write-Host "   [!] $Nombre copiado con advertencias (Archivos bloqueados omitidos)." -ForegroundColor Yellow
    }
}

Write-Host "`n [3/7] 📁 Respaldando Escritorio..." -ForegroundColor Cyan
Invoke-FastBackup -Nombre "Escritorio" -SourceSubPath "Desktop" -DestSubName "Escritorio"

Write-Host "`n [4/7] 📄 Respaldando Documentos..." -ForegroundColor Cyan
Invoke-FastBackup -Nombre "Documentos" -SourceSubPath "Documents" -DestSubName "Documentos"

Write-Host "`n [5/7] 🖼️ Respaldando Imágenes y Fotos..." -ForegroundColor Cyan
Invoke-FastBackup -Nombre "Imágenes" -SourceSubPath "Pictures" -DestSubName "Imagenes"

Write-Host "`n [6/7] 📥 Respaldando Descargas..." -ForegroundColor Cyan
Invoke-FastBackup -Nombre "Descargas" -SourceSubPath "Downloads" -DestSubName "Descargas"

Write-Host "`n [7/7] 🎬 Respaldando Videos y Música..." -ForegroundColor Cyan
Invoke-FastBackup -Nombre "Videos" -SourceSubPath "Videos" -DestSubName "Videos"
Invoke-FastBackup -Nombre "Música" -SourceSubPath "Music" -DestSubName "Musica"

# Resumen Final
Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "         ✅ RESCATE EXPRÉS COMPLETADO EXITOSAMENTE                   " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Destino: $targetBackupDir" -ForegroundColor Cyan

try {
    $backupSize = (Get-ChildItem -LiteralPath $targetBackupDir -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    $backupSizeMB = [math]::Round($backupSize / 1MB, 2)
    $backupSizeGB = [math]::Round($backupSize / 1GB, 2)
    if ($backupSizeGB -ge 1) {
        Write-Host " Tamaño total respaldado: $backupSizeGB GB" -ForegroundColor White
    } else {
        Write-Host " Tamaño total respaldado: $backupSizeMB MB" -ForegroundColor White
    }
} catch {}

Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host " Abriendo carpeta de respaldo en el explorador..." -ForegroundColor Yellow
Start-Process explorer.exe -ArgumentList "`"$targetBackupDir`""

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
