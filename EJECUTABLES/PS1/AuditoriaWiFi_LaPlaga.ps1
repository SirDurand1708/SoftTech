# ==============================================================================
# RESTAURACION Y AUDITORIA SUPREMA DE REDES WI-FI - REINO DE LA PLAGA
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "AUDITORIA Y CENTINELA WI-FI - SOFTTECH SOVEREIGN"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "AUDITORIA Y CENTINELA WI-FI - SOFTTECH SOVEREIGN" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if (-not $isUnattended) { Clear-Host }

# 1. Validacion de corona
$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$currentIdentity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar. La extraccion de claves en texto plano requiere Administrador." -ForegroundColor DarkYellow
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       AUDITORIA Y CENTINELA WI-FI // REINO DE LA PLAGA                       " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Interrogando adaptadores inalambricos, telemetria de enlace y boveda..." -ForegroundColor DarkGray
Write-Host ""

function Get-FirstRegexValue {
    param(
        [string]$Text,
        [string]$Pattern,
        [string]$Default = ""
    )
    if ([string]::IsNullOrEmpty($Text)) { return $Default }
    $m = [regex]::Match($Text, $Pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::Multiline)
    if ($m.Success -and $m.Groups.Count -gt 1) {
        return $m.Groups[1].Value.Trim()
    }
    return $Default
}

function Get-DesktopFolderSafe {
    if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
        return (Get-SoftTechFolder -Name "Desktop")
    }
    return [Environment]::GetFolderPath("Desktop")
}

function Test-WanSafe {
    if (Get-Command Test-SoftTechWan -ErrorAction SilentlyContinue) {
        return (Test-SoftTechWan -TargetHost "1.1.1.1" -Port 53 -TimeoutMs 1000)
    }
    return $false
}

function Exit-WifiAudit {
    param(
        [int]$ExitCode = 0,
        [string]$Status = "OK",
        [hashtable]$Data = @{}
    )
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "AuditoriaWiFi_LaPlaga" -ExitCode $ExitCode -Status $Status -Data $Data
    }
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "Presiona Enter para cerrar la consola..." -ExitCode $ExitCode
    } elseif (-not $isUnattended) {
        [void](Read-Host "Presiona Enter para cerrar la consola...")
    }
    exit $ExitCode
}

# 2. VERIFICACION DEL SERVICIO WLAN Y ADAPTADORES
$wlanService = Get-Service -Name "WlanSvc" -ErrorAction SilentlyContinue
if (-not $wlanService) {
    Write-Host "  [SENTENCIA]: El servicio WlanSvc no existe en este equipo (sin subsistema Wi-Fi)." -ForegroundColor Yellow
    $eth = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" })
    if ($eth.Count -gt 0) {
        Write-Host "`n  [ENLACE ETHERNET ACTIVO DETECTADO]:" -ForegroundColor Cyan
        foreach ($e in $eth) {
            Write-Host "    * Interfaz : $($e.Name) ($($e.InterfaceDescription))" -ForegroundColor White
            Write-Host "    * Velocidad: $($e.LinkSpeed) | MAC: $($e.MacAddress)" -ForegroundColor Gray
        }
    }
    Write-Host ""
    Exit-WifiAudit -ExitCode 0 -Status "OK" -Data @{ wifiPresent = $false; reason = "NoWlanSvc" }
}

if ($wlanService.Status -ne "Running") {
    if (-not $isAdmin) {
        Write-Host "  [AVISO]: El servicio WlanSvc esta detenido ($($wlanService.Status))." -ForegroundColor Yellow
        Write-Host "           Se requieren privilegios de Administrador para iniciarlo." -ForegroundColor DarkYellow
        Write-Host ""
        Exit-WifiAudit -ExitCode 1 -Status "ERROR" -Data @{ wifiPresent = $true; reason = "WlanSvcStoppedNoAdmin" }
    }
    try {
        Start-Service -Name "WlanSvc" -ErrorAction Stop
        $wlanService = Get-Service -Name "WlanSvc" -ErrorAction SilentlyContinue
    } catch {
        Write-Host "  [ERROR]: No se pudo iniciar el servicio WlanSvc: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host ""
        Exit-WifiAudit -ExitCode 1 -Status "ERROR" -Data @{ wifiPresent = $true; reason = "WlanSvcStartFailed" }
    }
}

