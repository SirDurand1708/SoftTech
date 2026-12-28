# ==============================================================================
#   SOFTTECH SOVEREIGN SUITE - INSTALADOR OFICIAL DE SISTEMA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
    $Host.UI.RawUI.WindowTitle = "SOFTTECH SOVEREIGN - INSTALADOR DE SISTEMA"
} catch {}

Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "          INSTALADOR DE SOFTTECH SOVEREIGN SUITE v4.6.0 // LA PLAGA           " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando despliegue de instalacion permanente en el sistema operativo..." -ForegroundColor DarkGray
Write-Host ""

# 0. Verificacion de Actualizaciones Previas
Write-Host " [?] Opciones de Despliegue:" -ForegroundColor Yellow
Write-Host "   [1] Proceder con la instalacion en el sistema (Recomendado)" -ForegroundColor Green
Write-Host "   [2] 🔄 Verificar si existe una version mas reciente en GitHub Releases" -ForegroundColor Cyan
Write-Host "   [0] Cancelar instalacion" -ForegroundColor DarkGray

$opcInst = Read-Host "`n Ingrese una opcion (Default: 1)"
if ($opcInst -eq "2") {
    Write-Host "`n[*] Consultando GitHub Releases..." -ForegroundColor Cyan
    try {
        [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
        try { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]12288 } catch {}
        $rel = $null
        $usedGh = $false
        $ghToken = if ($env:GITHUB_TOKEN) { $env:GITHUB_TOKEN } elseif ($env:GH_TOKEN) { $env:GH_TOKEN } else { $null }
        try {
            $hdr = @{ "User-Agent" = "SoftTech-Setup" }
            if ($ghToken) { $hdr["Authorization"] = "Bearer $ghToken" }
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/SirDurand1708/SoftTech/releases/latest" -Headers $hdr -TimeoutSec 8 -ErrorAction Stop
        } catch {
            $ghCmd = Get-Command gh.exe -ErrorAction SilentlyContinue
            if ($ghCmd) {
                $ghOut = & $ghCmd.Source api "repos/SirDurand1708/SoftTech/releases/latest" 2>$null
                if ($LASTEXITCODE -eq 0 -and $ghOut) {
                    $rel = ($ghOut -join "`n") | ConvertFrom-Json
                    $usedGh = $true
                }
            }
            if (-not $rel) { throw }
        }
        Write-Host "  -> Ultimo Release oficial : $($rel.tag_name) ($($rel.name))" -ForegroundColor Green
        $setupAsset = $rel.assets | Where-Object { $_.name -match "SoftTech_Setup.*\.exe$" } | Select-Object -First 1
        if ($setupAsset) {
            $dl = Read-Host "`nDeseas descargar el instalador mas reciente ($($setupAsset.name))? (S/N)"
            if ($dl -match "^[sSyY]") {
                $destDir = [Environment]::GetFolderPath("Desktop")
                $dest = Join-Path $destDir "SoftTech_Setup_Latest.exe"
                Write-Host "Descargando instalador en Escritorio: $dest..." -ForegroundColor Cyan
                if ($usedGh) {
                    $ghCmd = Get-Command gh.exe -ErrorAction Stop
                    & $ghCmd.Source release download $rel.tag_name --repo "SirDurand1708/SoftTech" --pattern $setupAsset.name --dir $destDir --clobber
                    $dlFile = Join-Path $destDir $setupAsset.name
                    if (Test-Path -LiteralPath $dlFile) { Move-Item -LiteralPath $dlFile -Destination $dest -Force }
                } else {
                    $wc = New-Object System.Net.WebClient
                    try {
                        $wc.Headers.Add("User-Agent", "SoftTech-Setup")
                        $wc.DownloadFile($setupAsset.browser_download_url, $dest)
                    } finally {
                        $wc.Dispose()
                    }
                }
                $sigSetup = Get-AuthenticodeSignature -FilePath $dest -ErrorAction SilentlyContinue
                $validStates = @("Valid", "UnknownError")
                $expectedThumb = "D260F3272A8F3F35ADA246F52D3D2780293D5387"
                if (-not $sigSetup -or ($validStates -notcontains $sigSetup.Status) -or -not $sigSetup.SignerCertificate -or ($sigSetup.SignerCertificate.Thumbprint -ne $expectedThumb) -or ($sigSetup.SignerCertificate.NotAfter -le (Get-Date))) {
                    Write-Host "  [ALERTA]: El instalador descargado no supera la firma Authenticode ($($sigSetup.Status)). Abortando." -ForegroundColor Red
                    Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
                } else {
                    Write-Host "Descarga completada y verificada con exito. Ejecutando nuevo instalador..." -ForegroundColor Green
                    Start-Process $dest
                    exit
                }
            }
        }
    } catch {
        Write-Host "  [!] No se pudo conectar a GitHub: $($_.Exception.Message)" -ForegroundColor Yellow
    }
} elseif ($opcInst -eq "0") {
    Write-Host "Instalacion cancelada por el usuario." -ForegroundColor DarkGray
    exit
}

