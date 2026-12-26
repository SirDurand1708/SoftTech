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

# Forzar codificación UTF-8 en consola
try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // EXTRACTOR DE LICENCIAS OEM & BIOS"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // BÓVEDA & EXTRACTOR DE LICENCIA OEM ⚔️       ║
║             Interrogatorio de Tablas MSDM/OA3.0 en Firmware UEFI/BIOS        ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Obtener-ClaveBIOS {
    $clave = $null
    
    # Intento 1: SoftwareLicensingService vía CIM
    try {
        $sls = Get-CimInstance SoftwareLicensingService -ErrorAction SilentlyContinue
        if ($sls -and $sls.OA3xOriginalProductKey) {
            $clave = $sls.OA3xOriginalProductKey.Trim()
        }
    } catch {}

    # Intento 2: ACPI MSDM Table directa en registro
    if (-not $clave) {
        try {
            $acpi = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\mssmbios\Data" -ErrorAction SilentlyContinue).SMBiosData
            if ($acpi) {
                $asciiStr = [System.Text.Encoding]::ASCII.GetString($acpi)
                if ($asciiStr -match "([A-Z0-9]{5}-[A-Z0-9]{5}-[A-Z0-9]{5}-[A-Z0-9]{5}-[A-Z0-9]{5})") {
                    $clave = $matches[1]
                }
            }
        } catch {}
    }

    return $clave
}

function Obtener-InfoLicenciaActual {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue | Select-Object -First 1

    return [PSCustomObject]@{
        EdicionSO          = if ($os.Caption) { $os.Caption } else { "Windows Desconocido" }
        Version            = if ($os.Version) { $os.Version } else { "N/A" }
        Build              = if ($os.BuildNumber) { $os.BuildNumber } else { "N/A" }
        ClaveParcialActual = if ($lic.PartialProductKey) { "*****-*****-*****-****-$($lic.PartialProductKey)" } else { "No detectada" }
        DescripcionLic     = if ($lic.Description) { $lic.Description } else { "Canal Desconocido" }
        EstadoLicencia     = switch ($lic.LicenseStatus) {
            1 { "Licenciado Permanentemente (Genuino)" }
            2 { "Periodo de Gracia Inicial" }
            3 { "Periodo de Gracia Adicional" }
            4 { "Periodo de Gracia por No Tolerancia" }
            5 { "Notificación de Not Genuine" }
            default { "No activado / Estado $($lic.LicenseStatus)" }
        }
    }
}

