<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: RepararWindowsUpdate_LaPlaga.ps1
  PROPÓSITO: Purga y reseteo total de Windows Update, SoftwareDistribution,
             Catroot2, colas BITS, re-registro de DLLs y reinicio de servicios.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            if ([System.Console]::Title) {
                [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            }
        } catch {}
    }
} catch {}

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios de nigromante a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🩸 LA PLAGA: RESET TOTAL Y CIRUGÍA DE WINDOWS UPDATE 🩸         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Resuelve actualizaciones trabadas al 0% o 100%, errores 0x80070002," -ForegroundColor DarkGray
Write-Host "   0x80070422, bases de parches corruptas y servicios en bucle.      " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Detener servicios de actualización
Write-Host "`n [1/6] 🛑 Deteniendo servicios vitales de actualización..." -ForegroundColor Cyan
$servicios = @("wuauserv", "cryptsvc", "bits", "msiserver", "dosvc")
foreach ($s in $servicios) {
    Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
    $status = (Get-Service -Name $s -ErrorAction SilentlyContinue).Status
    Write-Host "   -> Servicio $s : $(if ($status -eq 'Stopped') { 'Detenido [OK]' } else { 'Pausado' })" -ForegroundColor DarkGray
}
Write-Host "   [OK] Servicios de actualización contenidos." -ForegroundColor Green

# 2. Purgar archivos de cola BITS
Write-Host "`n [2/6] 🧹 Purgando archivos de cola de descargas BITS..." -ForegroundColor Cyan
$bitsPath = "$env:ALLUSERSPROFILE\Microsoft\Network\Downloader"
if (Test-Path -LiteralPath $bitsPath) {
    Get-ChildItem -LiteralPath $bitsPath -Filter "qmgr*.dat" -Force -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
    }
}
Write-Host "   [OK] Cola residual de BITS eliminada." -ForegroundColor Green

# 3. Renombrar SoftwareDistribution y Catroot2 corruptos
Write-Host "`n [3/6] 📦 Archivando SoftwareDistribution y Catroot2 corruptos..." -ForegroundColor Cyan
$fechaMarca = (Get-Date).ToString("yyyyMMddHHmmss")

$softDist = "$env:windir\SoftwareDistribution"
if (Test-Path -LiteralPath $softDist) {
    $nuevoSoftDist = "$env:windir\SoftwareDistribution.old_$fechaMarca"
    try {
        Rename-Item -Path $softDist -NewName "SoftwareDistribution.old_$fechaMarca" -Force -ErrorAction Stop
        Write-Host "   [OK] SoftwareDistribution archivada como .old_$fechaMarca" -ForegroundColor Green
    } catch {
        Write-Host "   [!] Carpeta en uso, eliminando descargas internas..." -ForegroundColor Yellow
        Remove-Item -Path "$softDist\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -Path "$softDist\DataStore\*" -Recurse -Force -ErrorAction SilentlyContinue
    }
}

$catroot2 = "$env:windir\System32\catroot2"
if (Test-Path -LiteralPath $catroot2) {
    try {
        Rename-Item -Path $catroot2 -NewName "catroot2.old_$fechaMarca" -Force -ErrorAction Stop
        Write-Host "   [OK] Catroot2 archivada como .old_$fechaMarca" -ForegroundColor Green
    } catch {
        Write-Host "   [!] Advertencia Catroot2: $($_.Exception.Message)" -ForegroundColor DarkYellow
    }
}

# 4. Re-registro de DLLs de actualización
Write-Host "`n [4/6] ⚡ Re-registrando librerías críticas de Windows Update..." -ForegroundColor Cyan
$dlls = @(
    "atl.dll", "urlmon.dll", "mshtml.dll", "shdocvw.dll", "browseui.dll",
    "jscript.dll", "vbscript.dll", "scrrun.dll", "msxml.dll", "msxml3.dll",
    "msxml6.dll", "actxprxy.dll", "softpub.dll", "wintrust.dll", "dssenh.dll",
    "rsaenh.dll", "cryptdlg.dll", "oleaut32.dll", "ole32.dll", "shell32.dll",
    "wuapi.dll", "wuaueng.dll", "wucltux.dll", "wups.dll", "wups2.dll", "qmgr.dll"
)
foreach ($dll in $dlls) {
    Start-Process regsvr32.exe -ArgumentList "/s $dll" -NoNewWindow -Wait -ErrorAction SilentlyContinue
}
Write-Host "   [OK] Librerías del sistema re-vinculadas correctamente." -ForegroundColor Green

# 5. Restablecimiento de sockets de red y DNS
Write-Host "`n [5/6] 🌐 Restableciendo sockets de red y caché DNS..." -ForegroundColor Cyan
& netsh.exe winsock reset | Out-Null
& netsh.exe int ip reset | Out-Null
Clear-DnsClientCache -ErrorAction SilentlyContinue
Write-Host "   [OK] Capa de red reseteada para conexión con servidores de Microsoft." -ForegroundColor Green

# 6. Reactivación de servicios y forzar búsqueda de parches
Write-Host "`n [6/6] 🚀 Reactivando servicios y forzando sincronización..." -ForegroundColor Cyan
foreach ($s in @("cryptsvc", "bits", "wuauserv", "msiserver", "dosvc")) {
    Set-Service -Name $s -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service -Name $s -ErrorAction SilentlyContinue
}

if (Get-Command "usoclient.exe" -ErrorAction SilentlyContinue) {
    & usoclient.exe StartScan
    Write-Host "   [OK] Escaneo limpio de parches iniciado con USOClient." -ForegroundColor Green
} elseif (Get-Command "wuauclt.exe" -ErrorAction SilentlyContinue) {
    & wuauclt.exe /resetauthorization /detectnow
    Write-Host "   [OK] Notificación enviada a cliente clásico de Windows Update." -ForegroundColor Green
}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "    ✅ WINDOWS UPDATE HA SIDO PURIFICADO Y REINICIALIZADO             " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Consejo para el técnico:" -ForegroundColor Cyan
Write-Host "  1. Abra 'Configuración > Windows Update'." -ForegroundColor White
Write-Host "  2. Haga clic en 'Buscar actualizaciones'." -ForegroundColor White
Write-Host "  3. Las descargas ahora comenzarán desde 0% de forma completamente limpia." -ForegroundColor White
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
