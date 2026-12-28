# ==============================================================================
# GESTOR MAESTRO DE WINDOWS UPDATE - REINO DE LA PLAGA
# (Fusiona: RepararWindowsUpdate + CongeladorWindowsUpdate)
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "GESTOR MAESTRO DE WINDOWS UPDATE - SOFTTECH"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "GESTOR MAESTRO DE WINDOWS UPDATE - SOFTTECH" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "RepararWindowsUpdate_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $isAdminFallback = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdminFallback) {
        if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
            Write-Warning "Se requieren privilegios de Administrador."
            exit 2
        }
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $procElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
            exit $(if ($procElev) { $procElev.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
            exit 2
        }
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)

function Wait-WuPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`nPresiona Enter para continuar..."
    } elseif (-not $isUnattended) {
        [void](Read-Host "`nPresiona Enter para continuar...")
    }
}

function Stop-ServiceAndWait {
    param(
        [Parameter(Mandatory = $true)][string]$ServiceName,
        [int]$TimeoutSec = 10
    )
    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if (-not $svc) { return $true }
    if ($svc.Status -eq "Stopped") { return $true }
    try {
        Stop-Service -Name $ServiceName -Force -ErrorAction Stop
    } catch {
        Write-Verbose "Stop-Service '$ServiceName' aviso: $($_.Exception.Message)"
    }
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $check = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        if (-not $check -or $check.Status -eq "Stopped") { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

function Invoke-WindowsUpdateRepair {
    $errors = 0
    Write-Host "`n[1/5] Deteniendo servicios de actualizacion (espera verificada)..." -ForegroundColor Cyan
    foreach ($s in @("wuauserv", "cryptsvc", "bits", "msiserver", "dosvc")) {
        $stopped = Stop-ServiceAndWait -ServiceName $s -TimeoutSec 10
        if (-not $stopped) {
            Write-Host "  [AVISO] El servicio '$s' no se detuvo tras 10s." -ForegroundColor DarkYellow
        }
    }

    Write-Host "[2/5] Purgando colas BITS y archivando SoftwareDistribution / Catroot2..." -ForegroundColor Cyan
    $dlQueue = Join-Path $env:ALLUSERSPROFILE "Microsoft\Network\Downloader"
    if (Test-Path -LiteralPath $dlQueue) {
        Get-ChildItem -LiteralPath $dlQueue -Filter "qmgr*.dat" -Force -ErrorAction SilentlyContinue |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    }

    $tag = (Get-Date).ToString("yyyyMMddHHmmss")
    $sdPath = Join-Path $env:SystemRoot "SoftwareDistribution"
    if (Test-Path -LiteralPath $sdPath) {
        try {
            Rename-Item -LiteralPath $sdPath -NewName "SoftwareDistribution.old_$tag" -Force -ErrorAction Stop
        } catch {
            $sdDl = Join-Path $sdPath "Download"
            if (Test-Path -LiteralPath $sdDl) {
                Get-ChildItem -LiteralPath $sdDl -Force -ErrorAction SilentlyContinue |
                    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
            }
            Write-Host "  [AVISO] No se pudo renombrar SoftwareDistribution; se limpio Download." -ForegroundColor DarkYellow
        }
    }

    $catPath = Join-Path $env:SystemRoot "System32\catroot2"
    if (Test-Path -LiteralPath $catPath) {
        try {
            Rename-Item -LiteralPath $catPath -NewName "catroot2.old_$tag" -Force -ErrorAction Stop
        } catch {
            Write-Host "  [AVISO] No se pudo renombrar catroot2: $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }

    Write-Host "[3/5] Re-registrando librerias DLL de Windows Update existentes..." -ForegroundColor Cyan
    $sys32 = Join-Path $env:SystemRoot "System32"
    $regsvrExe = Join-Path $sys32 "regsvr32.exe"
    $dlls = @(
        "atl.dll", "urlmon.dll", "mshtml.dll", "shdocvw.dll", "browseui.dll",
        "jscript.dll", "vbscript.dll", "scrrun.dll", "msxml.dll", "msxml3.dll",
        "msxml6.dll", "actxprxy.dll", "softpub.dll", "wintrust.dll", "dssenh.dll",
        "rsaenh.dll", "cryptdlg.dll", "oleaut32.dll", "ole32.dll", "shell32.dll",
        "wuapi.dll", "wuaueng.dll", "wucltux.dll", "wups.dll", "wups2.dll", "qmgr.dll"
    )
    foreach ($dll in $dlls) {
        $dllFull = Join-Path $sys32 $dll
        if (Test-Path -LiteralPath $dllFull) {
            Start-Process -FilePath $regsvrExe -ArgumentList @("/s", "`"$dllFull`"") -NoNewWindow -Wait -ErrorAction SilentlyContinue
        }
    }

    Write-Host "[4/5] Restableciendo red y reactivando servicios con tipos de inicio correctos..." -ForegroundColor Cyan
    $ipResetLog = Join-Path ([System.IO.Path]::GetTempPath()) ("softtech_wu_ipreset_" + [guid]::NewGuid().ToString("N") + ".log")
    $wsRc = -1
    $ipRc = -1
    try {
        & netsh.exe winsock reset | Out-Null
        $wsRc = $LASTEXITCODE
        & netsh.exe int ip reset "$ipResetLog" | Out-Null
        $ipRc = $LASTEXITCODE
    } finally {
        if (Test-Path -LiteralPath $ipResetLog) {
            Remove-Item -LiteralPath $ipResetLog -Force -ErrorAction SilentlyContinue
        }
    }
    if ($wsRc -ne 0 -or $ipRc -ne 0) {
        Write-Host "  [AVISO] Reset de red retorno avisos (winsock=$wsRc, ipreset=$ipRc)." -ForegroundColor DarkYellow
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue

    # Restaurar StartupType correcto: cryptsvc=Automatic; wuauserv/bits/msiserver/dosvc=Manual
    $servicePolicies = [ordered]@{
        "cryptsvc"  = "Automatic"
        "bits"      = "Manual"
        "wuauserv"  = "Manual"
        "msiserver" = "Manual"
        "dosvc"     = "Manual"
    }
    foreach ($kv in $servicePolicies.GetEnumerator()) {
        try {
            Set-Service -Name $kv.Key -StartupType $kv.Value -ErrorAction Stop
            if ($kv.Key -in @("cryptsvc", "wuauserv")) {
                Start-Service -Name $kv.Key -ErrorAction Stop
            }
        } catch {
            if ($kv.Key -in @("cryptsvc", "wuauserv")) { $errors++ }
            Write-Host "  [AVISO] Servicio '$($kv.Key)': $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }

    Write-Host "[5/5] Disparando escaneo limpio..." -ForegroundColor Cyan
    $usoExe = Join-Path $sys32 "usoclient.exe"
    if (Test-Path -LiteralPath $usoExe) {
        & $usoExe StartScan 2>$null
    }

    if ($errors -eq 0) {
        Write-Host "  [OK] Windows Update purificado y reinicializado." -ForegroundColor Green
        return $true
    } else {
        Write-Host "  [!] Reparacion completada con $errors error(es) critico(s) en wuauserv." -ForegroundColor Red
        return $false
    }
}

function Set-WindowsUpdateFreeze {
    param([bool]$Freeze)
    $regAU = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    $regUX = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"

    if ($Freeze) {
        Write-Host "`n [ADVERTENCIA DE SEGURIDAD]: Congelar Windows Update bloquea tambien" -ForegroundColor Red
        Write-Host "   actualizaciones de seguridad criticas y firmas de Microsoft Defender." -ForegroundColor Yellow
        $conf = Read-Host " ¿Confirmas congelar Windows Update? (S/N)"
        if ($conf -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
            Write-Host "  [i] Operacion cancelada." -ForegroundColor DarkGray
            return $true
        }
        try {
            if (-not (Test-Path -LiteralPath $regAU)) { New-Item -Path $regAU -Force -ErrorAction Stop | Out-Null }
            Set-ItemProperty -LiteralPath $regAU -Name "NoAutoUpdate" -Value 1 -Type DWord -Force -ErrorAction Stop
            if (-not (Test-Path -LiteralPath $regUX)) { New-Item -Path $regUX -Force -ErrorAction Stop | Out-Null }
            $pauseEnd = (Get-Date).AddYears(10).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
            Set-ItemProperty -LiteralPath $regUX -Name "PauseUpdatesExpiryTime" -Value $pauseEnd -Type String -Force -ErrorAction Stop
            foreach ($s in @("wuauserv", "dosvc")) {
                [void](Stop-ServiceAndWait -ServiceName $s -TimeoutSec 10)
                Set-Service -Name $s -StartupType Disabled -ErrorAction Stop
            }
            Write-Host "  [OK] Windows Update congelado." -ForegroundColor Green
            return $true
        } catch {
            Write-Host "  [-] Error congelando Windows Update: $($_.Exception.Message)" -ForegroundColor Red
            return $false
        }
    } else {
        Write-Host "`n[*] Descongelando y reactivando Windows Update..." -ForegroundColor Cyan
        try {
            if (Test-Path -LiteralPath $regAU) {
                Remove-ItemProperty -LiteralPath $regAU -Name "NoAutoUpdate" -ErrorAction SilentlyContinue
            }
            if (Test-Path -LiteralPath $regUX) {
                foreach ($prop in @("PauseUpdatesExpiryTime", "PauseFeatureUpdatesEndTime", "PauseQualityUpdatesEndTime", "PauseUpdatesStartTime")) {
                    Remove-ItemProperty -LiteralPath $regUX -Name $prop -ErrorAction SilentlyContinue
                }
            }
            foreach ($s in @("wuauserv", "bits", "dosvc")) {
                Set-Service -Name $s -StartupType Manual -ErrorAction Stop
            }
            Start-Service -Name "wuauserv" -ErrorAction Stop
            $wuPost = Get-Service -Name "wuauserv" -ErrorAction Stop
            if ($wuPost.Status -eq "Running") {
                Write-Host "  [OK] Windows Update reactivado (wuauserv Running)." -ForegroundColor Green
                return $true
            }
            Write-Host "  [!] wuauserv quedo en estado '$($wuPost.Status)'." -ForegroundColor Yellow
            return $false
        } catch {
            Write-Host "  [-] Error descongelando Windows Update: $($_.Exception.Message)" -ForegroundColor Red
            return $false
        }
    }
}

# Modo desatendido: ejecutar reparacion principal de Windows Update
if ($isUnattended) {
    $ok = Invoke-WindowsUpdateRepair
    $rc = if ($ok) { 0 } else { 1 }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "RepararWindowsUpdate_LaPlaga" -ExitCode $rc -Status $(if ($ok) { "OK" } else { "ERROR" }) -Data @{ wuRepaired = $ok }
    }
    exit $rc
}

$lastExit = 0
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
        "1" { $ok = Invoke-WindowsUpdateRepair; $lastExit = if ($ok) { 0 } else { 1 }; Wait-WuPause }
        "2" { $ok = Set-WindowsUpdateFreeze -Freeze $true; $lastExit = if ($ok) { 0 } else { 1 }; Wait-WuPause }
        "3" { $ok = Set-WindowsUpdateFreeze -Freeze $false; $lastExit = if ($ok) { 0 } else { 1 }; Wait-WuPause }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "RepararWindowsUpdate_LaPlaga" -ExitCode $lastExit -Status $(if ($lastExit -eq 0) { "OK" } else { "ERROR" }) -Data @{}
}
exit $lastExit