do {
    Mostrar-Banner
    Write-Host "  [1] 🔍 Extraer Clave OEM de BIOS y Auditar Licencia Actual" -ForegroundColor Yellow
    Write-Host "  [2] ⚡ Inyectar y Activar Clave OEM de BIOS en Windows (1-Clic)" -ForegroundColor Green
    Write-Host "  [3] 📋 Exportar Certificado de Licencia a Archivo de Texto" -ForegroundColor Cyan
    Write-Host "  [4] 📜 Diagnóstico Oficial de Licencia (slmgr /xpr & /dli)" -ForegroundColor Magenta
    Write-Host "  [5] ⚡ Lanzar Activador Universal MAS (Windows / Office HWID/KMS38)" -ForegroundColor Cyan
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-5]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Write-Host "  [*] Interrogando memoria no volátil del firmware UEFI/BIOS..." -ForegroundColor Cyan
            Start-Sleep -Milliseconds 600
            
            $claveBIOS = Obtener-ClaveBIOS
            $infoActual = Obtener-InfoLicenciaActual

            Write-Host "`n  ╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor DarkCyan
            Write-Host "  ║                FICHA DE AUDITORÍA DE LICENCIAMIENTO            ║" -ForegroundColor DarkCyan
            Write-Host "  ╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor DarkCyan
            Write-Host "    Sistema Operativo : $($infoActual.EdicionSO) (Build $($infoActual.Build))" -ForegroundColor White
            Write-Host "    Estado Actual     : $($infoActual.EstadoLicencia)" -ForegroundColor $(if ($infoActual.EstadoLicencia -like "*Permanent*") { "Green" } else { "Yellow" })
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
                Write-Host "    ⚠️ No se halló tabla MSDM en el BIOS de este equipo." -ForegroundColor Yellow
                Write-Host "    [i] Típico en PC de escritorio ensambladas o equipos con licencias Retail/KMS." -ForegroundColor DarkGray
            }
            Write-Host ""
            Pause
        }

        "2" {
            Mostrar-Banner
            Write-Host "  [*] Recuperando clave OEM del hardware..." -ForegroundColor Cyan
            $claveBIOS = Obtener-ClaveBIOS
            if (-not $claveBIOS) {
                Write-Host "`n  [!] Error: No se encontró una clave de producto incrustada en el BIOS." -ForegroundColor Red
                Write-Host "      No se puede activar automáticamente mediante OA3.0." -ForegroundColor Yellow
                Pause
                break
            }

            Write-Host "  [+] Clave de Fábrica detectada: $claveBIOS" -ForegroundColor Green
            $confirma = Read-Host "`n  ¿Deseas inyectar esta clave y activar Windows ahora mismo? (S/N)"
            if ($confirma -eq "S" -or $confirma -eq "s") {
                Write-Host "`n  [*] Desplegando slmgr.vbs para inyección de clave..." -ForegroundColor Cyan
                $procIpk = Start-Process -FilePath "cscript.exe" -ArgumentList "//nologo `"$env:SystemRoot\System32\slmgr.vbs`" /ipk $claveBIOS" -Wait -PassThru -NoNewWindow
                if ($procIpk.ExitCode -ne 0) {
                    Write-Host "  [!] Advertencia: slmgr /ipk retorno codigo $($procIpk.ExitCode)." -ForegroundColor Yellow
                }

                Write-Host "  [*] Contactando servidores de activación de Microsoft (/ato)..." -ForegroundColor Cyan
                $procAto = Start-Process -FilePath "cscript.exe" -ArgumentList "//nologo `"$env:SystemRoot\System32\slmgr.vbs`" /ato" -Wait -PassThru -NoNewWindow
                if ($procAto.ExitCode -eq 0) {
                    Write-Host "`n  [✓] Proceso de activación finalizado correctamente." -ForegroundColor Green
                } else {
                    Write-Host "`n  [!] slmgr /ato retorno codigo $($procAto.ExitCode). Revisa la conexión o licencia." -ForegroundColor Yellow
                }
                Write-Host "  Verificando estado inmediato..." -ForegroundColor Gray
                Start-Sleep -Seconds 1

                $infoNueva = Obtener-InfoLicenciaActual
                Write-Host "  Nuevo Estado: $($infoNueva.EstadoLicencia)" -ForegroundColor $(if ($infoNueva.EstadoLicencia -like "*Permanent*") { "Green" } else { "Yellow" })
            }
            Pause
        }

        "3" {
            Mostrar-Banner
            $claveBIOS = Obtener-ClaveBIOS
            $infoActual = Obtener-InfoLicenciaActual
            $fecha = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
            $rutaArchivo = "$env:USERPROFILE\Desktop\Certificado_Licencia_OEM_$fecha.txt"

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
            Start-Process explorer.exe -ArgumentList "/select,`"$rutaArchivo`""
            Pause
        }

        "4" {
            Mostrar-Banner
            Write-Host "  [*] Invocando diagnóstico oficial de licenciamiento de Windows..." -ForegroundColor Cyan
            Write-Host ""
            cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /xpr
            Write-Host ""
            cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /dli
            Write-Host ""
            Pause
        }

        "5" {
            Mostrar-Banner
            Write-Host "  [*] Estableciendo canal TLS 1.2+ hacia get.activated.win / massgrave.dev..." -ForegroundColor Cyan
            [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
            try { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]12288 } catch {}
            $cmdPayload = "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { & ([ScriptBlock]::Create((irm https://get.activated.win))) } catch { & ([ScriptBlock]::Create((irm https://massgrave.dev/get))) }"
            $psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
            $pMas = Start-Process -FilePath $psExe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -NoExit -Command `"$cmdPayload`"" -PassThru -ErrorAction SilentlyContinue
            if ($pMas) { $pMas.WaitForExit() }
        }
    }
} while ($opcion -ne "0" -and -not [string]::IsNullOrEmpty($opcion))
