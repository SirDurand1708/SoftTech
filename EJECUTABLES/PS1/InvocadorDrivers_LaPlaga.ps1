param(
    [switch]$BackupOem
)

# ==============================================================================
# PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TECNICO "LA PLAGA"
# HERRAMIENTA: InvocadorDrivers_LaPlaga.ps1
# PROPOSITO: Deteccion forense de drivers faltantes, errores PnP (Codigo 28/43/10),
#            busqueda e instalacion de drivers oficiales WHQL via Microsoft
#            Catalog, inyeccion de paquetes .INF locales y GPU dedicada.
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
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LA PLAGA // INVOCADOR DE DRIVERS" }
    } catch {
        Write-Verbose "No se pudo configurar UTF-8 de consola: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }

$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Request-AdminElevationInteractive {
    param([string[]]$ExtraArgs = @())
    if ($isAdmin) { return $true }
    if ($isUnattended) {
        Write-Warning "Se requieren privilegios de Administrador para esta operacion."
        return $false
    }
    $ans = Read-Host " Esta accion requiere privilegios de Administrador. ¿Elevar ahora? (S/N)"
    if ($ans -match '^(?i)(?:s|si|sí|y|yes)$') {
        if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
            return [bool](Assert-SoftTechAdmin -ScriptPath $selfPath -PassThruArgs $ExtraArgs)
        }
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $argList = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") + $ExtraArgs
            $pElev = Start-Process -FilePath $hostExe -ArgumentList $argList -Verb RunAs -Wait -PassThru
            exit $(if ($pElev) { $pElev.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
        }
    }
    return $false
}

function Wait-DriverPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "Presiona Enter para continuar..."
    } elseif (-not $isUnattended) {
        [void](Read-Host "Presiona Enter para continuar...")
    }
}

