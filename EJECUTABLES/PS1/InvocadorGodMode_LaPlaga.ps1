<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // INVOCADOR DE MODO DIOS (GOD MODE) [LA PLAGA] ⚔️
================================================================================
  Despliega el Consorcio Maestro de Administración Oculto de Windows.
  Crea la carpeta mística God Mode con GUID {ED7BA470-8E54-465E-825C-99712043E01C}
  que reúne los 200+ controles del sistema en una sola lista clasificada y limpia.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // INVOCADOR DE MODO DIOS & ATAJOS MAESTROS"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // INVOCADOR DE MODO DIOS (GOD MODE) ⚔️        ║
║             Panel Maestro Supremo con 200+ Controles Administrativos         ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

$rutaGodMode = "$env:USERPROFILE\Desktop\Modo Dios.{ED7BA470-8E54-465E-825C-99712043E01C}"
$carpetaAtajos = "$env:USERPROFILE\Desktop\Atajos_Tecnicos_SoftTech"

function Crear-GodMode {
    if (-not (Test-Path -LiteralPath $rutaGodMode)) {
        New-Item -ItemType Directory -Path $rutaGodMode -Force -ErrorAction SilentlyContinue | Out-Null
        Write-Host "  [✓] ¡Carpeta 'Modo Dios' manifestada en el Escritorio con éxito!" -ForegroundColor Green
        Write-Host "      Contiene más de 200 herramientas de administración en una sola ventana." -ForegroundColor Yellow
        Start-Process explorer.exe -ArgumentList "`"$rutaGodMode`""
    } else {
        Write-Host "  [i] La carpeta 'Modo Dios' ya existe en el Escritorio." -ForegroundColor Yellow
        Start-Process explorer.exe -ArgumentList "`"$rutaGodMode`""
    }
}

function Abrir-GodModeDirecto {
    Write-Host "  [*] Abriendo panel de control maestro en memoria (sin crear icono)..." -ForegroundColor Cyan
    $tempGod = "$env:TEMP\ModoDios.{ED7BA470-8E54-465E-825C-99712043E01C}"
    if (-not (Test-Path -LiteralPath $tempGod)) {
        New-Item -ItemType Directory -Path $tempGod -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Start-Process explorer.exe -ArgumentList "`"$tempGod`""
    Write-Host "  [✓] Consola de Modo Dios desplegada." -ForegroundColor Green
}

function Crear-AtajosTecnicos {
    Write-Host "  [*] Creando paquete de accesos directos tácticos en el Escritorio..." -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $carpetaAtajos)) {
        New-Item -ItemType Directory -Path $carpetaAtajos -Force -ErrorAction SilentlyContinue | Out-Null
    }

    $wsh = New-Object -ComObject WScript.Shell
    $atajos = @(
        @{ Nom = "1. Panel de Control Clásico.lnk";   Target = "control.exe"; Args = "" },
        @{ Nom = "2. Conexiones de Red (ncpa).lnk";   Target = "ncpa.cpl";    Args = "" },
        @{ Nom = "3. Programas y Características.lnk";Target = "appwiz.cpl";  Args = "" },
        @{ Nom = "4. Administrador de Dispositivos.lnk"; Target = "devmgmt.msc"; Args = "" },
        @{ Nom = "5. Administración de Discos.lnk";   Target = "diskmgmt.msc"; Args = "" },
        @{ Nom = "6. Servicios del Sistema.lnk";      Target = "services.msc"; Args = "" },
        @{ Nom = "7. Propiedades del Sistema.lnk";    Target = "sysdm.cpl";   Args = "" },
        @{ Nom = "8. Editor de Directivas Locales.lnk"; Target = "gpedit.msc"; Args = "" }
    )

    foreach ($a in $atajos) {
        $sc = $wsh.CreateShortcut("$carpetaAtajos\$($a.Nom)")
        $sc.TargetPath = $a.Target
        if ($a.Args) { $sc.Arguments = $a.Args }
        $sc.Save()
    }

    Write-Host "  [✓] Carpeta 'Atajos_Tecnicos_SoftTech' creada en el Escritorio." -ForegroundColor Green
    Start-Process explorer.exe -ArgumentList "`"$carpetaAtajos`""
}

function Limpiar-Atajos {
    Write-Host "  [*] Eliminando rastros de Modo Dios y atajos del Escritorio..." -ForegroundColor Cyan
    if (Test-Path -LiteralPath $rutaGodMode) {
        Remove-Item -LiteralPath $rutaGodMode -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [✓] Modo Dios eliminado del Escritorio." -ForegroundColor Green
    }
    if (Test-Path -LiteralPath $carpetaAtajos) {
        Remove-Item -LiteralPath $carpetaAtajos -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [✓] Carpeta de atajos eliminada del Escritorio." -ForegroundColor Green
    }
    Write-Host "  [✓] Escritorio limpio y purificado." -ForegroundColor Yellow
}

do {
    Mostrar-Banner
    Write-Host "  [1] 👑 CREAR 'MODO DIOS' EN EL ESCRITORIO (Acceso a 200+ Controles)" -ForegroundColor Green
    Write-Host "  [2] ⚡ ABRIR 'MODO DIOS' AL VUELO (En memoria sin dejar icono en Escritorio)" -ForegroundColor Cyan
    Write-Host "  [3] 📂 CREAR CARPETA DE ATAJOS TÁCTICOS (ncpa, appwiz, devmgmt, gpedit)" -ForegroundColor Yellow
    Write-Host "  [4] 🧹 LIMPIAR / ELIMINAR ACCESOS DEL ESCRITORIO (Cero huellas)" -ForegroundColor Magenta
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-4]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Crear-GodMode
            Pause
        }
        "2" {
            Mostrar-Banner
            Abrir-GodModeDirecto
            Pause
        }
        "3" {
            Mostrar-Banner
            Crear-AtajosTecnicos
            Pause
        }
        "4" {
            Mostrar-Banner
            Limpiar-Atajos
            Pause
        }
    }
} while ($opcion -ne "0")
