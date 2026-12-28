param(
    [switch]$Force
)

# ==============================================================================
# ❄️ PURGA TOTAL Y EXTIRPACIÓN DEFINITIVA DE MICROSOFT OFFICE - LA PLAGA ❄️
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "PURGA UNIVERSAL DE OFFICE - SOFTTECH"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
$passArgs = if ($Force) { @("-Force") } else { @() }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath -PassThruArgs $passArgs)) {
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
            $argList = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") + $passArgs
            $p = Start-Process -FilePath $hostExe -ArgumentList $argList -Verb RunAs -Wait -PassThru
            exit $(if ($p) { $p.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
            exit 2
        }
    }
}

Clear-Host
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 PURGA TOTAL: ERRADICACIÓN COMPLETA DE MICROSOFT OFFICE - ARTHAS ❄️  " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando desinstalación de licencias, C2R/MSI, UWP, credenciales y residuos..." -ForegroundColor DarkGray
Write-Host ""

# Seguridad: nunca ejecutar purga destructiva en modo desatendido sin -Force
if (-not $Force) {
    if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
        Write-Host "[!] PurgaUniversalOffice requiere -Force o confirmación interactiva. Abortando." -ForegroundColor Yellow
        exit 2
    }
    Write-Host "⚠️  ADVERTENCIA CRÍTICA DE OPERACIÓN DESTRUCTIVA:" -ForegroundColor Red
    Write-Host "   • Se cerrarán todos los procesos de Word, Excel, Outlook, PowerPoint y Access." -ForegroundColor Yellow
    Write-Host "   • Se desinstalará Microsoft Office por completo (ClickToRun y MSI)." -ForegroundColor Yellow
    Write-Host "   • Se desmantelarán paquetes UWP y se purgarán las licencias de Office." -ForegroundColor Yellow
    Write-Host ""
    $resp = Read-Host "¿Estás completamente seguro de que deseas ERRADICAR Office? (S/N, Default: N)"
    if ($resp -notmatch "^[sSyY]") {
        Write-Host "`n[✓] Operación cancelada por el usuario. La instalación de Office permanece intacta." -ForegroundColor Green
        Start-Sleep -Seconds 1
        exit 0
    }
    Write-Host ""
}

# 1. CERRAR PROCESOS ACTIVOS (NO tocar OneDrive)
Write-Host "⚔️ [1/6] Cerrando procesos de Office en memoria RAM..." -ForegroundColor Yellow
$procesos = @(
    "winword", "excel", "powerpnt", "outlook", "onenote", "msaccess",
    "OfficeClickToRun", "officec2rclient", "msoia", "appvshnotify",
    "communicator", "lync", "groove"
)
foreach ($p in $procesos) {
    Stop-Process -Name $p -Force -ErrorAction SilentlyContinue
}
Get-Process -Name "setup" -ErrorAction SilentlyContinue | Where-Object { $_.Path -match "Office|ClickToRun|Microsoft Shared" } | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Host "  [OK] Procesos de Office detenidos." -ForegroundColor Green
Write-Host ""

