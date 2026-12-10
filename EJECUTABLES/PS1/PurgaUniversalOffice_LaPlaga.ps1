param(
    [switch]$Force
)

# ==============================================================================
# ❄️ PURGA TOTAL Y EXTIRPACIÓN DEFINITIVA DE MICROSOFT OFFICE - LA PLAGA ❄️
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "❄️ PURGA UNIVERSAL DE OFFICE - EL REY EXÁNIME ❄️"
Clear-Host

# 1. Validación de autoridad imperial (Administrador)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "⚔️ [ELEVACIÓN] Permisos insuficientes para purgar el software de los escribas." -ForegroundColor Yellow
    Write-Host "   Invocando la autoridad de Frostmourne..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    if ($Force) { $elevArgs += " -Force" }
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       👑 PURGA TOTAL: ERRADICACIÓN COMPLETA DE MICROSOFT OFFICE - ARTHAS ❄️  " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando demolición de ejecutables, servicios, paquetes, licencias y registros..." -ForegroundColor DarkGray
Write-Host ""

# Verificación interactiva de seguridad si no se especificó -Force
if (-not $Force) {
    Write-Host "⚠️  ADVERTENCIA CRÍTICA DE OPERACIÓN DESTRUCTIVA:" -ForegroundColor Red
    Write-Host "   • Se cerrarán de inmediato todos los procesos de Word, Excel, Outlook y PowerPoint." -ForegroundColor Yellow
    Write-Host "   • Se desinstalará Microsoft Office por completo (ClickToRun y MSI)." -ForegroundColor Yellow
    Write-Host "   • Se desmantelarán paquetes UWP y se purgarán todas las licencias del sistema." -ForegroundColor Yellow
    Write-Host ""
    $resp = Read-Host "¿Estás completamente seguro de que deseas ERRADICAR Office? (S/N, Default: N)"
    if ($resp -notmatch "^[sSyY]") {
        Write-Host "`n[✓] Operación cancelada por el usuario. La instalación de Office permanece intacta." -ForegroundColor Green
        Start-Sleep -Seconds 2
        exit
    }
    Write-Host ""
}

# 2. ANIQUILACIÓN DE PROCESOS ACTIVOS
Write-Host "⚔️ [1/6] Erradicando procesos de Office en memoria RAM..." -ForegroundColor Yellow
$procesos = @(
    "winword", "excel", "powerpnt", "outlook", "onenote", "msaccess", 
    "OfficeClickToRun", "officec2rclient", "msoia", "appvshnotify",
    "communicator", "lync", "groove", "onedrive"
)
foreach ($p in $procesos) {
    Stop-Process -Name $p -Force -ErrorAction SilentlyContinue
}
Get-Process -Name "setup" -ErrorAction SilentlyContinue | Where-Object { $_.Path -match "Office|ClickToRun|Microsoft Shared" } | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Host "  [OK] Silencio sepulcral en la tabla de procesos." -ForegroundColor Green
Write-Host ""

# 3. INVOCACIÓN DEL DESINSTALADOR NATIVO CLICKTORUN
Write-Host "💥 [2/6] Ejecutando desinstalación silenciosa de ClickToRun..." -ForegroundColor Yellow

$c2rClientPaths = @(
    "$env:CommonProgramFiles\Microsoft Shared\ClickToRun\OfficeClickToRun.exe",
    "${env:CommonProgramFiles(x86)}\Microsoft Shared\ClickToRun\OfficeClickToRun.exe",
    "$env:ProgramFiles\Microsoft Office\Office16\OfficeClickToRun.exe",
    "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OfficeClickToRun.exe"
)

$desinstaladoC2R = $false
foreach ($c2r in $c2rClientPaths) {
    if (Test-Path -LiteralPath $c2r) {
        Write-Host "  -> Desinstalador C2R hallado en: $c2r" -ForegroundColor Cyan
        Write-Host "     Desmantelando componentes en segundo plano..." -ForegroundColor Gray
        Start-Process -FilePath $c2r -ArgumentList "scenario=install scenariosubtype=uninstall baseurl=`"`" platform=x86 forceappshutdown=True displaylevel=False" -Wait -NoNewWindow
        Start-Process -FilePath $c2r -ArgumentList "scenario=install scenariosubtype=uninstall baseurl=`"`" platform=x64 forceappshutdown=True displaylevel=False" -Wait -NoNewWindow
        $desinstaladoC2R = $true
        break
    }
}

if (-not $desinstaladoC2R) {
    Write-Host "  [AVISO] No se halló el motor ClickToRun directo; procediendo con la purga profunda." -ForegroundColor DarkYellow
} else {
    Write-Host "  [OK] El motor ClickToRun ha sido purgado del sistema." -ForegroundColor Green
}
Write-Host ""

# 4. EXTIRPACIÓN DE APLICACIONES UWP / TIENDA DE WINDOWS
Write-Host "📱 [3/6] Barriendo paquetes UWP de Office preinstalados..." -ForegroundColor Yellow
$uwpApps = Get-AppxPackage -AllUsers *Microsoft.Office* -ErrorAction SilentlyContinue | 
           Where-Object { $_.Name -notmatch "OneNoteWindows10" }

