# ==============================================================================
# GESTOR MAESTRO DE WINDOWS UPDATE - REINO DE LA PLAGA
# (Fusiona: RepararWindowsUpdate + CongeladorWindowsUpdate)
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "GESTOR MAESTRO DE WINDOWS UPDATE - SOFTTECH"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

function Invoke-WindowsUpdateRepair {
    Write-Host "`n[1/5] Deteniendo servicios de actualizacion..." -ForegroundColor Cyan
    foreach ($s in @("wuauserv", "cryptsvc", "bits", "msiserver", "dosvc")) {
        Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
    }
    Write-Host "[2/5] Purgando colas BITS y archivando SoftwareDistribution / Catroot2..." -ForegroundColor Cyan
    Get-ChildItem -LiteralPath "$env:ALLUSERSPROFILE\Microsoft\Network\Downloader" -Filter "qmgr*.dat" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    $tag = (Get-Date).ToString("yyyyMMddHHmmss")
    if (Test-Path "$env:windir\SoftwareDistribution") {
        try { Rename-Item "$env:windir\SoftwareDistribution" -NewName "SoftwareDistribution.old_$tag" -Force -ErrorAction Stop } catch { Remove-Item "$env:windir\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue }
    }
    if (Test-Path "$env:windir\System32\catroot2") {
        try { Rename-Item "$env:windir\System32\catroot2" -NewName "catroot2.old_$tag" -Force -ErrorAction Stop } catch {}
    }
    Write-Host "[3/5] Re-registrando librerias DLL de Windows Update..." -ForegroundColor Cyan
    foreach ($dll in @("atl.dll","urlmon.dll","mshtml.dll","shdocvw.dll","browseui.dll","jscript.dll","vbscript.dll","scrrun.dll","msxml.dll","msxml3.dll","msxml6.dll","actxprxy.dll","softpub.dll","wintrust.dll","dssenh.dll","rsaenh.dll","cryptdlg.dll","oleaut32.dll","ole32.dll","shell32.dll","wuapi.dll","wuaueng.dll","wucltux.dll","wups.dll","wups2.dll","qmgr.dll")) {
        Start-Process regsvr32.exe -ArgumentList "/s $dll" -NoNewWindow -Wait -ErrorAction SilentlyContinue
    }
    Write-Host "[4/5] Restableciendo red y reactivando servicios..." -ForegroundColor Cyan
    & netsh.exe winsock reset | Out-Null
    & netsh.exe int ip reset | Out-Null
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    foreach ($s in @("cryptsvc", "bits", "wuauserv", "msiserver", "dosvc")) {
        Set-Service -Name $s -StartupType Automatic -ErrorAction SilentlyContinue
        Start-Service -Name $s -ErrorAction SilentlyContinue
    }
    Write-Host "[5/5] Disparando escaneo limpio..." -ForegroundColor Cyan
    if (Get-Command usoclient.exe -ErrorAction SilentlyContinue) { & usoclient.exe StartScan }
    Write-Host "  [OK] Windows Update purificado y reinicializado." -ForegroundColor Green
}

function Set-WindowsUpdateFreeze ([bool]$Freeze) {
    $regAU = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    $regUX = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
    if ($Freeze) {
        Write-Host "`n[*] Congelando Windows Update y pausando actualizaciones..." -ForegroundColor Yellow
        if (-not (Test-Path $regAU)) { New-Item -Path $regAU -Force | Out-Null }
        Set-ItemProperty -Path $regAU -Name "NoAutoUpdate" -Value 1 -Type DWord -Force
        if (-not (Test-Path $regUX)) { New-Item -Path $regUX -Force | Out-Null }
        $pauseEnd = (Get-Date).AddYears(10).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
        Set-ItemProperty -Path $regUX -Name "PauseUpdatesExpiryTime" -Value $pauseEnd -Type String -Force
        foreach ($s in @("wuauserv", "dosvc")) {
            Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
            Set-Service -Name $s -StartupType Disabled -ErrorAction SilentlyContinue
        }
        Write-Host "  [OK] Windows Update congelado." -ForegroundColor Green
    } else {
        Write-Host "`n[*] Descongelando y reactivando Windows Update..." -ForegroundColor Cyan
        if (Test-Path $regAU) { Remove-ItemProperty -Path $regAU -Name "NoAutoUpdate" -ErrorAction SilentlyContinue }
        if (Test-Path $regUX) { Remove-ItemProperty -Path $regUX -Name "PauseUpdatesExpiryTime" -ErrorAction SilentlyContinue }
        foreach ($s in @("wuauserv", "bits", "dosvc")) {
            Set-Service -Name $s -StartupType Automatic -ErrorAction SilentlyContinue
            Start-Service -Name $s -ErrorAction SilentlyContinue
        }
        Write-Host "  [OK] Windows Update reactivado." -ForegroundColor Green
    }
}

do {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "         GESTOR MAESTRO DE WINDOWS UPDATE - SOFTTECH SOVEREIGN                " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Reparar y Purificar Windows Update (Reset completo)" -ForegroundColor Green
    Write-Host "  [2] Congelar / Pausar Windows Update" -ForegroundColor Yellow
    Write-Host "  [3] Descongelar / Reactivar Windows Update" -ForegroundColor Cyan
    Write-Host "  [0] Salir" -ForegroundColor DarkGray
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    $op = Read-Host "Elige una opcion"
    switch ($op) {
        "1" { Invoke-WindowsUpdateRepair; Read-Host "`nPresiona Enter..." }
        "2" { Set-WindowsUpdateFreeze -Freeze $true; Read-Host "`nPresiona Enter..." }
        "3" { Set-WindowsUpdateFreeze -Freeze $false; Read-Host "`nPresiona Enter..." }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
