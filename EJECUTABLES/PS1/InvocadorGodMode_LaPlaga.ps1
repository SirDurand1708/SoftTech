<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // INVOCADOR DE MODO DIOS (GOD MODE) [LA PLAGA] ⚔️
================================================================================
  Despliega el Consorcio Maestro de Administración Oculto de Windows.
  Crea la carpeta mística God Mode con GUID {ED7BA470-8E54-465E-825C-99712043E01C}
  que reúne los 200+ controles del sistema en una sola lista clasificada y limpia.
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "SOFTTECH // INVOCADOR DE MODO DIOS & ATAJOS MAESTROS"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "SOFTTECH // INVOCADOR DE MODO DIOS & ATAJOS MAESTROS" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if ($isUnattended) {
    Write-Warning "[ABORTADO] InvocadorGodMode_LaPlaga es una herramienta interactiva y no se ejecuta en modo desatendido."
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "InvocadorGodMode_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "UnattendedNotAllowed" }
    }
    exit 2
}

$desktopDir = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
    Get-SoftTechFolder -Name "Desktop"
} else {
    [Environment]::GetFolderPath("Desktop")
}
$explorerExe = Join-Path $env:SystemRoot "explorer.exe"
$system32Dir = Join-Path $env:SystemRoot "System32"

$rutaGodMode = Join-Path $desktopDir "Modo Dios.{ED7BA470-8E54-465E-825C-99712043E01C}"
$carpetaAtajos = Join-Path $desktopDir "Atajos_Tecnicos_SoftTech"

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

function Wait-GodModePause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`n  Presiona Enter para continuar..."
    } else {
        [void](Read-Host "`n  Presiona Enter para continuar...")
    }
}

function Crear-GodMode {
    try {
        if (-not (Test-Path -LiteralPath $rutaGodMode)) {
            New-Item -ItemType Directory -Path $rutaGodMode -Force -ErrorAction Stop | Out-Null
            Write-Host "  [✓] ¡Carpeta 'Modo Dios' manifestada en el Escritorio con éxito!" -ForegroundColor Green
            Write-Host "      Contiene más de 200 herramientas de administración en una sola ventana." -ForegroundColor Yellow
        } else {
            Write-Host "  [i] La carpeta 'Modo Dios' ya existe en el Escritorio." -ForegroundColor Yellow
        }
        Start-Process -FilePath $explorerExe -ArgumentList "`"$rutaGodMode`""
    } catch {
        Write-Host "  [-] Error al crear carpeta Modo Dios: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Abrir-GodModeDirecto {
    Write-Host "  [*] Abriendo panel de control maestro en memoria (sin dejar carpetas temporales)..." -ForegroundColor Cyan
    Start-Process -FilePath $explorerExe -ArgumentList "shell:::{ED7BA470-8E54-465E-825C-99712043E01C}"
    Write-Host "  [✓] Consola de Modo Dios desplegada." -ForegroundColor Green
}

function Crear-AtajosTecnicos {
    Write-Host "  [*] Creando paquete de accesos directos tácticos en el Escritorio..." -ForegroundColor Cyan
    $wsh = $null
    try {
        if (-not (Test-Path -LiteralPath $carpetaAtajos)) {
            New-Item -ItemType Directory -Path $carpetaAtajos -Force -ErrorAction Stop | Out-Null
        }

        $wsh = New-Object -ComObject WScript.Shell
        $atajos = @(
            @{ Nom = "1. Panel de Control Clásico.lnk";    Target = (Join-Path $system32Dir "control.exe") },
            @{ Nom = "2. Conexiones de Red (ncpa).lnk";    Target = (Join-Path $system32Dir "ncpa.cpl") },
            @{ Nom = "3. Programas y Características.lnk"; Target = (Join-Path $system32Dir "appwiz.cpl") },
            @{ Nom = "4. Administrador de Dispositivos.lnk"; Target = (Join-Path $system32Dir "devmgmt.msc") },
            @{ Nom = "5. Administración de Discos.lnk";    Target = (Join-Path $system32Dir "diskmgmt.msc") },
            @{ Nom = "6. Servicios del Sistema.lnk";       Target = (Join-Path $system32Dir "services.msc") },
            @{ Nom = "7. Propiedades del Sistema.lnk";     Target = (Join-Path $system32Dir "sysdm.cpl") },
            @{ Nom = "8. Editor de Directivas Locales.lnk"; Target = (Join-Path $system32Dir "gpedit.msc") }
        )

        $creados = 0
        foreach ($a in $atajos) {
            if (-not (Test-Path -LiteralPath $a.Target)) {
                Write-Host "  [i] Omitido '$($a.Nom)' (no disponible en esta edición de Windows)." -ForegroundColor DarkGray
                continue
            }
            $sc = $wsh.CreateShortcut((Join-Path $carpetaAtajos $a.Nom))
            try {
                $sc.TargetPath = $a.Target
                $sc.Save()
                $creados++
            } finally {
                if ($sc) {
                    try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($sc) } catch { Write-Verbose $_.Exception.Message }
                }
            }
        }

        Write-Host "  [✓] Carpeta 'Atajos_Tecnicos_SoftTech' lista ($creados acceso(s) creado(s))." -ForegroundColor Green
        Start-Process -FilePath $explorerExe -ArgumentList "`"$carpetaAtajos`""
    } catch {
        Write-Host "  [-] Error al crear atajos técnicos: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        if ($wsh) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($wsh) } catch { Write-Verbose $_.Exception.Message }
        }
    }
}

