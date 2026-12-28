<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // EXTRACTOR DE LICENCIAS OEM & BIOS [LA PLAGA] ⚔️
================================================================================
  Módulo de Cripto-Análisis de Licencias de Fábrica (OA3.0 / MSDM Firmware Table).
  Extrae la clave de producto genuina original incrustada en la placa madre por
  el fabricante (Dell, HP, Lenovo, Asus, Acer, etc.) y permite reactivar Windows
  legítimamente sin pagar licencias adicionales.
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "SOFTTECH // EXTRACTOR DE LICENCIAS OEM & BIOS"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "SOFTTECH // EXTRACTOR DE LICENCIAS OEM & BIOS" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // BÓVEDA & EXTRACTOR DE LICENCIA OEM ⚔️       ║
║             Interrogatorio de Tablas MSDM/OA3.0 en Firmware UEFI/BIOS        ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Test-ValidProductKey {
    param([string]$Candidate)
    if ([string]::IsNullOrWhiteSpace($Candidate)) { return $false }
    $norm = $Candidate.Trim().ToUpperInvariant()
    if ($norm -notmatch '^[BCDFGHJKMPQRTVWXYN2346789]{5}(?:-[BCDFGHJKMPQRTVWXYN2346789]{5}){4}\z') { return $false }
    return (([regex]::Matches($norm, 'N')).Count -le 1)
}

function Wait-LicPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`n  Presiona Enter para continuar..."
    } elseif (-not $isUnattended) {
        [void](Read-Host "`n  Presiona Enter para continuar...")
    }
}

function Mostrar-Banner {
    if (-not $isUnattended) { Clear-Host }
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Obtener-ClaveBIOS {
    $clave = $null

    # Intento 1: SoftwareLicensingService vía CIM
    try {
        $sls = Get-CimInstance SoftwareLicensingService -ErrorAction SilentlyContinue
        if ($sls -and $sls.OA3xOriginalProductKey) {
            $cand = $sls.OA3xOriginalProductKey.Trim().ToUpperInvariant()
            if (Test-ValidProductKey -Candidate $cand) {
                $clave = $cand
            }
        }
    } catch {
        Write-Verbose "Fallo consulta SoftwareLicensingService: $($_.Exception.Message)"
    }

    # Intento 2: Tabla SMBiosData / ACPI en registro (validando alfabeto estricto Microsoft 25-char)
    if (-not $clave) {
        try {
            $acpi = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\mssmbios\Data" -ErrorAction SilentlyContinue).SMBiosData
            if ($acpi) {
                $asciiStr = [System.Text.Encoding]::ASCII.GetString($acpi)
                if ($asciiStr -match '([BCDFGHJKMPQRTVWXYN2346789]{5}(?:-[BCDFGHJKMPQRTVWXYN2346789]{5}){4})') {
                    $cand = $matches[1].ToUpperInvariant()
                    if (Test-ValidProductKey -Candidate $cand) {
                        $clave = $cand
                    }
                }
            }
        } catch {
            Write-Verbose "Fallo lectura tabla SMBiosData: $($_.Exception.Message)"
        }
    }

    return $clave
}

function Obtener-InfoLicenciaActual {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    # Filtrar específicamente Windows (ApplicationID 55c92734-d682-4d71-98e3-d6ec3f16059f) para no confundir con Office
    $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID = '55c92734-d682-4d71-98e3-d6ec3f16059f'" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $lic) {
        $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -ErrorAction SilentlyContinue | Select-Object -First 1
    }

    $licStatusCode = if ($lic) { $lic.LicenseStatus } else { $null }
    return [PSCustomObject]@{
        EdicionSO          = if ($os -and $os.Caption) { $os.Caption } else { "Windows Desconocido" }
        Version            = if ($os -and $os.Version) { $os.Version } else { "N/A" }
        Build              = if ($os -and $os.BuildNumber) { $os.BuildNumber } else { "N/A" }
        ClaveParcialActual = if ($lic -and $lic.PartialProductKey) { "*****-*****-*****-****-$($lic.PartialProductKey)" } else { "No detectada" }
        DescripcionLic     = if ($lic -and $lic.Description) { $lic.Description } else { "Canal Desconocido" }
        Activado           = ($licStatusCode -eq 1)
        EstadoLicencia     = switch ($licStatusCode) {
            1 { "Licenciado Permanentemente (Genuino)" }
            2 { "Periodo de Gracia Inicial" }
            3 { "Periodo de Gracia Adicional" }
            4 { "Periodo de Gracia por No Tolerancia" }
            5 { "Notificación de Not Genuine" }
            default { "No activado / Estado $licStatusCode" }
        }
    }
}