# 1. Comprobacion de Privilegios Administrativos
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$tempSetupDir = Join-Path $env:TEMP "SoftTech_Setup"
$sourceDir = if ($PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot "SoftTech_Launcher.ps1"))) {
    $PSScriptRoot
} elseif (Test-Path -LiteralPath $tempSetupDir) {
    $tempSetupDir
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} elseif ([System.AppDomain]::CurrentDomain.BaseDirectory) {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/')
} else {
    Split-Path -Parent ([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName)
}

# Definir ruta de instalacion segun nivel de privilegios
if ($isAdmin) {
    $installDir = Join-Path $env:ProgramFiles "SoftTech"
    $startMenuDir = Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs\SoftTech"
    $uninstallReg = "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SoftTech"
    Write-Host "  -> Nivel: Administrador (Instalacion para todos los usuarios)" -ForegroundColor Green
} else {
    $installDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
    $startMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\SoftTech"
    $uninstallReg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SoftTech"
    Write-Host "  -> Nivel: Usuario Local (Instalacion en perfil de usuario)" -ForegroundColor Yellow
}

Write-Host "  -> Directorio de destino: $installDir" -ForegroundColor Cyan

# 2. Creacion de Carpetas
if (-not (Test-Path -LiteralPath $installDir)) {
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $startMenuDir)) {
    New-Item -ItemType Directory -Path $startMenuDir -Force | Out-Null
}

# 3. Detener procesos activos y copiar Archivos del Arsenal
Write-Host "`n[*] Desplegando archivos del arsenal..." -ForegroundColor Cyan
Get-Process -Name "SoftTech_Suite", "Purificador_Descargas" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

$filesToCopy = @(
    "SoftTech_Suite.exe",
    "SoftTech_Launcher.ps1",
    "SoftTech_Launcher.bat",
    "SoftTech_Icon.ico",
    "SoftTech_Manifest.json",
    "VERSION",
    "Build_Helpers.ps1",
    "Compilar_SoftTech_Exe.ps1",
    "Desinstalar_SoftTech.ps1",
    "README.md"
)

foreach ($f in $filesToCopy) {
    $src = Join-Path $sourceDir $f
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $installDir $f) -Force
        Write-Host "  [OK] Copiado: $f" -ForegroundColor DarkCyan
    }
}

# Copiar directorio de ejecutables
$srcEjs = Join-Path $sourceDir "EJECUTABLES"
if (Test-Path -LiteralPath $srcEjs) {
    Copy-Item -Path $srcEjs -Destination $installDir -Recurse -Force
    Write-Host "  [OK] Desplegada cripta de herramientas en EJECUTABLES\PS1" -ForegroundColor Green
}

# 4. Creacion de Accesos Directos (Start Menu y Escritorio)
Write-Host "`n[*] Forjando accesos directos con icono soberano..." -ForegroundColor Cyan

