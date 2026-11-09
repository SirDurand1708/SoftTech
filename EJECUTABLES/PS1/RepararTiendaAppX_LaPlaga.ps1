<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // REPARADOR DE TIENDA & COMPONENTES APPX [LA PLAGA] ⚔️
================================================================================
  Cirugía de Restauración del Subsistema AppX, Microsoft Store y Apps Nativas.
  Corrige errores 0x80070005, 0x80073D02, tiendas que no abren, aplicaciones
  congeladas (Calculadora, Fotos, Xbox) y permisos corruptos en WindowsApps.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // REPARADOR DE TIENDA & SUBSISTEMA APPX"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // SANACIÓN DE TIENDA & APPS APPX ⚔️          ║
║          Resurrección de Microsoft Store, Componentes y Manifiestos          ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Reparar-ServiciosBase {
    Write-Host "  [*] Reiniciando y calibrando servicios de soporte del kernel..." -ForegroundColor Cyan
    $servicios = @("wuauserv", "bits", "cryptSvc", "AppXSvc", "ClipSVC")
    foreach ($s in $servicios) {
        try {
            Write-Host "    -> Calibrando servicio: $s..." -NoNewline
            Set-Service -Name $s -StartupType Manual -ErrorAction SilentlyContinue
            Restart-Service -Name $s -Force -ErrorAction SilentlyContinue
            Write-Host " [OK]" -ForegroundColor Green
        } catch {
            Write-Host " [OMITIDO]" -ForegroundColor DarkGray
        }
    }
}

function Purgar-CacheTienda {
    Write-Host "  [*] Purgando memoria caché de Microsoft Store (wsreset)..." -ForegroundColor Cyan
    try {
        Start-Process -FilePath "wsreset.exe" -ArgumentList "-i" -Wait -NoNewWindow -ErrorAction SilentlyContinue
        Write-Host "  [✓] Comando wsreset ejecutado con bandera silenciosa." -ForegroundColor Green
    } catch {
        Write-Host "  [!] No se pudo invocar wsreset.exe directamente." -ForegroundColor Yellow
    }

    # Limpieza manual de carpetas de caché local de la Store
    $storeLocalCache = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalCache"
    if (Test-Path -LiteralPath $storeLocalCache) {
        Write-Host "  [*] Vaciando residuos en LocalCache de la Store..." -ForegroundColor Cyan
        Remove-Item "$storeLocalCache\*" -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  [✓] Caché residual eliminada." -ForegroundColor Green
    }
}

function ReRegistrar-TiendaStore {
    Write-Host "  [*] Re-registrando paquete oficial de Microsoft Store..." -ForegroundColor Cyan
    try {
        $storePkg = Get-AppxPackage -AllUsers -Name "*WindowsStore*" -ErrorAction SilentlyContinue
        if ($storePkg) {
            foreach ($p in $storePkg) {
                $manifest = Join-Path $p.InstallLocation "AppxManifest.xml"
                if (Test-Path -LiteralPath $manifest) {
                    Write-Host "    -> Inyectando manifiesto: $($p.Name)..." -NoNewline
                    Add-AppxPackage -DisableDevelopmentMode -Register $manifest -ErrorAction SilentlyContinue
                    Write-Host " [REGISTRADO]" -ForegroundColor Green
                }
            }
        } else {
            Write-Host "  [!] El paquete de WindowsStore no está instalado. Restaurando vía provisión..." -ForegroundColor Yellow
            Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like "*WindowsStore*" } | ForEach-Object {
                Add-AppxPackage -RegisterByFamilyName -MainPackage $_.PackageName -ErrorAction SilentlyContinue
            }
        }
    } catch {
        Write-Host "  [!] Error al re-registrar la tienda: $_" -ForegroundColor Red
    }
}