function Limpiar-Atajos {
    Write-Host "  [*] Eliminando rastros de Modo Dios y atajos del Escritorio..." -ForegroundColor Cyan
    $errores = 0
    foreach ($ruta in @($rutaGodMode, $carpetaAtajos)) {
        if (Test-Path -LiteralPath $ruta) {
            try {
                Remove-Item -LiteralPath $ruta -Recurse -Force -ErrorAction Stop
                Write-Host "  [✓] Eliminado: $ruta" -ForegroundColor Green
            } catch {
                $errores++
                Write-Host "  [-] No se pudo eliminar '$ruta': $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }
    if ($errores -eq 0) {
        Write-Host "  [✓] Escritorio limpio y purificado." -ForegroundColor Yellow
    } else {
        Write-Host "  [!] Limpieza completada con $errores error(es)." -ForegroundColor Yellow
    }
}

do {
    Mostrar-Banner
    Write-Host "  [1] 👑 CREAR 'MODO DIOS' EN EL ESCRITORIO (Acceso a 200+ Controles)" -ForegroundColor Green
    Write-Host "  [2] ⚡ ABRIR 'MODO DIOS' AL VUELO (En memoria sin dejar carpetas)" -ForegroundColor Cyan
    Write-Host "  [3] 📂 CREAR CARPETA DE ATAJOS TÁCTICOS (ncpa, appwiz, devmgmt, gpedit)" -ForegroundColor Yellow
    Write-Host "  [4] 🧹 LIMPIAR / ELIMINAR ACCESOS DEL ESCRITORIO (Cero huellas)" -ForegroundColor Magenta
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-4]"

    switch ($opcion) {
        "1" { Mostrar-Banner; Crear-GodMode; Wait-GodModePause }
        "2" { Mostrar-Banner; Abrir-GodModeDirecto; Wait-GodModePause }
        "3" { Mostrar-Banner; Crear-AtajosTecnicos; Wait-GodModePause }
        "4" { Mostrar-Banner; Limpiar-Atajos; Wait-GodModePause }
    }
} while ($opcion -ne "0" -and -not [string]::IsNullOrEmpty($opcion))

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "InvocadorGodMode_LaPlaga" -ExitCode 0 -Status "OK" -Data @{}
}
exit 0