$wshShell = New-Object -ComObject WScript.Shell
$targetExe = Join-Path $installDir "SoftTech_Suite.exe"
if (-not (Test-Path -LiteralPath $targetExe)) {
    $targetExe = Join-Path $installDir "SoftTech_Launcher.bat"
}
$targetIco = Join-Path $installDir "SoftTech_Icon.ico"

# Acceso directo en Menu Inicio
$startLnkPath = Join-Path $startMenuDir "SoftTech Sovereign Suite.lnk"
$startLnk = $wshShell.CreateShortcut($startLnkPath)
$startLnk.TargetPath = $targetExe
$startLnk.WorkingDirectory = $installDir
$startLnk.Description = "Suite Tecnica Soberana de Diagnostico y Cirugia del Kernel"
if (Test-Path -LiteralPath $targetIco) {
    $startLnk.IconLocation = "$targetIco,0"
}
$startLnk.Save()
Write-Host "  [OK] Acceso directo en Menu Inicio forjado." -ForegroundColor Green

# Acceso directo en Escritorio
$desktopDir = [Environment]::GetFolderPath("Desktop")
$desktopLnkPath = Join-Path $desktopDir "SoftTech Sovereign Suite.lnk"
$desktopLnk = $wshShell.CreateShortcut($desktopLnkPath)
$desktopLnk.TargetPath = $targetExe
$desktopLnk.WorkingDirectory = $installDir
$desktopLnk.Description = "Suite Tecnica Soberana de Diagnostico y Cirugia del Kernel"
if (Test-Path -LiteralPath $targetIco) {
    $desktopLnk.IconLocation = "$targetIco,0"
}
$desktopLnk.Save()
Write-Host "  [OK] Acceso directo en Escritorio forjado." -ForegroundColor Green

# 5. Registro en Windows (Panel de Control / Aplicaciones y Caracteristicas)
Write-Host "`n[*] Registrando en el Registro de Windows (Panel de Control)..." -ForegroundColor Cyan

try {
    if (-not (Test-Path -LiteralPath $uninstallReg)) {
        New-Item -Path $uninstallReg -Force | Out-Null
    }
    
    $uninstScript = Join-Path $installDir "Desinstalar_SoftTech.ps1"
    $uninstCmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$uninstScript`""
    
    Set-ItemProperty -Path $uninstallReg -Name "DisplayName" -Value "SoftTech Sovereign Suite v4.6.0 [La Plaga Edition]" -Force
    Set-ItemProperty -Path $uninstallReg -Name "DisplayVersion" -Value "4.6.0" -Force
    Set-ItemProperty -Path $uninstallReg -Name "Publisher" -Value "SoftTech Solutions // SirDurand1708" -Force
    Set-ItemProperty -Path $uninstallReg -Name "InstallLocation" -Value $installDir -Force
    Set-ItemProperty -Path $uninstallReg -Name "UninstallString" -Value $uninstCmd -Force
    if (Test-Path -LiteralPath $targetIco) {
        Set-ItemProperty -Path $uninstallReg -Name "DisplayIcon" -Value "$targetIco,0" -Force
    }
    Write-Host "  [OK] Suite registrada en Programas y Caracteristicas de Windows." -ForegroundColor Green
} catch {
    Write-Host "  [!] Advertencia: No se pudo escribir en el registro de desinstalacion: $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "`n==============================================================================" -ForegroundColor Green
Write-Host "       INSTALACION COMPLETADA CON EXITO // SOFTTECH SOVEREIGN v4.6.0          " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "  Ubicacion: $installDir" -ForegroundColor White
Write-Host "  Accesos  : Menu Inicio y Escritorio con icono oficial." -ForegroundColor White
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host ""

$lanzar = Read-Host "Deseas iniciar SoftTech Sovereign Suite ahora mismo? (S/N)"
if ($lanzar -match "^[sSyY]") {
    Start-Process -FilePath $targetExe
}
