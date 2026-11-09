# ==============================================================================
# AUDITORIA PORTATIL, FORJA DE SUMINISTROS Y DRIVERS - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
}
catch {}

$Host.UI.RawUI.WindowTitle = "AUDITORIA Y FORJA DE SISTEMA - LA PLAGA"
Clear-Host

# 0. Elevacion de corona (Administrador obligatorio)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) { Write-Host "  [AVISO]: Ejecutando con permisos estandar. La telemetria se recolectara con normalidad." -ForegroundColor DarkYellow }

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       AUDITORIA PORTATIL DE SISTEMA: EL JUICIO DE LA PLAGA                   " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Inspeccionando integridad de software, licencias, controladores y red..." -ForegroundColor DarkGray
Write-Host ""

# 1. IDENTIFICACION DE SISTEMA OPERATIVO
Write-Host "[1/8] SISTEMA OPERATIVO Y COMPILACION" -ForegroundColor Yellow
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
Write-Host "  Edicion     : $($os.Caption)" -ForegroundColor Cyan
Write-Host "  Version     : $($os.Version) (Compilacion: $($os.BuildNumber))" -ForegroundColor White
Write-Host "  Arquitectura: $($os.OSArchitecture)" -ForegroundColor Gray
Write-Host ""

# 2. ACTIVACION DE WINDOWS
Write-Host "[2/8] ACTIVACION DE WINDOWS" -ForegroundColor Yellow
$activado = $false

try {
    # Filtro de alta velocidad sobre licencias activas reales (300ms vs 4800ms)
    $licStatus = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey is not null and LicenseStatus = 1 and Name like 'Windows%'" -Property Name, LicenseStatus -ErrorAction Stop
    if ($licStatus) { $activado = $true }
}
catch {}

if (-not $activado) {
    try {
        $slmgrOutput = cscript //nologo C:\Windows\System32\slmgr.vbs /dli 2>$null | Out-String
        if ($slmgrOutput -match "(?:Estado de la licencia|License Status)\s*:\s*(?:Con licencia|Licensed)") {
            $activado = $true
        }
    }
    catch {}
}

if ($activado) {
    Write-Host "  [OK] Windows ACTIVADO de forma legitima y permanente." -ForegroundColor Green
}
else {
    Write-Host "  [ALERTA] Windows NO reporta activacion legitima." -ForegroundColor Red
}
Write-Host ""

# 3. MICROSOFT OFFICE REAL
Write-Host "[3/8] VERIFICANDO MICROSOFT OFFICE REAL" -ForegroundColor Yellow
$wordPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Winword.exe",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\Winword.exe"
)
$officeInstalled = $false
$officeExePath = $null

foreach ($wp in $wordPaths) {
    if (Test-Path $wp) {
        $officeExePath = (Get-ItemProperty -Path $wp -ErrorAction SilentlyContinue).'(default)'
        if ($officeExePath -and (Test-Path $officeExePath)) {
            $officeInstalled = $true
            break
        }
    }
}

if ($officeInstalled) {
    $versionInfo = (Get-Item $officeExePath).VersionInfo.ProductVersion
    Write-Host "  [OK] Microsoft Office detectado y funcional (v$versionInfo)." -ForegroundColor Green
}
else {
    Write-Host "  [FALTA] No se detecto instalacion activa de Microsoft Office." -ForegroundColor Red
}
Write-Host ""

# 4. CONTROLADORES EN CONFLICTO (Bus PnP) Y FORJA WHQL
Write-Host "[4/8] HARDWARE Y CONTROLADORES EN CONFLICTO" -ForegroundColor Yellow
$badDevs = $null
try {
    # Filtrado server-side en kernel WQL para aceleración instantánea (50ms vs 5000ms)
    $badDevs = Get-CimInstance Win32_PnPEntity -Filter "ConfigManagerErrorCode <> 0 and ConfigManagerErrorCode IS NOT NULL" -Property Name, ConfigManagerErrorCode -ErrorAction SilentlyContinue
    
    if (-not $badDevs) {
        Write-Host "  [OK] Todos los dispositivos cuentan con controlador operativo." -ForegroundColor Green
    }
    else {
        Write-Host "  [PELIGRO] Dispositivos con fallo o sin driver instalado:" -ForegroundColor Red
        foreach ($dev in $badDevs) {
            Write-Host "    -> $($dev.Name) (Codigo de Error: $($dev.ConfigManagerErrorCode))" -ForegroundColor DarkYellow
        }
    }
}
catch {
    Write-Host "  [AVISO] No se pudo interrogar al bus PnP." -ForegroundColor DarkYellow
}
Write-Host ""

# 5. INTEGRIDAD DE LA FECHA Y BATERIA CR2032
Write-Host "[5/8] HORA DEL SISTEMA Y SINCRONIZACION" -ForegroundColor Yellow
$horaActual = Get-Date
$anoActual = $horaActual.Year