function Invoke-ExternalActivationScript {
    $urls = @("https://get.activated.win", "https://massgrave.dev/get")
    $allowedHosts = @("get.activated.win", "massgrave.dev", "raw.githubusercontent.com", "github.com")
    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("SoftTech_Ext_" + [guid]::NewGuid().ToString("N"))
    $tmpScript = Join-Path $tmpDir "script.ps1"
    try {
        New-Item -ItemType Directory -Path $tmpDir -Force -ErrorAction Stop | Out-Null
        try {
            $acl = Get-Acl -LiteralPath $tmpDir -ErrorAction Stop
            $acl.SetAccessRuleProtection($true, $false)
            foreach ($er in @($acl.Access)) { [void]$acl.RemoveAccessRule($er) }
            foreach ($sid in @([System.Security.Principal.WindowsIdentity]::GetCurrent().User, [System.Security.Principal.SecurityIdentifier]::new("S-1-5-18"), [System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-544"))) {
                $acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($sid, "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"))
            }
            Set-Acl -LiteralPath $tmpDir -AclObject $acl -ErrorAction Stop
        } catch { Write-Verbose "ACL temp dir: $($_.Exception.Message)" }

        [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12
        $downloadedUrl = $null
        $lastErr = ""

        foreach ($u in $urls) {
            if ($u -notmatch '^https://') { continue }
            try {
                Write-Host "  [*] Descargando script para inspección local desde $u..." -ForegroundColor Cyan
                $resp = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop
                $finalUri = if ($resp.BaseResponse -and $resp.BaseResponse.RequestMessage -and $resp.BaseResponse.RequestMessage.RequestUri) {
                    $resp.BaseResponse.RequestMessage.RequestUri
                } elseif ($resp.BaseResponse -and $resp.BaseResponse.ResponseUri) {
                    $resp.BaseResponse.ResponseUri
                } else {
                    [System.Uri]$u
                }
                if ($finalUri.Scheme -ne 'https' -or ($allowedHosts -notcontains $finalUri.Host.ToLowerInvariant())) {
                    throw "Redirección a host/esquema no permitido: $($finalUri.AbsoluteUri)"
                }
                $content = if ($resp.Content -is [byte[]]) { [System.Text.Encoding]::UTF8.GetString($resp.Content) } else { [string]$resp.Content }
                if ([string]::IsNullOrWhiteSpace($content)) {
                    throw "El servidor devolvió contenido vacío."
                }
                if ($content.TrimStart() -match '^(?i)(?:<!DOCTYPE\s+html|<html\b)') {
                    throw "El servidor devolvió HTML en lugar de un script PowerShell."
                }
                [System.IO.File]::WriteAllText($tmpScript, $content, [System.Text.UTF8Encoding]::new($true))
                $downloadedUrl = $finalUri.AbsoluteUri
                break
            } catch {
                $lastErr = $_.Exception.Message
            }
        }

        if (-not $downloadedUrl -or -not (Test-Path -LiteralPath $tmpScript)) {
            Write-Host "  [-] No se pudo descargar el script externo: $lastErr" -ForegroundColor Red
            return
        }

        $fileInfo = Get-Item -LiteralPath $tmpScript
        $sha256 = (Get-FileHash -LiteralPath $tmpScript -Algorithm SHA256).Hash.ToUpperInvariant()

        Write-Host ""
        Write-Host "  [ADVERTENCIA DE SEGURIDAD - SCRIPT DE TERCEROS]" -ForegroundColor Yellow
        Write-Host "    Esta herramienta externa NO pertenece a Microsoft ni al canal OEM oficial." -ForegroundColor Yellow
        Write-Host "    URL final : $downloadedUrl" -ForegroundColor White
        Write-Host "    Tamaño    : $($fileInfo.Length) bytes" -ForegroundColor White
        Write-Host "    SHA-256   : $sha256" -ForegroundColor Cyan
        Write-Host ""

        $confirmExt = Read-Host "  ¿Confirmas ejecutar este script externo tras revisar su origen y hash? (S/N)"
        if ($confirmExt -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
            Write-Host "  [i] Ejecución cancelada por el usuario." -ForegroundColor DarkGray
            return
        }

        $recheckHash = (Get-FileHash -LiteralPath $tmpScript -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($recheckHash -ne $sha256) {
            throw "Integridad comprometida (TOCTOU): el hash SHA-256 del script cambió antes de ejecutarse."
        }

        $psExe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        if (-not (Test-Path -LiteralPath $psExe)) { $psExe = (Get-Process -Id $PID).Path }
        $pMas = Start-Process -FilePath $psExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-NoExit", "-File", "`"$tmpScript`"") -Wait -PassThru
        if ($pMas -and $pMas.ExitCode -ne 0) {
            Write-Host "  [!] La sesión externa finalizó con código $($pMas.ExitCode)." -ForegroundColor Yellow
        }
    } finally {
        if (Test-Path -LiteralPath $tmpDir) {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Modo desatendido: solo diagnóstico de lectura (SIN imprimir clave OEM en texto plano)
if ($isUnattended) {
    $claveOk = [bool](Obtener-ClaveBIOS)
    $info = Obtener-InfoLicenciaActual
    Write-Host "  Sistema Operativo : $($info.EdicionSO) (Build $($info.Build))" -ForegroundColor White
    Write-Host "  Estado Actual     : $($info.EstadoLicencia)" -ForegroundColor White
    Write-Host "  Clave OEM en BIOS : $(if ($claveOk) { 'Detectada (oculta en modo desatendido)' } else { 'No detectada' })" -ForegroundColor White
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "ExtractorLicenciaOEM_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
            oemKeyPresent    = $claveOk
            windowsActivated = $info.Activado
            licenseStatus    = $info.EstadoLicencia
        }
    }
    exit 0
}

do {
    Mostrar-Banner
    Write-Host "  [1] 🔍 Extraer Clave OEM de BIOS y Auditar Licencia Actual" -ForegroundColor Yellow
    Write-Host "  [2] ⚡ Inyectar y Activar Clave OEM de BIOS en Windows (1-Clic)" -ForegroundColor Green
    Write-Host "  [3] 📋 Exportar Certificado de Licencia a Archivo de Texto" -ForegroundColor Cyan
    Write-Host "  [4] 📜 Diagnóstico Oficial de Licencia (slmgr /xpr & /dli)" -ForegroundColor Magenta
    Write-Host "  [5] 🌐 Descargar y Revisar Script Externo MAS (con SHA-256 y confirmación)" -ForegroundColor Cyan
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-5]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Write-Host "  [*] Interrogando memoria no volátil del firmware UEFI/BIOS..." -ForegroundColor Cyan
            $claveBIOS = Obtener-ClaveBIOS
            $infoActual = Obtener-InfoLicenciaActual

            Write-Host "`n  ╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor DarkCyan
            Write-Host "  ║                FICHA DE AUDITORÍA DE LICENCIAMIENTO            ║" -ForegroundColor DarkCyan
            Write-Host "  ╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor DarkCyan
            Write-Host "    Sistema Operativo : $($infoActual.EdicionSO) (Build $($infoActual.Build))" -ForegroundColor White
            Write-Host "    Estado Actual     : $($infoActual.EstadoLicencia)" -ForegroundColor $(if ($infoActual.Activado) { "Green" } else { "Yellow" })
            Write-Host "    Canal / Tipo      : $($infoActual.DescripcionLic)" -ForegroundColor Gray
            Write-Host "    Clave en Uso      : $($infoActual.ClaveParcialActual)" -ForegroundColor Gray
            Write-Host "  ──────────────────────────────────────────────────────────────────" -ForegroundColor DarkGray

            if ($claveBIOS) {
                Write-Host "    ✨ CLAVE OEM DE FÁBRICA HALLADA EN BIOS (MSDM):" -ForegroundColor Green
                Write-Host "    ===============================================" -ForegroundColor Green
                Write-Host "    🔑 $claveBIOS" -ForegroundColor Yellow
                Write-Host "    ===============================================" -ForegroundColor Green
                Write-Host "    [!] Esta clave es legítima y única de esta computadora." -ForegroundColor Cyan
                Write-Host "    [!] Si Windows no está activado, usa la opción [2] para inyectarla." -ForegroundColor Cyan
            } else {
                Write-Host "    ⚠️ No se halló tabla MSDM válida en el BIOS de este equipo." -ForegroundColor Yellow
                Write-Host "    [i] Típico en PC de escritorio ensambladas o equipos con licencias Retail/KMS." -ForegroundColor DarkGray
            }
            Wait-LicPause
        }

        "2" {
            Mostrar-Banner
            if (-not $isAdmin) {
                Write-Host "  [!] slmgr.vbs /ipk y /ato requieren privilegios de Administrador." -ForegroundColor Yellow
                $elevAns = Read-Host "  ¿Deseas elevar a Administrador ahora? (S/N)"
                if ($elevAns -match '^(?i)(?:s|si|sí|y|yes)$') {
                    if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
                        [void](Assert-SoftTechAdmin -ScriptPath $selfPath)
                    }
                }
                Wait-LicPause
                break
            }

            Write-Host "  [*] Recuperando clave OEM del hardware..." -ForegroundColor Cyan
            $claveBIOS = Obtener-ClaveBIOS
            if (-not $claveBIOS -or -not (Test-ValidProductKey -Candidate $claveBIOS)) {
                Write-Host "`n  [!] Error: No se encontró una clave OEM válida incrustada en el BIOS." -ForegroundColor Red
                Wait-LicPause
                break
            }

            Write-Host "  [+] Clave de Fábrica detectada: $claveBIOS" -ForegroundColor Green
            $confirma = Read-Host "`n  ¿Deseas inyectar esta clave y activar Windows ahora mismo? (S/N)"
            if ($confirma -match '^(?i)(?:s|si|sí|y|yes)$') {
                $slmgr = Join-Path $env:SystemRoot "System32\slmgr.vbs"
                $cscriptExe = Join-Path $env:SystemRoot "System32\cscript.exe"
                Write-Host "`n  [*] Desplegando slmgr.vbs para inyección de clave..." -ForegroundColor Cyan
                $procIpk = Start-Process -FilePath $cscriptExe -ArgumentList @("//nologo", "`"$slmgr`"", "/ipk", $claveBIOS) -Wait -PassThru -NoNewWindow
                if ($procIpk -and $procIpk.ExitCode -ne 0) {
                    Write-Host "  [!] Advertencia: slmgr /ipk retornó código $($procIpk.ExitCode)." -ForegroundColor Yellow
                }

                Write-Host "  [*] Contactando servidores de activación de Microsoft (/ato)..." -ForegroundColor Cyan
                $procAto = Start-Process -FilePath $cscriptExe -ArgumentList @("//nologo", "`"$slmgr`"", "/ato") -Wait -PassThru -NoNewWindow
                if ($procAto -and $procAto.ExitCode -eq 0) {
                    Write-Host "`n  [✓] Proceso de activación finalizado correctamente." -ForegroundColor Green
                } else {
                    $atoCode = if ($procAto) { $procAto.ExitCode } else { -1 }
                    Write-Host "`n  [!] slmgr /ato retornó código $atoCode. Revisa la conexión o licencia." -ForegroundColor Yellow
                }
                Start-Sleep -Seconds 1
                $infoNueva = Obtener-InfoLicenciaActual
                Write-Host "  Nuevo Estado: $($infoNueva.EstadoLicencia)" -ForegroundColor $(if ($infoNueva.Activado) { "Green" } else { "Yellow" })
            }
            Wait-LicPause
        }

        "3" {
            Mostrar-Banner
            $claveBIOS = Obtener-ClaveBIOS
            $infoActual = Obtener-InfoLicenciaActual
            $fecha = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
            $desktopDir = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
                Get-SoftTechFolder -Name "Desktop"
            } else {
                [Environment]::GetFolderPath("Desktop")
            }
            $rutaArchivo = Join-Path $desktopDir "Certificado_Licencia_OEM_$fecha.txt"

            $contenido = @"
================================================================================
  SOFTTECH SOVEREIGN // CERTIFICADO FORENSE DE LICENCIA OEM DE FÁBRICA
================================================================================
  Fecha y Hora       : $(Get-Date -Format "dd/MM/yyyy HH:mm:ss")
  Nombre de Host     : $env:COMPUTERNAME
  Sistema Operativo  : $($infoActual.EdicionSO)
  Compilación Kernel : $($infoActual.Build)
  Estado Actual      : $($infoActual.EstadoLicencia)
  Clave en Uso       : $($infoActual.ClaveParcialActual)
--------------------------------------------------------------------------------
  CLAVE DE FÁBRICA BIOS (MSDM / OA3.0):
  $(if ($claveBIOS) { $claveBIOS } else { "No incrustada en firmware (Placa retail/ensamblado)" })
--------------------------------------------------------------------------------
  Certificado generado automáticamente por la Suite de Mantenimiento SoftTech.
  Guarde este documento en un medio seguro para futuras restauraciones.
================================================================================
"@
            $utf8 = New-Object System.Text.UTF8Encoding($true)
            [System.IO.File]::WriteAllText($rutaArchivo, $contenido, $utf8)

            Write-Host "`n  [✓] Certificado exportado con éxito al Escritorio:" -ForegroundColor Green
            Write-Host "      $rutaArchivo" -ForegroundColor Yellow
            Write-Host "      [AVISO] Si OneDrive sincroniza tu Escritorio, considera moverlo a almacenamiento cifrado/offline." -ForegroundColor DarkYellow
            Start-Process explorer.exe -ArgumentList "/select,`"$rutaArchivo`""
            Wait-LicPause
        }

        "4" {
            Mostrar-Banner
            $slmgr = Join-Path $env:SystemRoot "System32\slmgr.vbs"
            $cscriptExe = Join-Path $env:SystemRoot "System32\cscript.exe"
            Write-Host "  [*] Invocando diagnóstico oficial de licenciamiento de Windows..." -ForegroundColor Cyan
            Write-Host ""
            & $cscriptExe //nologo "$slmgr" /xpr
            Write-Host ""
            & $cscriptExe //nologo "$slmgr" /dli
            Write-Host ""
            Wait-LicPause
        }

        "5" {
            Mostrar-Banner
            Invoke-ExternalActivationScript
            Wait-LicPause
        }
    }
} while ($opcion -ne "0" -and -not [string]::IsNullOrEmpty($opcion))

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "ExtractorLicenciaOEM_LaPlaga" -ExitCode 0 -Status "OK" -Data @{}
}
exit 0
