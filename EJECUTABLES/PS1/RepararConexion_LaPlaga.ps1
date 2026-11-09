# ==============================================================================
# ❄️ PURIFICACIÓN Y RESTAURACIÓN TOTAL DE RED - REINO DE LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "❄️ EXORCISMO Y RESTAURACIÓN DE RED - EL REY EXÁNIME ❄️"
Clear-Host

# 1. Validación de corona (Privilegios de Administrador requeridos para reescribir TCP/IP)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "⚔️ [ELEVACIÓN] Los privilegios son insuficientes para manipular el kernel de red." -ForegroundColor Yellow
    Write-Host "   Invocando la autoridad suprema del Administrador..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process powershell.exe -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 PURGA DE SOCKETS Y RECONSTRUCCIÓN DE PILA TCP/IP - ARTHAS ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# 2. PURGA DE CACHÉS Y TABLAS OBSOLETAS
Write-Host "⚡ [1/5] Erradicando cachés de DNS, tablas ARP y resolución NetBIOS..." -ForegroundColor Yellow
Clear-DnsClientCache
arp -d * > $null 2>&1
nbtstat -R > $null 2>&1
nbtstat -RR > $null 2>&1
Write-Host "  [OK] Registros de resolución purificados." -ForegroundColor Green
Write-Host ""

# 3. LIBERACIÓN Y NEGOCIACIÓN DE IDENTIDAD IP
Write-Host "🌐 [2/5] Despojando concesiones viejas y solicitando aliento al DHCP..." -ForegroundColor Yellow
ipconfig /release > $null 2>&1
Start-Sleep -Seconds 1
ipconfig /renew > $null 2>&1
Write-Host "  [OK] Interfaces reinvocadas ante el portal de red." -ForegroundColor Green
Write-Host ""

# 4. RECONSTRUCCIÓN DE WINSOCK Y CATÁLOGO DE SOCKETS
Write-Host "🔧 [3/5] Demoliendo y reconstruyendo el catálogo Winsock..." -ForegroundColor Yellow
netsh winsock reset > $null 2>&1
Write-Host "  [OK] Catálogo de sockets restaurado a su génesis." -ForegroundColor Green
Write-Host ""

# 5. REAJUSTE DE LA PILA DEL PROTOCOLO TCP/IP
Write-Host "📜 [4/5] Reescribiendo el núcleo del protocolo TCP/IP..." -ForegroundColor Yellow
$logPath = "$env:TEMP\resetlog-plaga.txt"
netsh int ip reset $logPath > $null 2>&1
Write-Host "  [OK] Protocolo de Internet reestablecido con éxito." -ForegroundColor Green
Write-Host ""

# 6. REINICIO DE SERVICIOS LOCALES DE RED
Write-Host "🔄 [5/5] Reanimando subsistemas locales de red..." -ForegroundColor Yellow
Clear-DnsClientCache
# Intento controlado de reinicio de servicio Dnscache (bloqueado por diseño en W10/11)
try {
    Restart-Service -Name "Dnscache" -Force -ErrorAction Stop
} catch {
    # Dnscache está protegido por el kernel en Windows moderno; Clear-DnsClientCache ya limpió la tabla
}
Write-Host "  [OK] Tablas de nombres reiniciadas y listas." -ForegroundColor Green
Write-Host ""

# 7. SENTENCIA FINAL Y PRUEBA DE FUEGO
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "🔍 Verificando eco hacia el mundo exterior (Ping a Cloudflare 1.1.1.1)..." -ForegroundColor Yellow

# Sonda ultrarrápida no bloqueante a DNS Cloudflare (1.1.1.1:53)
$pingTest = $false
try {
    $tcpProbe = New-Object System.Net.Sockets.TcpClient
    $iarProbe = $tcpProbe.BeginConnect("1.1.1.1", 53, $null, $null)
    $pingTest = $iarProbe.AsyncWaitHandle.WaitOne(400, $false) -and $tcpProbe.Connected
    if ($pingTest) { $tcpProbe.EndConnect($iarProbe) }
    $tcpProbe.Close()
} catch { $pingTest = $false }

if ($pingTest) {
    Write-Host "  [TRIUNFO] La máquina respira y tiene comunicación con el exterior." -ForegroundColor Green
} else {
    Write-Host "  [ALERTA] No hay eco exterior aún. Se exige un REINICIO para aplicar los sockets." -ForegroundColor Red
}
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host ""

$reiniciar = Read-Host "¿Deseas reiniciar la máquina en 10 segundos para sellar la purga? (S/N)"
if ($reiniciar -match "^[sS]") {
    Write-Host "❄️ Reiniciando el reino..." -ForegroundColor Cyan
    shutdown /r /t 10 /c "La Plaga ha restaurado tu red. Reiniciando para consolidar cambios."
} else {
    Write-Host "❄️ Recuerda reiniciar manualmente si los navegadores siguen ciegos." -ForegroundColor DarkYellow
    Read-Host "Presiona Enter para cerrar..."
}
