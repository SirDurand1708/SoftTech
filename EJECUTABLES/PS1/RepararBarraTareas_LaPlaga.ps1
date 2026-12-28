# ==============================================================================
# REPARACION DE INTERFAZ, BARRA DE TAREAS, STORE Y MENU CLASICO - LA PLAGA
# (Fusiona: RepararBarraTareas + RepararTiendaAppX + MenuContextualClasico)
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "REPARADOR DE INTERFAZ, STORE Y SHELL - SOFTTECH"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "REPARADOR DE INTERFAZ, STORE Y SHELL - SOFTTECH" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "RepararBarraTareas_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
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

function Wait-ShellPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`nPresiona Enter para continuar..."
    } elseif (-not $isUnattended) {
        [void](Read-Host "`nPresiona Enter para continuar...")
    }
}

function Restart-ExplorerClean {
    Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
    # Esperar hasta 5s a que Windows relance explorer.exe automaticamente
    for ($i = 0; $i -lt 10; $i++) {
        Start-Sleep -Milliseconds 500
        if (Get-Process -Name "explorer" -ErrorAction SilentlyContinue) { return $true }
    }
    $explorerExe = Join-Path $env:SystemRoot "explorer.exe"
    Start-Process -FilePath $explorerExe
    Start-Sleep -Milliseconds 800
    return [bool](Get-Process -Name "explorer" -ErrorAction SilentlyContinue)
}

function Register-AppxByName {
    param(
        [Parameter(Mandatory = $true)][string]$PackageName,
        [switch]$AllUsers
    )
    $pkgs = if ($AllUsers) {
        @(Get-AppxPackage -AllUsers $PackageName -ErrorAction SilentlyContinue)
    } else {
        @(Get-AppxPackage $PackageName -ErrorAction SilentlyContinue)
    }
    $ok = 0
    $fail = 0
    foreach ($p in $pkgs) {
        if (-not $p.InstallLocation) { continue }
        $manifestPath = Join-Path $p.InstallLocation "AppXManifest.xml"
        if (-not (Test-Path -LiteralPath $manifestPath)) { continue }
        try {
            Add-AppxPackage -DisableDevelopmentMode -Register $manifestPath -ErrorAction Stop
            $ok++
        } catch {
            $fail++
            Write-Verbose "Fallo registro AppX '$manifestPath': $($_.Exception.Message)"
        }
    }
    return [PSCustomObject]@{ Ok = $ok; Failed = $fail }
}

function Invoke-TaskbarRepair {
    Write-Host "`n[*] Reconstruyendo cache de iconos, Menu Inicio y Barra de Tareas..." -ForegroundColor Cyan
    $errors = 0
    Stop-Process -Name "StartMenuExperienceHost", "ShellExperienceHost", "SearchHost", "explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1

    $iconCache = Join-Path $env:LOCALAPPDATA "IconCache.db"
    if (Test-Path -LiteralPath $iconCache) {
        Remove-Item -LiteralPath $iconCache -Force -ErrorAction SilentlyContinue
    }
    $explorerCacheDir = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Explorer"
    if (Test-Path -LiteralPath $explorerCacheDir) {
        Get-ChildItem -LiteralPath $explorerCacheDir -Filter "iconcache*.db" -Force -ErrorAction SilentlyContinue |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    }

    foreach ($pkgName in @("Microsoft.Windows.ShellExperienceHost", "Microsoft.Windows.StartMenuExperienceHost")) {
        $regRes = Register-AppxByName -PackageName $pkgName
        if ($regRes.Failed -gt 0) {
            $errors++
            Write-Host "  [AVISO] No se pudo re-registrar '$pkgName' ($($regRes.Failed) fallo(s))." -ForegroundColor DarkYellow
        }
    }

    $expOk = Restart-ExplorerClean
    if (-not $expOk) {
        $errors++
        Write-Host "  [-] No se pudo confirmar el arranque de explorer.exe." -ForegroundColor Red
    } elseif ($errors -eq 0) {
        Write-Host "  [OK] Barra de Tareas y Shell reinicializados." -ForegroundColor Green
    } else {
        Write-Host "  [!] Barra de Tareas reinicializada con $errors advertencia(s) de AppX." -ForegroundColor Yellow
    }
    return ($errors -eq 0)
}