if ($uwpApps) {
    foreach ($app in $uwpApps) {
        Write-Host "  [DESMANTELANDO]: $($app.Name)" -ForegroundColor Gray
        Remove-AppxPackage -Package $app.PackageFullName -AllUsers -ErrorAction SilentlyContinue
    }
    Write-Host "  [OK] Paquetes de la Tienda aniquilados." -ForegroundColor Green
} else {
    Write-Host "  [OK] Sin paquetes de la Tienda detectados." -ForegroundColor DarkYellow
}
Write-Host ""

# 5. DESPOJO DE LICENCIAS Y CLAVES VÍA OSPP.VBS
Write-Host "📜 [4/6] Desenterrando y despojando licencias residuales (KMS / Retail)..." -ForegroundColor Yellow

$osppPaths = @(
    "$env:ProgramFiles\Microsoft Office\Office16\OSPP.VBS",
    "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OSPP.VBS",
    "$env:ProgramFiles\Microsoft Office\Office15\OSPP.VBS",
    "${env:ProgramFiles(x86)}\Microsoft Office\Office15\OSPP.VBS"
)

$vbsFound = $null
foreach ($path in $osppPaths) {
    if (Test-Path -LiteralPath $path) {
        $vbsFound = $path
        break
    }
}

if ($vbsFound) {
    $dstatus = cscript //nologo "$vbsFound" /dstatus 2>$null
    $claves = $dstatus | Select-String "(?:Last 5 characters of installed product key|Últimos 5 caracteres de la clave de producto instalada):\s*([A-Z0-9]{5})" | ForEach-Object {
        $_.Matches.Groups[1].Value.Trim()
    }

    if ($claves) {
        foreach ($key in $claves) {
            Write-Host "  [EXTIRPANDO] Licencia residual detectada: ****-$key" -ForegroundColor Red
            cscript //nologo "$vbsFound" /unpkey:$key | Out-Null
            Write-Host "  [OK] Clave $key desterrada al olvido." -ForegroundColor Green
        }
    } else {
        Write-Host "  [OK] No se hallaron claves residuales atadas a OSPP." -ForegroundColor DarkYellow
    }
} else {
    Write-Host "  [OK] OSPP.VBS ya no existe tras la desinstalación previa." -ForegroundColor Green
}
Write-Host ""

# 6. PURGA DE CREDENCIALES Y RAMAS DE REGISTRO (Multiidioma)
Write-Host "🛡️ [5/6] Purgando credenciales de identidad y directivas de registro..." -ForegroundColor Yellow

# Credenciales de Windows (Soporte en Español 'Destino:' e Inglés 'Target:')
$credsRaw = cmdkey /list
$creds = $credsRaw | Select-String "(?:Target|Destino):\s*(\S*(?:MicrosoftOffice|Office15|Office16)\S*)" | ForEach-Object {
    $_.Matches.Groups[1].Value.Trim()
}

foreach ($target in $creds) {
    cmdkey /delete:$target | Out-Null
    Write-Host "  [OK] Credencial eliminada: $target" -ForegroundColor Green
}

# Ramas de registro residuales
$regRamas = @(
    "HKLM:\SOFTWARE\Microsoft\Office",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office",
    "HKCU:\Software\Microsoft\Office",
    "HKLM:\SOFTWARE\Microsoft\OfficeClickToRun",
    "HKLM:\SOFTWARE\Policies\Microsoft\office"
)
foreach ($reg in $regRamas) {
    if (Test-Path -LiteralPath $reg) {
        Remove-Item -LiteralPath $reg -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [OK] Registro desmantelado: $reg" -ForegroundColor Green
    }
}

# Tareas programadas de Office
Get-ScheduledTask -TaskPath "\Microsoft\Office\*" -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false -ErrorAction SilentlyContinue

Write-Host ""

# 7. DEMOLICIÓN DE DIRECTORIOS Y ARCHIVOS RESIDUALES
Write-Host "📁 [6/6] Purga de directorios residuales en el sistema de archivos..." -ForegroundColor Yellow

$carpetasResiduos = @(
    "$env:ProgramFiles\Microsoft Office",
    "${env:ProgramFiles(x86)}\Microsoft Office",
    "$env:CommonProgramFiles\Microsoft Shared\ClickToRun",
    "${env:CommonProgramFiles(x86)}\Microsoft Shared\ClickToRun",
    "$env:CommonProgramFiles\Microsoft Shared\OFFICE16",
    "${env:CommonProgramFiles(x86)}\Microsoft Shared\OFFICE16",
    "$env:ProgramData\Microsoft\Office"
)

foreach ($carpeta in $carpetasResiduos) {
    if (Test-Path -LiteralPath $carpeta) {
        Remove-Item -LiteralPath $carpeta -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [OK] Directorio arrasado: $carpeta" -ForegroundColor Green
    }
}
Write-Host ""

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   ❄️ ERRADICACIÓN TOTAL CONCLUIDA: NI UNA SOLA ALMA DE OFFICE HA QUEDADO ❄️  " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Reinicia el equipo para que el kernel de Windows selle la purga definitiva." -ForegroundColor Yellow
Write-Host ""
Read-Host "Presiona Enter para disolver la consola..."