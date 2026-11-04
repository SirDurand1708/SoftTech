# ==============================================================================
# RESTAURACION Y AUDITORIA SUPREMA DE REDES WI-FI - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
}
catch {}

$Host.UI.RawUI.WindowTitle = "AUDITORIA Y CENTINELA WI-FI - EL REY EXANIME"
Clear-Host

# 1. Validacion de corona (Administrador obligatorio para revelar llaves)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "[ELEVACION] Los privilegios son indignos para interrogar la boveda de claves." -ForegroundColor Yellow
    Write-Host "Invocando la autoridad imperial de Frostmourne..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       AUDITORIA Y CENTINELA WI-FI: EL JUICIO DE LA PLAGA                     " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Interrogando adaptadores inalambricos, telemetria de enlace y boveda..." -ForegroundColor DarkGray
Write-Host ""

# 2. VERIFICACION DEL SERVICIO WLAN
$wlanService = Get-Service -Name "WlanSvc" -ErrorAction SilentlyContinue
if (-not $wlanService -or $wlanService.Status -ne "Running") {
    Write-Host "[ERROR FATAL]: El servicio WlanSvc yace inerte o no existe hardware inalambrico." -ForegroundColor Red
    Read-Host "`nPresiona Enter para retirarte en desgracia..."
    exit
}

# 3. ESTADO DEL ENLACE ACTUAL (TELEMETRIA EN VIVO)
Write-Host "[1/2] TELEMETRIA DEL ENLACE ACTIVO" -ForegroundColor Yellow
$interfazRaw = netsh wlan show interfaces

$estadoMatch = $interfazRaw | Select-String "(?:Estado|State)\s*:\s*(.+)$"
$estadoConexion = if ($estadoMatch) { $estadoMatch.Matches.Groups[1].Value.Trim() } else { "Desconectado" }

$ssidActivo = $null

