# ==============================================================================
# CENTRO FORENSE Y REPARACION INTEGRAL DE RED - REINO DE LA PLAGA
# (Fusiona: RepararConexion + ConmutadorDNS + PurificadorHosts + AuditorConexiones)
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "CENTRO DE RED FORENSE - SOFTTECH SOVEREIGN"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

function Invoke-NetworkRepair {
    Write-Host "`n[1/5] Purgando caches DNS, ARP y NetBIOS..." -ForegroundColor Yellow
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    arp -d * > $null 2>&1
    nbtstat -R > $null 2>&1
    nbtstat -RR > $null 2>&1

    Write-Host "[2/5] Renovando concesiones DHCP..." -ForegroundColor Yellow
    ipconfig /release > $null 2>&1
    Start-Sleep -Seconds 1
    ipconfig /renew > $null 2>&1

    Write-Host "[3/5] Reconstruyendo catalogo Winsock y pila TCP/IP..." -ForegroundColor Yellow
    netsh winsock reset > $null 2>&1
    netsh int ip reset "$env:TEMP\resetlog-plaga.txt" > $null 2>&1
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    try { Restart-Service -Name "Dnscache" -Force -ErrorAction Stop } catch {}

    $pingTest = $false
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $iar = $tcp.BeginConnect("1.1.1.1", 53, $null, $null)
        $pingTest = $iar.AsyncWaitHandle.WaitOne(400, $false) -and $tcp.Connected
        if ($pingTest) { $tcp.EndConnect($iar) }
        $tcp.Close()
    } catch {}
    if ($pingTest) {
        Write-Host "  [OK] Red reparada y conectividad WAN operativa." -ForegroundColor Green
    } else {
        Write-Host "  [AVISO] Sockets reparados. Reinicia el equipo si persiste sin red." -ForegroundColor Yellow
    }
}

function Invoke-DnsSwitch {
    $adaptadores = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" })
    if ($adaptadores.Count -eq 0) {
        Write-Host "`n  [-] No hay adaptadores de red activos." -ForegroundColor Red
        return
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
    switch ($dnsOp) {
        "1" { Set-DnsClientServerAddress -InterfaceAlias $target -ServerAddresses @("94.140.14.14","94.140.15.15") }
        "2" { Set-DnsClientServerAddress -InterfaceAlias $target -ServerAddresses @("1.1.1.1","1.0.0.1") }
        "3" { Set-DnsClientServerAddress -InterfaceAlias $target -ServerAddresses @("8.8.8.8","8.8.4.4") }
        "4" { Set-DnsClientServerAddress -InterfaceAlias $target -ResetServerAddresses }
        default { return }
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    Write-Host "  [OK] DNS aplicado en '$target'." -ForegroundColor Green
}

function Invoke-HostsPurge {
    $hostsPath = "$env:windir\System32\drivers\etc\hosts"
    if (-not (Test-Path -LiteralPath $hostsPath)) {
        Write-Host "`n  [!] Archivo hosts no encontrado." -ForegroundColor Yellow
        return
    }
    $lines = Get-Content -LiteralPath $hostsPath -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '^\s*#' -and -not [string]::IsNullOrWhiteSpace($_) }
    Write-Host "`nEntradas activas en archivo hosts: $($lines.Count)" -ForegroundColor Cyan
    foreach ($l in ($lines | Select-Object -First 15)) { Write-Host "  -> $l" -ForegroundColor Gray }
    $resp = Read-Host "`n¿Restaurar archivo hosts limpio de fabrica (con respaldo .bak)? (S/N)"
    if ($resp -match '^[sS]') {
        Copy-Item -LiteralPath $hostsPath -Destination "$hostsPath.bak_$(Get-Date -Format 'yyyyMMddHHmmss')" -Force
        Set-Content -LiteralPath $hostsPath -Value "# Copyright (c) Microsoft Corp. - Restaurado por SoftTech Sovereign`r`n127.0.0.1 localhost`r`n::1 localhost" -Encoding ASCII -Force
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        Write-Host "  [OK] Archivo hosts purificado." -ForegroundColor Green
    }
}

function Invoke-ConnectionAudit {
    Write-Host "`n[*] Escaneando conexiones TCP establecidas..." -ForegroundColor Yellow
    $conns = @(Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue | Where-Object { $_.RemoteAddress -notmatch '^(127\.|::1|0\.0\.0\.0)' })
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
        "1" { Invoke-NetworkRepair; Read-Host "`nPresiona Enter..." }
        "2" { Invoke-DnsSwitch; Read-Host "`nPresiona Enter..." }
        "3" { Invoke-HostsPurge; Read-Host "`nPresiona Enter..." }
        "4" { Invoke-ConnectionAudit; Read-Host "`nPresiona Enter..." }
        "5" { Invoke-NetworkRepair; Invoke-HostsPurge; Read-Host "`nPresiona Enter..." }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
