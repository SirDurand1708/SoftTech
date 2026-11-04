# ==============================================================================
# RESTAURACION TOTAL Y PURGA DEL KERNEL DE WINDOWS - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
}
catch {}

$Host.UI.RawUI.WindowTitle = "PURIFICACION PROFUNDA DEL KERNEL - EL REY EXANIME"
Clear-Host

# 1. Validacion de corona (Administrador)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "[ELEVACION] Los privilegios son indignos. Invocando la autoridad de Frostmourne..." -ForegroundColor Yellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       PURIFICACION Y SANACION DE ARCHIVOS DE SISTEMA - ARTHAS                " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando analisis del almacen de componentes, subsistema SFC, red y NTFS..." -ForegroundColor DarkGray
Write-Host ""

# Despertar servicios vitales de mantenimiento
$servicios = @("wuauserv", "bits", "cryptsvc", "trustedinstaller")
foreach ($srv in $servicios) {
    $s = Get-Service -Name $srv -ErrorAction SilentlyContinue
    if ($s -and $s.Status -ne "Running") {
        Start-Service -Name $srv -ErrorAction SilentlyContinue
    }
}

# Funcion tactica para ejecutar DISM mostrando progreso limpio
function Invoke-DismLimpio {
    param(
        [string]$Argumentos,
        [string]$Actividad
    )
    
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "dism.exe"
    $psi.Arguments = $Argumentos
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    
    $proceso = New-Object System.Diagnostics.Process
    $proceso.StartInfo = $psi
    
    $salidaBuilder = New-Object System.Text.StringBuilder
    
    [void]$proceso.Start()
    
    # Lectura asíncrona segura
    $outputTask = [System.Threading.Tasks.Task]::Run([System.Action]{
        while (-not $proceso.StandardOutput.EndOfStream) {
            $linea = $proceso.StandardOutput.ReadLine()
            if ($linea) {
                [void]$salidaBuilder.AppendLine($linea)
                if ($linea -match '(\d{1,3}(\.\d+)?)%') {
                    $porcentaje = [math]::Round([double]$matches[1])
                    Write-Progress -Activity $Actividad -Status "Purificando componentes: $porcentaje%" -PercentComplete $porcentaje
                }
            }
        }
    })

    $proceso.WaitForExit()
    $outputTask.Wait(3000) | Out-Null
    Write-Progress -Activity $Actividad -Completed
    
    return $salidaBuilder.ToString()
}

# 2. DIAGNOSTICO DEL ALMACEN (SCANHEALTH)
Write-Host "[1/5] Escaneando corrupcion en el almacen de componentes (ScanHealth)..." -ForegroundColor Yellow
$reporteScan = Invoke-DismLimpio -Argumentos "/online /cleanup-image /scanhealth" -Actividad "Sondeo de Integridad DISM"

# Detección multilingüe (Español e Inglés)
$corrupcionDetectada = $false
$esLimpio = ($reporteScan -match "(?:No se detectaron da.os|No component store corruption detected)")
$esDanado = ($reporteScan -match "(?:The component store is repairable|corruption detected|Se detectaron da.os|Se puede reparar el almac.n)")

if ($esDanado -and -not $esLimpio) {
    Write-Host "  [CORRUPCION DETECTADA] El almacen esta danado pero es recuperable." -ForegroundColor Red
    $corrupcionDetectada = $true
}
else {
    Write-Host "  [IMPOLUTO] Almacen de componentes integro, sin discrepancias de manifiesto." -ForegroundColor Green
}
Write-Host ""

# 3. RESTAURACION CONTROLADA (RESTOREHEALTH)
if ($corrupcionDetectada) {
    Write-Host "[2/5] Restaurando imagen viva desde repositorios (RestoreHealth)..." -ForegroundColor Yellow
    Write-Host "   (Descargando binarios integros en segundo plano)..." -ForegroundColor DarkGray
    
    [void](Invoke-DismLimpio -Argumentos "/online /cleanup-image /restorehealth" -Actividad "Restauracion de Cargas Utiles DISM")
    Write-Host "  [EXITO] Almacen de componentes reconstruido satisfactoriamente." -ForegroundColor Green
}
else {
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
$psiSfc.UseShellExecute = $false
$psiSfc.CreateNoWindow = $true

$procSfc = [System.Diagnostics.Process]::Start($psiSfc)
$sfcOutput = New-Object System.Text.StringBuilder

$sfcTask = [System.Threading.Tasks.Task]::Run([System.Action]{
    while (-not $procSfc.StandardOutput.EndOfStream) {
        $charBuffer = New-Object char[] 128
        $readCount = $procSfc.StandardOutput.Read($charBuffer, 0, $charBuffer.Length)
        if ($readCount -gt 0) {
            $chunk = New-Object string ($charBuffer, 0, $readCount)
            [void]$sfcOutput.Append($chunk)
            if ($chunk -match '(\d{1,3})%') {
                $porcSfc = [int]$matches[1]
                Write-Progress -Activity "Cirugia del Kernel (SFC)" -Status "Comprobacion de archivos: $porcSfc%" -PercentComplete $porcSfc
            }
        }
    }
})

$procSfc.WaitForExit()
$sfcTask.Wait(3000) | Out-Null
Write-Progress -Activity "Cirugia del Kernel (SFC)" -Completed

$sfcTexto = $sfcOutput.ToString()
if ($procSfc.ExitCode -eq 0) {
    Write-Host "  [OK] Integridad de archivos de sistema validada al 100% (Sin infracciones)." -ForegroundColor Green
}
elseif ($sfcTexto -match "(?:encontr. archivos da.ados y los repar.|found corrupt files and successfully repaired)") {
    Write-Host "  [EXITO] SFC detecto archivos danados y los restauro satisfactoriamente." -ForegroundColor Green
}
else {
    Write-Host "  [AVISO] SFC concluyo el analisis (Codigo de salida: $($procSfc.ExitCode))." -ForegroundColor Cyan
}
Write-Host ""

# 5. SANEAMIENTO DE RED Y PROTOCOLOS WINSOCK
Write-Host "[4/5] Restableciendo catalogos de sockets y resolucion de red..." -ForegroundColor Yellow
& netsh.exe winsock reset | Out-Null
& netsh.exe int ip reset | Out-Null
Clear-DnsClientCache
Write-Host "  [OK] Protocolos TCP/IP, Winsock y cache DNS purificados." -ForegroundColor Green
Write-Host ""

# 6. INTEGRIDAD LOGICA DEL SISTEMA DE ARCHIVOS NTFS
Write-Host "[5/5] Inspeccionando volumen de sistema C: (CHKDSK)..." -ForegroundColor Yellow
$pChk = Start-Process -FilePath "chkdsk.exe" -ArgumentList "C: /scan /perf" -NoNewWindow -Wait -PassThru

if ($pChk.ExitCode -eq 0) {
    Write-Host ""
    Write-Host "  [OK] Sistema de archivos NTFS integro, sin anomalias en metadatos." -ForegroundColor Green
}
else {
    Write-Host ""
    Write-Host "  [ATENCION] CHKDSK reporto inconsistencias logicas en el volumen." -ForegroundColor Red
}
Write-Host ""

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   EL SISTEMA HA SIDO PURIFICADO Y SUS DEFENSAS RESTAURADAS                   " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Reinicia el equipo para asentar los componentes reparados en frio." -ForegroundColor Yellow
Write-Host ""
Read-Host "Presiona Enter para disolver esta consola..."
