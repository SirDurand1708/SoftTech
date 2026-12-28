<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: CopiaRescate_LaPlaga.ps1
  PROPÓSITO: Rescate exprés de perfil de usuario (Escritorio, Documentos, Fotos,
             Descargas, OneDrive KFM, Marcadores Chrome/Edge/Brave/Firefox y Wi-Fi).
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA // RESCATE EXPRES DE PERFILES"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

function Invoke-PauseCompat {
    param([string]$Prompt = "Presiona Enter para continuar...")
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt $Prompt
    } elseif ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected) {
        [void](Read-Host $Prompt)
    }
}

if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
    Write-Host " [AVISO] CopiaRescate requiere seleccion interactiva de perfil y unidad destino. Omitiendo en modo desatendido." -ForegroundColor Yellow
    exit 0
}

$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar (otros perfiles y claves Wi-Fi pueden requerir Administrador)." -ForegroundColor DarkYellow
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "       💀 LA PLAGA: RESCATE EXPRÉS DE PERFILES DE USUARIO 💀         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Respaldo de documentos, fotos, descargas, carpetas OneDrive KFM,  " -ForegroundColor DarkGray
Write-Host "   marcadores Chrome/Edge/Brave/Firefox y claves Wi-Fi guardadas.    " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
$usersPath = Join-Path "$sysDrive\" "Users"
$excluded = @("All Users", "Default", "Default User", "desktop.ini", "Public")
$userFolders = @(Get-ChildItem -LiteralPath $usersPath -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin $excluded })

if (-not $userFolders -or $userFolders.Count -eq 0) {
    Write-Host " [-] No se detectaron perfiles de usuario en $usersPath." -ForegroundColor Red
    Invoke-PauseCompat
    exit 1
}

Write-Host "`n [?] Selecciona el perfil de usuario a rescatar:" -ForegroundColor Yellow
for ($i = 0; $i -lt $userFolders.Count; $i++) {
    Write-Host "   [$($i + 1)] $($userFolders[$i].Name)" -ForegroundColor Cyan
}

$userChoice = (Read-Host "`n Ingrese el número del usuario (Default: 1)").Trim()
if ([string]::IsNullOrWhiteSpace($userChoice)) {
    $userIndex = 0
} elseif ($userChoice -match '^\d+$') {
    $userIndex = [int]$userChoice - 1
    if ($userIndex -lt 0 -or $userIndex -ge $userFolders.Count) {
        Write-Host " [-] Selección fuera de rango. Operación cancelada." -ForegroundColor Red
        Invoke-PauseCompat
        exit 1
    }
} else {
    Write-Host " [-] Entrada inválida ('$userChoice'). Se esperaba un número." -ForegroundColor Red
    Invoke-PauseCompat
    exit 1
}

$selectedUser = $userFolders[$userIndex].Name
$sourceUserPath = Join-Path $usersPath $selectedUser
Write-Host " [+] Perfil origen seleccionado: $sourceUserPath" -ForegroundColor Green

if (-not $isAdmin -and ($selectedUser -ine $env:USERNAME)) {
    Write-Host " [!] Vas a respaldar el perfil de otro usuario ('$selectedUser') sin permisos de Administrador." -ForegroundColor Yellow
    $elev = Read-Host " ¿Elevar a Administrador ahora? (S/N)"
    if ($elev -match '^[sSyY]') {
        $selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
            [void](Assert-SoftTechAdmin -ScriptPath $selfPath)
        }
    }
}

# 2. Detección y selección de destino seguro (solo USB/Disco con espacio libre)
Write-Host "`n [?] Buscando unidades de almacenamiento disponibles para el respaldo..." -ForegroundColor Yellow

$volumes = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object {
    $_.DriveLetter -and $_.DriveLetter -ne $sysDrive -and $_.DriveType -in @(2, 3) -and $_.FreeSpace -gt 0
})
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
    $driveChoice = (Read-Host "`n Ingrese el número de unidad destino (o 'M')").Trim()

    if ($driveChoice -match '^\d+$') {
        $dIdx = [int]$driveChoice - 1
        if ($dIdx -ge 0 -and $dIdx -lt $destOptions.Count) {
            $destBase = "$($destOptions[$dIdx].DriveLetter)\"
        }
    }
}

