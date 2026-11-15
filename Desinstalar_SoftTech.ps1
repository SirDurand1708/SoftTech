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
$installDirs = @(
    (Join-Path $env:ProgramFiles "SoftTech"),
    (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech")
)

$currentDir = if ($PSScriptRoot) { $PSScriptRoot } else { "" }

foreach ($id in $installDirs) {
    if (Test-Path -LiteralPath $id) {
        # Si estamos ejecutando desde el mismo directorio, programar auto-eliminacion
        if ($currentDir -and $currentDir.StartsWith($id, [System.StringComparison]::OrdinalIgnoreCase)) {
            # Comando diferido cmd /c para borrar carpeta despues de cerrar
            $cmd = "cmd.exe /c timeout /t 2 /nobreak >nul & rmdir /s /q `"$id`""
            Start-Process -FilePath "cmd.exe" -ArgumentList "/c `"$cmd`"" -WindowStyle Hidden
            Write-Host "  [OK] Eliminacion programada al cerrar este proceso." -ForegroundColor Green
        } else {
            Remove-Item -LiteralPath $id -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "  [OK] Directorio eliminado: $id" -ForegroundColor Green
        }
    }
}

Write-Host "`n==============================================================================" -ForegroundColor Green
Write-Host "        DESINSTALACION COMPLETADA // CERO RESIDUOS EN EL EQUIPO                " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host ""
Start-Sleep -Seconds 2