if (-not $wlanService -or $wlanService.Status -ne "Running") {
    Write-Host "  [SENTENCIA]: No se detecto adaptador Wi-Fi activo en este equipo." -ForegroundColor Yellow
    $eth = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" })
    if ($eth.Count -gt 0) {
        Write-Host "`n  [ENLACE ETHERNET ACTIVO DETECTADO]:" -ForegroundColor Cyan
        foreach ($e in $eth) {
            Write-Host "    * Interfaz : $($e.Name) ($($e.InterfaceDescription))" -ForegroundColor White
            Write-Host "    * Velocidad: $($e.LinkSpeed) | MAC: $($e.MacAddress)" -ForegroundColor Gray
        }
    }
    Write-Host ""
    Exit-WifiAudit -ExitCode 0 -Status "OK" -Data @{ wifiPresent = $false; reason = "WlanSvcNotRunning" }
}

# 3. ESTADO DEL ENLACE ACTUAL (TELEMETRIA EN VIVO MULTI-ADAPTADOR)
Write-Host "[1/2] TELEMETRIA DEL ENLACE ACTIVO" -ForegroundColor Yellow
$interfazRawText = (& netsh.exe wlan show interfaces 2>$null) -join "`n"
$bloques = @([regex]::Split($interfazRawText, '(?m)^(?=\s*(?:Nombre|Name)\s*:)') | Where-Object { $_ -match '(?:Estado|State)\s*:' })

$bloqueSeleccionado = $null
$estadoConexion = "Desconectado"
foreach ($b in $bloques) {
    $est = Get-FirstRegexValue -Text $b -Pattern '(?:Estado|State)\s*:\s*(.+)$' -Default "Desconectado"
    if ($est -match '^(?:conectado|connected)$') {
        $bloqueSeleccionado = $b
        $estadoConexion = $est
        break
    }
}
if (-not $bloqueSeleccionado -and $bloques.Count -gt 0) {
    $bloqueSeleccionado = $bloques[0]
    $estadoConexion = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Estado|State)\s*:\s*(.+)$' -Default "Desconectado"
}

$ssidActivo = $null
$bssid = "N/A"
$protocolo = "N/A"
$banda = "N/A"
$canal = "N/A"
$senal = "N/A"
$velocidad = "N/A"
$ipActual = "N/A"
$gatewayActual = "N/A"
$salidaNet = "N/A"