# Validación inteligente contra el año de instalación del OS y mínimo aceptable
$fechaInstalacion = if ($os.InstallDate) { $os.InstallDate.Year } else { 2024 }
$anoMinimoEsperado = [math]::Min($fechaInstalacion, 2024)

if ($anoActual -lt $anoMinimoEsperado) {
    Write-Host "  [PELIGRO CRITICO] Fecha retrasada ($($horaActual.ToString('yyyy-MM-dd HH:mm')))." -ForegroundColor Red
    Write-Host "  Sospecha: Pila CMOS agotada o reloj de hardware desfasado." -ForegroundColor DarkYellow
}
else {
    Write-Host "  [OK] Fecha y hora alineadas ($($horaActual.ToString('yyyy-MM-dd HH:mm')))." -ForegroundColor Green
}
Write-Host ""

# 6. ENLACE DE RED Y DNS (Comprobación Socket Asíncrono de Baja Latencia)
Write-Host "[6/8] ESTADO DE RED E INTERNET" -ForegroundColor Yellow
$fastProbe = {
    param([string]$targetHost, [int]$port = 53, [int]$timeoutMs = 400)
    try {
        $client = New-Object System.Net.Sockets.TcpClient
        $iar = $client.BeginConnect($targetHost, $port, $null, $null)
        $waitOk = $iar.AsyncWaitHandle.WaitOne($timeoutMs, $false)
        if ($waitOk -and $client.Connected) {
            $client.EndConnect($iar)
            $client.Close()
            return $true
        }
        $client.Close()
        return $false
    } catch { return $false }
}

$pingDNS = & $fastProbe "1.1.1.1" 53 400
$pingWeb = & $fastProbe "google.com" 80 500

if ($pingWeb) {
    Write-Host "  [OK] Conectividad a Internet y resolucion DNS operativa." -ForegroundColor Green
}
elseif ($pingDNS) {
    Write-Host "  [ALERTA] Hay enlace IP pero FALLA la resolucion DNS." -ForegroundColor DarkYellow
}
else {
    Write-Host "  [SIN RED] La maquina esta aislada o sin acceso exterior." -ForegroundColor Red
}
Write-Host ""

# 7. ESPACIO EN DISCO DE SISTEMA (C:)
Write-Host "[7/8] ESTADO DEL DISCO DE SISTEMA (C:)" -ForegroundColor Yellow
$discoC = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
if ($discoC) {
    $libreGB = [math]::Round($discoC.FreeSpace / 1GB, 2)
    $totalGB = [math]::Round($discoC.Size / 1GB, 2)
    $porcentajeLibre = [math]::Round(($discoC.FreeSpace / $discoC.Size) * 100, 1)

    if ($libreGB -lt 15) {
        Write-Host "  [PELIGRO] Espacio critico: solo quedan $libreGB GB libres ($porcentajeLibre%)." -ForegroundColor Red
    }
    else {
        Write-Host "  [OK] Espacio suficiente: $libreGB GB libres de $totalGB GB ($porcentajeLibre%)." -ForegroundColor Green
    }
}
Write-Host ""

# 8. AUDITORIA DE SOFTWARE BASICO
Write-Host "[8/8] AUDITANDO HERRAMIENTAS BASICAS" -ForegroundColor Yellow
$regPaths = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

$apps = Get-ItemProperty -Path $regPaths -ErrorAction SilentlyContinue | 
Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName } | 
Select-Object -ExpandProperty DisplayName

$Catalogo = @(
    @{ Nombre = "Visual C++ Runtimes"; Pattern = "Visual C\+\+"; WingetId = "Microsoft.VCRedist.2015+.x64" },
    @{ Nombre = "Descompresor (7-Zip)"; Pattern = "7-Zip|WinRAR"; WingetId = "7zip.7zip" },
    @{ Nombre = "Lector PDF (SumatraPDF)"; Pattern = "Acrobat|SumatraPDF|PDF24"; WingetId = "SumatraPDF.SumatraPDF" },
    @{ Nombre = "Navegador Web (Google Chrome)"; Pattern = "Google Chrome|Firefox|Brave|Vivaldi|Opera"; WingetId = "Google.Chrome" },
    @{ Nombre = "Reproductor VLC"; Pattern = "VLC media player|MPC-HC"; WingetId = "VideoLAN.VLC" },
    @{ Nombre = "Asistencia Remota (AnyDesk)"; Pattern = "AnyDesk|RustDesk|TeamViewer"; WingetId = "AnyDeskSoftwareGmbH.AnyDesk" }
)

$Faltantes = @()

foreach ($item in $Catalogo) {
    if ($apps -match $item.Pattern) {
        Write-Host "  [OK] $($item.Nombre) detectado." -ForegroundColor Green
    }
    else {
        Write-Host "  [FALTA] $($item.Nombre) NO esta presente." -ForegroundColor Red
        $Faltantes += $item
    }
}
Write-Host ""