if ($estadoConexion -match "(?:conectado|connected)") {
    # Extraer nombre exacto de la interfaz Wi-Fi
    $interfazNombreMatch = $interfazRaw | Select-String "^\s*(?:Nombre|Name)\s*:\s*(.+)$"
    $nombreInterfaz = if ($interfazNombreMatch) { $interfazNombreMatch.Matches.Groups[1].Value.Trim() } else { "Wi-Fi" }

    $ssidMatch = $interfazRaw | Select-String "^\s*(?:SSID)\s*:\s*(.+)$"
    $bssidMatch = $interfazRaw | Select-String "(?:BSSID)\s*:\s*(.+)$"
    $radioMatch = $interfazRaw | Select-String "(?:Tipo de radio|Radio type)\s*:\s*(.+)$"
    $bandaMatch = $interfazRaw | Select-String "(?:Banda|Band)\s*:\s*(.+)$"
    $canalMatch = $interfazRaw | Select-String "(?:Canal|Channel)\s*:\s*(.+)$"
    $senalMatch = $interfazRaw | Select-String "(?:Senal|Señal|Signal)\s*:\s*(.+)$"
    $rxMatch = $interfazRaw | Select-String "(?:Velocidad de recepcion|Velocidad de recepci\S*|Receive rate)\s*:\s*(.+)$"
    $txMatch = $interfazRaw | Select-String "(?:Velocidad de transmision|Velocidad de transmisi\S*|Transmit rate)\s*:\s*(.+)$"

    $ssidActivo = if ($ssidMatch) { $ssidMatch.Matches.Groups[1].Value.Trim() } else { "Desconocido" }
    $bssid = if ($bssidMatch) { $bssidMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $protocolo = if ($radioMatch) { $radioMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $banda = if ($bandaMatch) { $bandaMatch.Matches.Groups[1].Value.Trim() } else { "Auto/5GHz" }
    $canal = if ($canalMatch) { $canalMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }
    $senal = if ($senalMatch) { $senalMatch.Matches.Groups[1].Value.Trim() } else { "0%" }
    
    $rxVel = if ($rxMatch -and $rxMatch.Matches.Groups.Count -gt 1) { $rxMatch.Matches.Groups[1].Value.Trim() } else { "Dinamica" }
    $txVel = if ($txMatch -and $txMatch.Matches.Groups.Count -gt 1) { $txMatch.Matches.Groups[1].Value.Trim() } else { "Dinamica" }
    $velocidad = "$rxVel (Rx) / $txVel (Tx)"

    # Telemetria IP de la interfaz conectada
    $ipConfig = Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias $nombreInterfaz -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $ipConfig) {
        $ipConfig = Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "*Wi-Fi*", "*Inalambrico*", "*Wireless*" -ErrorAction SilentlyContinue | Select-Object -First 1
    }
    $ipActual = if ($ipConfig) { $ipConfig.IPAddress } else { "Sin Asignacion" }
    
    $rutaGateway = if ($ipConfig) {
        Get-NetRoute -DestinationPrefix "0.0.0.0/0" -InterfaceIndex $ipConfig.InterfaceIndex -ErrorAction SilentlyContinue | Select-Object -First 1
    } else { $null }
    $gatewayActual = if ($rutaGateway) { $rutaGateway.NextHop } else { "Sin Gateway" }

    # Prueba de enlace exterior (Ping 1.1.1.1)
    $testPing = Test-Connection -ComputerName "1.1.1.1" -Count 1 -Quiet -ErrorAction SilentlyContinue
    $salidaNet = if ($testPing) { "EN LINEA (Latencia Optima)" } else { "AISLADO / SIN INTERNET" }

    $senalNum = [int]("0" + ($senal -replace '\D', ''))

    Write-Host "  ┌── [CONECTADO]: $ssidActivo" -ForegroundColor Green
    Write-Host "  │   Interfaz Adaptador      : $nombreInterfaz" -ForegroundColor Gray
    Write-Host "  │   Punto de Acceso (BSSID) : $bssid" -ForegroundColor Gray
    Write-Host "  │   Calidad de Senal        : $senal" -ForegroundColor $(if ($senalNum -ge 60) { "Green" } else { "DarkYellow" })
    Write-Host "  │   Frecuencia y Canal      : $banda (Canal $canal)" -ForegroundColor Cyan
    Write-Host "  │   Protocolo de Radio      : $protocolo" -ForegroundColor Gray
    Write-Host "  │   Tasa de Transferencia   : $velocidad" -ForegroundColor White
    Write-Host "  │   Direccion IPv4 Local    : $ipActual" -ForegroundColor Yellow
    Write-Host "  │   Puerta de Enlace (GW)   : $gatewayActual" -ForegroundColor Yellow
    Write-Host "  └── Estado de Salida WAN    : $salidaNet" -ForegroundColor $(if ($testPing) { "Green" } else { "Red" })
}
else {
    Write-Host "  [ESTADO]: La maquina NO esta asociada a ninguna red inalambrica." -ForegroundColor DarkYellow
    Write-Host "            (Puede estar operando mediante enlace Ethernet o fuera de linea)." -ForegroundColor DarkGray
}
Write-Host ""

# 4. EXTRACCION DE CREDENCIALES ALMACENADAS
Write-Host "[2/2] BOVEDA DE PERFILES REGISTRADOS" -ForegroundColor Yellow

$perfilesRaw = netsh wlan show profiles
$perfiles = $perfilesRaw | Select-String "(?:Perfil de todos los usuarios|All User Profile)\s*:\s*(.+)$" | ForEach-Object {
    $_.Matches.Groups[1].Value.Trim()
}

if (-not $perfiles -or $perfiles.Count -eq 0) {
    Write-Host "No se hallaron perfiles Wi-Fi guardados en este equipo." -ForegroundColor Red
    Read-Host "`nPresiona Enter para disolver el oraculo..."
    exit
}

$botin = [System.Collections.Generic.List[PSCustomObject]]::new()

foreach ($red in $perfiles) {
    $detalle = netsh wlan show profile name="$red" key=clear

    $authMatch = $detalle | Select-String "(?:Autenticaci|Authentication)\S*\s*:\s*(.+)$"
    $auth = if ($authMatch) { $authMatch.Matches.Groups[1].Value.Trim() } else { "Desconocida" }

    $cifradoMatch = $detalle | Select-String "(?:Cifrado|Cipher)\s*:\s*(.+)$"
    $cifrado = if ($cifradoMatch) { $cifradoMatch.Matches.Groups[1].Value.Trim() } else { "N/A" }

    $claveMatch = $detalle | Select-String "(?:Contenido de la clave|Key Content)\s*:\s*(.+)$"
    $clave = if ($claveMatch) {
        $claveMatch.Matches.Groups[1].Value.Trim()
    }
    else {
        "[Red Abierta / 802.1X Enterprise]"
    }

    $esActual = if ($ssidActivo -and ($red -ieq $ssidActivo)) { ">> ACTIVA <<" } else { "Almacenada" }

    $botin.Add([PSCustomObject]@{
            "Estado"           = $esActual
            "Red Wi-Fi (SSID)" = $red
            "Seguridad"        = $auth
            "Cifrado"          = $cifrado
            "Contrasena"       = $clave
        })
}

$botin | Format-Table -AutoSize

# 5. EXPORTACION TACTICA
Write-Host "------------------------------------------------------------------------------" -ForegroundColor Cyan
$exportar = Read-Host "¿Deseas exportar este inventario al Escritorio? (S/N)"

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

Write-Host "`nJuicio concluido. El espectro yace doblegado." -ForegroundColor Cyan
Read-Host "Presiona Enter para cerrar la consola..."
