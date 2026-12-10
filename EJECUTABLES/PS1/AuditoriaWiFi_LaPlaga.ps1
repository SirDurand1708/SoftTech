# ==============================================================================
# RESTAURACION Y AUDITORIA SUPREMA DE REDES WI-FI - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "AUDITORIA Y CENTINELA WI-FI - SOFTTECH SOVEREIGN"
Clear-Host

# 1. Validacion de corona
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar. La extraccion de claves en texto plano requiere Administrador." -ForegroundColor DarkYellow
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       AUDITORIA Y CENTINELA WI-FI // REINO DE LA PLAGA                       " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Interrogando adaptadores inalambricos, telemetria de enlace y boveda..." -ForegroundColor DarkGray
Write-Host ""

# 2. VERIFICACION DEL SERVICIO WLAN Y ADAPTADORES
$wlanService = Get-Service -Name "WlanSvc" -ErrorAction SilentlyContinue
if ($wlanService -and $wlanService.Status -ne "Running") {
    Start-Service -Name "WlanSvc" -ErrorAction SilentlyContinue
    $wlanService = Get-Service -Name "WlanSvc" -ErrorAction SilentlyContinue
}

if (-not $wlanService -or $wlanService.Status -ne "Running") {
    Write-Host "  [SENTENCIA]: No se detecto adaptador Wi-Fi activo en este equipo." -ForegroundColor Yellow
    Write-Host "               El equipo opera mediante conexion Ethernet por cable (LAN) o carece de antena." -ForegroundColor Gray
    
    $eth = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" }
    if ($eth) {
        Write-Host "`n  [ENLACE ETHERNET ACTIVO DETECTADO]:" -ForegroundColor Cyan
        foreach ($e in $eth) {
            Write-Host "    * Interfaz : $($e.Name) ($($e.InterfaceDescription))" -ForegroundColor White
            Write-Host "    * Velocidad: $($e.LinkSpeed) | MAC: $($e.MacAddress)" -ForegroundColor Gray
        }
    }
    Write-Host ""
    Read-Host "Presiona Enter para cerrar la consola..."
    exit
}

# 3. ESTADO DEL ENLACE ACTUAL (TELEMETRIA EN VIVO)
Write-Host "[1/2] TELEMETRIA DEL ENLACE ACTIVO" -ForegroundColor Yellow
$interfazRaw = netsh wlan show interfaces

$estadoMatch = $interfazRaw | Select-String "(?:Estado|State)\s*:\s*(.+)$"
$estadoConexion = if ($estadoMatch) { $estadoMatch.Matches.Groups[1].Value.Trim() } else { "Desconectado" }

$ssidActivo = $null