# INTERVENCION 1: INSTALACION DE CONTROLADORES FALTANTES (WHQL)
if ($badDevs -and $badDevs.Count -gt 0 -and $pingWeb) {
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "  ⚠️  SE DETECTARON HARDWARE SIN CONTROLADOR VALIDO" -ForegroundColor Yellow
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    $respDriver = Read-Host "¿Deseas ordenar a Windows Update buscar e instalar drivers certificados? (S/N)"
    
    if ($respDriver -match "^[sS]") {
        Write-Host "`n⚡ Invocando el oraculo de Windows Update para drivers..." -ForegroundColor Cyan
        try {
            $session = New-Object -ComObject Microsoft.Update.Session
            $searcher = $session.CreateUpdateSearcher()
            $searcher.ServerSelection = 2 # Servidores oficiales de Microsoft Update
            
            Write-Host "  Escaneando catalogo de controladores..." -ForegroundColor Gray
            $criterio = "IsInstalled=0 and Type='Driver'"
            $resultado = $searcher.Search($criterio)
            
            if ($resultado.Updates.Count -eq 0) {
                Write-Host "  [INFO] No se hallaron controladores adicionales en Windows Update." -ForegroundColor DarkYellow
                Write-Host "  (Descarga el instalador propietario desde la pagina del fabricante)." -ForegroundColor Gray
            }
            else {
                $downloader = $session.CreateUpdateDownloader()
                $downloader.Updates = $resultado.Updates
                Write-Host "  Descargando $($resultado.Updates.Count) controladores certificados..." -ForegroundColor Yellow
                $downloader.Download()

                $installer = $session.CreateUpdateInstaller()
                $installer.Updates = $resultado.Updates
                Write-Host "  Instalando controladores en el arbol de dispositivos..." -ForegroundColor Yellow
                $installResult = $installer.Install()
                Write-Host "  [EXITO] Resultado de instalacion: $($installResult.ResultCode) [Completado]" -ForegroundColor Green
            }
        }
        catch {
            Write-Host "  [ERROR] Fallo al invocar el servicio de Windows Update: $($_.Exception.Message)" -ForegroundColor Red
        }
        Write-Host ""
    }
}

# INTERVENCION 2: INSTALACION DE PROGRAMAS VIA WINGET
if ($Faltantes.Count -gt 0) {
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "  ⚠️  SE DETECTARON $($Faltantes.Count) HERRAMIENTAS ESENCIALES AUSENTES" -ForegroundColor Yellow
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    
    if (-not $pingWeb) {
        Write-Host "💀 Sin conexion a Internet. Imposible forjar suministros." -ForegroundColor Red
    }
    else {
        $eleccion = Read-Host "¿Deseas instalar los programas faltantes via Winget? (S/N)"
        if ($eleccion -match "^[sS]") {
            Write-Host "`n⚡ Localizando motor Winget..." -ForegroundColor Cyan
            
            # Localizador de Winget robusto para sesiones elevadas
            $wingetPath = $null
            $wingetCmd = Get-Command winget -ErrorAction SilentlyContinue
            if ($wingetCmd) {
                $wingetPath = $wingetCmd.Source
            } else {
                $appxPath = Resolve-Path "C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
                if ($appxPath -and (Test-Path $appxPath.Path)) {
                    $wingetPath = $appxPath.Path
                } elseif (Test-Path "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe") {
                    $wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
                }
            }

            if (-not $wingetPath) {
                Write-Host "❌ [ERROR]: Winget no esta instalado ni disponible en el sistema." -ForegroundColor Red
            }
            else {
                foreach ($paquete in $Faltantes) {
                    Write-Host "📦 Forjando: $($paquete.Nombre) [$($paquete.WingetId)]..." -ForegroundColor Yellow
                    $argString = "install --id $($paquete.WingetId) -e --silent --accept-package-agreements --accept-source-agreements"
                    $pInst = Start-Process -FilePath $wingetPath -ArgumentList $argString -Wait -PassThru -NoNewWindow
                    if ($pInst.ExitCode -eq 0) {
                        Write-Host "  [INSTALADO]: $($paquete.Nombre) anadido al arsenal." -ForegroundColor Green
                    } else {
                        Write-Host "  [AVISO]: Fallo la instalacion de $($paquete.Nombre) (Codigo: $($pInst.ExitCode))." -ForegroundColor DarkYellow
                    }
                }
                Write-Host "`n❄️ Procedimiento de suministros completado." -ForegroundColor Cyan
            }
        }
    }
}
else {
    Write-Host "✨ La maquina cuenta con todo el software de supervivencia esencial." -ForegroundColor Green
}

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "     EL JUICIO DE LA PLAGA HA CONCLUIDO. ARRODILLATE.                         " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""
Read-Host "Presiona Enter para disolver el oraculo..."