if ($bloqueSeleccionado -and ($estadoConexion -match '^(?:conectado|connected)$')) {
    $nombreInterfaz = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '^\s*(?:Nombre|Name)\s*:\s*(.+)$' -Default "Wi-Fi"
    $ssidActivo     = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '^\s*SSID\s*:\s*(.+)$' -Default "Desconocido"
    $bssid          = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:BSSID)\s*:\s*(.+)$' -Default "N/A"
    $protocolo      = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Tipo de radio|Radio type)\s*:\s*(.+)$' -Default "N/A"
    $bandaRaw       = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Banda|Band)\s*:\s*(.+)$' -Default ""
    $canal          = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Canal|Channel)\s*:\s*(.+)$' -Default "N/A"
    $senal          = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Se.?al|Signal)\s*:\s*(.+)$' -Default "N/A"
    $rx             = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Velocidad de recepci.?n|Receive rate)(?:\s*\([^)]+\))?\s*:\s*(.+)$' -Default "N/A"
    $tx             = Get-FirstRegexValue -Text $bloqueSeleccionado -Pattern '(?:Velocidad de transmisi.?n|Transmit rate)(?:\s*\([^)]+\))?\s*:\s*(.+)$' -Default "N/A"

    if (-not [string]::IsNullOrWhiteSpace($bandaRaw)) {
        $banda = $bandaRaw
    } else {
        $canalNum = 0
        if ([int]::TryParse($canal, [ref]$canalNum) -and $canalNum -gt 0) {
            if ($canalNum -ge 1 -and $canalNum -le 14) { $banda = "2.4 GHz" }
            elseif ($canalNum -ge 36 -and $canalNum -le 177) { $banda = "5 GHz" }
            elseif ($canalNum -gt 177) { $banda = "5/6 GHz" }
            else { $banda = "N/A" }
        } else {
            $banda = "N/A"
        }
    }

    $velocidad = "$rx (Rx) / $tx (Tx)"

    $ipConfig = Get-NetIPAddress -InterfaceAlias $nombreInterfaz -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
    $ipActual = if ($ipConfig) { $ipConfig.IPAddress } else { "No asignada (DHCP pendiente)" }

    $routeConfig = Get-NetRoute -InterfaceAlias $nombreInterfaz -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Select-Object -First 1
    $gatewayActual = if ($routeConfig) { $routeConfig.NextHop } else { "Desconocido" }

    $pingTest = Test-WanSafe
    $salidaNet = if ($pingTest) { "Conectividad WAN Nominal (Internet OK)" } else { "Aislado / Sin acceso a Internet" }

    Write-Host "  Interfaz Activa   : $nombreInterfaz" -ForegroundColor Cyan
    Write-Host "  SSID Enlazado     : $ssidActivo" -ForegroundColor Green
    Write-Host "  BSSID Punto Acceso: $bssid" -ForegroundColor Gray
    Write-Host "  Intensidad Senal  : $senal" -ForegroundColor $(if ($senal -match '100%|9\d%|8\d%') { "Green" } else { "Yellow" })
    Write-Host "  Banda y Frecuencia: $banda (Canal: $canal)" -ForegroundColor Gray
    Write-Host "  Protocolo IEEE    : $protocolo" -ForegroundColor Gray
    Write-Host "  Tasa de Enlace    : $velocidad" -ForegroundColor White
    Write-Host "  Direccion IP Local: $ipActual" -ForegroundColor White
    Write-Host "  Puerta de Enlace  : $gatewayActual" -ForegroundColor Gray
    Write-Host "  Estado del Trafico: $salidaNet" -ForegroundColor $(if ($pingTest) { "Green" } else { "Red" })
} else {
    Write-Host "  El adaptador inalambrico se encuentra desconectado de cualquier red (Estado: $estadoConexion)." -ForegroundColor DarkYellow
}
Write-Host ""

# 4. EXTRACCION DE PERFILES GUARDADOS Y CLAVES (vía XML UTF-8 agnóstico de idioma/OEM)
Write-Host "[2/2] INVENTARIO DE REDES GUARDADAS Y CLAVES EN BOVEDA" -ForegroundColor Yellow

