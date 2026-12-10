# ==============================================================================
#   SOFTTECH SOVEREIGN SUITE - DESINSTALADOR OFICIAL
# ==============================================================================
param(
    [switch]$Force
)

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "SOFTTECH SOVEREIGN - DESINSTALADOR"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$needsAdmin = (Test-Path "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SoftTech") -or (Test-Path (Join-Path $env:ProgramFiles "SoftTech"))
if ($needsAdmin -and -not $isAdmin) {
    $selfScript = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
    if ($selfScript) {
        $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$selfScript`""
        if ($Force) { $argList += " -Force" }
        try {
            Start-Process powershell.exe -ArgumentList $argList -Verb RunAs
            exit 0
        } catch {
            Write-Host "  [!] Se requieren permisos de Administrador para desinstalar de Program Files." -ForegroundColor Red
        }
    }
}

Clear-Host

Write-Host "==============================================================================" -ForegroundColor Yellow
Write-Host "         DESINSTALADOR DE SOFTTECH SOVEREIGN SUITE // LA PLAGA                " -ForegroundColor Yellow
Write-Host "==============================================================================" -ForegroundColor Yellow
Write-Host ""

if (-not $Force) {
    $confirm = Read-Host "Estas seguro de que deseas desinstalar SoftTech Sovereign Suite de este equipo? (S/N)"
    if ($confirm -notmatch "^[sSyY]") {
        Write-Host "`nDesinstalacion cancelada por el usuario. La suite permanece intacta." -ForegroundColor Cyan
        Start-Sleep -Seconds 2
        exit
    }
}

Write-Host "`n[*] Eliminando accesos directos..." -ForegroundColor Yellow

# Eliminar acceso directo del Escritorio
$desktopDir = [Environment]::GetFolderPath("Desktop")
$desktopLnk = Join-Path $desktopDir "SoftTech Sovereign Suite.lnk"
if (Test-Path -LiteralPath $desktopLnk) {
    Remove-Item -LiteralPath $desktopLnk -Force -ErrorAction SilentlyContinue
    Write-Host "  [OK] Acceso directo del Escritorio eliminado." -ForegroundColor Green
}

# Eliminar carpeta del Menu Inicio (Admin y Usuario)
$startDirs = @(
    (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs\SoftTech"),
    (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\SoftTech")
)
foreach ($sd in $startDirs) {
    if (Test-Path -LiteralPath $sd) {
        Remove-Item -LiteralPath $sd -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [OK] Carpeta del Menu Inicio eliminada: $sd" -ForegroundColor Green
    }
}

# Detener procesos activos y limpiar auto-arranque del Centinela
Get-Process -Name "SoftTech_Suite", "Purificador_Descargas" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$runKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
if (Test-Path -LiteralPath $runKey) {
    Remove-ItemProperty -Path $runKey -Name "PurificadorDescargas" -ErrorAction SilentlyContinue
}

# Eliminar entradas del Registro de Desinstalacion
Write-Host "`n[*] Purgando registros de Windows..." -ForegroundColor Yellow
$regKeys = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SoftTech",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SoftTech"
)
foreach ($rk in $regKeys) {
    if (Test-Path -LiteralPath $rk) {
        Remove-Item -LiteralPath $rk -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [OK] Registro purgado: $rk" -ForegroundColor Green
    }
}

# Eliminar archivos del directorio de instalacion
Write-Host "`n[*] Desmontando archivos del sistema..." -ForegroundColor Yellow
$progDir = Join-Path $env:ProgramFiles "SoftTech"
$localDataDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
$currentDir = if ($PSScriptRoot) { $PSScriptRoot } else { "" }

if (Test-Path -LiteralPath $progDir) {
    if ($currentDir -and $currentDir.StartsWith($progDir, [System.StringComparison]::OrdinalIgnoreCase)) {
        Start-Process -FilePath "cmd.exe" -ArgumentList "/c ping -n 3 127.0.0.1 >nul & rmdir /s /q `"$progDir`"" -WindowStyle Hidden
        Write-Host "  [OK] Eliminacion de Program Files programada al cerrar este proceso." -ForegroundColor Green
    } else {
        Remove-Item -LiteralPath $progDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [OK] Directorio eliminado: $progDir" -ForegroundColor Green
    }
}

if (Test-Path -LiteralPath $localDataDir) {
    $wipeLocalData = $Force
    if (-not $Force) {
        $respData = Read-Host "  ¿Deseas eliminar tambien tu historial SQLite y presets en $localDataDir? (S/N)"
        if ($respData -match "^[sSyY]") { $wipeLocalData = $true }
    }
    if ($wipeLocalData) {
        if ($currentDir -and $currentDir.StartsWith($localDataDir, [System.StringComparison]::OrdinalIgnoreCase)) {
            Start-Process -FilePath "cmd.exe" -ArgumentList "/c ping -n 3 127.0.0.1 >nul & rmdir /s /q `"$localDataDir`"" -WindowStyle Hidden
            Write-Host "  [OK] Eliminacion de datos locales programada al cerrar." -ForegroundColor Green
        } else {
            Remove-Item -LiteralPath $localDataDir -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "  [OK] Datos locales eliminados: $localDataDir" -ForegroundColor Green
        }
    } else {
        Write-Host "  [INFO] Historial SQLite y presets conservados en: $localDataDir" -ForegroundColor Cyan
    }
}

foreach ($tmpDir in @("$env:TEMP\SoftTech", "$env:TEMP\SoftTech_Setup")) {
    if (Test-Path -LiteralPath $tmpDir) {
        Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "`n==============================================================================" -ForegroundColor Green
Write-Host "        DESINSTALACION COMPLETADA // CERO RESIDUOS EN EL EQUIPO                " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host ""
Start-Sleep -Seconds 2
