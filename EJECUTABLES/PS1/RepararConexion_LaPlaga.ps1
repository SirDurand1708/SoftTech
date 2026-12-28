# ==============================================================================
# CENTRO FORENSE Y REPARACION INTEGRAL DE RED - REINO DE LA PLAGA
# (Fusiona: RepararConexion + ConmutadorDNS + PurificadorHosts + AuditorConexiones)
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "CENTRO DE RED FORENSE - SOFTTECH SOVEREIGN"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "CENTRO DE RED FORENSE - SOFTTECH SOVEREIGN" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "RepararConexion_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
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

function Wait-NetPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`nPresiona Enter para continuar..."
    } elseif (-not $isUnattended) {
        [void](Read-Host "`nPresiona Enter para continuar...")
    }
}

function Invoke-NetworkRepair {
    Write-Host "`n[1/5] Purgando caches DNS, ARP y NetBIOS..." -ForegroundColor Yellow
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    & arp.exe -d * > $null 2>&1
    & nbtstat.exe -R > $null 2>&1
    & nbtstat.exe -RR > $null 2>&1

    Write-Host "[2/5] Renovando concesiones DHCP..." -ForegroundColor Yellow
    & ipconfig.exe /release > $null 2>&1
    Start-Sleep -Seconds 1
    & ipconfig.exe /renew > $null 2>&1

    Write-Host "[3/5] Reconstruyendo catalogo Winsock y pila TCP/IP..." -ForegroundColor Yellow
    $ipResetLog = Join-Path ([System.IO.Path]::GetTempPath()) ("softtech_ipreset_" + [guid]::NewGuid().ToString("N") + ".log")
    $winsockExit = -1
    $ipResetExit = -1
    try {
        & netsh.exe winsock reset > $null 2>&1
        $winsockExit = $LASTEXITCODE
        & netsh.exe int ip reset "$ipResetLog" > $null 2>&1
        $ipResetExit = $LASTEXITCODE
    } finally {
        if (Test-Path -LiteralPath $ipResetLog) {
            Remove-Item -LiteralPath $ipResetLog -Force -ErrorAction SilentlyContinue
        }
    }

    Clear-DnsClientCache -ErrorAction SilentlyContinue
    try { Restart-Service -Name "Dnscache" -Force -ErrorAction Stop } catch { Write-Verbose $_.Exception.Message }

    $wanOk = if (Get-Command Test-SoftTechWan -ErrorAction SilentlyContinue) {
        Test-SoftTechWan -TargetHost "1.1.1.1" -Port 53 -TimeoutMs 1000
    } else {
        $false
    }

    if ($winsockExit -eq 0 -and $ipResetExit -eq 0 -and $wanOk) {
        Write-Host "  [OK] Red reparada y conectividad WAN operativa." -ForegroundColor Green
        return $true
    } elseif ($winsockExit -eq 0 -and $ipResetExit -eq 0) {
        Write-Host "  [AVISO] Sockets reparados (sin respuesta WAN inmediata). Reinicia el equipo si persiste sin red." -ForegroundColor Yellow
        return $true
    } else {
        Write-Host "  [ERROR] Fallo en reset de red (winsock=$winsockExit, ipreset=$ipResetExit)." -ForegroundColor Red
        return $false
    }
}

