param(
    [switch]$BackupOem
)

# ==============================================================================
# PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TECNICO "LA PLAGA"
# HERRAMIENTA: InvocadorDrivers_LaPlaga.ps1
# PROPOSITO: Deteccion forense de drivers faltantes, errores PnP (Codigo 28/43/10),
#            busqueda e instalacion desatendida de drivers oficiales WHQL via
#            Microsoft Catalog, inyeccion de paquetes .INF locales y GPU dedicada.
# AUTOR: La Plaga / SoftTech Solutions
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA // INVOCADOR DE DRIVERS"
} else {
    try {
        if ([System.Console]::Title) {
            [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            [Console]::InputEncoding = [System.Text.Encoding]::UTF8
            $OutputEncoding = [System.Text.Encoding]::UTF8
        }
    } catch {
        Write-Verbose "No se pudo configurar UTF-8 de consola: $($_.Exception.Message)"
    }
}

$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if ($BackupOem) {
    if (-not $isAdmin) {
        $selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
            $okAdmin = Assert-SoftTechAdmin -ScriptPath $selfPath -PassThruArgs @("-BackupOem")
            if (-not $okAdmin) { exit 2 }
        } else {
            Write-Host " [ERROR] Se requieren privilegios de Administrador para exportar controladores OEM con DISM." -ForegroundColor Red
            exit 2
        }
    }
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "   SOFTTECH SOVEREIGN // EXPORTADOR DE CONTROLADORES OEM (DISM KERNEL)        " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    $safeHost = ($env:COMPUTERNAME -replace '[^A-Za-z0-9_-]', '_')
    $dst = Join-Path "$env:SystemDrive\" "SoftTech_Drivers_Backup_$safeHost"
    Write-Host " Destino: $dst" -ForegroundColor Yellow
    if (-not (Test-Path -LiteralPath $dst)) {
        New-Item -ItemType Directory -Path $dst -Force | Out-Null
    }
    Write-Host " [*] Exportando controladores instalados en este equipo..." -ForegroundColor Green
    & dism.exe /online /export-driver /destination:"$dst"
    $dismExit = $LASTEXITCODE
    if ($dismExit -eq 0) {
        Write-Host "`n [OK] Operacion completada. Drivers respaldados en: $dst" -ForegroundColor Green
        if ($env:SOFTTECH_UNATTENDED -ne "1") {
            Start-Process "explorer.exe" -ArgumentList "`"$dst`""
        }
    } else {
        Write-Host "`n [AVISO] DISM retorno codigo $dismExit." -ForegroundColor Yellow
    }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "espejo_drivers" -ExitCode $dismExit -Status $(if ($dismExit -eq 0) { "OK" } else { "ERROR" }) -Data @{ destination = $dst }
    }
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "Presiona Enter para cerrar esta consola..."
    } elseif ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected) {
        [void](Read-Host "Presiona Enter para cerrar esta consola...")
    }
    exit $dismExit
}

if (-not $isAdmin) {
    Write-Host " [AVISO]: Ejecutando con permisos estandar. El escaneo de dispositivos y busqueda de drivers operara con normalidad." -ForegroundColor DarkYellow
}

function Mostrar-Banner {
    Clear-Host
    Write-Host ""
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host "     [#] LA PLAGA: INVOCADOR Y AUDITOR UNIVERSAL DE DRIVERS [#]       " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host "   Detecta dispositivos sin controlador, errores de bus PnP, busca   " -ForegroundColor DarkGray
    Write-Host "   drivers oficiales WHQL en Microsoft Catalog e inyecta paquetes INF." -ForegroundColor DarkGray
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
}

function Obtener-DiagnosticoDrivers {
    Write-Host "`n [*] Escaneando arbol de dispositivos y controladores..." -ForegroundColor Cyan
    
    # 1. Dispositivos con errores o sin driver (ConfigManagerErrorCode != 0)
    $dispositivosConProblemas = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | 
                               Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne $null })
    
    # 2. Controladores de video basicos genericos (Microsoft Basic Display Adapter)
    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    $gpusGenericas = @($gpus | Where-Object { 
        $_.Name -match "Microsoft Basic Display Adapter|Controlador de pantalla basico de Microsoft|VGA estandar" -or
        $_.InstalledDisplayDrivers -match "basicdisplay" 
    })

    # 3. Dispositivos USB y Perifericos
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
        1  { "No configurado (Codigo 1)" }
        10 { "Dispositivo no puede iniciar (Codigo 10)" }
        14 { "Requiere reinicio del sistema (Codigo 14)" }
        18 { "Reinstalar controlador (Codigo 18)" }
        22 { "Dispositivo deshabilitado (Codigo 22)" }
        24 { "Fallo o no presente (Codigo 24)" }
        28 { "SIN CONTROLADOR INSTALADO (Codigo 28)" }
        31 { "Controlador no funciona bien (Codigo 31)" }
        43 { "Detenido por problemas en driver/firmware (Codigo 43)" }
        default { "Advertencia de hardware (Codigo $code)" }
    }
}

