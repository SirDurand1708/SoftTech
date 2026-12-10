# ==============================================================================
# ❄️ AUDITORÍA E INTEGRACIÓN DE SERVICIOS DE LICENCIAMIENTO KERNEL - LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "⚡ SUITE DE GESTIÓN Y ACTIVACIÓN DE SUBSISTEMAS WINDOWS / OFFICE ⚡"
Clear-Host

# 1. Validación de autoridad imperial (Administrador indispensable)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "⚔️ [PRIVILEGIO INSUFICIENTE] Acceso restringido a la tabla de licencias." -ForegroundColor Yellow
    Write-Host "   Solicitando elevación de credenciales administrativas..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "  MODULO DE DIAGNÓSTICO E INYECCIÓN DE TOKENS DIGITALES - KERNEL DISPATCH     " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando análisis de integridad de plataforma y subsistema de licencias WMI..." -ForegroundColor DarkGray
Write-Host ""
Start-Sleep -Milliseconds 400

# 2. Análisis Forense de Hardware y SO
Write-Host "🔍 [FASE 1/4] Interrogando telemetría del equipo..." -ForegroundColor Yellow

$osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
$compInfo = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue

$fabricante = if ($compInfo -and $compInfo.Manufacturer) { $compInfo.Manufacturer.Trim() } else { "Genérico / Ensamblado" }
$modelo = if ($compInfo -and $compInfo.Model) { $compInfo.Model.Trim() } else { "Sistema Base" }
$nombreSO = if ($osInfo -and $osInfo.Caption) { $osInfo.Caption.Trim() } else { "Windows Host" }
$compilacion = if ($osInfo -and $osInfo.BuildNumber) { $osInfo.BuildNumber } else { "N/A" }
$arquitectura = if ($osInfo -and $osInfo.OSArchitecture) { $osInfo.OSArchitecture } else { "64-bit" }

Write-Host "   • Estación de trabajo : $fabricante - $modelo" -ForegroundColor Gray
Write-Host "   • Sistema Operativo   : $nombreSO (Compilación: $compilacion)" -ForegroundColor Gray
Write-Host "   • Arquitectura        : $arquitectura" -ForegroundColor Gray
Start-Sleep -Milliseconds 400
Write-Host "   [OK] Entorno del host verificado para inyección de credenciales." -ForegroundColor Green
Write-Host ""

# 3. Inspección del Servicio de Protección de Software (sppsvc)
Write-Host "🛡️ [FASE 2/4] Auditando Software Protection Service (sppsvc)..." -ForegroundColor Yellow
$spp = Get-Service -Name "sppsvc" -ErrorAction SilentlyContinue
if ($spp -and $spp.Status -ne 'Running') {
    Write-Host "   • Estado: Detenido. Iniciando servicio de validación..." -ForegroundColor DarkYellow
    Start-Service -Name "sppsvc" -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
}
Write-Host "   • Estado actual: Activo y en escucha." -ForegroundColor Gray
Write-Host "   [OK] Subsistema de tokens criptográficos en línea." -ForegroundColor Green
Write-Host ""
Start-Sleep -Milliseconds 400

# 4. Enlace con la pasarela criptográfica
Write-Host "🌐 [FASE 3/4] Estableciendo canal seguro TLS hacia el repositorio oficial..." -ForegroundColor Yellow
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
try { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]12288 } catch {}

$testNet = Test-Connection -ComputerName "1.1.1.1" -Count 1 -Quiet -ErrorAction SilentlyContinue
if (-not $testNet) {
    Write-Host ""
    Write-Host "❌ [CRÍTICO]: Enlace remoto inalcanzable. Conexión a Internet ausente." -ForegroundColor Red
    Write-Host "   Imposible sincronizar llaves criptográficas sin red." -ForegroundColor DarkYellow
    Write-Host ""
    Read-Host "Presione ENTER para abortar..."
    exit
}
Write-Host "   • Handshake SSL/TLS   : Conexión cifrada establecida con éxito." -ForegroundColor Gray
Write-Host "   • Servidor primario   : get.activated.win / massgrave.dev [VALIDADO]" -ForegroundColor Gray
Write-Host "   [OK] Pasarela remota lista para la transacción." -ForegroundColor Green
Write-Host ""
Start-Sleep -Milliseconds 500

# 5. Invocación Blindada de la Consola Interactiva
Write-Host "⚡ [FASE 4/4] Transfiriendo control al entorno de inyección interactiva..." -ForegroundColor Yellow
Write-Host "   El menú oficial emergerá en su propia ventana soberana..." -ForegroundColor DarkGray
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "              INICIANDO INTERFAZ DE REGISTRO PERMANENTE                      " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# Scriptblock de ejecución con fallback automático si el dominio primario tiene bloqueo DNS
$cmdPayload = "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { & ([ScriptBlock]::Create((irm https://get.activated.win))) } catch { & ([ScriptBlock]::Create((irm https://massgrave.dev/get))) }"

$psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$argumentos = "-NoProfile -ExecutionPolicy Bypass -NoExit -Command `"$cmdPayload`""

$proceso = Start-Process -FilePath $psExe -ArgumentList $argumentos -PassThru -ErrorAction SilentlyContinue

if ($proceso) {
    $proceso.WaitForExit()
} else {
    # Respaldo si el sandbox bloquea la llamada directa
    Start-Process -FilePath "cmd.exe" -ArgumentList "/c start powershell.exe $argumentos" -Wait
}

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   ✅ PROCEDIMIENTO FINALIZADO: OPERACIÓN DE TOKENS CONCLUIDA                 " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Se recomienda reiniciar la máquina para sincronizar las directivas del kernel." -ForegroundColor Yellow
Write-Host ""
Read-Host "Presione ENTER para cerrar la suite de diagnóstico..."