if ([string]::IsNullOrWhiteSpace($destBase)) {
    $manualPath = (Read-Host "`n Ingrese la letra o ruta de respaldo (ej. D:\ o E:\Backup, Enter para cancelar)").Trim().Trim('"')
    if ([string]::IsNullOrWhiteSpace($manualPath)) {
        Write-Host " [-] Respaldo cancelado por el usuario (no se especificó destino)." -ForegroundColor Yellow
        Invoke-PauseCompat
        exit 2
    }
    $trimmedManual = $manualPath.TrimEnd('\')
    $destBase = if ($trimmedManual -match '^[A-Za-z]:$') { "$trimmedManual\" } else { $trimmedManual }
}

try {
    $fullSrcNorm = [System.IO.Path]::GetFullPath($sourceUserPath).TrimEnd('\') + '\'
    $fullDestNorm = [System.IO.Path]::GetFullPath($destBase).TrimEnd('\') + '\'
    if ($fullDestNorm.StartsWith($fullSrcNorm, [System.StringComparison]::OrdinalIgnoreCase)) {
        Write-Host " [ERROR] La ruta destino '$destBase' está dentro del perfil origen '$sourceUserPath' (bucle infinito bloqueado)." -ForegroundColor Red
        Invoke-PauseCompat
        exit 1
    }
} catch {
    Write-Host " [ERROR] Ruta destino inválida ('$destBase'): $($_.Exception.Message)" -ForegroundColor Red
    Invoke-PauseCompat
    exit 1
}

$timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
$targetBackupDir = Join-Path $destBase "Rescate_${selectedUser}_$timestamp"

Write-Host " [+] Directorio de respaldo destino: $targetBackupDir" -ForegroundColor Green
try {
    if (-not (Test-Path -LiteralPath $targetBackupDir)) {
        New-Item -ItemType Directory -Path $targetBackupDir -Force -ErrorAction Stop | Out-Null
    }
} catch {
    Write-Host " [ERROR] No se pudo crear el directorio destino '$targetBackupDir': $($_.Exception.Message)" -ForegroundColor Red
    Invoke-PauseCompat
    exit 1
}

$warnings = 0
$fatalErrors = 0

# 3. Exportación Forense de Claves Wi-Fi
Write-Host "`n [1/7] 📶 Extrayendo perfiles y contraseñas de Wi-Fi..." -ForegroundColor Cyan
$wifiTargetDir = Join-Path $targetBackupDir "WiFi_Perfiles"
try {
    New-Item -ItemType Directory -Path $wifiTargetDir -Force -ErrorAction Stop | Out-Null
    & netsh.exe wlan export profile folder="$wifiTargetDir" key=clear | Out-Null
    if ($LASTEXITCODE -ne 0) {
        $warnings++
        Write-Host "   [!] netsh retorno código $LASTEXITCODE (¿sin adaptador Wi-Fi o sin permisos de Administrador?)." -ForegroundColor Yellow
    }
    $wifiFiles = @(Get-ChildItem -LiteralPath $wifiTargetDir -Filter "*.xml" -ErrorAction SilentlyContinue)

    $wifiReport = @()
    $wifiReport += "=========================================================="
    $wifiReport += " REPORTE DE REDES WI-FI EXTRAIDAS - LA PLAGA RESCATE"
    $wifiReport += " Fecha: $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')"
    $wifiReport += "=========================================================="
    $wifiReport += ""

    foreach ($wf in $wifiFiles) {
        try {
            [xml]$xmlContent = Get-Content -LiteralPath $wf.FullName -Raw -Encoding UTF8 -ErrorAction Stop
            $ssid = $xmlContent.WLANProfile.SSIDConfig.SSID.name
            $pass = $xmlContent.WLANProfile.MSM.security.sharedKey.keyMaterial
            if (-not $pass) { $pass = "[Sin contraseña / Red abierta / WPA Enterprise]" }
            $wifiReport += " SSID: $ssid"
            $wifiReport += " CLAVE: $pass"
            $wifiReport += " ----------------------------------------------------------"
        } catch {
            Write-Verbose "XML Wi-Fi ilegible '$($wf.FullName)': $($_.Exception.Message)"
        }
    }

    $reportPath = Join-Path $targetBackupDir "CLAVES_WIFI_LEER_AQUI.txt"
    $wifiReport | Out-File -FilePath $reportPath -Encoding UTF8
    Write-Host "   [OK] $($wifiFiles.Count) redes Wi-Fi guardadas en 'CLAVES_WIFI_LEER_AQUI.txt'." -ForegroundColor Green
} catch {
    $warnings++
    Write-Host "   [!] No se pudieron extraer redes Wi-Fi: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

# 4. Exportación de Marcadores de Navegadores (TODOS los perfiles)
Write-Host "`n [2/7] 🌐 Extrayendo marcadores y favoritos web..." -ForegroundColor Cyan
$navDir = Join-Path $targetBackupDir "Navegadores_Favoritos"
New-Item -ItemType Directory -Path $navDir -Force -ErrorAction SilentlyContinue | Out-Null

$chromiumBrowsers = @(
    @{ Name = "Chrome"; Path = "AppData\Local\Google\Chrome\User Data" },
    @{ Name = "Edge";   Path = "AppData\Local\Microsoft\Edge\User Data" },
    @{ Name = "Brave";  Path = "AppData\Local\BraveSoftware\Brave-Browser\User Data" }
)
foreach ($br in $chromiumBrowsers) {
    $udPath = Join-Path $sourceUserPath $br.Path
    if (-not (Test-Path -LiteralPath $udPath)) { continue }
    $profiles = @(Get-ChildItem -LiteralPath $udPath -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq "Default" -or $_.Name -like "Profile *" })
    foreach ($pf in $profiles) {
        $bm = Join-Path $pf.FullName "Bookmarks"
        if (Test-Path -LiteralPath $bm) {
            try {
                $safePf = $pf.Name -replace '[^A-Za-z0-9_-]', '_'
                Copy-Item -LiteralPath $bm -Destination (Join-Path $navDir "$($br.Name)_${safePf}_Bookmarks.json") -Force -ErrorAction Stop
                Write-Host "   [OK] Marcadores $($br.Name) ($($pf.Name)) respaldados." -ForegroundColor Green
            } catch {
                $warnings++
                Write-Host "   [!] Error copiando marcadores $($br.Name) ($($pf.Name)): $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    }
}

$firefoxProfiles = Join-Path $sourceUserPath "AppData\Roaming\Mozilla\Firefox\Profiles"
if (Test-Path -LiteralPath $firefoxProfiles) {
    $ffDirs = @(Get-ChildItem -LiteralPath $firefoxProfiles -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*.default*" })
    foreach ($ffd in $ffDirs) {
        $safeFf = $ffd.Name -replace '[^A-Za-z0-9_.-]', '_'
        foreach ($dbFile in @("places.sqlite", "places.sqlite-wal", "places.sqlite-shm")) {
            $srcDb = Join-Path $ffd.FullName $dbFile
            if (Test-Path -LiteralPath $srcDb) {
                try {
                    Copy-Item -LiteralPath $srcDb -Destination (Join-Path $navDir "Firefox_${safeFf}_${dbFile}") -Force -ErrorAction Stop
                    if ($dbFile -eq "places.sqlite") {
                        Write-Host "   [OK] Marcadores/historial Firefox ($($ffd.Name)) respaldados." -ForegroundColor Green
                    }
                } catch {
                    $warnings++
                    Write-Host "   [!] Error copiando Firefox $dbFile ($($ffd.Name)): $($_.Exception.Message)" -ForegroundColor Yellow
                }
            }
        }
    }
}

# 5. Función de Respaldo Ultrarrápido con Robocopy
function Invoke-FastBackup {
    param (
        [string]$Nombre,
        [string]$SourcePath,
        [string]$DestSubName,
        [switch]$ExcludeOffline
    )

    if (-not (Test-Path -LiteralPath $SourcePath)) {
        Write-Host "   [-] $Nombre no encontrado o vacío ($SourcePath)." -ForegroundColor DarkGray
        return
    }

    $dst = Join-Path $targetBackupDir $DestSubName
    Write-Host "   [>] Respaldando $Nombre..." -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $dst)) {
        New-Item -ItemType Directory -Path $dst -Force -ErrorAction Stop | Out-Null
    }

    $robocopyArgs = @(
        "`"$SourcePath`"",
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
    if ($ExcludeOffline) {
        $robocopyArgs += "/XA:O"
    }

    $proc = Start-Process -FilePath "robocopy.exe" -ArgumentList $robocopyArgs -Wait -NoNewWindow -PassThru
    if (-not $proc) {
        $script:fatalErrors++
        Write-Host "   [ERROR FATAL] No se pudo lanzar robocopy.exe para $Nombre." -ForegroundColor Red
        return
    }
    $rc = $proc.ExitCode
    if ($rc -lt 8) {
        Write-Host "   [OK] $Nombre respaldado con éxito (Robocopy=$rc)." -ForegroundColor Green
    } elseif ($rc -lt 16) {
        $script:warnings++
        Write-Host "   [!] $Nombre copiado con advertencias/archivos omitidos (Robocopy=$rc)." -ForegroundColor Yellow
    } else {
        $script:fatalErrors++
        Write-Host "   [ERROR FATAL] Falló el respaldo de $Nombre (Robocopy=$rc)." -ForegroundColor Red
    }
}

$foldersSpec = @(
    @{ Step = "[3/7] 📁 Respaldando Escritorio...";       Name = "Escritorio"; Sub = "Desktop";   Dest = "Escritorio" },
    @{ Step = "[4/7] 📄 Respaldando Documentos...";       Name = "Documentos"; Sub = "Documents"; Dest = "Documentos" },
    @{ Step = "[5/7] 🖼️ Respaldando Imágenes y Fotos..."; Name = "Imágenes";   Sub = "Pictures";  Dest = "Imagenes" },
    @{ Step = "[6/7] 📥 Respaldando Descargas...";        Name = "Descargas";  Sub = "Downloads"; Dest = "Descargas" },
    @{ Step = "[7/7] 🎬 Respaldando Videos y Música...";  Name = "Videos";     Sub = "Videos";    Dest = "Videos" },
    @{ Step = "";                                         Name = "Música";     Sub = "Music";     Dest = "Musica" }
)

foreach ($fs in $foldersSpec) {
    if ($fs.Step) { Write-Host "`n $($fs.Step)" -ForegroundColor Cyan }
    Invoke-FastBackup -Nombre $fs.Name -SourcePath (Join-Path $sourceUserPath $fs.Sub) -DestSubName $fs.Dest
}

# Respaldo adicional de carpetas OneDrive KFM si existen
$oneDriveDirs = @(Get-ChildItem -LiteralPath $sourceUserPath -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "OneDrive*" })
if ($oneDriveDirs.Count -gt 0) {
    Write-Host "`n [+] Detectadas carpetas OneDrive/KFM; respaldando copias locales..." -ForegroundColor Cyan
    $kfmMap = @{
        "Desktop"   = @("Desktop", "Escritorio")
        "Documents" = @("Documents", "Documentos")
        "Pictures"  = @("Pictures", "Imagenes", "Imágenes")
    }
    foreach ($od in $oneDriveDirs) {
        $safeOd = ($od.Name -replace '[^A-Za-z0-9_-]', '_')
        foreach ($k in $kfmMap.Keys) {
            foreach ($candName in $kfmMap[$k]) {
                $kfmSrc = Join-Path $od.FullName $candName
                if (Test-Path -LiteralPath $kfmSrc) {
                    $safeCand = ($candName -replace '[^A-Za-z0-9_-]', '_')
                    Invoke-FastBackup -Nombre "$($od.Name)\$candName" -SourcePath $kfmSrc -DestSubName "${safeOd}_${k}_${safeCand}" -ExcludeOffline
                }
            }
        }
    }
}

$finalStatus = if ($fatalErrors -gt 0) { "ERROR" } elseif ($warnings -gt 0) { "WARN" } else { "OK" }
$finalExit = if ($fatalErrors -gt 0) { 1 } else { 0 }

$bannerColor = if ($fatalErrors -gt 0) { "Red" } elseif ($warnings -gt 0) { "Yellow" } else { "Green" }
Write-Host "`n ====================================================================" -ForegroundColor $bannerColor
if ($fatalErrors -gt 0) {
    Write-Host "    [ERROR] RESCATE FINALIZADO CON $fatalErrors ERROR(ES) FATAL(ES) Y $warnings AVISO(S)" -ForegroundColor White
} elseif ($warnings -gt 0) {
    Write-Host "    [!] RESCATE COMPLETADO CON $warnings ADVERTENCIA(S)            " -ForegroundColor White
} else {
    Write-Host "         ✅ RESCATE EXPRÉS COMPLETADO EXITOSAMENTE                   " -ForegroundColor White
}
Write-Host " ====================================================================" -ForegroundColor $bannerColor
Write-Host " Destino: $targetBackupDir" -ForegroundColor Cyan

$backupSizeMB = 0
try {
    $sumBytes = (Get-ChildItem -LiteralPath $targetBackupDir -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    $backupSizeMB = [math]::Round(($sumBytes / 1MB), 2)
    $backupSizeGB = [math]::Round(($sumBytes / 1GB), 2)
    if ($backupSizeGB -ge 1) {
        Write-Host " Tamaño total respaldado: $backupSizeGB GB" -ForegroundColor White
    } else {
        Write-Host " Tamaño total respaldado: $backupSizeMB MB" -ForegroundColor White
    }
} catch {
    Write-Verbose "Error calculando tamano de respaldo: $($_.Exception.Message)"
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "copia_rescate" -ExitCode $finalExit -Status $finalStatus -Data @{ sizeMB = $backupSizeMB; warnings = $warnings; fatalErrors = $fatalErrors; destination = $targetBackupDir }
}

Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
Write-Host " Abriendo carpeta de respaldo en el explorador..." -ForegroundColor Yellow
Start-Process "explorer.exe" -ArgumentList "`"$targetBackupDir`""

Invoke-PauseCompat -Prompt "Presiona Enter para finalizar..."
exit $finalExit
