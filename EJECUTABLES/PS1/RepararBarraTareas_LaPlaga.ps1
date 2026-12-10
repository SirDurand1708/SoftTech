# ==============================================================================
# REPARACION DE INTERFAZ, BARRA DE TAREAS, STORE Y MENU CLASICO - LA PLAGA
# (Fusiona: RepararBarraTareas + RepararTiendaAppX + MenuContextualClasico)
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "REPARADOR DE INTERFAZ, STORE Y SHELL - SOFTTECH"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

function Restart-ExplorerClean {
    Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) {
        Start-Process "explorer.exe"
    }
}

function Invoke-TaskbarRepair {
    Write-Host "`n[*] Reconstruyendo cache de iconos, Menu Inicio y Barra de Tareas..." -ForegroundColor Cyan
    Stop-Process -Name "StartMenuExperienceHost", "ShellExperienceHost", "SearchHost", "explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    Remove-Item "$env:LOCALAPPDATA\IconCache.db" -Force -ErrorAction SilentlyContinue
    Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache*.db" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    Get-AppxPackage Microsoft.Windows.ShellExperienceHost -ErrorAction SilentlyContinue | ForEach-Object {
        Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppXManifest.xml" -ErrorAction SilentlyContinue
    }
    Restart-ExplorerClean
    Write-Host "  [OK] Barra de Tareas y Shell reinicializados." -ForegroundColor Green
}

function Invoke-StoreAppXRepair {
    Write-Host "`n[*] Reparando Microsoft Store y re-registrando paquetes AppX..." -ForegroundColor Cyan
    Start-Process wsreset.exe -NoNewWindow -Wait -ErrorAction SilentlyContinue
    Get-AppxPackage -AllUsers Microsoft.WindowsStore -ErrorAction SilentlyContinue | ForEach-Object {
        Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppXManifest.xml" -ErrorAction SilentlyContinue
    }
    foreach ($svc in @("InstallService", "AppXSvc", "ClipSVC")) {
        Set-Service -Name $svc -StartupType Manual -ErrorAction SilentlyContinue
        Start-Service -Name $svc -ErrorAction SilentlyContinue
    }
    Write-Host "  [OK] Microsoft Store y servicios AppX reparados." -ForegroundColor Green
}

function Invoke-ContextMenuToggle {
    $clsid = "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32"
    if (Test-Path $clsid) {
        Write-Host "`n[*] Menu Contextual Clasico DETECTADO. Restaurando menu moderno de Windows 11..." -ForegroundColor Yellow
        Remove-Item "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        Write-Host "`n[*] Activando Menu Contextual Clasico completo (estilo Windows 10 en Win11)..." -ForegroundColor Green
        New-Item -Path $clsid -Force | Out-Null
        Set-ItemProperty -Path $clsid -Name "(default)" -Value "" -Force
    }
    Restart-ExplorerClean
    Write-Host "  [OK] Menu contextual actualizado." -ForegroundColor Green
}

do {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "       REPARACION DE INTERFAZ, STORE Y SHELL WINDOWS - SOFTTECH               " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Reparar Barra de Tareas, Menu Inicio y Cache de Iconos" -ForegroundColor Green
    Write-Host "  [2] Reparar Microsoft Store y Aplicaciones UWP (wsreset + AppX)" -ForegroundColor Cyan
    Write-Host "  [3] Alternar Menu Contextual Clasico en Windows 11" -ForegroundColor Yellow
    Write-Host "  [4] Reparacion Completa de Shell + Store (1 + 2)" -ForegroundColor Magenta
    Write-Host "  [0] Salir" -ForegroundColor DarkGray
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    $op = Read-Host "Elige una opcion"
    switch ($op) {
        "1" { Invoke-TaskbarRepair; Read-Host "`nPresiona Enter..." }
        "2" { Invoke-StoreAppXRepair; Read-Host "`nPresiona Enter..." }
        "3" { Invoke-ContextMenuToggle; Read-Host "`nPresiona Enter..." }
        "4" { Invoke-TaskbarRepair; Invoke-StoreAppXRepair; Read-Host "`nPresiona Enter..." }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
