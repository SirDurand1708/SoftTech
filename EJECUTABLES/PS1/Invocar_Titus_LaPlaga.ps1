# ==============================================================================
# ❄️ INVOCACIÓN SUPREMA DE TITUS WINUTIL - SINCRONÍA RESTAURADA - LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "❄️ INVOCADOR DE TITUS TECH - EL REY EXÁNIME ❄️"
Clear-Host

# 0. Validación de corona (Administrador obligatorio para WinUtil)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "⚔️ [ELEVACIÓN] Los privilegios son insuficientes para ejecutar optimizaciones de kernel." -ForegroundColor Yellow
    Write-Host "   Invocando la autoridad de Frostmourne..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 ABRIENDO EL PORTAL A CHRIS TITUS WINUTIL - ARTHAS ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Comprobación de comunicación exterior
Write-Host "🌐 [1/2] Verificando vínculo con los reinos de Internet..." -ForegroundColor Yellow
$probeHost = "1.1.1.1"
$conexion = Test-Connection -ComputerName $probeHost -Count 1 -Quiet -ErrorAction SilentlyContinue

if (-not $conexion) {
    Write-Host ""
    Write-Host "💀 [ERROR FATAL] No hay eco exterior. Conexión a Internet ausente." -ForegroundColor Red
    Write-Host ""
    Read-Host "Presiona Enter para cerrar el portal..."
    exit
}

Write-Host "  [OK] Conexión firme y bendecida por la Plaga." -ForegroundColor Green
Write-Host ""

# 2. Despliegue del motor gráfico de Chris Titus
Write-Host "⚡ [2/2] Desplegando el motor gráfico de Chris Titus..." -ForegroundColor Yellow
Write-Host "   El arsenal nativo emergerá en su propia ventana soberana." -ForegroundColor DarkGray
Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   ❄️ PORTAL ABIERTO CON ÉXITO: TITUS ENTRA EN BATALLA ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# 3. Invocar PowerShell nativo con soporte TLS y fallback
$cmdPayload = "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { irm https://christitus.com/win | iex } catch { irm https://raw.githubusercontent.com/ChrisTitusTech/winutil/main/winutil.ps1 | iex }"
$psNative = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$argumentos = "-NoProfile -ExecutionPolicy Bypass -Sta -WindowStyle Normal -Command `"$cmdPayload`""

# -Wait congela este script hasta que se cierre la ventana de Titus
Start-Process -FilePath $psNative -ArgumentList $argumentos -Wait

Write-Host ""
Write-Host "❄️ La sesión de Chris Titus ha concluido. El Rey Exánime retoma el control." -ForegroundColor Green
Write-Host ""
Read-Host "Presiona Enter para disolver esta consola..."