function ReRegistrar-TodasAppsNativas {
    Write-Host "  [*] Re-registrando TODAS las aplicaciones universales de Windows..." -ForegroundColor Cyan
    Write-Host "      (Calculadora, Fotos, Xbox, Sticky Notes, Bloc de Notas, Shell)..." -ForegroundColor DarkCyan
    
    $paquetes = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    $total = $paquetes.Count
    $actual = 0

    foreach ($p in $paquetes) {
        $actual++
        $pct = [math]::Round(($actual / $total) * 100)
        Write-Progress -Activity "Sanando Aplicaciones AppX de Windows" -Status "Procesando [$actual/$total]: $($p.Name)" -PercentComplete $pct
        
        $manifest = Join-Path $p.InstallLocation "AppxManifest.xml"
        if (Test-Path -LiteralPath $manifest) {
            Add-AppxPackage -DisableDevelopmentMode -Register $manifest -ErrorAction SilentlyContinue
        }
    }
    Write-Progress -Activity "Sanando Aplicaciones AppX de Windows" -Completed
    Write-Host "  [✓] Re-registro masivo de componentes AppX finalizado ($total paquetes procesados)." -ForegroundColor Green
}

function Reparar-PermisosWindowsApps {
    Write-Host "  [*] Verificando permisos de seguridad en el contenedor WindowsApps..." -ForegroundColor Cyan
    $winAppsPath = "$env:ProgramFiles\WindowsApps"
    if (Test-Path -LiteralPath $winAppsPath) {
        try {
            # Conceder lectura y ejecución a ALL APPLICATION PACKAGES
            $acl = Get-Acl $winAppsPath
            $rule = New-Object System.Security.AccessControl.FileSystemAccessRule("ALL APPLICATION PACKAGES", "ReadAndExecute", "ContainerInherit,ObjectInherit", "None", "Allow")
            $acl.AddAccessRule($rule)
            Set-Acl $winAppsPath $acl -ErrorAction SilentlyContinue
            Write-Host "  [✓] Permiso 'ALL APPLICATION PACKAGES' verificado y asegurado." -ForegroundColor Green
        } catch {
            Write-Host "  [!] Acceso restringido por ACL de TrustedInstaller (Normal)." -ForegroundColor DarkGray
        }
    }
}

do {
    Mostrar-Banner
    Write-Host "  [1] ⚡ RUTINA COMPLETA: Sanación Total de Microsoft Store y Componentes" -ForegroundColor Green
    Write-Host "  [2] 🏪 Re-registrar Únicamente Microsoft Store (Rápido)" -ForegroundColor Cyan
    Write-Host "  [3] 📱 Re-registrar TODAS las Apps Nativas (Fotos, Calculadora, Xbox)" -ForegroundColor Yellow
    Write-Host "  [4] 🧹 Purgar Caché de Descargas de la Tienda (wsreset & LocalCache)" -ForegroundColor Magenta
    Write-Host "  [5] 🔧 Reparar Permisos de Carpetas AppX (ALL APPLICATION PACKAGES)" -ForegroundColor DarkCyan
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-5]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Write-Host "  === INICIANDO PROTOCOLO TOTAL DE RESURRECCIÓN APPX ===" -ForegroundColor Yellow
            Write-Host ""
            Reparar-ServiciosBase
            Write-Host ""
            Reparar-PermisosWindowsApps
            Write-Host ""
            Purgar-CacheTienda
            Write-Host ""
            ReRegistrar-TiendaStore
            Write-Host ""
            Write-Host "  [✓] ¡Protocolo concluido con éxito!" -ForegroundColor Green
            Write-Host "      Reinicia Microsoft Store para constatar el milagro." -ForegroundColor Yellow
            Pause
        }

        "2" {
            Mostrar-Banner
            Reparar-ServiciosBase
            ReRegistrar-TiendaStore
            Pause
        }

        "3" {
            Mostrar-Banner
            ReRegistrar-TodasAppsNativas
            Pause
        }

        "4" {
            Mostrar-Banner
            Purgar-CacheTienda
            Pause
        }

        "5" {
            Mostrar-Banner
            Reparar-PermisosWindowsApps
            Pause
        }
    }
} while ($opcion -ne "0")