# 2. DESINSTALAR LICENCIAS DE OFFICE ANTES DE BORRAR ARCHIVOS (CIM nativo, sin VBScript/OSPP)
Write-Host "📜 [2/6] Purgando licencias residuales de Office (CIM SoftwareLicensingProduct)..." -ForegroundColor Yellow
try {
    $officeLics = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='0ff1ce15-a989-479d-af46-f275c6370663' AND PartialProductKey IS NOT NULL" -ErrorAction Stop)
    if ($officeLics.Count -gt 0) {
        foreach ($lic in $officeLics) {
            try {
                Write-Host "  [EXTIRPANDO] $($lic.Name) (****-$($lic.PartialProductKey))" -ForegroundColor Red
                $null = Invoke-CimMethod -InputObject $lic -MethodName UninstallProductKey -ErrorAction Stop
                Write-Host "  [OK] Clave ****-$($lic.PartialProductKey) desinstalada." -ForegroundColor Green
            } catch {
                Write-Host "  [AVISO] No se pudo desinstalar clave ****-$($lic.PartialProductKey): $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    } else {
        Write-Host "  [OK] Sin licencias residuales de Office en SoftwareLicensingProduct." -ForegroundColor DarkYellow
    }
} catch {
    Write-Host "  [AVISO] Error consultando licencias Office via CIM: $($_.Exception.Message)" -ForegroundColor Yellow
}
Write-Host ""

# 3. DESINSTALACIÓN REAL CLICKTORUN + MSI
Write-Host "💥 [3/6] Ejecutando desinstalación de ClickToRun y paquetes MSI..." -ForegroundColor Yellow
$c2rClientPaths = @(
    "$env:CommonProgramFiles\Microsoft Shared\ClickToRun\OfficeClickToRun.exe",
    "${env:CommonProgramFiles(x86)}\Microsoft Shared\ClickToRun\OfficeClickToRun.exe",
    "$env:ProgramFiles\Microsoft Office\Office16\OfficeClickToRun.exe",
    "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OfficeClickToRun.exe"
)
$c2rExe = $c2rClientPaths | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$c2rCfgKey = "HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration"

if ($c2rExe) {
    Write-Host "  -> Motor ClickToRun hallado: $c2rExe" -ForegroundColor Cyan
    $cfg = if (Test-Path -LiteralPath $c2rCfgKey) { Get-ItemProperty -LiteralPath $c2rCfgKey -ErrorAction SilentlyContinue } else { $null }
    $releaseIds = if ($cfg -and $cfg.ProductReleaseIds) { @($cfg.ProductReleaseIds -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) } else { @() }
    $platform = if ($cfg -and $cfg.Platform) { $cfg.Platform } else { "x64" }
    $culture = if ($cfg -and $cfg.ClientCulture) { $cfg.ClientCulture } else { "es-es" }

    $c2rAllOk = $true
    if ($releaseIds.Count -gt 0) {
        foreach ($rid in $releaseIds) {
            $argC2r = "scenario=install scenariosubtype=ARP sourcetype=None productstoremove=${rid}.16_${culture}_x-none culture=${culture} platform=${platform} forceappshutdown=True displaylevel=False"
            Write-Host "     Desinstalando producto C2R: $rid ($platform / $culture)..." -ForegroundColor Gray
            $procC2r = Start-Process -FilePath $c2rExe -ArgumentList $argC2r -Wait -PassThru -NoNewWindow
            if ($procC2r -and ($procC2r.ExitCode -eq 0 -or $procC2r.ExitCode -eq 3010)) {
                Write-Host "  [OK] Producto C2R '$rid' desinstalado (ExitCode=$($procC2r.ExitCode))." -ForegroundColor Green
            } else {
                $c2rAllOk = $false
                Write-Host "  [AVISO] C2R '$rid' retorno ExitCode=$(if ($procC2r) { $procC2r.ExitCode } else { 'N/A' })." -ForegroundColor Yellow
            }
        }
    } else {
        Write-Host "  [AVISO] Sin ProductReleaseIds en registro; intentando limpieza directa de servicio ClickToRunSvc." -ForegroundColor DarkYellow
    }

    if ($c2rAllOk) {
        & sc.exe stop ClickToRunSvc 2>$null | Out-Null
        & sc.exe delete ClickToRunSvc 2>$null | Out-Null
    } else {
        Write-Host "  [AVISO] ClickToRunSvc conservado porque C2R reporto errores; reintenta tras reiniciar o usa Microsoft SaRA." -ForegroundColor Yellow
    }
} else {
    Write-Host "  [OK] No se halló motor ClickToRun activo." -ForegroundColor DarkYellow
}

# Desinstalación real de Office MSI
$uninstallRoots = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
$msiGuids = @()
foreach ($ur in $uninstallRoots) {
    $entries = @(Get-ItemProperty -Path $ur -ErrorAction SilentlyContinue | Where-Object {
        $_.DisplayName -match 'Microsoft Office' -and $_.UninstallString -match 'msiexec'
    })
    foreach ($e in $entries) {
        if ($e.UninstallString -match '(\{[0-9A-Fa-f\-]{36}\})') {
            $msiGuids += [PSCustomObject]@{ Name = $e.DisplayName; Guid = $Matches[1] }
        }
    }
}
foreach ($msi in ($msiGuids | Sort-Object Guid -Unique)) {
    Write-Host "  -> Desinstalando Office MSI: $($msi.Name) ($($msi.Guid))..." -ForegroundColor Cyan
    $procMsi = Start-Process -FilePath "msiexec.exe" -ArgumentList "/x $($msi.Guid) /qn /norestart" -Wait -PassThru -NoNewWindow
    if ($procMsi -and ($procMsi.ExitCode -eq 0 -or $procMsi.ExitCode -eq 3010)) {
        Write-Host "  [OK] MSI $($msi.Guid) desinstalado (ExitCode=$($procMsi.ExitCode))." -ForegroundColor Green
    } else {
        Write-Host "  [AVISO] msiexec retorno ExitCode=$(if ($procMsi) { $procMsi.ExitCode } else { 'N/A' }) para $($msi.Guid)." -ForegroundColor Yellow
    }
}
Write-Host ""

# 4. EXTIRPACIÓN DE PAQUETES UWP Y PROVISIONED
Write-Host "📱 [4/6] Barriendo paquetes UWP y Provisioned de Office..." -ForegroundColor Yellow
if ($PSVersionTable.PSVersion.Major -ge 6) {
    try { Import-Module Appx -UseWindowsPowerShell -ErrorAction Stop } catch {
        Write-Host "  [AVISO] No se pudo cargar modulo Appx en PS 7+: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}
$uwpPatterns = @("*Microsoft.Office*", "*Microsoft.MicrosoftOfficeHub*")
$provAll = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
$uwpRemoved = 0
foreach ($pat in $uwpPatterns) {
    $uwpApps = @(Get-AppxPackage -AllUsers -Name $pat -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch "OneNoteWindows10" })
    foreach ($app in $uwpApps) {
        try {
            Remove-AppxPackage -Package $app.PackageFullName -AllUsers -ErrorAction Stop
            $uwpRemoved++
            Write-Host "  [OK] UWP removido: $($app.Name)" -ForegroundColor Green
        } catch {
            Write-Host "  [AVISO] Error removiendo UWP $($app.Name): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    foreach ($prov in ($provAll | Where-Object { $_.DisplayName -like $pat -and $_.DisplayName -notmatch "OneNoteWindows10" })) {
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
            Write-Host "  [OK] Provisioned removido: $($prov.DisplayName)" -ForegroundColor Green
        } catch {
            Write-Host "  [AVISO] Error removiendo Provisioned $($prov.DisplayName): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
}
if ($uwpRemoved -eq 0) {
    Write-Host "  [OK] Sin paquetes UWP de Office pendientes." -ForegroundColor DarkYellow
}
Write-Host ""

# 5. PURGA DE CREDENCIALES (cmdkey sin prefijo), REGISTRO Y TAREAS
Write-Host "🛡️ [5/6] Purgando credenciales, ramas de registro y tareas..." -ForegroundColor Yellow
$credsRaw = & cmdkey.exe /list
$creds = @($credsRaw | Select-String "(?:Target|Destino):\s*(\S*(?:MicrosoftOffice|Office15|Office16)\S*)" | ForEach-Object {
    $_.Matches[0].Groups[1].Value.Trim()
} | Select-Object -Unique)

foreach ($target in $creds) {
    $cleanTarget = $target -replace '^(?:LegacyGeneric|Domain|Generic):target=', ''
    & cmdkey.exe /delete:"$cleanTarget" 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  [OK] Credencial eliminada: $cleanTarget" -ForegroundColor Green
    } else {
        Write-Host "  [AVISO] cmdkey retorno codigo $LASTEXITCODE para '$cleanTarget'." -ForegroundColor Yellow
    }
}

$regRamas = @(
    "HKLM:\SOFTWARE\Microsoft\Office",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office",
    "HKCU:\Software\Microsoft\Office",
    "HKLM:\SOFTWARE\Microsoft\OfficeClickToRun",
    "HKLM:\SOFTWARE\Microsoft\AppVISV",
    "HKLM:\SOFTWARE\Policies\Microsoft\office"
)
foreach ($reg in $regRamas) {
    if (Test-Path -LiteralPath $reg) {
        Remove-Item -LiteralPath $reg -Recurse -Force -ErrorAction SilentlyContinue
        if (-not (Test-Path -LiteralPath $reg)) {
            Write-Host "  [OK] Registro eliminado: $reg" -ForegroundColor Green
        } else {
            Write-Host "  [AVISO] Registro parcialmente retenido o protegido: $reg" -ForegroundColor Yellow
        }
    }
}

Get-ScheduledTask -TaskPath "\Microsoft\Office\*" -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false -ErrorAction SilentlyContinue
Write-Host ""

# 6. PURGA DE DIRECTORIOS RESIDUALES
Write-Host "📁 [6/6] Purga de directorios residuales..." -ForegroundColor Yellow
$carpetasResiduos = @(
    "$env:ProgramFiles\Microsoft Office",
    "${env:ProgramFiles(x86)}\Microsoft Office",
    "$env:CommonProgramFiles\Microsoft Shared\ClickToRun",
    "${env:CommonProgramFiles(x86)}\Microsoft Shared\ClickToRun",
    "$env:CommonProgramFiles\Microsoft Shared\OFFICE16",
    "${env:CommonProgramFiles(x86)}\Microsoft Shared\OFFICE16",
    "$env:ProgramData\Microsoft\Office",
    "$env:ProgramData\Microsoft\ClickToRun",
    "$env:LOCALAPPDATA\Microsoft\Office"
)

$residualesRetenidos = 0
foreach ($carpeta in $carpetasResiduos) {
    if (Test-Path -LiteralPath $carpeta) {
        Remove-Item -LiteralPath $carpeta -Recurse -Force -ErrorAction SilentlyContinue
        if (-not (Test-Path -LiteralPath $carpeta)) {
            Write-Host "  [OK] Directorio eliminado: $carpeta" -ForegroundColor Green
        } else {
            $residualesRetenidos++
            Write-Host "  [AVISO] Directorio retenido (requiere reinicio o archivo en uso): $carpeta" -ForegroundColor Yellow
        }
    }
}
Write-Host ""

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   ❄️ PURGA DE OFFICE FINALIZADA (Directorios retenidos: $residualesRetenidos) ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Reinicia el equipo para completar la limpieza de archivos en uso." -ForegroundColor Yellow

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "desinstalador_office" -ExitCode 0 -Status $(if ($residualesRetenidos -gt 0) { "WARN" } else { "OK" }) -Data @{ retainedDirs = $residualesRetenidos; uwpRemoved = $uwpRemoved }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para disolver la consola..."
} elseif ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected) {
    [void](Read-Host "Presiona Enter para disolver la consola...")
}
