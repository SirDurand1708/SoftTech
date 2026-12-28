# ==============================================================================
# AUDITORIA PORTATIL, FORJA DE SUMINISTROS Y DRIVERS - REINO DE LA PLAGA
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "AUDITORIA Y FORJA DE SISTEMA - LA PLAGA"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "AUDITORIA Y FORJA DE SISTEMA - LA PLAGA" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
$sysDriveRoot = "$sysDrive\"
$slmgrPath = Join-Path $env:SystemRoot "System32\slmgr.vbs"

$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $isAdmin -and -not $isUnattended) {
    $selfScript = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
    if ($selfScript) {
        if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
            [void](Assert-SoftTechAdmin -ScriptPath $selfScript)
        } else {
            try {
                Write-Host "  [UAC] Solicitando privilegios de Administrador para forja completa..." -ForegroundColor Yellow
                $hostExe = (Get-Process -Id $PID).Path
                $pElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfScript`"") -Verb RunAs -Wait -PassThru
                exit $(if ($pElev) { $pElev.ExitCode } else { 2 })
            } catch {
                Write-Verbose "Elevacion cancelada: $($_.Exception.Message)"
            }
        }
    }
}

if (-not $isUnattended) { Clear-Host }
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
    $licStatus = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey is not null and LicenseStatus = 1 and ApplicationID = '55c92734-d682-4d71-98e3-d6ec3f16059f'" -Property Name, LicenseStatus -ErrorAction Stop
    if ($licStatus) { $activado = $true }
} catch {
    Write-Verbose "Consulta CIM licencia fallo: $($_.Exception.Message)"
}

if (-not $activado -and (Test-Path -LiteralPath $slmgrPath)) {
    try {
        $slmgrOutput = & cscript.exe //nologo "$slmgrPath" /dli 2>$null | Out-String
        if ($slmgrOutput -match "(?:Estado de la licencia|License Status)\s*:\s*(?:Con licencia|Licensed)") {
            $activado = $true
        }
    } catch {
        Write-Verbose "Consulta slmgr fallo: $($_.Exception.Message)"
    }
}

if ($activado) {
    Write-Host "  [OK] Windows ACTIVADO de forma legitima y permanente." -ForegroundColor Green
} else {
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
        if ($officeExePath -and (Test-Path -LiteralPath $officeExePath)) {
            $officeInstalled = $true
            break
        }
    }
}

if ($officeInstalled) {
    $versionInfo = (Get-Item -LiteralPath $officeExePath).VersionInfo.ProductVersion
    Write-Host "  [OK] Microsoft Office detectado y funcional (v$versionInfo)." -ForegroundColor Green
} else {
    Write-Host "  [FALTA] No se detecto instalacion activa de Microsoft Office." -ForegroundColor Red
}
Write-Host ""

# 4. AUDITORIA PROFUNDA DE CONTROLADORES: GRAFICA, PROCESADOR, PERIFERICOS E IMPRESORAS
Write-Host "[4/8] AUDITORIA DE DRIVERS (GRAFICA, CPU/CHIPSET, PERIFERICOS E IMPRESORAS)" -ForegroundColor Yellow

$driverAudit = [PSCustomObject]@{
    HasIssues      = $false
    GenericGpu     = $false
    GpuVendors     = @()
    CpuVendor      = "Unknown"
    BadDevs        = @()
    PrinterIssues  = @()
    SpoolerStopped = $false
    CatalogQueries = @()
}

try {
    # 4A. Grafica (GPU)
    $gpus = @(Get-CimInstance Win32_VideoController -Property Name, DriverVersion, PNPDeviceID, InstalledDisplayDrivers, ConfigManagerErrorCode -ErrorAction SilentlyContinue)
    foreach ($g in $gpus) {
        $isBasicGpu = ($g.Name -match "Microsoft Basic Display Adapter|Controlador de pantalla b.sico de Microsoft|VGA est.ndar") -or ($g.InstalledDisplayDrivers -match "basicdisplay") -or ($null -ne $g.ConfigManagerErrorCode -and $g.ConfigManagerErrorCode -ne 0)
        $vendor = if ($g.PNPDeviceID -match "VEN_10DE") { "NVIDIA" } elseif ($g.PNPDeviceID -match "VEN_1002") { "AMD" } elseif ($g.PNPDeviceID -match "VEN_8086") { "Intel" } else { "Otro" }
        if ($vendor -ne "Otro" -and ($driverAudit.GpuVendors -notcontains $vendor)) { $driverAudit.GpuVendors += $vendor }
        if ($isBasicGpu) {
            $driverAudit.GenericGpu = $true
            $driverAudit.HasIssues = $true
            Write-Host "  [FALTA DRIVER GPU] $($g.Name) ($vendor) - Sin aceleracion oficial!" -ForegroundColor Red
            if ($g.PNPDeviceID -match "(VEN_[0-9A-Fa-f]{4}&DEV_[0-9A-Fa-f]{4})") {
                $driverAudit.CatalogQueries += ($matches[1] -replace '&', ' ')
            }
        } else {
            Write-Host "  [OK] Grafica ($vendor): $($g.Name) (v$($g.DriverVersion))" -ForegroundColor Green
        }
    }

    # 4B. Procesador & Chipset
    $cpuObj = Get-CimInstance Win32_Processor -Property Name, Manufacturer -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cpuObj) {
        $driverAudit.CpuVendor = if ($cpuObj.Manufacturer -match "Intel") { "Intel" } elseif ($cpuObj.Manufacturer -match "AMD") { "AMD" } else { $cpuObj.Manufacturer }
        $cpuNameStr = if ($cpuObj.Name) { $cpuObj.Name.Trim() } else { "Procesador Detectado" }
        Write-Host "  [OK] Procesador ($($driverAudit.CpuVendor)): $cpuNameStr" -ForegroundColor Green
    }

    # 4C. Perifericos y Dispositivos PnP con fallo o sin driver (ErrorCode <> 0)
    $badDevs = @(Get-CimInstance Win32_PnPEntity -Filter "ConfigManagerErrorCode <> 0 and ConfigManagerErrorCode IS NOT NULL" -Property Name, ConfigManagerErrorCode, PNPClass, DeviceID -ErrorAction SilentlyContinue)
    $driverAudit.BadDevs = $badDevs
    if ($badDevs.Count -eq 0) {
        Write-Host "  [OK] Perifericos, Chipset, Audio y Red sin conflictos PnP." -ForegroundColor Green
    } else {
        $driverAudit.HasIssues = $true
        Write-Host "  [PELIGRO] $($badDevs.Count) componente(s)/periferico(s) sin controlador valido:" -ForegroundColor Red
        foreach ($dev in $badDevs) {
            Write-Host "    -> [$($dev.PNPClass)] $($dev.Name) (Error: $($dev.ConfigManagerErrorCode))" -ForegroundColor DarkYellow
            if ($dev.DeviceID -match "((?:VEN|VID)_[0-9A-Fa-f]{4}&(?:DEV|PID)_[0-9A-Fa-f]{4})") {
                $q = $matches[1] -replace '&', ' '
                if ($driverAudit.CatalogQueries -notcontains $q) { $driverAudit.CatalogQueries += $q }
            } elseif ($dev.Name) {
                $driverAudit.CatalogQueries += $dev.Name
            }
        }
    }

    # 4D. Impresoras & Servicio Spooler
    $spoolerSvc = Get-Service -Name "Spooler" -ErrorAction SilentlyContinue
    $printers = @(Get-CimInstance Win32_Printer -Property Name, DriverName, PrinterStatus, WorkOffline, DetectedErrorState -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch "Microsoft Print to PDF|OneNote|Microsoft XPS|Fax" })
    if ($printers.Count -gt 0 -and $spoolerSvc -and $spoolerSvc.Status -ne "Running") {
        $driverAudit.SpoolerStopped = $true
        $driverAudit.HasIssues = $true
        Write-Host "  [ALERTA] Servicio Spooler detenido con $($printers.Count) impresora(s) configurada(s)." -ForegroundColor Red
    }
    $pnpPrinters = @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass = 'Printer' or PNPClass = 'PrintQueue' or PNPClass = 'Image'" -Property Name, ConfigManagerErrorCode, DeviceID -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $null -ne $_.ConfigManagerErrorCode })
    if ($printers.Count -eq 0 -and $pnpPrinters.Count -eq 0) {
        Write-Host "  [INFO] No hay impresoras fisicas conectadas actualmente." -ForegroundColor DarkGray
    } else {
        foreach ($pr in $printers) {
            if ($pr.DetectedErrorState -gt 2 -or $pr.DriverName -match "Generic|Text Only") {
                $driverAudit.PrinterIssues += $pr.Name
                $driverAudit.HasIssues = $true
                Write-Host "  [ALERTA IMPRESORA] $($pr.Name) (Driver: $($pr.DriverName) | EstadoError: $($pr.DetectedErrorState))" -ForegroundColor Yellow
                $driverAudit.CatalogQueries += $pr.Name
            } else {
                Write-Host "  [OK] Impresora: $($pr.Name) [$($pr.DriverName)]" -ForegroundColor Green
            }
        }
        foreach ($pp in $pnpPrinters) {
            $driverAudit.PrinterIssues += $pp.Name
            $driverAudit.HasIssues = $true
            Write-Host "  [FALTA DRIVER IMPRESORA/ESCANER] $($pp.Name) (Error: $($pp.ConfigManagerErrorCode))" -ForegroundColor Red
            if ($pp.Name) { $driverAudit.CatalogQueries += $pp.Name }
        }
    }
} catch {
    Write-Host "  [AVISO] No se pudo completar la auditoria PnP/Impresoras: $($_.Exception.Message)" -ForegroundColor DarkYellow
}
Write-Host ""

# 5. INTEGRIDAD DE LA FECHA Y BATERIA CR2032
Write-Host "[5/8] HORA DEL SISTEMA Y SINCRONIZACION" -ForegroundColor Yellow
$horaActual = Get-Date
$anoActual = $horaActual.Year
$fechaInstalacion = if ($os -and $os.InstallDate) { $os.InstallDate.Year } else { 2024 }
$anoMinimoEsperado = [math]::Min($fechaInstalacion, 2024)

$clockNeedsSync = $false
if ($anoActual -lt $anoMinimoEsperado) {
    $clockNeedsSync = $true
    Write-Host "  [PELIGRO CRITICO] Fecha retrasada ($($horaActual.ToString('yyyy-MM-dd HH:mm')))." -ForegroundColor Red
    Write-Host "  Sospecha: Pila CMOS agotada o reloj de hardware desfasado (afecta SSL/Winget)." -ForegroundColor DarkYellow
} else {
    Write-Host "  [OK] Fecha y hora alineadas ($($horaActual.ToString('yyyy-MM-dd HH:mm')))." -ForegroundColor Green
}
Write-Host ""

# 6. ENLACE DE RED Y DNS (Test-SoftTechWan sin fuga de sockets)
Write-Host "[6/8] ESTADO DE RED E INTERNET" -ForegroundColor Yellow
$pingDNS = $false
$pingWeb = $false
if (Get-Command Test-SoftTechWan -ErrorAction SilentlyContinue) {
    $pingDNS = Test-SoftTechWan -TargetHost "1.1.1.1" -Port 53 -TimeoutMs 500
    $pingWeb = Test-SoftTechWan -TargetHost "google.com" -Port 80 -TimeoutMs 600
}

if ($pingWeb) {
    Write-Host "  [OK] Conectividad a Internet y resolucion DNS operativa." -ForegroundColor Green
} elseif ($pingDNS) {
    Write-Host "  [ALERTA] Hay enlace IP pero FALLA la resolucion DNS." -ForegroundColor DarkYellow
} else {
    Write-Host "  [SIN RED] La maquina esta aislada o sin acceso exterior." -ForegroundColor Red
}
Write-Host ""

# 7. ESPACIO EN DISCO DE SISTEMA
Write-Host "[7/8] ESTADO DEL DISCO DE SISTEMA ($sysDrive)" -ForegroundColor Yellow
$discoSys = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$sysDrive'" -ErrorAction SilentlyContinue
if ($discoSys -and $null -ne $discoSys.Size -and $discoSys.Size -gt 0) {
    $libreRaw = if ($null -ne $discoSys.FreeSpace) { [double]$discoSys.FreeSpace } else { 0.0 }
    $libreGB = [math]::Round($libreRaw / 1GB, 2)
    $totalGB = [math]::Round($discoSys.Size / 1GB, 2)
    $porcentajeLibre = [math]::Round(($libreRaw / $discoSys.Size) * 100, 1)

    if ($libreGB -lt 15) {
        Write-Host "  [PELIGRO] Espacio critico: solo quedan $libreGB GB libres ($porcentajeLibre%)." -ForegroundColor Red
    } else {
        Write-Host "  [OK] Espacio suficiente: $libreGB GB libres de $totalGB GB ($porcentajeLibre%)." -ForegroundColor Green
    }
} else {
    Write-Host "  [AVISO] No se pudo consultar el espacio disponible en $sysDrive." -ForegroundColor DarkYellow
}
Write-Host ""

# 8. AUDITORIA DE SOFTWARE Y DEPENDENCIAS BASICAS
Write-Host "[8/8] AUDITANDO MOTOR WINGET, DEPENDENCIAS Y SOFTWARE BASICO" -ForegroundColor Yellow

function Get-HostArchTag {
    if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64" -or $env:PROCESSOR_ARCHITEW6432 -eq "ARM64") { return "arm64" }
    if ([Environment]::Is64BitOperatingSystem) { return "x64" }
    return "x86"
}

function Find-WingetExecutable {
    $candidates = @()
    $cmd = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { $cmd = Get-Command winget -ErrorAction SilentlyContinue }
    if ($cmd -and $cmd.Source) { $candidates += $cmd.Source }

    $archTag = Get-HostArchTag
    $winAppsRoot = Join-Path $env:ProgramFiles "WindowsApps"
    $appxMatches = Resolve-Path "$winAppsRoot\Microsoft.DesktopAppInstaller_*_${archTag}__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue | Sort-Object Path -Descending
    foreach ($m in $appxMatches) {
        if ($m.Path) { $candidates += $m.Path }
    }
    $aliasPath = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\winget.exe"
    if (Test-Path -LiteralPath $aliasPath) { $candidates += $aliasPath }

    foreach ($cand in ($candidates | Select-Object -Unique)) {
        try {
            $verOut = & $cand --version 2>$null
            if ($LASTEXITCODE -eq 0 -and $verOut) {
                return [PSCustomObject]@{ Path = $cand; Version = ($verOut | Select-Object -First 1).ToString().Trim() }
            }
        } catch {
            Write-Verbose "Candidato winget '$cand' no ejecutable: $($_.Exception.Message)"
        }
    }
    return $null
}

function Set-PrivateTempAcl {
    param([Parameter(Mandatory = $true)][string]$DirPath)
    try {
        $acl = Get-Acl -LiteralPath $DirPath -ErrorAction Stop
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($er in @($acl.Access)) { [void]$acl.RemoveAccessRule($er) }
        foreach ($sid in @([System.Security.Principal.WindowsIdentity]::GetCurrent().User, [System.Security.Principal.SecurityIdentifier]::new("S-1-5-18"), [System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-544"))) {
            $acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($sid, "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"))
        }
        Set-Acl -LiteralPath $DirPath -AclObject $acl -ErrorAction Stop
    } catch { Write-Verbose "ACL temp dir: $($_.Exception.Message)" }
}

function Test-MicrosoftSignedFile {
    param([Parameter(Mandatory = $true)][string]$FilePath)
    $sig = Get-AuthenticodeSignature -FilePath $FilePath -ErrorAction SilentlyContinue
    if (-not $sig -or $sig.Status -ne "Valid" -or -not $sig.SignerCertificate) { return $false }
    return ($sig.SignerCertificate.Subject -match '^CN=Microsoft Corporation,\s')
}

function Test-AllowedDownloadUrl {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string[]]$AllowedHosts
    )
    $uri = $null
    if (-not [System.Uri]::TryCreate($Url, [System.UriKind]::Absolute, [ref]$uri)) { return $false }
    if ($uri.Scheme -ne 'https') { return $false }
    return ($AllowedHosts -contains $uri.Host.ToLowerInvariant())
}

function Install-WingetWithoutStore {
    Write-Host "`n[*] Descargando e instalando Winget de forma autonoma (sin Microsoft Store)..." -ForegroundColor Cyan
    $allowedWingetHosts = @("github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com", "aka.ms", "download.microsoft.com")
    $wgTemp = Join-Path ([System.IO.Path]::GetTempPath()) ("SoftTech_Winget_" + [guid]::NewGuid().ToString("N"))
    try {
        New-Item -ItemType Directory -Path $wgTemp -Force -ErrorAction Stop | Out-Null
        Set-PrivateTempAcl -DirPath $wgTemp
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $headers = @{ "User-Agent" = "SoftTech-Sovereign" }
        $release = Invoke-RestMethod -Uri "https://api.github.com/repos/microsoft/winget-cli/releases/latest" -Headers $headers -TimeoutSec 25 -ErrorAction Stop
        $archTag = Get-HostArchTag

        $depPaths = @()
        $depAsset = $release.assets | Where-Object { $_.name -eq "DesktopAppInstaller_Dependencies.zip" } | Select-Object -First 1
        if ($depAsset -and (Test-AllowedDownloadUrl -Url ([string]$depAsset.browser_download_url) -AllowedHosts $allowedWingetHosts)) {
            $depZip = Join-Path $wgTemp "deps.zip"
            $depDir = Join-Path $wgTemp "deps"
            Write-Host "  -> Descargando dependencias oficiales ($archTag)..." -ForegroundColor Gray
            Invoke-WebRequest -Uri ([string]$depAsset.browser_download_url) -OutFile $depZip -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop
            Expand-Archive -Path $depZip -DestinationPath $depDir -Force
            $depPkgs = Get-ChildItem -Path $depDir -Recurse -Include *.appx, *.msix -ErrorAction SilentlyContinue |
                Where-Object { $_.FullName -match "\\$archTag\\" -or $_.Name -match "_${archTag}_" } |
                Sort-Object { if ($_.Name -match "VCLibs") { 0 } elseif ($_.Name -match "UI\.Xaml") { 1 } else { 2 } }, Name
            foreach ($dp in $depPkgs) {
                if (-not (Test-MicrosoftSignedFile -FilePath $dp.FullName)) {
                    Write-Host "  [AVISO] Dependencia $($dp.Name) omitida por firma Authenticode invalida o no-Microsoft." -ForegroundColor Yellow
                    continue
                }
                $depPaths += $dp.FullName
                try {
                    Add-AppxPackage -Path $dp.FullName -ErrorAction Stop
                } catch {
                    Write-Host "  [INFO] Dependencia $($dp.Name): $($_.Exception.Message)" -ForegroundColor DarkGray
                }
            }
        } else {
            $vcLibsUrl = "https://aka.ms/Microsoft.VCLibs.${archTag}.14.00.Desktop.appx"
            $vcLibsPath = Join-Path $wgTemp "VCLibs.appx"
            try {
                Invoke-WebRequest -Uri $vcLibsUrl -OutFile $vcLibsPath -UseBasicParsing -TimeoutSec 45 -ErrorAction Stop
                if (-not (Test-MicrosoftSignedFile -FilePath $vcLibsPath)) {
                    throw "Firma digital invalida en fallback VCLibs."
                }
                $depPaths += $vcLibsPath
                Add-AppxPackage -Path $vcLibsPath -ErrorAction SilentlyContinue
            } catch {
                Write-Host "  [AVISO] Fallback VCLibs no disponible: $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }

        $bundleAsset = $release.assets | Where-Object { $_.name -like "Microsoft.DesktopAppInstaller_*.msixbundle" } | Select-Object -First 1
        if (-not $bundleAsset) {
            throw "No se encontro el paquete .msixbundle en el ultimo release de winget-cli."
        }
        $safeBundleName = [System.IO.Path]::GetFileName([string]$bundleAsset.name)
        if ($safeBundleName -notmatch '^[A-Za-z0-9._-]+$') {
            throw "Nombre de bundle inesperado: '$safeBundleName'."
        }
        if (-not (Test-AllowedDownloadUrl -Url ([string]$bundleAsset.browser_download_url) -AllowedHosts $allowedWingetHosts)) {
            throw "URL de bundle fuera de lista blanca HTTPS."
        }
        $bundlePath = Join-Path $wgTemp $safeBundleName
        Write-Host "  -> Descargando $safeBundleName ($($release.tag_name))..." -ForegroundColor Gray
        Invoke-WebRequest -Uri ([string]$bundleAsset.browser_download_url) -OutFile $bundlePath -UseBasicParsing -TimeoutSec 90 -ErrorAction Stop

        if (-not (Test-MicrosoftSignedFile -FilePath $bundlePath)) {
            throw "Firma digital invalida o no-Microsoft en $safeBundleName."
        }

        $licenseAsset = $release.assets | Where-Object { $_.name -like "*License*.xml" } | Select-Object -First 1
        $licensePath = $null
        if ($licenseAsset) {
            $safeLicName = [System.IO.Path]::GetFileName([string]$licenseAsset.name)
            if ($safeLicName -match '^[A-Za-z0-9._-]+$' -and (Test-AllowedDownloadUrl -Url ([string]$licenseAsset.browser_download_url) -AllowedHosts $allowedWingetHosts)) {
                $licensePath = Join-Path $wgTemp $safeLicName
                try { Invoke-WebRequest -Uri ([string]$licenseAsset.browser_download_url) -OutFile $licensePath -UseBasicParsing -TimeoutSec 25 -ErrorAction Stop } catch { $licensePath = $null }
            }
        }

        Write-Host "  -> Registrando Microsoft.DesktopAppInstaller en Windows..." -ForegroundColor Yellow
        $installedOk = $false
        try {
            if ($depPaths.Count -gt 0) {
                Add-AppxPackage -Path $bundlePath -DependencyPath $depPaths -ErrorAction Stop
            } else {
                Add-AppxPackage -Path $bundlePath -ErrorAction Stop
            }
            $installedOk = $true
        } catch {
            Write-Host "  [INFO] Add-AppxPackage con dependencias retorno: $($_.Exception.Message)" -ForegroundColor DarkGray
            try {
                # Fallback sin -DependencyPath si las dependencias ya estaban instaladas en version superior
                Add-AppxPackage -Path $bundlePath -ErrorAction Stop
                $installedOk = $true
            } catch {
                Write-Host "  [INFO] Add-AppxPackage simple retorno: $($_.Exception.Message)" -ForegroundColor DarkGray
            }
            if (-not $installedOk -and $isAdmin) {
                try {
                    $provParams = @{ Online = $true; PackagePath = $bundlePath; ErrorAction = "Stop" }
                    if ($depPaths.Count -gt 0) { $provParams["DependencyPackagePath"] = $depPaths }
                    if ($licensePath -and (Test-Path -LiteralPath $licensePath)) {
                        $provParams["LicensePath"] = $licensePath
                    } else {
                        $provParams["SkipLicense"] = $true
                    }
                    Add-AppxProvisionedPackage @provParams | Out-Null
                    $installedOk = $true
                } catch {
                    Write-Host "  [AVISO] Add-AppxProvisionedPackage fallo: $($_.Exception.Message)" -ForegroundColor DarkYellow
                }
            }
        }

        Start-Sleep -Milliseconds 900
        $verified = Find-WingetExecutable
        if ($verified) {
            Write-Host "  [OK] Motor Winget instalado y operativo ($($verified.Version))." -ForegroundColor Green
            try { & $verified.Path source update --disable-interactivity 2>$null | Out-Null } catch { Write-Verbose $_.Exception.Message }
            return $verified.Path
        } elseif ($installedOk) {
            Write-Host "  [AVISO] Paquete registrado, pero winget.exe aun no responde en PATH." -ForegroundColor DarkYellow
        } else {
            Write-Host "  [ERROR] No se pudo registrar Microsoft.DesktopAppInstaller." -ForegroundColor Red
        }
    } catch {
        Write-Host "  [ERROR] Fallo la instalacion autonoma de Winget: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        if (Test-Path -LiteralPath $wgTemp) {
            Remove-Item -LiteralPath $wgTemp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    return $null
}

$wingetInfo = Find-WingetExecutable
$wingetPath = if ($wingetInfo) { $wingetInfo.Path } else { $null }
if ($wingetInfo) {
    Write-Host "  [OK] Motor Winget operativo ($($wingetInfo.Version))." -ForegroundColor Green
} else {
    Write-Host "  [FALTA] Motor Winget NO detectado (o sin Microsoft Store)." -ForegroundColor Red
}

if (Test-Path "$env:WINDIR\System32\d3d12.dll") {
    Write-Host "  [OK] DirectX 12 del sistema operativo detectado." -ForegroundColor Green
} else {
    Write-Host "  [AVISO] DirectX 12 (d3d12.dll) no detectado en System32." -ForegroundColor DarkYellow
}

$regPaths = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

$apps = Get-ItemProperty -Path $regPaths -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName } |
    Select-Object -ExpandProperty DisplayName

$Catalogo = @(
    @{ Nombre = "Visual C++ Runtimes (x64)"; Pattern = "Visual C\+\+.*(2015|2017|2019|2022|v14).*x64"; WingetId = "Microsoft.VCRedist.2015+.x64"; DirectUrl = "https://aka.ms/vs/17/release/vc_redist.x64.exe"; DirectArgs = "/install /quiet /norestart" },
    @{ Nombre = "Visual C++ Runtimes (x86)"; Pattern = "Visual C\+\+.*(2015|2017|2019|2022|v14).*x86"; WingetId = "Microsoft.VCRedist.2015+.x86"; DirectUrl = "https://aka.ms/vs/17/release/vc_redist.x86.exe"; DirectArgs = "/install /quiet /norestart" },
    @{ Nombre = "DirectX / DirectX 9.0c (D3DX9/XInput)"; Pattern = ""; WingetId = "Microsoft.DirectX"; DirectUrl = "https://download.microsoft.com/download/1/7/1/1718CCC4-6315-4D8E-9543-8E28A4E18C4C/dxwebsetup.exe"; DirectArgs = "/Q"; CheckScript = { if ([Environment]::Is64BitOperatingSystem) { (Test-Path "$env:WINDIR\System32\d3dx9_43.dll") -and (Test-Path "$env:WINDIR\SysWOW64\d3dx9_43.dll") } else { Test-Path "$env:WINDIR\System32\d3dx9_43.dll" } } },
    @{ Nombre = ".NET Desktop Runtime 8 (LTS)"; Pattern = "(?:\.NET|Windows).*Desktop Runtime.*8\."; WingetId = "Microsoft.DotNet.DesktopRuntime.8" },
    @{ Nombre = "Descompresor (7-Zip)"; Pattern = "7-Zip|WinRAR"; WingetId = "7zip.7zip" },
    @{ Nombre = "Lector PDF (SumatraPDF)"; Pattern = "Acrobat|SumatraPDF|PDF24"; WingetId = "SumatraPDF.SumatraPDF" },
    @{ Nombre = "Navegador Web (Google Chrome)"; Pattern = "Google Chrome|Firefox|Brave|Vivaldi|Opera"; WingetId = "Google.Chrome" },
    @{ Nombre = "Reproductor VLC"; Pattern = "VLC media player|MPC-HC"; WingetId = "VideoLAN.VLC" },
    @{ Nombre = "Asistencia Remota (AnyDesk)"; Pattern = "AnyDesk|RustDesk|TeamViewer"; WingetId = "AnyDeskSoftwareGmbH.AnyDesk" }
)

$Faltantes = @()

foreach ($item in $Catalogo) {
    $present = if ($item.ContainsKey("CheckScript") -and $item.CheckScript) {
        & $item.CheckScript
    } else {
        [bool]($apps -match $item.Pattern)
    }
    if ($present) {
        Write-Host "  [OK] $($item.Nombre) detectado." -ForegroundColor Green
    } else {
        Write-Host "  [FALTA] $($item.Nombre) NO esta presente." -ForegroundColor Red
        $Faltantes += $item
    }
}
Write-Host ""

if ($isUnattended) {
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "AuditoriaSuministros_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
            windowsActivated = $activado
            officeInstalled  = $officeInstalled
            driverIssues     = $driverAudit.HasIssues
            wingetPresent    = [bool]$wingetPath
            missingCount     = $Faltantes.Count
            internetOk       = $pingWeb
            clockNeedsSync   = $clockNeedsSync
        }
    }
    exit 0
}

function Install-DirectDependencyFallback ($paquete) {
    if (-not $paquete.ContainsKey("DirectUrl") -or -not $paquete.DirectUrl) { return $false }
    $allowedDirectHosts = @("aka.ms", "download.microsoft.com")
    if (-not (Test-AllowedDownloadUrl -Url ([string]$paquete.DirectUrl) -AllowedHosts $allowedDirectHosts)) {
        Write-Host "  [ERROR] URL directa fuera de lista blanca: $($paquete.DirectUrl)" -ForegroundColor Red
        return $false
    }
    $dlDir = Join-Path ([System.IO.Path]::GetTempPath()) ("SoftTech_Dep_" + [guid]::NewGuid().ToString("N"))
    $dlTemp = Join-Path $dlDir "installer.exe"
    try {
        New-Item -ItemType Directory -Path $dlDir -Force -ErrorAction Stop | Out-Null
        Set-PrivateTempAcl -DirPath $dlDir
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Write-Host "  -> Descargando instalador oficial directo para $($paquete.Nombre)..." -ForegroundColor Gray
        Invoke-WebRequest -Uri $paquete.DirectUrl -OutFile $dlTemp -UseBasicParsing -TimeoutSec 90 -ErrorAction Stop
        $sigDep = Get-AuthenticodeSignature -FilePath $dlTemp -ErrorAction SilentlyContinue
        if (-not $sigDep -or $sigDep.Status -ne "Valid" -or -not $sigDep.SignerCertificate -or ($sigDep.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation,\s')) {
            throw "Firma Authenticode no valida o no-Microsoft para instalador oficial ($($sigDep.Status))."
        }
        $startParams = @{ FilePath = $dlTemp; Wait = $true; PassThru = $true }
        if ($paquete.ContainsKey("DirectArgs") -and $paquete.DirectArgs) { $startParams["ArgumentList"] = $paquete.DirectArgs }
        if ($isAdmin) { $startParams["NoNewWindow"] = $true } else { $startParams["Verb"] = "RunAs" }
        $pDirect = Start-Process @startParams
        if (-not $pDirect) { return $false }
        if ($pDirect.ExitCode -eq 3010) {
            Write-Host "  [AVISO]: $($paquete.Nombre) instalado; requiere reinicio para completar cambios." -ForegroundColor DarkYellow
        }
        return ($pDirect.ExitCode -eq 0 -or $pDirect.ExitCode -eq 3010)
    } catch {
        Write-Host "  [ERROR] Fallo descarga directa de $($paquete.Nombre): $($_.Exception.Message)" -ForegroundColor Red
        return $false
    } finally {
        if (Test-Path -LiteralPath $dlDir) {
            Remove-Item -LiteralPath $dlDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-DriversAutoResolve ($auditInfo, $wgPath) {
    Write-Host "`n⚡ [DRIVERS] Iniciando resolucion de controladores (GPU, CPU/Chipset, Perifericos e Impresoras)..." -ForegroundColor Cyan

    if ($auditInfo.SpoolerStopped) {
        Write-Host "  -> Reactivando servicio de cola de impresion (Spooler)..." -ForegroundColor Yellow
        try {
            if ($isAdmin) {
                Set-Service -Name "Spooler" -StartupType Automatic -ErrorAction Stop
                Start-Service -Name "Spooler" -ErrorAction Stop
            }
            if ((Get-Service -Name "Spooler" -ErrorAction SilentlyContinue).Status -eq "Running") {
                Write-Host "  [OK] Servicio Spooler iniciado." -ForegroundColor Green
            } else {
                Write-Host "  [AVISO] No se pudo iniciar Spooler (requiere permisos de Administrador)." -ForegroundColor DarkYellow
            }
        } catch {
            Write-Host "  [AVISO] Error al iniciar Spooler: $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }

    # Capa 1: Microsoft Windows Update Driver API (WHQL oficial)
    try {
        $session = New-Object -ComObject Microsoft.Update.Session
        $searcher = $session.CreateUpdateSearcher()
        $searcher.ServerSelection = 2
        Write-Host "  -> Consultando Microsoft Update (Type='Driver')..." -ForegroundColor Gray
        $resultado = $searcher.Search("IsInstalled=0 and Type='Driver'")
        if ($resultado.Updates.Count -gt 0) {
            Write-Host "  -> Descargando e instalando $($resultado.Updates.Count) controlador(es) WHQL..." -ForegroundColor Yellow
            $downloader = $session.CreateUpdateDownloader()
            $downloader.Updates = $resultado.Updates
            $dlRes = $downloader.Download()
            if ($dlRes.ResultCode -in @(2, 3)) {
                $installer = $session.CreateUpdateInstaller()
                $installer.Updates = $resultado.Updates
                $installResult = $installer.Install()
                if ($installResult.ResultCode -in @(2, 3)) {
                    Write-Host "  [OK] Drivers WHQL aplicados (Codigo: $($installResult.ResultCode))." -ForegroundColor Green
                } else {
                    Write-Host "  [AVISO] Instalacion WHQL retorno codigo $($installResult.ResultCode)." -ForegroundColor DarkYellow
                }
            } else {
                Write-Host "  [AVISO] Descarga WHQL retorno codigo $($dlRes.ResultCode)." -ForegroundColor DarkYellow
            }
        } else {
            Write-Host "  [INFO] Windows Update no reporto paquetes WHQL pendientes." -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "  [AVISO] Windows Update Driver API: $($_.Exception.Message)" -ForegroundColor DarkYellow
    }

    # Capa 2: Asistentes oficiales por fabricante (GPU / CPU) via Winget (--source winget) o pagina oficial
    if ($auditInfo.GenericGpu -or $auditInfo.BadDevs.Count -gt 0) {
        if ($wgPath -and ($auditInfo.GpuVendors -contains "NVIDIA") -and $auditInfo.GenericGpu) {
            Write-Host "  -> GPU NVIDIA sin driver oficial: instalando NVIDIA App / GeForce..." -ForegroundColor Yellow
            $pNv = Start-Process -FilePath $wgPath -ArgumentList "install --id Nvidia.GeForceExperience -e --source winget --silent --accept-package-agreements --accept-source-agreements" -Wait -PassThru -NoNewWindow
            $rcNv = if ($pNv) { $pNv.ExitCode } else { -1 }
            if ($rcNv -eq 0 -or $rcNv -eq 3010) {
                Write-Host "  [OK] NVIDIA App/GeForce instalado (codigo $rcNv)." -ForegroundColor Green
            } else {
                Write-Host "  [AVISO] NVIDIA installer retorno codigo $rcNv." -ForegroundColor Yellow
            }
        }
        if ($wgPath -and (($auditInfo.GpuVendors -contains "Intel") -or ($auditInfo.CpuVendor -eq "Intel"))) {
            Write-Host "  -> Instalando Intel Driver & Support Assistant (Chipset / Graficos Intel)..." -ForegroundColor Yellow
            $pIn = Start-Process -FilePath $wgPath -ArgumentList "install --id Intel.IntelDriverAndSupportAssistant -e --source winget --silent --accept-package-agreements --accept-source-agreements" -Wait -PassThru -NoNewWindow
            $rcIn = if ($pIn) { $pIn.ExitCode } else { -1 }
            if ($rcIn -eq 0 -or $rcIn -eq 3010) {
                Write-Host "  [OK] Intel Driver & Support Assistant instalado (codigo $rcIn)." -ForegroundColor Green
            } else {
                Write-Host "  [AVISO] Intel DSA installer retorno codigo $rcIn." -ForegroundColor Yellow
            }
        }
        if (($auditInfo.GpuVendors -contains "AMD") -and $auditInfo.GenericGpu) {
            Write-Host "  -> Portal oficial AMD Radeon: https://www.amd.com/en/support/download/drivers.html" -ForegroundColor Yellow
            if (-not $isAdmin) { try { Start-Process "https://www.amd.com/en/support/download/drivers.html" -ErrorAction Stop } catch { Write-Verbose $_.Exception.Message } }
        }
    }

    # Capa 3: Microsoft Update Catalog por Hardware ID exacto para perifericos/impresoras sin resolver
    $uniqueQueries = @($auditInfo.CatalogQueries | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique | Select-Object -First 4)
    if ($uniqueQueries.Count -gt 0 -and ($auditInfo.GenericGpu -or $auditInfo.BadDevs.Count -gt 0 -or $auditInfo.PrinterIssues.Count -gt 0)) {
        Write-Host "  -> Consultando Microsoft Update Catalog por HardwareID / Modelo:" -ForegroundColor Cyan
        foreach ($q in $uniqueQueries) {
            $enc = [System.Uri]::EscapeDataString($q)
            $catUrl = "https://www.catalog.update.microsoft.com/Search.aspx?q=$enc"
            Write-Host "     * $q -> $catUrl" -ForegroundColor Gray
            if (-not $isAdmin) { try { Start-Process $catUrl -ErrorAction Stop } catch { Write-Verbose $_.Exception.Message } }
        }
    }
}

# INTERVENCION UNIFICADA: MODO AUTO-PILOTO (1-CLIC)
$algoPendiente = $driverAudit.HasIssues -or (-not $wingetPath) -or ($Faltantes.Count -gt 0) -or $clockNeedsSync
$installFailures = 0

if ($algoPendiente) {
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "  ⚠️  ACCIONES RECOMENDADAS DETECTADAS PARA DEJAR EL EQUIPO 100% OPERATIVO" -ForegroundColor Yellow
    if ($driverAudit.HasIssues) { Write-Host "     • Drivers pendientes/genéricos (GPU / Chipset / Periféricos / Impresora)" -ForegroundColor White }
    if (-not $wingetPath)       { Write-Host "     • Motor Winget ausente (se instalará sin Microsoft Store)" -ForegroundColor White }
    if ($Faltantes.Count -gt 0) { Write-Host "     • $($Faltantes.Count) dependencias/programas básicos faltantes (VC++, DX9, .NET 8, Apps)" -ForegroundColor White }
    if ($clockNeedsSync)        { Write-Host "     • Reloj del sistema desfasado (w32tm resync)" -ForegroundColor White }
    Write-Host "==============================================================================" -ForegroundColor DarkYellow

    if (-not $pingWeb) {
        Write-Host "💀 Sin conexion a Internet. Imposible descargar drivers, Winget o suministros." -ForegroundColor Red
    } else {
        $eleccion = Read-Host "¿Ejecutar MODO AUTO-PILOTO (1-Clic: Punto de Restauracion + Drivers + Winget + Runtimes/Apps)? (S/N)"
        if ($eleccion -match '^[sSyY]') {
            # 1. Punto de Restauracion preventivo vía CIM (compatible PS 5.1/7+)
            if ($isAdmin) {
                Write-Host "`n[1/5] Creando Punto de Restauracion preventivo en $sysDriveRoot..." -ForegroundColor Cyan
                try {
                    [void](Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "Enable" -Arguments @{ Drive = $sysDriveRoot } -ErrorAction Stop)
                    $rpRes = Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "CreateRestorePoint" -Arguments @{
                        Description      = "SoftTech_AutoPiloto_Suministros"
                        RestorePointType = [uint32]0
                        EventType        = [uint32]100
                    } -ErrorAction Stop
                    if ($rpRes -and $rpRes.ReturnValue -eq 0) {
                        Write-Host "  [OK] Respaldo preventivo asegurado." -ForegroundColor Green
                    } else {
                        Write-Host "  [INFO] Punto de restauracion retorno codigo $($rpRes.ReturnValue)." -ForegroundColor DarkGray
                    }
                } catch {
                    if ((Get-Command Enable-ComputerRestore -ErrorAction SilentlyContinue) -and (Get-Command Checkpoint-Computer -ErrorAction SilentlyContinue)) {
                        try {
                            Enable-ComputerRestore -Drive $sysDriveRoot -ErrorAction Stop
                            Checkpoint-Computer -Description "SoftTech_AutoPiloto_Suministros" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
                            Write-Host "  [OK] Respaldo preventivo asegurado." -ForegroundColor Green
                        } catch {
                            Write-Host "  [INFO] Punto de restauracion omitido: $($_.Exception.Message)" -ForegroundColor DarkGray
                        }
                    } else {
                        Write-Host "  [INFO] Punto de restauracion omitido: $($_.Exception.Message)" -ForegroundColor DarkGray
                    }
                }
            }

            # 2. Sincronizar hora si hace falta
            if ($clockNeedsSync -and $isAdmin) {
                Write-Host "`n[2/5] Sincronizando fecha y hora con servidores NTP..." -ForegroundColor Cyan
                try {
                    Start-Service -Name "w32time" -ErrorAction SilentlyContinue
                    & w32tm.exe /resync /force 2>$null | Out-Null
                    if ($LASTEXITCODE -eq 0) {
                        Write-Host "  [OK] Reloj sincronizado: $(Get-Date -Format 'yyyy-MM-dd HH:mm')." -ForegroundColor Green
                    } else {
                        Write-Host "  [AVISO] w32tm retorno codigo $LASTEXITCODE (desfase CMOS elevado; ajustar fecha manualmente)." -ForegroundColor DarkYellow
                    }
                } catch {
                    Write-Host "  [AVISO] Error al sincronizar reloj: $($_.Exception.Message)" -ForegroundColor DarkYellow
                }
            }

            # 3. Instalar Winget sin Store si falta
            if (-not $wingetPath) {
                Write-Host "`n[3/5] Instalando motor Winget sin Microsoft Store..." -ForegroundColor Cyan
                $wingetPath = Install-WingetWithoutStore
            }

            # 4. Resolver Drivers
            if ($driverAudit.HasIssues) {
                Write-Host "`n[4/5] Resolviendo drivers faltantes..." -ForegroundColor Cyan
                Invoke-DriversAutoResolve -auditInfo $driverAudit -wgPath $wingetPath
            }

            # 5. Instalar Dependencias Basicas y Software faltante
            if ($Faltantes.Count -gt 0) {
                Write-Host "`n[5/5] Instalando dependencias basicas y software esencial..." -ForegroundColor Cyan
                foreach ($paquete in $Faltantes) {
                    $installed = $false
                    if ($wingetPath) {
                        Write-Host "📦 Forjando: $($paquete.Nombre) [$($paquete.WingetId)]..." -ForegroundColor Yellow
                        $argString = "install --id $($paquete.WingetId) -e --source winget --silent --accept-package-agreements --accept-source-agreements"
                        $pInst = Start-Process -FilePath $wingetPath -ArgumentList $argString -Wait -PassThru -NoNewWindow
                        $rcInst = if ($pInst) { $pInst.ExitCode } else { -1 }
                        if ($rcInst -eq 0 -or $rcInst -eq 3010) {
                            $installed = $true
                            Write-Host "  [INSTALADO]: $($paquete.Nombre) anadido al arsenal." -ForegroundColor Green
                        } elseif ($rcInst -eq -1978335138) {
                            Write-Host "  [AVISO]: Error de certificado/fuente Winget (0x8a15005e). Actualizando indice 'winget' y reintentando..." -ForegroundColor DarkYellow
                            & $wingetPath source update --name winget | Out-Null
                            $pRetry = Start-Process -FilePath $wingetPath -ArgumentList $argString -Wait -PassThru -NoNewWindow
                            $rcRetry = if ($pRetry) { $pRetry.ExitCode } else { -1 }
                            if ($rcRetry -eq 0 -or $rcRetry -eq 3010) {
                                $installed = $true
                                Write-Host "  [INSTALADO]: $($paquete.Nombre) anadido al arsenal." -ForegroundColor Green
                            } else {
                                Write-Host "  [AVISO]: Winget retorno codigo $rcRetry para $($paquete.Nombre)." -ForegroundColor DarkYellow
                            }
                        } else {
                            Write-Host "  [AVISO]: Winget retorno codigo $rcInst para $($paquete.Nombre)." -ForegroundColor DarkYellow
                        }
                    }

                    if (-not $installed -and $paquete.ContainsKey("DirectUrl")) {
                        if (Install-DirectDependencyFallback -paquete $paquete) {
                            $installed = $true
                            Write-Host "  [INSTALADO VIA DIRECTA]: $($paquete.Nombre) instalado correctamente." -ForegroundColor Green
                        }
                    }
                    if (-not $installed) {
                        $installFailures++
                    }
                }
            }
            if ($installFailures -eq 0) {
                Write-Host "`n❄️ MODO AUTO-PILOTO COMPLETADO. Equipo listo y operativo." -ForegroundColor Green
            } else {
                Write-Host "`n[AVISO] MODO AUTO-PILOTO finalizado con $installFailures paquete(s) no instalado(s)." -ForegroundColor Yellow
            }
        }
    }
} else {
    Write-Host "✨ El equipo ya cuenta con drivers validos, Winget, Visual C++, DirectX 9, .NET 8 y software esencial." -ForegroundColor Green
}

Write-Host ""
if ($pingWeb) {
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "OPCIONES ADICIONALES DE SOFTWARE ESENCIAL (WINGET):" -ForegroundColor Yellow
    Write-Host "  [A] Pack Oficina/Hogar (Chrome + 7-Zip + VLC + SumatraPDF + AnyDesk)" -ForegroundColor Green
    Write-Host "  [B] Pack Gaming/Stream (Chrome + 7-Zip + Discord + Visual C++ x64/x86 + DirectX 9)" -ForegroundColor Cyan
    Write-Host "  [Enter] Finalizar y salir" -ForegroundColor DarkGray
    $packChoice = Read-Host "Selecciona un pack adicional o presiona Enter para salir"
    if ($packChoice -match "^[aAbB]$") {
        if (-not $wingetPath) { $wingetPath = Install-WingetWithoutStore }
        $packIds = if ($packChoice -match "^[aA]$") {
            @("Google.Chrome", "7zip.7zip", "VideoLAN.VLC", "SumatraPDF.SumatraPDF", "AnyDeskSoftwareGmbH.AnyDesk")
        } else {
            @("Google.Chrome", "7zip.7zip", "Discord.Discord", "Microsoft.VCRedist.2015+.x64", "Microsoft.VCRedist.2015+.x86", "Microsoft.DirectX")
        }
        if ($wingetPath) {
            foreach ($pkgId in $packIds) {
                Write-Host "  -> Instalando $pkgId..." -ForegroundColor Cyan
                & $wingetPath install --id $pkgId -e --source winget --silent --accept-package-agreements --accept-source-agreements
                if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 3010) {
                    $installFailures++
                    Write-Host "  [AVISO] Winget retorno codigo $LASTEXITCODE para $pkgId." -ForegroundColor DarkYellow
                }
            }
        } else {
            $installFailures += $packIds.Count
            Write-Host "  [ERROR] Winget no esta disponible; no se pudo instalar el pack seleccionado." -ForegroundColor Red
        }
    }
}
$finalExit = if ($installFailures -gt 0) { 1 } else { 0 }
$finalStatus = if ($finalExit -eq 0) { "OK" } else { "ERROR" }

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "     EL JUICIO DE LA PLAGA HA CONCLUIDO. ARRODILLATE.                         " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "AuditoriaSuministros_LaPlaga" -ExitCode $finalExit -Status $finalStatus -Data @{
        windowsActivated = $activado
        officeInstalled  = $officeInstalled
        driverIssues     = $driverAudit.HasIssues
        wingetPresent    = [bool]$wingetPath
        missingCount     = $Faltantes.Count
        installFailures  = $installFailures
        internetOk       = $pingWeb
        clockNeedsSync   = $clockNeedsSync
    }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para disolver el oraculo..." -ExitCode $finalExit
} elseif (-not $isUnattended) {
    [void](Read-Host "Presiona Enter para disolver el oraculo...")
}

exit $finalExit