if ($BackupOem) {
    if (-not $isAdmin) {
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
    $dst = Join-Path "$sysDrive\" "SoftTech_Drivers_Backup_${safeHost}_$([guid]::NewGuid().ToString('N').Substring(0, 8))"
    Write-Host " Destino: $dst" -ForegroundColor Yellow
    if (-not (Test-Path -LiteralPath $dst)) {
        New-Item -ItemType Directory -Path $dst -Force | Out-Null
    } else {
        $dstItem = Get-Item -LiteralPath $dst -Force
        if (($dstItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            Write-Host " [ERROR] La ruta destino es un enlace/junction no seguro. Operacion abortada." -ForegroundColor Red
            exit 1
        }
    }
    $dismExe = Join-Path $env:SystemRoot "System32\dism.exe"
    Write-Host " [*] Exportando controladores instalados en este equipo..." -ForegroundColor Green
    & $dismExe /online /export-driver /destination:"$dst"
    $dismExit = $LASTEXITCODE
    if ($dismExit -eq 0) {
        Write-Host "`n [OK] Operacion completada. Drivers respaldados en: $dst" -ForegroundColor Green
        if (-not $isUnattended) {
            Start-Process "explorer.exe" -ArgumentList "`"$dst`""
        }
    } else {
        Write-Host "`n [AVISO] DISM retorno codigo $dismExit." -ForegroundColor Yellow
    }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "espejo_drivers" -ExitCode $dismExit -Status $(if ($dismExit -eq 0) { "OK" } else { "ERROR" }) -Data @{ destination = $dst }
    }
    Wait-DriverPause
    exit $dismExit
}

if (-not $isAdmin) {
    Write-Host " [AVISO]: Ejecutando con permisos estandar. La instalacion de drivers y exportacion DISM requeriran elevacion." -ForegroundColor DarkYellow
}

function Mostrar-Banner {
    if (-not $isUnattended) { Clear-Host }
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

    $dispositivosConProblemas = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue |
        Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $null -ne $_.ConfigManagerErrorCode })

    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    $gpusGenericas = @($gpus | Where-Object {
        $_.Name -match "Microsoft Basic Display Adapter|Controlador de pantalla b.sico de Microsoft|VGA est.ndar" -or
        $_.InstalledDisplayDrivers -match "basicdisplay"
    })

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
            return
        }

        Write-Host "`n [!] Se encontraron $($driversEncontrados.Count) controladores disponibles en Microsoft!:" -ForegroundColor Yellow
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

        for ($i = 0; $i -lt $driversEncontrados.Count; $i++) {
            $d = $driversEncontrados.Item($i)
            $tamMB = [math]::Round($d.MaxDownloadSize / 1MB, 2)
            Write-Host "   [$($i + 1)] $($d.Title)" -ForegroundColor White
            Write-Host "       Tamano aprox: $tamMB MB | Requisito: $(if ($d.InstallationBehavior.RebootBehavior -ne 0) { 'Requiere Reinicio' } else { 'No requiere reinicio' })" -ForegroundColor DarkCyan
        }
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray

        if (-not (Request-AdminElevationInteractive)) {
            return
        }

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
                return
            }
        } else {
            return
        }

        if ($driversAInstalar.Count -gt 0) {
            Write-Host "`n [1/2] Descargando $($driversAInstalar.Count) controlador(es)..." -ForegroundColor Cyan
            $downloader = $updateSession.CreateUpdateDownloader()
            $downloader.Updates = $driversAInstalar
            $downloadResult = $downloader.Download()

            if ($downloadResult.ResultCode -notin @(2, 3)) {
                Write-Host " [-] La descarga fallo con codigo $($downloadResult.ResultCode). Instalacion cancelada." -ForegroundColor Red
                return
            }
            Write-Host " [OK] Descarga completada con codigo: $($downloadResult.ResultCode)" -ForegroundColor Green

            Write-Host "`n [2/2] Inyectando e instalando en el sistema..." -ForegroundColor Cyan
            $installer = $updateSession.CreateUpdateInstaller()
            $installer.Updates = $driversAInstalar
            $installResult = $installer.Install()

            $resOk = ($installResult.ResultCode -in @(2, 3))
            Write-Host "`n ====================================================================" -ForegroundColor $(if ($resOk) { "Green" } else { "Red" })
            Write-Host "     $(if ($resOk) { '[OK]' } else { '[ERROR]' }) RESULTADO DE LA INSTALACION DE CONTROLADORES" -ForegroundColor White
            Write-Host " ====================================================================" -ForegroundColor $(if ($resOk) { "Green" } else { "Red" })
            Write-Host " Codigo de Resultado: $($installResult.ResultCode) (2 = Exito Total, 3 = Parcial)" -ForegroundColor White
            if ($installResult.RebootRequired) {
                Write-Host " [!] ADVERTENCIA: Uno o mas drivers requieren reiniciar el equipo para activarse." -ForegroundColor Yellow
            } elseif ($resOk) {
                Write-Host " [OK] Controladores instalados y enlazados sin necesidad de reinicio." -ForegroundColor Green
            } else {
                Write-Host " [-] La instalacion fallo o fue abortada." -ForegroundColor Red
            }
        }
    } catch {
        Write-Host " [-] Error durante la consulta de Microsoft Catalog: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Inyectar-DriversLocales {
    if (-not (Request-AdminElevationInteractive)) { return }

    Write-Host "`n ====================================================================" -ForegroundColor Cyan
    Write-Host "      [+] INSTALACION MASIVA DE DRIVERS LOCALES (.INF / USB)          " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host " Instala carpetas completas de controladores extraidos en formato .inf" -ForegroundColor DarkGray
    Write-Host " (Ideal para paquetes de drivers en tu USB o descargados del OEM).   " -ForegroundColor DarkGray
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

    $usbDrivers = @()
    $volumes = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })
    foreach ($v in $volumes) {
        $drvRoot = "$($v.DriveLetter.TrimEnd('\'))\"
        $rutaD = Join-Path $drvRoot "Drivers"
        if (Test-Path -LiteralPath $rutaD -PathType Container) {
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

    $rutaDrivers = $rutaDrivers.Trim().Trim('"')
    if ($rutaDrivers -notmatch '^[A-Za-z]:\\$') {
        $rutaDrivers = $rutaDrivers.TrimEnd('\')
    }
    if ([string]::IsNullOrWhiteSpace($rutaDrivers) -or -not (Test-Path -LiteralPath $rutaDrivers -PathType Container)) {
        Write-Host " [-] La ruta '$rutaDrivers' no existe o no es una carpeta valida." -ForegroundColor Red
        return
    }

    $infFiles = @(Get-ChildItem -LiteralPath $rutaDrivers -Filter "*.inf" -Recurse -File -ErrorAction SilentlyContinue)
    if ($infFiles.Count -eq 0) {
        Write-Host " [-] No se encontraron archivos .INF dentro de '$rutaDrivers'." -ForegroundColor Yellow
        return
    }

    $confInf = Read-Host " Se detectaron $($infFiles.Count) archivo(s) .INF en '$rutaDrivers'. ¿Confirmas inyectarlos con PnPUtil? (S/N)"
    if ($confInf -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
        Write-Host " [i] Inyeccion cancelada." -ForegroundColor DarkGray
        return
    }

    $infPattern = Join-Path $rutaDrivers "*.inf"
    $pnpUtilExe = Join-Path $env:SystemRoot "System32\pnputil.exe"
    Write-Host "`n [*] Analizando e inyectando archivos .INF recursivamente con PnPUtil..." -ForegroundColor Cyan
    $pnputilProc = Start-Process -FilePath $pnpUtilExe -ArgumentList @("/add-driver", "`"$infPattern`"", "/subdirs", "/install") -Wait -NoNewWindow -PassThru
    $rc = if ($pnputilProc) { $pnputilProc.ExitCode } else { -1 }

    if ($rc -eq 0) {
        Write-Host " [OK] Todos los paquetes de drivers compatibles fueron integrados e instalados!" -ForegroundColor Green
    } elseif ($rc -eq 3010) {
        Write-Host " [OK] Drivers integrados; se requiere REINICIAR Windows (codigo 3010)." -ForegroundColor Yellow
    } else {
        Write-Host " [!] PnPUtil finalizo con codigo $rc. Verifique los dispositivos en Administrador de Dispositivos." -ForegroundColor Yellow
    }
}

function Invoke-VendorWingetOrPortal {
    param(
        [Parameter(Mandatory = $true)][string]$WingetId,
        [Parameter(Mandatory = $true)][string]$PortalUrl,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $wgCmd = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($wgCmd) {
        Write-Host " [*] Buscando $Label via Winget (--source winget)..." -ForegroundColor Cyan
        & $wgCmd.Source install --id $WingetId -e --source winget --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 3010) {
            Write-Host " [OK] $Label instalado (codigo $LASTEXITCODE)." -ForegroundColor Green
            return
        }
        Write-Host " [!] Winget retorno codigo $LASTEXITCODE. Abriendo portal oficial..." -ForegroundColor Yellow
    } else {
        Write-Host " [!] Winget no esta disponible en este equipo. Abriendo portal oficial..." -ForegroundColor Yellow
    }
    Start-Process $PortalUrl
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
    if ($hayNvidia) { Write-Host "   [1] NVIDIA: Instalar / Descargar software y driver oficial" -ForegroundColor Green }
    if ($hayAmd)    { Write-Host "   [2] AMD: Instalar AMD Software Adrenalin Edition" -ForegroundColor Red }
    if ($hayIntel)  { Write-Host "   [3] INTEL: Instalar Intel Driver & Support Assistant" -ForegroundColor Cyan }
    Write-Host "   [4] Abrir web oficial de descargas del fabricante" -ForegroundColor White
    Write-Host "   [0] Volver" -ForegroundColor DarkGray

    $opGpu = Read-Host "`n Seleccione una opcion"
    switch ($opGpu) {
        "1" { Invoke-VendorWingetOrPortal -WingetId "Nvidia.GeForceExperience" -PortalUrl "https://www.nvidia.com/Download/index.aspx" -Label "NVIDIA App/GeForce" }
        "2" { Invoke-VendorWingetOrPortal -WingetId "AMD.RadeonSoftware" -PortalUrl "https://www.amd.com/es/support" -Label "AMD Software Adrenalin" }
        "3" { Invoke-VendorWingetOrPortal -WingetId "Intel.IntelDriverAndSupportAssistant" -PortalUrl "https://www.intel.la/content/www/xl/es/support/detect.html" -Label "Intel Driver & Support Assistant" }
        "4" {
            if ($hayNvidia) { Start-Process "https://www.nvidia.com/Download/index.aspx" }
            elseif ($hayAmd) { Start-Process "https://www.amd.com/es/support" }
            else { Start-Process "https://www.intel.la/content/www/xl/es/support/detect.html" }
        }
    }
}

# Modo desatendido (sin -BackupOem): solo diagnostico de lectura
if ($isUnattended) {
    Mostrar-Banner
    $diag = Obtener-DiagnosticoDrivers
    Write-Host " [INFO] Dispositivos con fallo PnP : $($diag.ConProblemas.Count)" -ForegroundColor Yellow
    Write-Host " [INFO] GPUs basicas/genericas     : $($diag.GpusGenericas.Count)" -ForegroundColor Yellow
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "InvocadorDrivers_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
            problemDevices = $diag.ConProblemas.Count
            genericGpus    = $diag.GpusGenericas.Count
            totalGpus      = $diag.TodasGpus.Count
        }
    }
    exit 0
}

# Bucle Principal de la Herramienta
$salir = $false
while (-not $salir) {
    Mostrar-Banner
    $diag = Obtener-DiagnosticoDrivers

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
            Wait-DriverPause
        }
        "2" {
            if (Request-AdminElevationInteractive) {
                $pnpUtilExe = Join-Path $env:SystemRoot "System32\pnputil.exe"
                Write-Host "`n [*] Forzando re-escaneo del bus PnP con pnputil..." -ForegroundColor Cyan
                & $pnpUtilExe /scan-devices
                if ($LASTEXITCODE -eq 0) {
                    Write-Host " [OK] Bus de hardware actualizado." -ForegroundColor Green
                } else {
                    Write-Host " [AVISO] pnputil retorno codigo $LASTEXITCODE." -ForegroundColor Yellow
                }
            }
            Wait-DriverPause
        }
        "3" {
            Inyectar-DriversLocales
            Wait-DriverPause
        }
        "4" {
            Gestionar-DriverGrafico $diag.TodasGpus
            Wait-DriverPause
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
                        $rawQuery = if ($targetDev.DeviceID -match "((?:VEN|VID)_[0-9A-Fa-f]{4}&(?:DEV|PID)_[0-9A-Fa-f]{4})") {
                            $matches[1] -replace '&', ' '
                        } else {
                            [string]$targetDev.Name
                        }
                        if ([string]::IsNullOrWhiteSpace($rawQuery)) {
                            Write-Host " [-] El dispositivo no tiene Hardware ID ni nombre valido para buscar." -ForegroundColor Yellow
                        } else {
                            $encQuery = [System.Uri]::EscapeDataString($rawQuery)
                            $url = "https://www.catalog.update.microsoft.com/Search.aspx?q=$encQuery"
                            Write-Host " [OK] Catalogo oficial: $url" -ForegroundColor Green
                            Start-Process $url
                        }
                    }
                }
            } else {
                Write-Host "`n [OK] No hay dispositivos con error para investigar." -ForegroundColor Green
            }
            Wait-DriverPause
        }
        "6" {
            Start-Process "devmgmt.msc"
        }
        "7" {
            if (Request-AdminElevationInteractive) {
                $desktopDir = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
                    Get-SoftTechFolder -Name "Desktop"
                } else {
                    [Environment]::GetFolderPath("Desktop")
                }
                $destDir = Join-Path $desktopDir "SoftTech_Drivers_Backup_$(Get-Date -Format 'yyyyMMdd_HHmm')"
                if (-not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
                $dismExe = Join-Path $env:SystemRoot "System32\dism.exe"
                Write-Host "`n [*] Exportando controladores de terceros OEM via DISM en: $destDir..." -ForegroundColor Cyan
                & $dismExe /online /export-driver /destination:"$destDir"
                if ($LASTEXITCODE -eq 0) {
                    Write-Host " [OK] Respaldo de Drivers OEM completado en Escritorio." -ForegroundColor Green
                } else {
                    Write-Host " [AVISO] DISM retorno codigo $LASTEXITCODE." -ForegroundColor Yellow
                }
            }
            Wait-DriverPause
        }
        "0" {
            $salir = $true
        }
        default {
            Write-Host " [-] Opcion no valida." -ForegroundColor Red
            Wait-DriverPause
        }
    }
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "InvocadorDrivers_LaPlaga" -ExitCode 0 -Status "OK" -Data @{}
}
Write-Host "`n Cerrando Invocador de Drivers de La Plaga..." -ForegroundColor DarkGray
Start-Sleep -Milliseconds 300
exit 0
