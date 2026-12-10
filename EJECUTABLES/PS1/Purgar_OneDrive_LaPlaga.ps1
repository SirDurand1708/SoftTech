# ==============================================================================
# ❄️ PURGA Y MIGRACIÓN TOTAL DE ONEDRIVE - REINO DE LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "❄️ PURGA TOTAL DE ONEDRIVE - EL REY EXÁNIME ❄️"
Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 DESMANTELAMIENTO Y EXORCISMO DE ONEDRIVE - ARTHAS ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. EJECUCIÓN CAPITAL DE LOS PROCESOS DE ONEDRIVE
Write-Host "⚔️ Aniquilando procesos rebeldes de OneDrive en memoria..." -ForegroundColor Yellow
Get-Process -Name "OneDrive", "FileCoAuth" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1

# Desactivar su resurrección en el auto-arranque del usuario
$RunKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
if (Get-ItemProperty -Path $RunKey -Name "OneDrive" -ErrorAction SilentlyContinue) {
    Remove-ItemProperty -Path $RunKey -Name "OneDrive" -Force -ErrorAction SilentlyContinue
    Write-Host "  [OK] Suspensión del autoarranque de OneDrive consumada." -ForegroundColor Green
}
Write-Host ""

# 2. ASEGURAR LOS SANTUARIOS LOCALES
Write-Host "🏰 Consagrando los santuarios locales en el perfil de usuario..." -ForegroundColor Yellow
$LocalFolders = @("Desktop", "Documents", "Pictures", "Music", "Videos")
foreach ($folder in $LocalFolders) {
    $targetDir = Join-Path $HOME $folder
    if (-not (Test-Path -LiteralPath $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
        Write-Host "  [+] Creado santuario: $folder" -ForegroundColor Green
    }
}
Write-Host ""

# 3. RESCATE Y MIGRACIÓN DE ARCHIVOS
$OneDrivePath = Join-Path $HOME "OneDrive"
if (-not (Test-Path -LiteralPath $OneDrivePath)) {
    $AlternativeOD = Get-ChildItem -Path $HOME -Directory -Filter "OneDrive*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($AlternativeOD) { $OneDrivePath = $AlternativeOD.FullName }
}

if (Test-Path -LiteralPath $OneDrivePath) {
    Write-Host "📦 Rescatando archivos atrapados en: $OneDrivePath" -ForegroundColor Yellow

    # Despojar atributos de enlace en la nube
    cmd /c "attrib -h -s -r /s /d `"$OneDrivePath\*`"" 2>$null

    $MigrationMap = [ordered]@{
        "Desktop"   = @("Desktop", "Escritorio")
        "Documents" = @("Documents", "Documentos")
        "Pictures"  = @("Pictures", "Imágenes", "Imagenes")
        "Music"     = @("Music", "Música", "Musica")
        "Videos"    = @("Videos", "Vídeos")
    }

    foreach ($localKey in $MigrationMap.Keys) {
        $destPath = Join-Path $HOME $localKey
        $possibleSources = $MigrationMap[$localKey]

        foreach ($srcName in $possibleSources) {
            $srcPath = Join-Path $OneDrivePath $srcName
            if (Test-Path -LiteralPath $srcPath) {
                Write-Host "  -> Procesando sector: $srcName -> $localKey" -ForegroundColor Cyan
                
                Get-ChildItem -LiteralPath $srcPath -Force -ErrorAction SilentlyContinue | ForEach-Object {
                    $itemDest = Join-Path $destPath $_.Name
                    
                    if (-not (Test-Path -LiteralPath $itemDest)) {
                        # No existe conflicto: traslado directo
                        Move-Item -LiteralPath $_.FullName -Destination $destPath -Force -ErrorAction SilentlyContinue
                        Write-Host "     [+] Rescatado: $($_.Name)" -ForegroundColor Green
                    }
                    else {
                        # Existe colisión de nombres
                        if ($_.PSIsContainer) {
                            # Es una carpeta: fusionar contenido solo si la copia fue integra
                            try {
                                $subItems = Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction Stop
                                foreach ($sub in $subItems) {
                                    Copy-Item -LiteralPath $sub.FullName -Destination $itemDest -Recurse -Force -ErrorAction Stop
                                }
                                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
                                Write-Host "     [~] Fusionada carpeta: $($_.Name)" -ForegroundColor DarkGreen
                            } catch {
                                Write-Host "     [!] Error al fusionar $($_.Name); se conserva carpeta origen por seguridad: $($_.Exception.Message)" -ForegroundColor Red
                            }
                        }
                        else {
                            # Es un archivo individual: respaldar con sufijo temporal
                            $backupName = "$([System.IO.Path]::GetFileNameWithoutExtension($_.Name))_OneDrive_$((Get-Date).ToString('yyyyMMddHHmmss'))$([System.IO.Path]::GetExtension($_.Name))"
                            $backupDest = Join-Path $destPath $backupName
                            Move-Item -LiteralPath $_.FullName -Destination $backupDest -Force -ErrorAction SilentlyContinue
                            Write-Host "     [!] Conflicto en archivo: Renombrado a $backupName" -ForegroundColor Yellow
                        }
                    }
                }
            }
        }
    }
}
else {
    Write-Host "🛡️ No se detectó rastro de fortalezas de OneDrive en este perfil." -ForegroundColor DarkYellow
}
Write-Host ""

# 4. PURGA DE DESKTOP.INI Y ATRIBUTOS FANTASMA
if (Test-Path -LiteralPath $OneDrivePath) {
    Get-ChildItem -LiteralPath $OneDrivePath -Recurse -Filter "desktop.ini" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
}

# 5. REESCRITURA DE LAS RUTAS SAGRADAS DEL REGISTRO
Write-Host "📜 Restaurando las rutas troncales en el Registro de Windows..." -ForegroundColor Yellow
$RegUserShell = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
$RegShellFolders = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders"

$Mappings = @{
    "Desktop"                                = "%USERPROFILE%\Desktop"
    "{754AC886-DFB6-4C2C-84EE-6109E68770F6}" = "%USERPROFILE%\Desktop"
    "Personal"                               = "%USERPROFILE%\Documents"
    "{F42EE2D3-909F-4907-8871-4C22FC0BF756}" = "%USERPROFILE%\Documents"
    "My Pictures"                            = "%USERPROFILE%\Pictures"
    "{0DDD015D-B061-477E-8C75-76CD90E23E5C}" = "%USERPROFILE%\Pictures"
    "My Music"                               = "%USERPROFILE%\Music"
    "{A0C69A99-21C8-4671-8703-79A962786028}" = "%USERPROFILE%\Music"
    "My Video"                               = "%USERPROFILE%\Videos"
    "{35286A68-3FA7-4180-A7D0-86B0E5B96260}" = "%USERPROFILE%\Videos"
}

foreach ($entry in $Mappings.GetEnumerator()) {
    Set-ItemProperty -Path $RegUserShell -Name $entry.Key -Value $entry.Value -Type ExpandString -Force -ErrorAction SilentlyContinue
}

$MappingsAbsolute = @{
    "Desktop"     = "$HOME\Desktop"
    "Personal"    = "$HOME\Documents"
    "My Pictures" = "$HOME\Pictures"
    "My Music"    = "$HOME\Music"
    "My Video"    = "$HOME\Videos"
}
foreach ($entry in $MappingsAbsolute.GetEnumerator()) {
    Set-ItemProperty -Path $RegShellFolders -Name $entry.Key -Value $entry.Value -Type String -Force -ErrorAction SilentlyContinue
}

# Bloquear política de sincronización automática de OneDrive
$policyOD = "HKCU:\Software\Policies\Microsoft\Windows\OneDrive"
if (-not (Test-Path $policyOD)) { New-Item -Path $policyOD -Force -ErrorAction SilentlyContinue | Out-Null }
Set-ItemProperty -Path $policyOD -Name "DisableFileSyncNGSC" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue

Write-Host "  [OK] Claves de Registro purificadas y desvinculadas de la nube." -ForegroundColor Green
Write-Host ""

# 6. OPCIÓN DE DESINSTALACIÓN COMPLETA
$odSetup = if (Test-Path "$env:SystemRoot\SysWOW64\OneDriveSetup.exe") {
    "$env:SystemRoot\SysWOW64\OneDriveSetup.exe"
} elseif (Test-Path "$env:SystemRoot\System32\OneDriveSetup.exe") {
    "$env:SystemRoot\System32\OneDriveSetup.exe"
} elseif (Test-Path "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe") {
    "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe"
} else { $null }

if ($odSetup) {
    $desinstalarOD = Read-Host "¿Deseas DESINSTALAR la aplicacion OneDrive por completo? (S/N)"
    if ($desinstalarOD -match "^[sS]") {
        Write-Host "⚡ Ejecutando desinstalacion de OneDrive..." -ForegroundColor Cyan
        Start-Process -FilePath $odSetup -ArgumentList "/uninstall" -Wait -NoNewWindow -ErrorAction SilentlyContinue
        Write-Host "  [OK] Binario de OneDrive desinstalado." -ForegroundColor Green
    }
}

# 7. REINICIO TÁCTICO DEL EXPLORADOR DE WINDOWS
Write-Host "`n🔄 Reiniciando el Explorador de Windows para sellar el veredicto..." -ForegroundColor Yellow
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1

if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
    Start-Process explorer.exe
}

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   ❄️ LIBERACIÓN COMPLETADA: EL REINO LOCAL HA SIDO RESTAURADO ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Read-Host "Presiona Enter para cerrar..."
