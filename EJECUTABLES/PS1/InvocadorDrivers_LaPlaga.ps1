<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: InvocadorDrivers_LaPlaga.ps1
  PROPÓSITO: Detección forense de drivers faltantes, errores PnP (Código 28/43/10),
             búsqueda e instalación desatendida de drivers oficiales WHQL vía
             Microsoft Catalog, inyección de paquetes .INF locales y GPU dedicada.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios de nigromante a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

function Mostrar-Banner {
    Clear-Host
    Write-Host ""
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host "     ⚡ LA PLAGA: INVOCADOR Y AUDITOR UNIVERSAL DE DRIVERS ⚡        " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host "   Detecta dispositivos sin controlador, errores de bus PnP, busca   " -ForegroundColor DarkGray
    Write-Host "   drivers oficiales WHQL en Microsoft Catalog e inyecta paquetes INF." -ForegroundColor DarkGray
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
}

function Obtener-DiagnosticoDrivers {
    Write-Host "`n [*] Escaneando árbol de dispositivos y controladores..." -ForegroundColor Cyan
    
    # 1. Dispositivos con errores o sin driver (ConfigManagerErrorCode != 0)
    $dispositivosConProblemas = Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | 
                               Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne $null }
    
    # 2. Controladores de video básicos genéricos (Microsoft Basic Display Adapter)
    $gpus = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue
    $gpusGenericas = $gpus | Where-Object { 
        $_.Name -match "Microsoft Basic Display Adapter|Controlador de pantalla básico de Microsoft|VGA estándar" -or
        $_.InstalledDisplayDrivers -match "basicdisplay" 
    }

    # 3. Dispositivos USB y Periféricos
    $perifericos = Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue |
                   Where-Object { ($_.PNPClass -in @("Printer", "PrintQueue", "Image", "Bluetooth", "Net", "Media")) -and $_.ConfigManagerErrorCode -ne 0 }

    return @{
        ConProblemas  = $dispositivosConProblemas
        GpusGenericas = $gpusGenericas
        TodasGpus     = $gpus
    }
}

function Traducir-CodigoError ($code) {
    switch ($code) {
        1  { "No configurado (Código 1)" }
        10 { "Dispositivo no puede iniciar (Código 10)" }
        14 { "Requiere reinicio del sistema (Código 14)" }
        18 { "Reinstalar controlador (Código 18)" }
        22 { "Dispositivo deshabilitado (Código 22)" }
        24 { "Fallo o no presente (Código 24)" }
        28 { "SIN CONTROLADOR INSTALADO (Código 28)" }
        31 { "Controlador no funciona bien (Código 31)" }
        43 { "Detenido por problemas en driver/firmware (Código 43)" }
        default { "Advertencia de hardware (Código $code)" }
    }
}