$botin = @()
$tmpWifi = Join-Path ([System.IO.Path]::GetTempPath()) "softtech_wifi_$([guid]::NewGuid().ToString('N'))"
try {
    New-Item -ItemType Directory -Path $tmpWifi -Force -ErrorAction Stop | Out-Null
    & netsh.exe wlan export profile folder="$tmpWifi" key=clear 2>$null | Out-Null
    $xmlFiles = @(Get-ChildItem -LiteralPath $tmpWifi -Filter "*.xml" -File -ErrorAction SilentlyContinue)

    foreach ($xf in $xmlFiles) {
        try {
            $xmlRaw = Get-Content -LiteralPath $xf.FullName -Raw -Encoding UTF8 -ErrorAction Stop
            [xml]$xmlDoc = $xmlRaw
            $firstSsid = $xmlDoc.WLANProfile.SSIDConfig.SSID | Select-Object -First 1
            $ssidName = if ($firstSsid -and $firstSsid.name) { [string]$firstSsid.name } else { "" }
            if ([string]::IsNullOrWhiteSpace($ssidName)) {
                $ssidName = [string]$xmlDoc.WLANProfile.name
            }
            if ([string]::IsNullOrWhiteSpace($ssidName)) { continue }

            $secNode = $xmlDoc.WLANProfile.MSM.security
            $auth = if ($secNode -and $secNode.authEncryption.authentication) { [string]$secNode.authEncryption.authentication } else { "Desconocida" }
            $cifrado = if ($secNode -and $secNode.authEncryption.encryption) { [string]$secNode.authEncryption.encryption } else { "Ninguno" }
            $useOneX = ($secNode -and [string]$secNode.authEncryption.useOneX -eq "true")
            $sharedKey = if ($secNode) { $secNode.sharedKey } else { $null }

            $clave = if ($auth -match '^(?i)open$') {
                "[RED ABIERTA / SIN CLAVE]"
            } elseif ($useOneX -or ($auth -match '^(?i)WPA[23]?$' -and -not $sharedKey)) {
                "[ENTERPRISE / 802.1X]"
            } elseif ($sharedKey -and [string]$sharedKey.protected -eq "false" -and -not [string]::IsNullOrEmpty([string]$sharedKey.keyMaterial)) {
                [string]$sharedKey.keyMaterial
            } elseif ($sharedKey -and [string]$sharedKey.protected -eq "true") {
                if ($isAdmin) { "[PROTEGIDA / NO EXPORTABLE]" } else { "[PROTEGIDA - REQUIERE ADMINISTRADOR]" }
            } elseif (-not $isAdmin) {
                "[REQUIERE ADMINISTRADOR]"
            } else {
                "[NO DISPONIBLE]"
            }

            $estadoPerfil = if ($ssidActivo -and $ssidName -eq $ssidActivo) { "[CONECTADA]" } else { "[GUARDADA]" }
            $botin += [PSCustomObject]@{
                "Estado"           = $estadoPerfil
                "Red Wi-Fi (SSID)" = $ssidName
                "Seguridad"        = $auth
                "Cifrado"          = $cifrado
                "Contrasena"       = $clave
            }
        } catch {
            Write-Verbose "No se pudo parsear perfil XML '$($xf.Name)': $($_.Exception.Message)"
        }
    }
} catch {
    Write-Verbose "Fallo exportacion XML de perfiles Wi-Fi: $($_.Exception.Message)"
} finally {
    if (Test-Path -LiteralPath $tmpWifi) {
        Remove-Item -LiteralPath $tmpWifi -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# Fallback si no hubo XML (p.ej. directiva que impide exportacion)
if ($botin.Count -eq 0) {
    $perfilesRaw = (& netsh.exe wlan show profiles 2>$null) -join "`n"
    foreach ($linea in ($perfilesRaw -split "`r?`n")) {
        if ($linea -match '(?:Perfil de todos los usuarios|All User Profile)\s*:\s*(.+)$') {
            $red = $matches[1].Trim()
            if ([string]::IsNullOrWhiteSpace($red)) { continue }
            $estadoPerfil = if ($ssidActivo -and $red -eq $ssidActivo) { "[CONECTADA]" } else { "[GUARDADA]" }
            $botin += [PSCustomObject]@{
                "Estado"           = $estadoPerfil
                "Red Wi-Fi (SSID)" = $red
                "Seguridad"        = "N/D (exportacion bloqueada)"
                "Cifrado"          = "N/D"
                "Contrasena"       = if ($isAdmin) { "[NO EXPORTABLE]" } else { "[REQUIERE ADMINISTRADOR]" }
            }
        }
    }
}

if ($botin.Count -eq 0) {
    Write-Host "  No se encontraron perfiles Wi-Fi almacenados en este equipo." -ForegroundColor DarkYellow
    Write-Host ""
    Exit-WifiAudit -ExitCode 0 -Status "OK" -Data @{ wifiPresent = $true; connected = [bool]$ssidActivo; profileCount = 0 }
}

Write-Host "  Total de redes registradas en la boveda: $($botin.Count)" -ForegroundColor Cyan
Write-Host ""
$botin | Format-Table -AutoSize

# 5. EXPORTACION TACTICA
Write-Host "------------------------------------------------------------------------------" -ForegroundColor Cyan
$exportar = if ($isUnattended) { "N" } else { Read-Host "Deseas exportar este inventario al Escritorio? (S/N)" }

if ($exportar -match '^[sSyY]') {
    $rutaDestino = Join-Path (Get-DesktopFolderSafe) "Reporte_WiFi_LaPlaga.txt"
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
Exit-WifiAudit -ExitCode 0 -Status "OK" -Data @{
    wifiPresent  = $true
    connected    = [bool]$ssidActivo
    profileCount = $botin.Count
}
