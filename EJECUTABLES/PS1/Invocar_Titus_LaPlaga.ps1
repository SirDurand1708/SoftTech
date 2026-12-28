# ==============================================================================
# ❄️ INVOCACIÓN SUPREMA DE TITUS WINUTIL - SINCRONÍA RESTAURADA - LA PLAGA ❄️
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "❄️ INVOCADOR DE TITUS TECH - EL REY EXÁNIME ❄️"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "❄️ INVOCADOR DE TITUS TECH - EL REY EXÁNIME ❄️" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if ($isUnattended) {
    Write-Warning "[ABORTADO] Invocar_Titus_LaPlaga lanza una GUI interactiva y no se ejecuta en modo desatendido."
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Invocar_Titus_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "UnattendedNotAllowed" }
    }
    exit 2
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "Invocar_Titus_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not ([Security.Principal.WindowsPrincipal]$currentIdentity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $procElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
            exit $(if ($procElev) { $procElev.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
            exit 2
        }
    }
}

Clear-Host
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 ABRIENDO EL PORTAL A CHRIS TITUS WINUTIL - ARTHAS ❄️" -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Comprobación de comunicación exterior vía TCP TLS (sin ICMP bloqueable)
Write-Host "🌐 [1/2] Verificando vínculo con los reinos de Internet..." -ForegroundColor Yellow
$wanOk = $false
if (Get-Command Test-SoftTechWan -ErrorAction SilentlyContinue) {
    $wanOk = Test-SoftTechWan -TargetHost "christitus.com" -Port 443 -TimeoutMs 2500
    if (-not $wanOk) {
        $wanOk = Test-SoftTechWan -TargetHost "raw.githubusercontent.com" -Port 443 -TimeoutMs 2500
    }
}

if (-not $wanOk) {
    Write-Host ""
    Write-Host "💀 [ERROR FATAL] Sin conectividad HTTPS hacia christitus.com ni raw.githubusercontent.com." -ForegroundColor Red
    Write-Host ""
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Invocar_Titus_LaPlaga" -ExitCode 1 -Status "ERROR" -Data @{ reason = "NoInternet" }
    }
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "Presiona Enter para cerrar el portal..." -ExitCode 1
    } else {
        [void](Read-Host "Presiona Enter para cerrar el portal...")
    }
    exit 1
}

Write-Host "  [OK] Conexión firme y bendecida por la Plaga." -ForegroundColor Green
Write-Host ""

# 2. Descargar script a archivo temporal GUID, mostrar SHA-256 y pedir confirmación (sin pipe a iex)
Write-Host "⚡ [2/2] Descargando Chris Titus WinUtil para inspección previa..." -ForegroundColor Yellow
$urls = @(
    "https://christitus.com/win",
    "https://raw.githubusercontent.com/ChrisTitusTech/winutil/main/winutil.ps1"
)
$allowedHosts = @("christitus.com", "raw.githubusercontent.com", "github.com")
$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("SoftTech_WinUtil_" + [guid]::NewGuid().ToString("N"))
$tmpWinUtil = Join-Path $tmpDir "winutil.ps1"
$exitCode = 0
$status = "OK"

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

    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $downloadedUrl = $null
    $lastErr = ""

    foreach ($u in $urls) {
        if ($u -notmatch '^https://') { continue }
        try {
            $resp = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 25 -ErrorAction Stop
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
            if ([string]::IsNullOrWhiteSpace($content) -or ($content.TrimStart() -match '^(?i)(?:<!DOCTYPE\s+html|<html\b)')) {
                throw "El servidor devolvió un documento vacío o HTML."
            }
            [System.IO.File]::WriteAllText($tmpWinUtil, $content, [System.Text.UTF8Encoding]::new($true))
            $downloadedUrl = $finalUri.AbsoluteUri
            break
        } catch {
            $lastErr = $_.Exception.Message
        }
    }

    if (-not $downloadedUrl -or -not (Test-Path -LiteralPath $tmpWinUtil)) {
        Write-Host "💀 [ERROR] No se pudo descargar WinUtil: $lastErr" -ForegroundColor Red
        $exitCode = 1
        $status = "ERROR"
    } else {
        $fInfo = Get-Item -LiteralPath $tmpWinUtil
        $sha = (Get-FileHash -LiteralPath $tmpWinUtil -Algorithm SHA256).Hash.ToUpperInvariant()

        Write-Host ""
        Write-Host "  URL final : $downloadedUrl" -ForegroundColor White
        Write-Host "  Tamaño    : $($fInfo.Length) bytes" -ForegroundColor White
        Write-Host "  SHA-256   : $sha" -ForegroundColor Cyan
        Write-Host ""

        $conf = Read-Host "  ¿Confirmas lanzar Chris Titus WinUtil tras verificar el origen y hash? (S/N)"
        if ($conf -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
            Write-Host "  [i] Ejecución cancelada por el usuario." -ForegroundColor DarkGray
            $exitCode = 2
            $status = "ABORTED"
        } else {
            $recheckSha = (Get-FileHash -LiteralPath $tmpWinUtil -Algorithm SHA256).Hash.ToUpperInvariant()
            if ($recheckSha -ne $sha) {
                throw "Integridad comprometida (TOCTOU): el hash SHA-256 de WinUtil cambió antes de ejecutarse."
            }
            Write-Host ""
            Write-Host "==============================================================================" -ForegroundColor Cyan
            Write-Host "   ❄️ PORTAL ABIERTO CON ÉXITO: TITUS ENTRA EN BATALLA ❄️" -ForegroundColor Cyan
            Write-Host "==============================================================================" -ForegroundColor Cyan
            Write-Host ""

            $psNative = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
            if (-not (Test-Path -LiteralPath $psNative)) { $psNative = (Get-Process -Id $PID).Path }
            $proc = Start-Process -FilePath $psNative -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Sta", "-WindowStyle", "Normal", "-File", "`"$tmpWinUtil`"") -Wait -PassThru
            $exitCode = if ($proc) { $proc.ExitCode } else { 1 }
            $status = if ($exitCode -eq 0) { "OK" } else { "ERROR" }
            Write-Host ""
            Write-Host "❄️ La sesión de Chris Titus ha concluido (código: $exitCode)." -ForegroundColor $(if ($exitCode -eq 0) { "Green" } else { "Yellow" })
        }
    }
} finally {
    if (Test-Path -LiteralPath $tmpDir) {
        Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "Invocar_Titus_LaPlaga" -ExitCode $exitCode -Status $status -Data @{}
}

Write-Host ""
if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para disolver esta consola..." -ExitCode $exitCode
} else {
    [void](Read-Host "Presiona Enter para disolver esta consola...")
}
exit $exitCode