function Buscar-DriversMicrosoftCatalog {
    Write-Host "`n ====================================================================" -ForegroundColor Cyan
    Write-Host "    [*] CONSULTANDO CATALOGO OFICIAL WHQL DE MICROSOFT UPDATE...     " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host " Conectando al orquestador de Microsoft para localizar drivers compatibles..." -ForegroundColor DarkGray
    
    try {
        $updateSession = New-Object -ComObject Microsoft.Update.Session
        $updateSearcher = $updateSession.CreateUpdateSearcher()
        $updateSearcher.ServerSelection = 2
        
        Write-Host " [*] Buscando actualizaciones de tipo 'Driver' pendientes..." -ForegroundColor Cyan
        $searchResult = $updateSearcher.Search("IsInstalled=0 and Type='Driver'")
        $driversEncontrados = $searchResult.Updates

        if ($driversEncontrados.Count -eq 0) {
            Write-Host "`n [OK] No se hallaron drivers pendientes en el catalogo de Microsoft." -ForegroundColor Green
            Write-Host "      Windows considera que los controladores actuales estan al dia o no requieren parches." -ForegroundColor DarkGray
            return $null
        }

        Write-Host "`n [!] Se encontraron $($driversEncontrados.Count) controladores disponibles en Microsoft!:" -ForegroundColor Yellow
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
        
        $listaDrivers = @()
        for ($i = 0; $i -lt $driversEncontrados.Count; $i++) {
            $d = $driversEncontrados.Item($i)
            $listaDrivers += $d
            $tamMB = [math]::Round($d.MaxDownloadSize / 1MB, 2)
            Write-Host "   [$($i + 1)] $($d.Title)" -ForegroundColor White
            Write-Host "       Tamano aprox: $tamMB MB | Requisito: $(if ($d.InstallationBehavior.RebootBehavior -ne 0) { 'Requiere Reinicio' } else { 'No requiere reinicio' })" -ForegroundColor DarkCyan
        }
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

        Write-Host "`n Opciones de instalacion:" -ForegroundColor Yellow
        Write-Host "   [T] Descargar e Instalar TODOS los drivers encontrados ahora mismo" -ForegroundColor Green
        Write-Host "   [N] Elegir el numero de un driver especifico" -ForegroundColor Cyan
        Write-Host "   [C] Cancelar y volver al menu principal" -ForegroundColor DarkGray

        $eleccion = Read-Host "`n Ingrese su opcion (T / Numero / C)"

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
                Write-Host " [-] Seleccion invalida." -ForegroundColor Red
                return $null
            }
        } else {
            return $null
        }

        if ($driversAInstalar.Count -gt 0) {
            Write-Host "`n [1/2] Descargando $($driversAInstalar.Count) controlador(es)..." -ForegroundColor Cyan
            $downloader = $updateSession.CreateUpdateDownloader()
            $downloader.Updates = $driversAInstalar
            $downloadResult = $downloader.Download()

            Write-Host " [OK] Descarga completada con codigo: $($downloadResult.ResultCode)" -ForegroundColor Green

            Write-Host "`n [2/2] Inyectando e instalando en el sistema..." -ForegroundColor Cyan
            $installer = $updateSession.CreateUpdateInstaller()
            $installer.Updates = $driversAInstalar
            $installResult = $installer.Install()

            Write-Host "`n ====================================================================" -ForegroundColor Green
            Write-Host "     [OK] RESULTADO DE LA INSTALACION DE CONTROLADORES               " -ForegroundColor White
            Write-Host " ====================================================================" -ForegroundColor Green
            Write-Host " Codigo de Resultado: $($installResult.ResultCode) (2 = Exito Total)" -ForegroundColor White
            if ($installResult.RebootRequired) {
                Write-Host " [!] ADVERTENCIA: Uno o mas drivers requieren reiniciar el equipo para activarse." -ForegroundColor Yellow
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
    Write-Host "      [+] INSTALACION MASIVA DE DRIVERS LOCALES (.INF / USB)          " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host " Instala carpetas completas de controladores extraidos en formato .inf" -ForegroundColor DarkGray
    Write-Host " (Ideal para paquetes de drivers en tu USB o descargados del OEM).   " -ForegroundColor DarkGray
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

    $usbDrivers = @()
    $volumes = Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter }
    foreach ($v in $volumes) {
        $rutaD = Join-Path $v.DriveLetter "Drivers"
        if (Test-Path -LiteralPath $rutaD) {
            $usbDrivers += $rutaD
        }
    }

    if ($usbDrivers.Count -gt 0) {
        Write-Host "`n Carpetas 'Drivers' detectadas automaticamente en tus unidades:" -ForegroundColor Yellow
        foreach ($ud in $usbDrivers) {
            Write-Host "  -> $ud" -ForegroundColor Cyan
        }
    }

    $rutaDrivers = Read-Host "`n Ingrese la ruta de la carpeta con los drivers (ej. D:\Drivers o E:\Laptops\Asus)"
    if ([string]::IsNullOrWhiteSpace($rutaDrivers)) {
        if ($usbDrivers.Count -gt 0) {
            $rutaDrivers = $usbDrivers[0]
        } else {
            Write-Host " [-] No se ingreso ninguna ruta." -ForegroundColor Red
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
        Write-Host " [OK] Todos los paquetes de drivers compatibles fueron integrados e instalados!" -ForegroundColor Green
    } else {
        Write-Host " [!] PnPUtil finalizo con codigo $($pnputilProc.ExitCode). Verifique los dispositivos en Administrador de Dispositivos." -ForegroundColor Yellow
    }
}

function Gestionar-DriverGrafico ($gpus) {
    Write-Host "`n ====================================================================" -ForegroundColor Cyan
    Write-Host "           [+] DETECCION Y GESTION DE DRIVERS DE VIDEO                " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan

    foreach ($g in $gpus) {
        Write-Host " * Adaptador detectado: $($g.Name)" -ForegroundColor White
        Write-Host "   Version actual: $($g.DriverVersion) | Fecha: $($g.DriverDate)" -ForegroundColor DarkGray
    }

    $hayNvidia = $gpus | Where-Object { $_.Name -match "NVIDIA|GeForce|Quadro|RTX|GTX" }
    $hayAmd    = $gpus | Where-Object { $_.Name -match "AMD|Radeon|ATI" }
    $hayIntel  = $gpus | Where-Object { $_.Name -match "Intel.*(HD|UHD|Iris|Arc)" }

    Write-Host "`n Opciones oficiales de descarga/instalacion para este hardware:" -ForegroundColor Yellow

    if ($hayNvidia) {
        Write-Host "   [1] NVIDIA: Instalar / Descargar software y driver oficial" -ForegroundColor Green
    }
    if ($hayAmd) {
        Write-Host "   [2] AMD: Instalar AMD Software Adrenalin Edition" -ForegroundColor Red
    }
    if ($hayIntel) {
        Write-Host "   [3] INTEL: Instalar Intel Driver & Support Assistant" -ForegroundColor Cyan
    }
    Write-Host "   [4] Abrir web oficial de descargas del fabricante" -ForegroundColor White
    Write-Host "   [0] Volver" -ForegroundColor DarkGray

    $opGpu = Read-Host "`n Seleccione una opcion"
    switch ($opGpu) {
        "1" {
            Write-Host " [*] Buscando aplicacion NVIDIA via Winget..." -ForegroundColor Cyan
            winget install --id Nvidia.GeForceExperience -e --source winget --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Host " [!] Abriendo portal oficial de drivers NVIDIA..." -ForegroundColor Yellow
                Start-Process "https://www.nvidia.com/Download/index.aspx"
            }
        }
        "2" {
            Write-Host " [*] Buscando AMD Software via Winget..." -ForegroundColor Cyan
            winget install --id AMD.RadeonSoftware -e --source winget --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Host " [!] Abriendo portal oficial de drivers AMD..." -ForegroundColor Yellow
                Start-Process "https://www.amd.com/es/support"
            }
        }
        "3" {
            Write-Host " [*] Buscando Intel Driver Assistant via Winget..." -ForegroundColor Cyan
            winget install --id Intel.DriverAndSupportAssistant -e --source winget --accept-package-agreements --accept-source-agreements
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
        Write-Host " [ALERTA]: Se detecto Adaptador Grafico BASICO / GENERICO:" -ForegroundColor Red
        foreach ($bg in $diag.GpusGenericas) {
            Write-Host "    -> $($bg.Name) (Requiere driver oficial para aceleracion 3D y resolucion nativa)" -ForegroundColor Yellow
        }
    }

    if ($diag.ConProblemas.Count -gt 0) {
        Write-Host " [ALERTA]: DISPOSITIVOS CON FALLO O SIN CONTROLADOR DETECTADOS ($($diag.ConProblemas.Count)):" -ForegroundColor Red
        for ($i = 0; $i -lt $diag.ConProblemas.Count; $i++) {
            $dev = $diag.ConProblemas[$i]
            $errDesc = Traducir-CodigoError $dev.ConfigManagerErrorCode
            Write-Host "   [$($i + 1)] $($dev.Name)" -ForegroundColor White
            Write-Host "       Estado  : $errDesc" -ForegroundColor Yellow
            Write-Host "       Clase   : $($dev.PNPClass) | ID: $($dev.DeviceID)" -ForegroundColor DarkGray
        }
    } else {
        Write-Host " [OK] No hay dispositivos con codigo de error amarillo en el bus PnP." -ForegroundColor Green
    }
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

    # Menu de Acciones Tecnicas
    Write-Host "`n Arsenal de Resolucion de Drivers:" -ForegroundColor Yellow
    Write-Host "   [1] Buscar e Instalar Drivers Oficiales en Microsoft Catalog (WHQL)" -ForegroundColor Green
    Write-Host "   [2] Re-escanear Bus PnP de Hardware (Forzar deteccion de Windows)" -ForegroundColor Cyan
    Write-Host "   [3] Instalar Masivamente desde Carpeta Local / USB (.INF recursivo)" -ForegroundColor Cyan
    Write-Host "   [4] Gestionar Driver Grafico Dedicado (NVIDIA / AMD / Intel)" -ForegroundColor Yellow
    Write-Host "   [5] Investigar Hardware ID en la Web (Para dispositivos desconocidos)" -ForegroundColor White
    Write-Host "   [6] Abrir Administrador de Dispositivos de Windows (devmgmt.msc)" -ForegroundColor DarkCyan
    Write-Host "   [7] Exportar Respaldo Completo de Drivers OEM (DISM al Escritorio)" -ForegroundColor Magenta
    Write-Host "   [0] Salir" -ForegroundColor DarkGray

    $opcion = Read-Host "`n Ingrese el numero de la opcion deseada"

    switch ($opcion) {
        "1" {
            Buscar-DriversMicrosoftCatalog
            Write-Host ""
            Read-Host "Presiona Enter para continuar..."
        }
        "2" {
            Write-Host "`n [*] Forzando re-escaneo del bus PnP con pnputil..." -ForegroundColor Cyan
            & pnputil.exe /scan-devices
            Write-Host " [OK] Bus de hardware actualizado. Verificando cambios..." -ForegroundColor Green
            Start-Sleep -Seconds 1
            Read-Host "Presiona Enter para continuar..."
        }
        "3" {
            Inyectar-DriversLocales
            Read-Host "Presiona Enter para continuar..."
        }
        "4" {
            Gestionar-DriverGrafico $diag.TodasGpus
            Read-Host "Presiona Enter para continuar..."
        }
        "5" {
            if ($diag.ConProblemas.Count -gt 0) {
                Write-Host "`n Dispositivos con problemas:" -ForegroundColor Yellow
                for ($i = 0; $i -lt $diag.ConProblemas.Count; $i++) {
                    Write-Host "  [$($i + 1)] $($diag.ConProblemas[$i].Name)" -ForegroundColor Cyan
                }
                $sel = Read-Host "`n Elija el numero a investigar en Microsoft Catalog"
                if ($sel -match '^\d+$') {
                    $sIdx = [int]$sel - 1
                    if ($sIdx -ge 0 -and $sIdx -lt $diag.ConProblemas.Count) {
                        $targetDev = $diag.ConProblemas[$sIdx]
                        if ($targetDev.DeviceID -match "(VEN_[0-9A-Fa-f]{4}&DEV_[0-9A-Fa-f]{4})") {
                            $hwQuery = $matches[1] -replace '&', ' '
                            $url = "https://www.catalog.update.microsoft.com/Search.aspx?q=$hwQuery"
                            Write-Host " [OK] Abriendo catalogo oficial con consulta: $hwQuery" -ForegroundColor Green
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
            Read-Host "Presiona Enter para continuar..."
        }
        "6" {
            Start-Process "devmgmt.msc"
        }
        "7" {
            $destDir = Join-Path ([Environment]::GetFolderPath("Desktop")) "SoftTech_Drivers_Backup_$(Get-Date -Format 'yyyyMMdd_HHmm')"
            if (-not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
            Write-Host "`n [*] Exportando controladores de terceros OEM via DISM en: $destDir..." -ForegroundColor Cyan
            & dism.exe /online /export-driver /destination:"$destDir"
            if ($LASTEXITCODE -eq 0) {
                Write-Host " [OK] Respaldo de Drivers OEM completado en Escritorio." -ForegroundColor Green
            } else {
                Write-Host " [AVISO] DISM retorno codigo $LASTEXITCODE." -ForegroundColor Yellow
            }
            Read-Host "Presiona Enter para continuar..."
        }
        "0" {
            $salir = $true
        }
        default {
            Write-Host " [-] Opcion no valida." -ForegroundColor Red
            Read-Host "Presiona Enter para continuar..."
        }
    }
}

Write-Host "`n Cerrando Invocador de Drivers de La Plaga..." -ForegroundColor DarkGray
Start-Sleep -Milliseconds 500