function Buscar-DriversMicrosoftCatalog {
    Write-Host "`n ====================================================================" -ForegroundColor Cyan
    Write-Host "    🌐 CONSULTANDO CATÁLOGO OFICIAL WHQL DE MICROSOFT UPDATE...     " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host " Conectando al orquestador de Microsoft para localizar drivers compatibles..." -ForegroundColor DarkGray
    
    try {
        # Inicializar sesión COM de Windows Update
        $updateSession = New-Object -ComObject Microsoft.Update.Session
        $updateSearcher = $updateSession.CreateUpdateSearcher()
        $updateSearcher.ServerSelection = 2 # Windows Update Catalog oficial

        Write-Host " [*] Buscando actualizaciones de tipo 'Driver' pendientes..." -ForegroundColor Cyan
        $searchResult = $updateSearcher.Search("IsInstalled=0 and Type='Driver'")
        $driversEncontrados = $searchResult.Updates

        if ($driversEncontrados.Count -eq 0) {
            Write-Host "`n [OK] No se hallaron drivers pendientes en el catálogo de Microsoft." -ForegroundColor Green
            Write-Host "      Windows considera que los controladores actuales están al día o no requieren parches." -ForegroundColor DarkGray
            return $null
        }

        Write-Host "`n [!] ¡Se encontraron $($driversEncontrados.Count) controladores disponibles en Microsoft!:" -ForegroundColor Yellow
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
        
        $listaDrivers = @()
        for ($i = 0; $i -lt $driversEncontrados.Count; $i++) {
            $d = $driversEncontrados.Item($i)
            $listaDrivers += $d
            $tamMB = [math]::Round($d.MaxDownloadSize / 1MB, 2)
            Write-Host "   [$($i + 1)] $($d.Title)" -ForegroundColor White
            Write-Host "       Tamaño aprox: $tamMB MB | Requisito: $(if ($d.InstallationBehavior.RebootBehavior -ne 0) { 'Requiere Reinicio' } else { 'No requiere reinicio' })" -ForegroundColor DarkCyan
        }
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

        Write-Host "`n Opciones de instalación:" -ForegroundColor Yellow
        Write-Host "   [T] ⚡ Descargar e Instalar TODOS los drivers encontrados ahora mismo" -ForegroundColor Green
        Write-Host "   [N] Elegir el número de un driver específico" -ForegroundColor Cyan
        Write-Host "   [C] Cancelar y volver al menú principal" -ForegroundColor DarkGray

        $eleccion = Read-Host "`n Ingrese su opción (T / Número / C)"

        $driversAInstalar = New-Object -ComObject Microsoft.Update.UpdateColl

        if ($eleccion -match '^[tT]$') {
            for ($i = 0; $i -lt $driversEncontrados.Count; $i++) {
                $driversAInstalar.Add($driversEncontrados.Item($i)) | Out-Null
            }
        } elseif ($eleccion -match '^\d+$') {
            $num = [int]$eleccion - 1
            if ($num -ge 0 -and $num -lt $driversEncontrados.Count) {
                $driversAInstalar.Add($driversEncontrados.Item($num)) | Out-Null
            } else {
                Write-Host " [-] Selección inválida." -ForegroundColor Red
                return $null
            }
        } else {
            return $null
        }

        if ($driversAInstalar.Count -gt 0) {
            Write-Host "`n [1/2] 📥 Descargando $($driversAInstalar.Count) controlador(es)..." -ForegroundColor Cyan
            $downloader = $updateSession.CreateUpdateDownloader()
            $downloader.Updates = $driversAInstalar
            $downloadResult = $downloader.Download()

            Write-Host " [OK] Descarga completada con código: $($downloadResult.ResultCode)" -ForegroundColor Green

            Write-Host "`n [2/2] ⚙️ Inyectando e instalando en el sistema..." -ForegroundColor Cyan
            $installer = $updateSession.CreateUpdateInstaller()
            $installer.Updates = $driversAInstalar
            $installResult = $installer.Install()

            Write-Host "`n ====================================================================" -ForegroundColor Green
            Write-Host "     ✅ RESULTADO DE LA INSTALACIÓN DE CONTROLADORES                 " -ForegroundColor White
            Write-Host " ====================================================================" -ForegroundColor Green
            Write-Host " Código de Resultado: $($installResult.ResultCode) (2 = Éxito Total)" -ForegroundColor White
            if ($installResult.RebootRequired) {
                Write-Host " [!] ADVERTENCIA: Uno o más drivers requieren reiniciar el equipo para activarse." -ForegroundColor Yellow
            } else {
                Write-Host " [OK] Controladores instalados y enlazados sin necesidad de reinicio." -ForegroundColor Green
            }
        }
    } catch {
        Write-Host " [-] Error durante la consulta de Microsoft Catalog: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Inyectar-DriversLocales {
    Write-Host "`n ====================================================================" -ForegroundColor Cyan
    Write-Host "      📂 INSTALACIÓN MASIVA DE DRIVERS LOCALES (.INF / USB)          " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host " Instala carpetas completas de controladores extraídos en formato .inf" -ForegroundColor DarkGray
    Write-Host " (Ideal para paquetes de drivers en tu USB o descargados del OEM).   " -ForegroundColor DarkGray
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

    # Buscar si hay carpetas 'Drivers' en USBs conectados
    $usbDrivers = @()
    $volumes = Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter }
    foreach ($v in $volumes) {
        $rutaD = Join-Path $v.DriveLetter "Drivers"
        if (Test-Path -LiteralPath $rutaD) {
            $usbDrivers += $rutaD
        }
    }

    if ($usbDrivers.Count -gt 0) {
        Write-Host "`n Carpetas 'Drivers' detectadas automáticamente en tus unidades:" -ForegroundColor Yellow
        foreach ($ud in $usbDrivers) {
            Write-Host "  -> $ud" -ForegroundColor Cyan
        }
    }

    $rutaDrivers = Read-Host "`n Ingrese la ruta de la carpeta con los drivers (ej. D:\Drivers o E:\Laptops\Asus)"
    if ([string]::IsNullOrWhiteSpace($rutaDrivers)) {
        if ($usbDrivers.Count -gt 0) {
            $rutaDrivers = $usbDrivers[0]
        } else {
            Write-Host " [-] No se ingresó ninguna ruta." -ForegroundColor Red
            return
        }
    }

    if (-not (Test-Path -LiteralPath $rutaDrivers)) {
        Write-Host " [-] La ruta '$rutaDrivers' no existe." -ForegroundColor Red
        return
    }

    Write-Host "`n [*] Analizando e inyectando archivos .INF recursivamente con PnPUtil..." -ForegroundColor Cyan
    $pnputilProc = Start-Process pnputil.exe -ArgumentList "/add-driver `"$rutaDrivers\*.inf`" /subdirs /install" -Wait -NoNewWindow -PassThru
    
    if ($pnputilProc.ExitCode -eq 0) {
        Write-Host " [OK] ¡Todos los paquetes de drivers compatibles fueron integrados e instalados!" -ForegroundColor Green
    } else {
        Write-Host " [!] PnPUtil finalizó con código $($pnputilProc.ExitCode). Verifique los dispositivos en Administrador de Dispositivos." -ForegroundColor Yellow
    }
}

function Gestionar-DriverGrafico ($gpus) {
    Write-Host "`n ====================================================================" -ForegroundColor Cyan
    Write-Host "           🎮 DETECCIÓN Y GESTIÓN DE DRIVERS DE VIDEO                " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan

    foreach ($g in $gpus) {
        Write-Host " • Adaptador detectado: $($g.Name)" -ForegroundColor White
        Write-Host "   Versión actual: $($g.DriverVersion) | Fecha: $($g.DriverDate)" -ForegroundColor DarkGray
    }

    $hayNvidia = $gpus | Where-Object { $_.Name -match "NVIDIA|GeForce|Quadro|RTX|GTX" }
    $hayAmd    = $gpus | Where-Object { $_.Name -match "AMD|Radeon|ATI" }
    $hayIntel  = $gpus | Where-Object { $_.Name -match "Intel.*(HD|UHD|Iris|Arc)" }

    Write-Host "`n Opciones oficiales de descarga/instalación para este hardware:" -ForegroundColor Yellow

    if ($hayNvidia) {
        Write-Host "   [1] 🟢 NVIDIA: Instalar / Descargar software y driver oficial" -ForegroundColor Green
    }
    if ($hayAmd) {
        Write-Host "   [2] 🔴 AMD: Instalar AMD Software Adrenalin Edition" -ForegroundColor Red
    }
    if ($hayIntel) {
        Write-Host "   [3] 🔵 INTEL: Instalar Intel Driver & Support Assistant" -ForegroundColor Cyan
    }
    Write-Host "   [4] 🌐 Abrir web oficial de descargas del fabricante" -ForegroundColor White
    Write-Host "   [0] Volver" -ForegroundColor DarkGray

    $opGpu = Read-Host "`n Seleccione una opción"
    switch ($opGpu) {
        "1" {
            Write-Host " [*] Buscando aplicación NVIDIA vía Winget..." -ForegroundColor Cyan
            winget install --id Nvidia.GeForceExperience -e --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Host " [!] Abriendo portal oficial de drivers NVIDIA..." -ForegroundColor Yellow
                Start-Process "https://www.nvidia.com/Download/index.aspx"
            }
        }
        "2" {
            Write-Host " [*] Buscando AMD Software vía Winget..." -ForegroundColor Cyan
            winget install --id AMD.RadeonSoftware -e --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Host " [!] Abriendo portal oficial de drivers AMD..." -ForegroundColor Yellow
                Start-Process "https://www.amd.com/es/support"
            }
        }
        "3" {
            Write-Host " [*] Buscando Intel Driver Assistant vía Winget..." -ForegroundColor Cyan
            winget install --id Intel.DriverAndSupportAssistant -e --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Host " [!] Abriendo portal oficial de Intel..." -ForegroundColor Yellow
                Start-Process "https://www.intel.la/content/www/xl/es/support/detect.html"
            }
        }
        "4" {
            if ($hayNvidia) { Start-Process "https://www.nvidia.com/Download/index.aspx" }
            elseif ($hayAmd) { Start-Process "https://www.amd.com/es/support" }
            else { Start-Process "https://www.intel.la/content/www/xl/es/support/detect.html" }
        }
    }
}

