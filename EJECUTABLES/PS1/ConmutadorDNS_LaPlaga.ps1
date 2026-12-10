<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: ConmutadorDNS_LaPlaga.ps1
  PROPÓSITO: Conmutador de DNS con filtro anti-publicidad (AdGuard), velocidad
             (Cloudflare 1.1.1.1), Google DNS y test de latencia en vivo.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            if ([System.Console]::Title) {
                [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            }
        } catch {}
    }
} catch {}

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🌐 LA PLAGA: CONMUTADOR DNS ANTI-PUBLICIDAD Y VELOCIDAD 🌐      " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Acelera la navegación web, anula anuncios maliciosos y phishing    " -ForegroundColor DarkGray
Write-Host "   cambiando a servidores DNS ultra-rápidos y seguros.                " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Detectar adaptadores de red activos
$adaptadores = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" })
if (-not $adaptadores -or $adaptadores.Count -eq 0) {
    Write-Host "`n [-] No se detectaron adaptadores de red activos conectados a internet." -ForegroundColor Red
    pause
    exit
}

Write-Host "`n Adaptadores de red activos detectados:" -ForegroundColor Yellow
for ($i = 0; $i -lt $adaptadores.Count; $i++) {
    $ad = $adaptadores[$i]
    $dnsActual = (Get-DnsClientServerAddress -InterfaceAlias $ad.Name -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses -join ", "
    if (-not $dnsActual) { $dnsActual = "Automático (DHCP)" }
    Write-Host "   [$($i + 1)] $($ad.Name) ($($ad.InterfaceDescription))" -ForegroundColor Cyan
    Write-Host "       DNS Actual: $dnsActual" -ForegroundColor DarkGray
}

$adIndex = 0
if ($adaptadores.Count -gt 1) {
    $selAd = Read-Host "`n Ingrese el número del adaptador a configurar (Default: 1)"
    if ($selAd -match '^\d+$') {
        $adIndex = [int]$selAd - 1
        if ($adIndex -lt 0 -or $adIndex -ge $adaptadores.Count) { $adIndex = 0 }
    }
}
$targetAdapter = $adaptadores[$adIndex].Name

Write-Host "`n ====================================================================" -ForegroundColor Yellow
Write-Host " Perfiles DNS de Alta Fidelidad para '$targetAdapter':" -ForegroundColor White
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "   [1] 🛡️ AdGuard DNS Anti-Adware (Bloquea publicidad invasiva y estafas)" -ForegroundColor Green
Write-Host "       IPs: 94.140.14.14 / 94.140.15.15" -ForegroundColor DarkGray
Write-Host "   [2] ⚡ Cloudflare 1.1.1.1 (Máxima velocidad de respuesta y privacidad)" -ForegroundColor Cyan
Write-Host "       IPs: 1.1.1.1 / 1.0.0.1" -ForegroundColor DarkGray
Write-Host "   [3] 🌐 Google Public DNS (Máxima compatibilidad global)" -ForegroundColor White
Write-Host "       IPs: 8.8.8.8 / 8.8.4.4" -ForegroundColor DarkGray
Write-Host "   [4] 🔄 Restaurar a DNS Automático (DHCP del Router / Proveedor)" -ForegroundColor Yellow
Write-Host "   [5] ⏱️ Test de Latencia (Ping) a los servidores DNS" -ForegroundColor DarkCyan
Write-Host "   [0] 🚪 Cancelar" -ForegroundColor DarkGray

$opcDns = Read-Host "`n Seleccione una opción"

switch ($opcDns) {
    "1" {
        Write-Host "`n [*] Configurando AdGuard DNS Anti-Publicidad..." -ForegroundColor Cyan
        Set-DnsClientServerAddress -InterfaceAlias $targetAdapter -ServerAddresses ("94.140.14.14", "94.140.15.15")
        Clear-DnsClientCache
        Write-Host " [OK] ¡AdGuard DNS activado! Anuncios y rastreadores bloqueados a nivel DNS." -ForegroundColor Green
    }
    "2" {
        Write-Host "`n [*] Configurando Cloudflare 1.1.1.1..." -ForegroundColor Cyan
        Set-DnsClientServerAddress -InterfaceAlias $targetAdapter -ServerAddresses ("1.1.1.1", "1.0.0.1")
        Clear-DnsClientCache
        Write-Host " [OK] ¡Cloudflare 1.1.1.1 activado! Velocidad de resolución maximizada." -ForegroundColor Green
    }
    "3" {
        Write-Host "`n [*] Configurando Google Public DNS..." -ForegroundColor Cyan
        Set-DnsClientServerAddress -InterfaceAlias $targetAdapter -ServerAddresses ("8.8.8.8", "8.8.4.4")
        Clear-DnsClientCache
        Write-Host " [OK] ¡Google DNS 8.8.8.8 activado!" -ForegroundColor Green
    }
    "4" {
        Write-Host "`n [*] Restableciendo DNS a Automático (DHCP)..." -ForegroundColor Cyan
        Set-DnsClientServerAddress -InterfaceAlias $targetAdapter -ResetServerAddresses
        Clear-DnsClientCache
        Write-Host " [OK] DNS restaurado a la configuración de fábrica de tu router." -ForegroundColor Green
    }
    "5" {
        Write-Host "`n [⏱️] Realizando prueba de latencia (Ping de resolución)..." -ForegroundColor Cyan
        $servidores = @(
            @{ Nombre = "Cloudflare (1.1.1.1)"; IP = "1.1.1.1" },
            @{ Nombre = "Google (8.8.8.8)";     IP = "8.8.8.8" },
            @{ Nombre = "AdGuard (94.140.14.14)"; IP = "94.140.14.14" }
        )
        foreach ($s in $servidores) {
            $ping = Test-Connection -ComputerName $s.IP -Count 2 -ErrorAction SilentlyContinue
            if ($ping) {
                $avg = [math]::Round(($ping | Measure-Object -Property ResponseTime -Average).Average, 1)
                Write-Host "   • $($s.Nombre) : $avg ms de latencia" -ForegroundColor $(if ($avg -lt 30) { "Green" } else { "Yellow" })
            } else {
                Write-Host "   • $($s.Nombre) : Sin respuesta" -ForegroundColor DarkGray
            }
        }
    }
    default {
        exit
    }
}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "     ✅ CONFIGURACIÓN DE RED Y DNS APLICADA EXITOSAMENTE             " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Caché DNS vaciada. Los cambios ya están en efecto en tu navegador." -ForegroundColor Cyan
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
