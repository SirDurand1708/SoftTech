<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: DesbloqueadorArchivos_LaPlaga.ps1
  PROPÓSITO: Desbloqueo y aniquilación forzada de archivos o carpetas en uso.
             Cierra procesos bloqueadores o programa borrado en el arranque (Boot).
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
    Write-Host " [!] Elevando privilegios a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     🧹 LA PLAGA: DESBLOQUEADOR Y ELIMINADOR DE ARCHIVOS EN USO 🧹   " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Resuelve el error 'El archivo está abierto en otro programa',      " -ForegroundColor DarkGray
Write-Host "   aniquila procesos bloqueadores o programa borrado en reinicio.     " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Arrastre el archivo/carpeta aquí o escriba su ruta completa:" -ForegroundColor Yellow
$inputRuta = Read-Host " Ruta"
if ([string]::IsNullOrWhiteSpace($inputRuta)) {
    Write-Host " [-] Ruta vacía." -ForegroundColor Red
    pause
    exit
}

$rutaLimpia = $inputRuta.Trim().Trim('"').Trim("'")

if (-not (Test-Path -LiteralPath $rutaLimpia)) {
    Write-Host "`n [-] El archivo o carpeta no existe: $rutaLimpia" -ForegroundColor Red
    pause
    exit
}

$esCarpeta = (Get-Item -LiteralPath $rutaLimpia) -is [System.IO.DirectoryInfo]
Write-Host "`n [+] Objetivo identificado: $(if ($esCarpeta) { 'CARPETA' } else { 'ARCHIVO' })" -ForegroundColor Green
Write-Host "     $rutaLimpia" -ForegroundColor White

# 1. Rastrear procesos que tengan cargado o abierto el archivo
Write-Host "`n [1/3] 🔍 Buscando procesos que mantienen secuestrado el archivo..." -ForegroundColor Cyan

$procesosCulpables = @()
$todosProcesos = Get-Process -ErrorAction SilentlyContinue

foreach ($p in $todosProcesos) {
    try {
        # Verificar si el proceso corre desde esa carpeta
        if ($p.Path -and $p.Path.StartsWith($rutaLimpia, [System.StringComparison]::OrdinalIgnoreCase)) {
            $procesosCulpables += $p
            continue
        }
        # Verificar módulos cargados
        $modulos = $p.Modules | Where-Object { $_.FileName -like "*$rutaLimpia*" }
        if ($modulos) {
            $procesosCulpables += $p
        }
    } catch {}
}

if ($procesosCulpables.Count -gt 0) {
    Write-Host " [!] Se detectaron $($procesosCulpables.Count) procesos bloqueadores:" -ForegroundColor Yellow
    foreach ($pc in $procesosCulpables) {
        Write-Host "   -> $($pc.Name) (PID: $($pc.Id))" -ForegroundColor Red
    }

    $matar = Read-Host "`n ¿Deseas forzar el cierre inmediato de estos procesos? (S/N)"
    if ($matar -match '^[sSyY]') {
        foreach ($pc in $procesosCulpables) {
            Stop-Process -Id $pc.Id -Force -ErrorAction SilentlyContinue
            Write-Host "   [OK] Proceso $($pc.Name) terminado." -ForegroundColor Green
        }
        Start-Sleep -Milliseconds 600
    }
} else {
    Write-Host " [i] No se hallaron procesos directos de usuario bloqueando el archivo." -ForegroundColor DarkGray
}

# 2. Intentar eliminación inmediata
Write-Host "`n [2/3] ⚡ Intentando eliminación directa forzada..." -ForegroundColor Cyan
$eliminado = $false

try {
    # Quitar atributos de solo lectura o sistema
    & attrib.exe -r -a -s -h "$rutaLimpia" /s /d 2>$null
    
    if ($esCarpeta) {
        Remove-Item -LiteralPath $rutaLimpia -Recurse -Force -ErrorAction Stop
    } else {
        Remove-Item -LiteralPath $rutaLimpia -Force -ErrorAction Stop
    }
    $eliminado = $true
} catch {
    Write-Host "   [-] Error de bloqueo: $($_.Exception.Message)" -ForegroundColor DarkYellow
}

if ($eliminado) {
    Write-Host "`n ====================================================================" -ForegroundColor Green
    Write-Host "     ✅ OBJETIVO ANIQUILADO CON ÉXITO: ELEMENTO ELIMINADO            " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Green
    Write-Host " El archivo/carpeta fue purgado del sistema de archivos sin resistencia." -ForegroundColor Cyan
} else {
    # 3. Método Kernel: Programar borrado en el arranque (PendingFileRenameOperations)
    Write-Host "`n [3/3] 🛡️ INVOCANDO PROTOCOLO KERNEL: BORRADO AL REINICIAR (BOOT DELETE)" -ForegroundColor Yellow
    Write-Host " El archivo está bloqueado por el kernel o un controlador del sistema." -ForegroundColor DarkGray
    Write-Host " Podemos programar que Windows lo destruya durante el próximo arranque antes" -ForegroundColor DarkGray
    Write-Host " de que cualquier programa, servicio o antivirus pueda cargarse.`n" -ForegroundColor DarkGray

    $confirmarBoot = Read-Host " ¿Deseas forzar su eliminación definitiva en el próximo reinicio? (S/N)"
    if ($confirmarBoot -match '^[sSyY]') {
        try {
            $regKey = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager"
            $valorPrevio = (Get-ItemProperty -Path $regKey -Name "PendingFileRenameOperations" -ErrorAction SilentlyContinue).PendingFileRenameOperations
            
            $rutaKernel = "\??\$rutaLimpia"
            $nuevosValores = @()
            if ($valorPrevio) { $nuevosValores += $valorPrevio }
            $nuevosValores += $rutaKernel
            $nuevosValores += "" # Una cadena vacía indica borrado

            Set-ItemProperty -Path $regKey -Name "PendingFileRenameOperations" -Value $nuevosValores -Type MultiString -Force
            
            Write-Host "`n ====================================================================" -ForegroundColor Green
            Write-Host "     ✅ DESTRUCCIÓN KERNEL PROGRAMADA PARA EL SIGUIENTE ARRANQUE      " -ForegroundColor White
            Write-Host " ====================================================================" -ForegroundColor Green
            Write-Host " Windows eliminará físicamente este elemento al encender o reiniciar." -ForegroundColor Cyan
            Write-Host " Registro inyectado en: PendingFileRenameOperations" -ForegroundColor White
        } catch {
            Write-Host " [-] Error al registrar la operación en el kernel: $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