# Bucle Principal de la Herramienta
$salir = $false
while (-not $salir) {
    Mostrar-Banner
    $diag = Obtener-DiagnosticoDrivers
    
    # 1. Resumen de estado de salud de controladores
    Write-Host "`n Estado de Controladores del Equipo:" -ForegroundColor Yellow
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

    if ($diag.GpusGenericas.Count -gt 0) {
        Write-Host " ⚠️ ALERTA: Se detectó Adaptador Gráfico BÁSICO / GENÉRICO:" -ForegroundColor Red
        foreach ($bg in $diag.GpusGenericas) {
            Write-Host "    -> $($bg.Name) (Requiere driver oficial para aceleración 3D y resolución nativa)" -ForegroundColor Yellow
        }
    }

    if ($diag.ConProblemas.Count -gt 0) {
        Write-Host " ⚠️ DISPOSITIVOS CON FALLO O SIN CONTROLADOR DETECTADOS ($($diag.ConProblemas.Count)):" -ForegroundColor Red
        for ($i = 0; $i -lt $diag.ConProblemas.Count; $i++) {
            $dev = $diag.ConProblemas[$i]
            $errDesc = Traducir-CodigoError $dev.ConfigManagerErrorCode
            Write-Host "   [$($i + 1)] $($dev.Name)" -ForegroundColor White
            Write-Host "       Estado  : $errDesc" -ForegroundColor Yellow
            Write-Host "       Clase   : $($dev.PNPClass) | ID: $($dev.DeviceID)" -ForegroundColor DarkGray
        }
    } else {
        Write-Host " ✅ No hay dispositivos con código de error amarillo en el bus PnP." -ForegroundColor Green
    }
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

    # Menú de Acciones Técnicas
    Write-Host "`n Arsenal de Resolución de Drivers:" -ForegroundColor Yellow
    Write-Host "   [1] 🌐 Buscar e Instalar Drivers Oficiales en Microsoft Catalog (WHQL)" -ForegroundColor Green
    Write-Host "   [2] 🔄 Re-escanear Bus PnP de Hardware (Forzar detección de Windows)" -ForegroundColor Cyan
    Write-Host "   [3] 📂 Instalar Masivamente desde Carpeta Local / USB (.INF recursivo)" -ForegroundColor Cyan
    Write-Host "   [4] 🎮 Gestionar Driver Gráfico Dedicado (NVIDIA / AMD / Intel)" -ForegroundColor Yellow
    Write-Host "   [5] 🔍 Investigar Hardware ID en la Web (Para dispositivos desconocidos)" -ForegroundColor White
    Write-Host "   [6] 🖥️ Abrir Administrador de Dispositivos de Windows (devmgmt.msc)" -ForegroundColor DarkCyan
    Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray

    $opcion = Read-Host "`n Ingrese el número de la opción deseada"

    switch ($opcion) {
        "1" {
            Buscar-DriversMicrosoftCatalog
            pause
        }
        "2" {
            Write-Host "`n [*] Forzando re-escaneo del bus PnP con pnputil..." -ForegroundColor Cyan
            & pnputil.exe /scan-devices
            Write-Host " [OK] Bus de hardware actualizado. Verificando cambios..." -ForegroundColor Green
            Start-Sleep -Seconds 1
            pause
        }
        "3" {
            Inyectar-DriversLocales
            pause
        }
        "4" {
            Gestionar-DriverGrafico $diag.TodasGpus
            pause
        }
        "5" {
            if ($diag.ConProblemas.Count -gt 0) {
                Write-Host "`n Dispositivos con problemas:" -ForegroundColor Yellow
                for ($i = 0; $i -lt $diag.ConProblemas.Count; $i++) {
                    Write-Host "  [$($i + 1)] $($diag.ConProblemas[$i].Name)" -ForegroundColor Cyan
                }
                $sel = Read-Host "`n Elija el número a investigar en Microsoft Catalog"
                if ($sel -match '^\d+$') {
                    $sIdx = [int]$sel - 1
                    if ($sIdx -ge 0 -and $sIdx -lt $diag.ConProblemas.Count) {
                        $targetDev = $diag.ConProblemas[$sIdx]
                        # Extraer VEN y DEV
                        if ($targetDev.DeviceID -match "(VEN_[0-9A-Fa-f]{4}&DEV_[0-9A-Fa-f]{4})") {
                            $hwQuery = $matches[1] -replace '&', ' '
                            $url = "https://www.catalog.update.microsoft.com/Search.aspx?q=$hwQuery"
                            Write-Host " [OK] Abriendo catálogo oficial con consulta: $hwQuery" -ForegroundColor Green
                            Start-Process $url
                        } else {
                            $query = [System.Uri]::EscapeDataString($targetDev.Name)
                            Start-Process "https://www.catalog.update.microsoft.com/Search.aspx?q=$query"
                        }
                    }
                }
            } else {
                Write-Host "`n [OK] No hay dispositivos con error para investigar." -ForegroundColor Green
            }
            pause
        }
        "6" {
            Start-Process "devmgmt.msc"
        }
        "0" {
            $salir = $true
        }
        default {
            Write-Host " [-] Opción no válida." -ForegroundColor Red
            pause
        }
    }
}

Write-Host "`n Cerrando Invocador de Drivers de La Plaga..." -ForegroundColor DarkGray
Start-Sleep -Milliseconds 500
