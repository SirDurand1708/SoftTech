# ==============================================================================
# RESTAURACION TOTAL Y PURGA DEL KERNEL DE WINDOWS - REINO DE LA PLAGA
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "PURIFICACION PROFUNDA DEL KERNEL - EL REY EXANIME"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "PURIFICACION PROFUNDA DEL KERNEL - EL REY EXANIME" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "RepararWindows_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
    if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
            Write-Warning "Se requieren privilegios de Administrador."
            exit 2
        }
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $procElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
            exit $(if ($procElev) { $procElev.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada o denegada: $($_.Exception.Message)"
            exit 2
        }
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if (-not $isUnattended) { Clear-Host }

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       PURIFICACION Y SANACION DE ARCHIVOS DE SISTEMA - ARTHAS                " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando analisis del almacen de componentes, subsistema SFC, red y NTFS..." -ForegroundColor DarkGray
Write-Host ""

$huboErrores = $false
$detalles = @{
    dismScanExit    = $null
    dismRestoreExit = $null
    sfcExit         = $null
    sfcResult       = ""
    chkdskExit      = $null
    disabledSvcs    = @()
}

# Verificar e iniciar servicios vitales de mantenimiento
$servicios = @("wuauserv", "bits", "cryptsvc", "trustedinstaller")
foreach ($srv in $servicios) {
    $s = Get-Service -Name $srv -ErrorAction SilentlyContinue
    if (-not $s) { continue }
    if ($s.StartType -eq "Disabled") {
        $detalles.disabledSvcs += $srv
        Write-Host "  [AVISO] El servicio '$srv' esta DESHABILITADO. DISM/RestoreHealth podria fallar si requiere Windows Update o TrustedInstaller." -ForegroundColor Yellow
        continue
    }
    if ($s.Status -ne "Running") {
        try {
            Start-Service -Name $srv -ErrorAction Stop
        } catch {
            Write-Host "  [AVISO] No se pudo iniciar el servicio '$srv': $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }
}

# Helper seguro de encoding OEM para herramientas nativas de Windows
function Get-OemEncodingSafe {
    try {
        $cp = [System.Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
        return [System.Text.Encoding]::GetEncoding($cp)
    } catch {
        return [System.Text.Encoding]::UTF8
    }
}

# Funcion tactica para ejecutar DISM mostrando progreso limpio y sin deadlock de stderr
function Invoke-DismLimpio {
    param(
        [Parameter(Mandatory = $true)][string]$Argumentos,
        [Parameter(Mandatory = $true)][string]$Actividad
    )

    $oemEnc = Get-OemEncodingSafe
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "dism.exe"
    $psi.Arguments = $Argumentos
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $oemEnc
    $psi.StandardErrorEncoding = $oemEnc
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $proceso = New-Object System.Diagnostics.Process
    $proceso.StartInfo = $psi
    $salidaBuilder = New-Object System.Text.StringBuilder
    $errText = ""
    $rc = -1

    try {
        [void]$proceso.Start()
        $errTask = $proceso.StandardError.ReadToEndAsync()

        while (-not $proceso.StandardOutput.EndOfStream) {
            $linea = $proceso.StandardOutput.ReadLine()
            if ($linea) {
                [void]$salidaBuilder.AppendLine($linea)
                if ($linea -match '(\d{1,3}(?:[.,]\d+)?)%') {
                    $numStr = $matches[1].Replace(',', '.')
                    $pctVal = 0.0
                    if ([double]::TryParse($numStr, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$pctVal)) {
                        $porcentaje = [math]::Min(100, [math]::Max(0, [math]::Round($pctVal)))
                        Write-Progress -Activity $Actividad -Status "Purificando componentes: $porcentaje%" -PercentComplete $porcentaje
                    }
                }
            }
        }

        $proceso.WaitForExit()
        $errText = $errTask.GetAwaiter().GetResult()
        $rc = $proceso.ExitCode
    } catch {
        $errText = $_.Exception.Message
        $rc = -1
    } finally {
        Write-Progress -Activity $Actividad -Completed
        if ($proceso) {
            $proceso.Dispose()
        }
    }

    return [PSCustomObject]@{
        ExitCode = $rc
        Output   = $salidaBuilder.ToString()
        Error    = $errText
    }
}

# 2. DIAGNOSTICO DEL ALMACEN (SCANHEALTH)
Write-Host "[1/5] Escaneando corrupcion en el almacen de componentes (ScanHealth)..." -ForegroundColor Yellow
$resScan = Invoke-DismLimpio -Argumentos "/online /cleanup-image /scanhealth" -Actividad "Sondeo de Integridad DISM"
$detalles.dismScanExit = $resScan.ExitCode
$reporteScan = $resScan.Output

$corrupcionDetectada = $false
if ($resScan.ExitCode -ne 0) {
    $huboErrores = $true
    $snippet = if ($resScan.Error) { $resScan.Error.Trim() } else { ($reporteScan.Trim() -split "`r?`n" | Select-Object -Last 3) -join " | " }
    Write-Host "  [ERROR] DISM ScanHealth fallo (Codigo: $($resScan.ExitCode))." -ForegroundColor Red
    if ($snippet) {
        Write-Host "          Detalle: $snippet" -ForegroundColor DarkRed
    }
} else {
    # Deteccion multilingue (Espanol e Ingles): evaluar irreparable ANTES de reparable
    $esIrreparable = ($reporteScan -match "(?:not repairable|no se puede reparar|irrecuperable)")
    $esLimpio = ($reporteScan -match "(?:No se detectaron da.os|No component store corruption detected)")
    $esDanado = ($reporteScan -match "(?:The component store is repairable|corruption detected|Se detectaron da.os|Se puede reparar el almac.n)")

    if ($esIrreparable) {
        $huboErrores = $true
        Write-Host "  [ERROR CRITICO] El almacen de componentes presenta corrupcion NO reparable." -ForegroundColor Red
    } elseif ($esDanado -and -not $esLimpio) {
        Write-Host "  [CORRUPCION DETECTADA] El almacen esta danado pero es recuperable." -ForegroundColor Red
        $corrupcionDetectada = $true
    } elseif ($esLimpio) {
        Write-Host "  [IMPOLUTO] Almacen de componentes integro, sin discrepancias de manifiesto." -ForegroundColor Green
    } else {
        Write-Host "  [AVISO] DISM ScanHealth finalizo con codigo 0, pero no devolvio mensaje concluyente." -ForegroundColor Yellow
    }
}
Write-Host ""

# 3. RESTAURACION CONTROLADA (RESTOREHEALTH)
if ($corrupcionDetectada) {
    Write-Host "[2/5] Restaurando imagen viva desde repositorios (RestoreHealth)..." -ForegroundColor Yellow
    Write-Host "   (Descargando binarios integros en segundo plano)..." -ForegroundColor DarkGray

    $resRestore = Invoke-DismLimpio -Argumentos "/online /cleanup-image /restorehealth" -Actividad "Restauracion de Cargas Utiles DISM"
    $detalles.dismRestoreExit = $resRestore.ExitCode
    if ($resRestore.ExitCode -eq 0) {
        Write-Host "  [EXITO] Almacen de componentes reconstruido satisfactoriamente." -ForegroundColor Green
    } else {
        $huboErrores = $true
        $snippetR = if ($resRestore.Error) { $resRestore.Error.Trim() } else { ($resRestore.Output.Trim() -split "`r?`n" | Select-Object -Last 3) -join " | " }
        Write-Host "  [ERROR] DISM RestoreHealth fallo (Codigo: $($resRestore.ExitCode))." -ForegroundColor Red
        if ($snippetR) {
            Write-Host "          Detalle: $snippetR" -ForegroundColor DarkRed
        }
    }
} elseif ($resScan.ExitCode -ne 0) {
    Write-Host "[2/5] Fase de restauracion omitida porque ScanHealth reporto error." -ForegroundColor DarkYellow
} else {
    Write-Host "[2/5] Fase de descarga omitida (El almacen se encuentra en armonia)." -ForegroundColor Green
}
Write-Host ""

# 4. INSPECCION Y CIRUGIA DE ARCHIVOS PROTEGIDOS (SFC /SCANNOW)
Write-Host "[3/5] Escaneando y reparando archivos de sistema (SFC /Scannow)..." -ForegroundColor Yellow
Write-Host "   (Verificando firmas binarias y tablas hash)..." -ForegroundColor DarkGray

$psiSfc = New-Object System.Diagnostics.ProcessStartInfo
$psiSfc.FileName = "sfc.exe"
$psiSfc.Arguments = "/scannow"
$psiSfc.RedirectStandardOutput = $true
$psiSfc.RedirectStandardError = $true
$psiSfc.StandardOutputEncoding = [System.Text.Encoding]::Unicode
$psiSfc.StandardErrorEncoding = [System.Text.Encoding]::Unicode
$psiSfc.UseShellExecute = $false
$psiSfc.CreateNoWindow = $true

$procSfc = $null
$sfcOutput = New-Object System.Text.StringBuilder
$sfcErrText = ""
$sfcExitCode = -1

try {
    $procSfc = [System.Diagnostics.Process]::Start($psiSfc)
    $sfcErrTask = $procSfc.StandardError.ReadToEndAsync()
    $charBuffer = New-Object char[] 128

    while (-not $procSfc.StandardOutput.EndOfStream) {
        $readCount = $procSfc.StandardOutput.Read($charBuffer, 0, $charBuffer.Length)
        if ($readCount -gt 0) {
            $chunk = (New-Object string ($charBuffer, 0, $readCount)).Replace("`0", "")
            [void]$sfcOutput.Append($chunk)
            if ($chunk -match '(\d{1,3})%') {
                $porcSfc = [math]::Min(100, [math]::Max(0, [int]$matches[1]))
                Write-Progress -Activity "Cirugia del Kernel (SFC)" -Status "Comprobacion de archivos: $porcSfc%" -PercentComplete $porcSfc
            }
        }
    }

    $procSfc.WaitForExit()
    $sfcErrText = $sfcErrTask.GetAwaiter().GetResult().Replace("`0", "")
    $sfcExitCode = $procSfc.ExitCode
} catch {
    $sfcErrText = $_.Exception.Message
    $sfcExitCode = -1
} finally {
    Write-Progress -Activity "Cirugia del Kernel (SFC)" -Completed
    if ($procSfc) {
        $procSfc.Dispose()
    }
}

$detalles.sfcExit = $sfcExitCode
$sfcTexto = $sfcOutput.ToString().Replace("`0", "")

# Evaluar patrones de texto ANTES de asumir exito por ExitCode == 0
if ($sfcTexto -match "(?:no pudo reparar|unable to fix|could not repair)") {
    $huboErrores = $true
    $detalles.sfcResult = "Irreparable"
    Write-Host "  [ERROR] SFC detecto archivos danados pero no pudo reparar algunos (Codigo: $sfcExitCode)." -ForegroundColor Red
} elseif ($sfcTexto -match "(?:encontr.{1,3}\s+archivos da.ados y los repar|found corrupt files and successfully repaired)") {
    $detalles.sfcResult = "Repaired"
    Write-Host "  [EXITO] SFC detecto archivos danados y los restauro satisfactoriamente." -ForegroundColor Green
} elseif ($sfcTexto -match "(?:no encontr.{1,3}\s+ninguna infracci|did not find any integrity violations)") {
    $detalles.sfcResult = "Clean"
    Write-Host "  [OK] Integridad de archivos de sistema validada al 100% (Sin infracciones)." -ForegroundColor Green
} elseif ($sfcExitCode -ne 0) {
    $huboErrores = $true
    $detalles.sfcResult = "Failed"
    Write-Host "  [ERROR] SFC concluyo con errores (Codigo de salida: $sfcExitCode)." -ForegroundColor Red
    if ($sfcErrText.Trim()) {
        Write-Host "          Detalle: $($sfcErrText.Trim())" -ForegroundColor DarkRed
    }
} else {
    $detalles.sfcResult = "Unknown"
    Write-Host "  [AVISO] SFC concluyo el analisis (Codigo de salida: $sfcExitCode)." -ForegroundColor Cyan
}
Write-Host ""

# 5. SANEAMIENTO DE RED Y PROTOCOLOS WINSOCK
Write-Host "[4/5] Restableciendo catalogos de sockets y resolucion de red..." -ForegroundColor Yellow
$ipResetLog = Join-Path ([System.IO.Path]::GetTempPath()) "softtech_ipreset_$([guid]::NewGuid().ToString('N')).log"
$winsockExit = -1
$ipResetExit = -1
try {
    & netsh.exe winsock reset | Out-Null
    $winsockExit = $LASTEXITCODE
    & netsh.exe int ip reset "$ipResetLog" | Out-Null
    $ipResetExit = $LASTEXITCODE
} finally {
    if (Test-Path -LiteralPath $ipResetLog) {
        Remove-Item -LiteralPath $ipResetLog -Force -ErrorAction SilentlyContinue
    }
}
$dnsOk = $false
try {
    Clear-DnsClientCache -ErrorAction Stop
    $dnsOk = $true
} catch {
    Write-Host "  [AVISO] No se pudo limpiar cache DNS: $($_.Exception.Message)" -ForegroundColor DarkYellow
}
if ($winsockExit -eq 0 -and $ipResetExit -eq 0 -and $dnsOk) {
    Write-Host "  [OK] Protocolos TCP/IP, Winsock y cache DNS purificados." -ForegroundColor Green
} else {
    $huboErrores = $true
    Write-Host "  [AVISO] Saneamiento de red con incidencias (winsock=$winsockExit, ipreset=$ipResetExit, dns=$dnsOk)." -ForegroundColor Yellow
}
Write-Host ""

# 6. INTEGRIDAD LOGICA DEL SISTEMA DE ARCHIVOS NTFS
$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
Write-Host "[5/5] Inspeccionando volumen de sistema $sysDrive (CHKDSK)..." -ForegroundColor Yellow
$chkExit = -1
try {
    $pChk = Start-Process -FilePath "chkdsk.exe" -ArgumentList "$sysDrive /scan /perf" -NoNewWindow -Wait -PassThru -ErrorAction Stop
    $chkExit = if ($pChk) { $pChk.ExitCode } else { -1 }
} catch {
    Write-Host "  [ERROR] No se pudo ejecutar chkdsk.exe: $($_.Exception.Message)" -ForegroundColor Red
    $chkExit = -1
}
$detalles.chkdskExit = $chkExit

switch ($chkExit) {
    0 {
        Write-Host ""
        Write-Host "  [OK] Sistema de archivos NTFS integro, sin anomalias en metadatos." -ForegroundColor Green
    }
    1 {
        Write-Host ""
        Write-Host "  [EXITO] CHKDSK detecto y corrigio errores menores en linea." -ForegroundColor Yellow
    }
    2 {
        Write-Host ""
        Write-Host "  [AVISO] CHKDSK realizo limpieza menor del volumen (Codigo: 2)." -ForegroundColor Cyan
    }
    3 {
        $huboErrores = $true
        Write-Host ""
        Write-Host "  [ATENCION] CHKDSK encontro errores en el volumen que requieren reparacion offline (Codigo: 3)." -ForegroundColor Red
        Write-Host "             Programa una revision al reiniciar con: chkdsk $sysDrive /f" -ForegroundColor DarkYellow
    }
    default {
        $huboErrores = $true
        Write-Host ""
        Write-Host "  [ERROR] CHKDSK reporto un estado inesperado (Codigo: $chkExit)." -ForegroundColor Red
    }
}
Write-Host ""

$finalExit = if ($huboErrores) { 1 } else { 0 }
$finalStatus = if ($finalExit -eq 0) { "OK" } else { "ERROR" }

if ($finalExit -eq 0) {
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "   EL SISTEMA HA SIDO PURIFICADO Y SUS DEFENSAS RESTAURADAS                   " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "Reinicia el equipo para asentar los componentes reparados en frio." -ForegroundColor Yellow
} else {
    Write-Host "==============================================================================" -ForegroundColor Red
    Write-Host "   PURIFICACION COMPLETADA CON ADVERTENCIAS O ERRORES (CODIGO $finalExit)     " -ForegroundColor Red
    Write-Host "==============================================================================" -ForegroundColor Red
    Write-Host "Revisa los detalles en rojo arriba antes de reiniciar." -ForegroundColor Yellow
}
Write-Host ""

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "RepararWindows_LaPlaga" -ExitCode $finalExit -Status $finalStatus -Data $detalles
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para disolver esta consola..." -ExitCode $finalExit
} elseif (-not $isUnattended) {
    [void](Read-Host "Presiona Enter para disolver esta consola...")
}

exit $finalExit