if ($estadoConexion -match "(?:conectado|connected)") {
    $interfazNombreMatch = $interfazRaw | Select-String "^\s*(?:Nombre|Name)\s*:\s*(.+)$"
    $nombreInterfaz = if ($interfazNombreMatch) { $interfazNombreMatch.Matches.Groups[1].Value.Trim() } else { "Wi-Fi" }

    $ssidMatch = $interfazRaw | Select-String "^\s*(?:SSID)\s*:\s*(.+)$"
    $bssidMatch = $interfazRaw | Select-String "(?:BSSID)\s*:\s*(.+)$"
    $radioMatch = $interfazRaw | Select-String "(?:Tipo de radio|Radio type)\s*:\s*(.+)$"
    $bandaMatch = $interfazRaw | Select-String "(?:Banda|Band)\s*:\s*(.+)$"
    $canalMatch = $interfazRaw | Select-String "(?:Canal|Channel)\s*:\s*(.+)$"
    $senalMatch = $interfazRaw | Select-String "(?:Se.?al|Signal)\s*:\s*(.+)$"
    $rxMatch = $interfazRaw | Select-String "(?:Velocidad de recepci.?n|Receive rate)\s*:\s*(.+)$"
    $txMatch = $interfazRaw | Select-String "(?:Velocidad de transmisi.?n|Transmit rate)\s*:\s*(.+)$"

    $ssidActivo = if ($ssidMatch) { $ssidMatch.Matches.Groups[1].Value.Trim() } else { "Desconocido" }
    $bssid = if ($bssidMatch) { $bssidMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $protocolo = if ($radioMatch) { $radioMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $banda = if ($bandaMatch) { $bandaMatch.Matches.Groups[1].Value.Trim() } else { "Auto/5GHz" }
    $canal = if ($canalMatch) { $canalMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $senal = if ($senalMatch) { $senalMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $rx = if ($rxMatch) { $rxMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $tx = if ($txMatch) { $txMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }

    $velocidad = "$rx (Rx) / $tx (Tx)"

    $ipConfig = Get-NetIPAddress -InterfaceAlias $nombreInterfaz -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
    $ipActual = if ($ipConfig) { $ipConfig.IPAddress } else { "No asignada (DHCP pendiente)" }

    $routeConfig = Get-NetRoute -InterfaceAlias $nombreInterfaz -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Select-Object -First 1
    $gatewayActual = if ($routeConfig) { $routeConfig.NextHop } else { "Desconocido" }

    # Verificación ultrarrápida de enlace WAN (socket TCP 350ms sin bloqueo ICMP)
    $pingTest = $false
    try {
        $tcpProbe = New-Object System.Net.Sockets.TcpClient
        $iarProbe = $tcpProbe.BeginConnect("1.1.1.1", 53, $null, $null)
        $pingTest = $iarProbe.AsyncWaitHandle.WaitOne(350, $false) -and $tcpProbe.Connected
        if ($pingTest) { $tcpProbe.EndConnect($iarProbe) }
        $tcpProbe.Close()
    } catch { $pingTest = $false }
    $salidaNet = if ($pingTest) { "Conectividad WAN Nominal (Internet OK)" } else { "Aislado / Sin acceso a Internet" }

    Write-Host "  Interfaz Activa   : $nombreInterfaz" -ForegroundColor Cyan
    Write-Host "  SSID Enlazado     : $ssidActivo" -ForegroundColor Green
    Write-Host "  BSSID Punto Acceso: $bssid" -ForegroundColor Gray
    Write-Host "  Intensidad Senal  : $senal" -ForegroundColor $(if ($senal -match "100%|9\d%|8\d%") { "Green" } else { "Yellow" })
    Write-Host "  Banda y Frecuencia: $banda (Canal: $canal)" -ForegroundColor Gray
    Write-Host "  Protocolo IEEE    : $protocolo" -ForegroundColor Gray
    Write-Host "  Tasa de Enlace    : $velocidad" -ForegroundColor White
    Write-Host "  Direccion IP Local: $ipActual" -ForegroundColor White
    Write-Host "  Puerta de Enlace  : $gatewayActual" -ForegroundColor Gray
    Write-Host "  Estado del Trafico: $salidaNet" -ForegroundColor $(if ($pingTest) { "Green" } else { "Red" })
} else {
    Write-Host "  El adaptador inalambrico se encuentra desconectado de cualquier red." -ForegroundColor DarkYellow
}
Write-Host ""

# 4. EXTRACCION DE PERFILES GUARDADOS Y CLAVES
Write-Host "[2/2] INVENTARIO DE REDES GUARDADAS Y CLAVES EN BOVEDA" -ForegroundColor Yellow

$perfilesRaw = netsh wlan show profiles
$nombresPerfiles = @()

foreach ($linea in ($perfilesRaw -split "`r?`n")) {
    if ($linea -match "(?:Perfil de todos los usuarios|All User Profile)\s*:\s*(.+)$") {
        $nombresPerfiles += $matches[1].Trim()
    }
}

if ($nombresPerfiles.Count -eq 0) {
    Write-Host "  No se encontraron perfiles Wi-Fi almacenados en este equipo." -ForegroundColor DarkYellow
    Read-Host "`nPresiona Enter para cerrar la consola..."
    exit
}

Write-Host "  Total de redes registradas en la boveda: $($nombresPerfiles.Count)" -ForegroundColor Cyan
Write-Host ""

$botin = @()

foreach ($red in $nombresPerfiles) {
    $detalleRaw = netsh wlan show profile name="$red" key=clear

    $authMatch = $detalleRaw | Select-String "(?:Autenticaci|Authentication)\S*\s*:\s*(.+)$"
    $cifradoMatch = $detalleRaw | Select-String "(?:Cifrado|Cipher)\s*:\s*(.+)$"
    $claveMatch = $detalleRaw | Select-String "(?:Contenido de la clave|Key Content)\s*:\s*(.+)$"

    $auth = if ($authMatch) { $authMatch.Matches.Groups[1].Value.Trim() } else { "Abierta/Desconocida" }
    $cifrado = if ($cifradoMatch) { $cifradoMatch.Matches.Groups[1].Value.Trim() } else { "Ninguno" }
    $clave = if ($claveMatch) { $claveMatch.Matches.Groups[1].Value.Trim() } else { 
        if ($auth -match "Open|Abierta") { "[RED ABIERTA / SIN CLAVE]" } else { "[REQUIERE ADMINISTRADOR]" }
    }

    $estado = if ($red -eq $ssidActivo) { "[CONECTADA]" } else { "[GUARDADA]" }

    $botin += [PSCustomObject]@{
        "Estado"           = $estado
        "Red Wi-Fi (SSID)" = $red
        "Seguridad"        = $auth
        "Cifrado"          = $cifrado
        "Contrasena"       = $clave
    }
}

$botin | Format-Table -AutoSize

# 5. EXPORTACION TACTICA
Write-Host "------------------------------------------------------------------------------" -ForegroundColor Cyan
$exportar = Read-Host "Deseas exportar este inventario al Escritorio? (S/N)"

if ($exportar -match "^[sS]") {
    $rutaDestino = [System.IO.Path]::Combine([Environment]::GetFolderPath("Desktop"), "Reporte_WiFi_LaPlaga.txt")

    $lineasReporte = @(
        "==============================================================================",
        "        REPORTE TACTICO DE REDES WI-FI - SOPORTE DE LA PLAGA",
        "        Fecha de extraccion: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
        "        Equipo auditado    : $env:COMPUTERNAME",
        "==============================================================================",
        ""
    )

    if ($ssidActivo) {
        $lineasReporte += ">>> ENLACE ACTIVO <<<"
        $lineasReporte += "SSID Activo      : $ssidActivo"
        $lineasReporte += "BSSID Router     : $bssid"
        $lineasReporte += "Calidad Senal    : $senal"
        $lineasReporte += "Banda y Canal    : $banda (Canal $canal)"
        $lineasReporte += "Protocolo Radio  : $protocolo"
        $lineasReporte += "Tasa Enlace      : $velocidad"
        $lineasReporte += "IPv4 Asignada    : $ipActual"
        $lineasReporte += "Gateway (Router) : $gatewayActual"
        $lineasReporte += "Salida a WAN     : $salidaNet"
        $lineasReporte += "------------------------------------------------------------------------------"
        $lineasReporte += ""
    }

    $lineasReporte += ">>> BOVEDA DE PERFILES Y CLAVES <<<"
    foreach ($item in $botin) {
        $lineasReporte += "Estado      : $($item.Estado)"
        $lineasReporte += "SSID        : $($item.'Red Wi-Fi (SSID)')"
        $lineasReporte += "Seguridad   : $($item.Seguridad) ($($item.Cifrado))"
        $lineasReporte += "Contrasena  : $($item.Contrasena)"
        $lineasReporte += "------------------------------------------------------------------------------"
    }

    $lineasReporte | Out-File -FilePath $rutaDestino -Encoding UTF8
    Write-Host "`n[CONQUISTA]: Archivo sellado en: $rutaDestino" -ForegroundColor Green
}

Write-Host "`nJuicio concluido. Auditoria finalizada con exito." -ForegroundColor Cyan
Read-Host "Presiona Enter para cerrar la consola..."