function Invoke-StoreAppXRepair {
    Write-Host "`n[*] Reparando Microsoft Store y re-registrando paquetes AppX..." -ForegroundColor Cyan
    $errors = 0

    $wsresetExe = Join-Path $env:SystemRoot "System32\wsreset.exe"
    if (Test-Path -LiteralPath $wsresetExe) {
        $pWs = $null
        try {
            $pWs = Start-Process -FilePath $wsresetExe -NoNewWindow -PassThru -ErrorAction Stop
            if ($pWs) {
                $exited = $pWs.WaitForExit(30000)
                if (-not $exited) {
                    try { $pWs.Kill() } catch { Write-Verbose $_.Exception.Message }
                    Write-Host "  [AVISO] wsreset.exe excedio 30s (terminado); continuando con el registro AppX." -ForegroundColor DarkYellow
                }
            }
        } catch {
            Write-Host "  [AVISO] wsreset.exe fallo: $($_.Exception.Message)" -ForegroundColor DarkYellow
        } finally {
            if ($pWs) { $pWs.Dispose() }
        }
    }

    $storeRes = Register-AppxByName -PackageName "Microsoft.WindowsStore" -AllUsers
    if ($storeRes.Failed -gt 0) {
        $errors++
        Write-Host "  [AVISO] Re-registro de Microsoft Store reporto $($storeRes.Failed) fallo(s)." -ForegroundColor Yellow
    } elseif ($storeRes.Ok -eq 0) {
        $errors++
        Write-Host "  [AVISO] No se encontro paquete Microsoft.WindowsStore para re-registrar." -ForegroundColor Yellow
    }

    foreach ($svcName in @("InstallService", "AppXSvc", "ClipSVC")) {
        try {
            $svc = Get-Service -Name $svcName -ErrorAction Stop
            if ($svc.StartType -eq "Disabled") {
                Set-Service -Name $svcName -StartupType Manual -ErrorAction Stop
            }
            if ($svc.Status -ne "Running") {
                Start-Service -Name $svcName -ErrorAction Stop
            }
        } catch {
            $errors++
            Write-Host "  [AVISO] Servicio '$svcName': $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }

    if ($errors -eq 0) {
        Write-Host "  [OK] Microsoft Store y servicios AppX reparados." -ForegroundColor Green
    } else {
        Write-Host "  [!] Reparacion de Microsoft Store completada con advertencias." -ForegroundColor Yellow
    }
    return ($errors -eq 0)
}

function Invoke-ContextMenuToggle {
    $osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -Property BuildNumber -ErrorAction SilentlyContinue
    $buildNum = if ($osInfo -and $osInfo.BuildNumber) { [int]$osInfo.BuildNumber } else { 0 }
    if ($buildNum -gt 0 -and $buildNum -lt 22000) {
        Write-Host "`n  [i] Este equipo ejecuta Windows 10 (build $buildNum), que ya utiliza el menu contextual clasico." -ForegroundColor Yellow
        return $true
    }

    $clsid = "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32"
    try {
        if (Test-Path -LiteralPath $clsid) {
            Write-Host "`n[*] Menu Contextual Clasico DETECTADO. Restaurando menu moderno de Windows 11..." -ForegroundColor Yellow
            Remove-Item -LiteralPath "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" -Recurse -Force -ErrorAction Stop
        } else {
            Write-Host "`n[*] Activando Menu Contextual Clasico completo (estilo Windows 10 en Win11)..." -ForegroundColor Green
            New-Item -Path $clsid -Force -ErrorAction Stop | Out-Null
            Set-ItemProperty -LiteralPath $clsid -Name "(default)" -Value "" -Force -ErrorAction Stop
        }
        [void](Restart-ExplorerClean)
        Write-Host "  [OK] Menu contextual actualizado." -ForegroundColor Green
        return $true
    } catch {
        Write-Host "  [-] Error actualizando menu contextual: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Modo desatendido: ejecutar reparacion principal de Barra de Tareas/Shell
if ($isUnattended) {
    $ok = Invoke-TaskbarRepair
    $rc = if ($ok) { 0 } else { 1 }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "RepararBarraTareas_LaPlaga" -ExitCode $rc -Status $(if ($ok) { "OK" } else { "ERROR" }) -Data @{ taskbarRepaired = $ok }
    }
    exit $rc
}

$lastExit = 0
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
        "1" { $ok = Invoke-TaskbarRepair; $lastExit = if ($ok) { 0 } else { 1 }; Wait-ShellPause }
        "2" { $ok = Invoke-StoreAppXRepair; $lastExit = if ($ok) { 0 } else { 1 }; Wait-ShellPause }
        "3" { $ok = Invoke-ContextMenuToggle; $lastExit = if ($ok) { 0 } else { 1 }; Wait-ShellPause }
        "4" {
            $ok1 = Invoke-TaskbarRepair
            $ok2 = Invoke-StoreAppXRepair
            $lastExit = if ($ok1 -and $ok2) { 0 } else { 1 }
            Wait-ShellPause
        }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "RepararBarraTareas_LaPlaga" -ExitCode $lastExit -Status $(if ($lastExit -eq 0) { "OK" } else { "ERROR" }) -Data @{}
}
exit $lastExit