function Invoke-DnsSwitch {
    $adaptadores = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" })
    if ($adaptadores.Count -eq 0) {
        Write-Host "`n  [-] No hay adaptadores de red activos." -ForegroundColor Red
        return $false
    }
    Write-Host "`nAdaptadores activos:" -ForegroundColor Yellow
    for ($i = 0; $i -lt $adaptadores.Count; $i++) {
        $ad = $adaptadores[$i]
        $dnsAct = (Get-DnsClientServerAddress -InterfaceAlias $ad.Name -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses -join ", "
        if (-not $dnsAct) { $dnsAct = "DHCP" }
        Write-Host "  [$($i + 1)] $($ad.Name) ($dnsAct)" -ForegroundColor Cyan
    }
    $adIndex = 0
    if ($adaptadores.Count -gt 1) {
        $selAd = Read-Host "Numero de adaptador (Default: 1)"
        if ($selAd -match '^\d+$') {
            $tmp = [int]$selAd - 1
            if ($tmp -ge 0 -and $tmp -lt $adaptadores.Count) { $adIndex = $tmp }
        }
    }
    $target = $adaptadores[$adIndex].Name
    Write-Host "`nPerfiles DNS para '$target':" -ForegroundColor Yellow
    Write-Host "  [1] AdGuard DNS Anti-Anuncios (94.140.14.14 / 94.140.15.15)" -ForegroundColor Green
    Write-Host "  [2] Cloudflare 1.1.1.1 (1.1.1.1 / 1.0.0.1)" -ForegroundColor Cyan
    Write-Host "  [3] Google DNS (8.8.8.8 / 8.8.4.4)" -ForegroundColor White
    Write-Host "  [4] Automatico DHCP (Restaurar)" -ForegroundColor DarkYellow
    $dnsOp = Read-Host "Elige perfil (1-4)"
    try {
        switch ($dnsOp) {
            "1" { Set-DnsClientServerAddress -InterfaceAlias $target -ServerAddresses @("94.140.14.14", "94.140.15.15") -ErrorAction Stop }
            "2" { Set-DnsClientServerAddress -InterfaceAlias $target -ServerAddresses @("1.1.1.1", "1.0.0.1") -ErrorAction Stop }
            "3" { Set-DnsClientServerAddress -InterfaceAlias $target -ServerAddresses @("8.8.8.8", "8.8.4.4") -ErrorAction Stop }
            "4" { Set-DnsClientServerAddress -InterfaceAlias $target -ResetServerAddresses -ErrorAction Stop }
            default { return $true }
        }
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        Write-Host "  [OK] DNS aplicado en '$target'." -ForegroundColor Green
        return $true
    } catch {
        Write-Host "  [-] Error aplicando DNS en '$target': $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Invoke-HostsPurge {
    $hostsPath = Join-Path $env:SystemRoot "System32\drivers\etc\hosts"
    if (-not (Test-Path -LiteralPath $hostsPath)) {
        Write-Host "`n  [!] Archivo hosts no encontrado." -ForegroundColor Yellow
        return $false
    }
    $hostsItem = Get-Item -LiteralPath $hostsPath -Force -ErrorAction SilentlyContinue
    if (-not $hostsItem) {
        Write-Host "`n  [-] No se pudieron leer los atributos del archivo hosts. Operacion abortada." -ForegroundColor Red
        return $false
    }
    if (($hostsItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        Write-Host "`n  [-] El archivo hosts es un enlace/junction no seguro. Operacion abortada." -ForegroundColor Red
        return $false
    }

    $lines = @(Get-Content -LiteralPath $hostsPath -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '^\s*#' -and -not [string]::IsNullOrWhiteSpace($_) })
    Write-Host "`nEntradas activas en archivo hosts: $($lines.Count)" -ForegroundColor Cyan
    foreach ($l in ($lines | Select-Object -First 15)) { Write-Host "  -> $l" -ForegroundColor Gray }

    $resp = Read-Host "`n¿Restaurar archivo hosts limpio de fabrica (con respaldo .bak)? (S/N)"
    if ($resp -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
        Write-Host "  [i] Operacion cancelada." -ForegroundColor DarkGray
        return $true
    }

    $bakPath = "$hostsPath.bak_$(Get-Date -Format 'yyyyMMddHHmmss')"
    try {
        Copy-Item -LiteralPath $hostsPath -Destination $bakPath -Force -ErrorAction Stop
        if (-not (Test-Path -LiteralPath $bakPath)) {
            throw "No se pudo confirmar el respaldo '$bakPath'."
        }
        if ($hostsItem -and $hostsItem.IsReadOnly) {
            $hostsItem.IsReadOnly = $false
        }
        Set-Content -LiteralPath $hostsPath -Value "# Copyright (c) Microsoft Corp. - Restaurado por SoftTech Sovereign`r`n127.0.0.1 localhost`r`n::1 localhost" -Encoding ASCII -Force -ErrorAction Stop
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        Write-Host "  [OK] Archivo hosts purificado (respaldo: $bakPath)." -ForegroundColor Green
        return $true
    } catch {
        Write-Host "  [-] Error restaurando archivo hosts: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Invoke-ConnectionAudit {
    Write-Host "`n[*] Escaneando conexiones TCP establecidas..." -ForegroundColor Yellow
    $conns = @(Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue | Where-Object { $_.RemoteAddress -notmatch '^(?:127\.|::1$|::$|0\.0\.0\.0$)' })
    if ($conns.Count -eq 0) {
        Write-Host "  [OK] Sin conexiones externas activas." -ForegroundColor Green
        return
    }
    $tabla = foreach ($c in ($conns | Select-Object -First 25)) {
        $p = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            PID     = $c.OwningProcess
            Proceso = if ($p) { $p.ProcessName } else { "Desconocido" }
            Remoto  = "$($c.RemoteAddress):$($c.RemotePort)"
            Local   = $c.LocalPort
        }
    }
    $tabla | Format-Table -AutoSize
}

# Modo desatendido: ejecutar reparacion principal de pila de red
if ($isUnattended) {
    $ok = Invoke-NetworkRepair
    $rc = if ($ok) { 0 } else { 1 }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "RepararConexion_LaPlaga" -ExitCode $rc -Status $(if ($ok) { "OK" } else { "ERROR" }) -Data @{ networkRepaired = $ok }
    }
    exit $rc
}

$lastExit = 0
do {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "       CENTRO FORENSE Y REPARACION DE RED - SOFTTECH SOVEREIGN                " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Reparar Pila TCP/IP, Winsock y Cache DNS" -ForegroundColor Green
    Write-Host "  [2] Cambiar DNS (AdGuard / Cloudflare / Google / DHCP)" -ForegroundColor Cyan
    Write-Host "  [3] Auditar y Purificar Archivo Hosts" -ForegroundColor Yellow
    Write-Host "  [4] Auditar Conexiones TCP Activas" -ForegroundColor White
    Write-Host "  [5] Reparacion Completa (1 + 3)" -ForegroundColor Magenta
    Write-Host "  [0] Salir" -ForegroundColor DarkGray
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    $op = Read-Host "Elige una opcion"
    switch ($op) {
        "1" { $ok = Invoke-NetworkRepair; $lastExit = if ($ok) { 0 } else { 1 }; Wait-NetPause }
        "2" { $ok = Invoke-DnsSwitch; $lastExit = if ($ok) { 0 } else { 1 }; Wait-NetPause }
        "3" { $ok = Invoke-HostsPurge; $lastExit = if ($ok) { 0 } else { 1 }; Wait-NetPause }
        "4" { Invoke-ConnectionAudit; Wait-NetPause }
        "5" {
            $ok1 = Invoke-NetworkRepair
            $ok2 = Invoke-HostsPurge
            $lastExit = if ($ok1 -and $ok2) { 0 } else { 1 }
            Wait-NetPause
        }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "RepararConexion_LaPlaga" -ExitCode $lastExit -Status $(if ($lastExit -eq 0) { "OK" } else { "ERROR" }) -Data @{}
}
exit $lastExit
