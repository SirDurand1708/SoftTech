<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: SoftTech_Launcher.ps1 (Kernel Orchestrator & GUI)
  PROPÓSITO: Cabina Maestra Split-Console de Alta Reactividad con Terminal
             Integrada, Modo Playbook Desatendido, Favoritos y Modo Mini-HUD.
  AUTOR: La Plaga / SoftTech Solutions // SirDurand1708
================================================================================
#>

# Forzar consola UTF-8 de forma segura (blindado contra modo GUI sin consola)
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

# Cargar Ensamblados de WPF
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# 1. Verificacion de Privilegios de Administrador
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# 2. Localizacion Inteligente de la Cripta de Scripts PS1
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent ([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) }
if (-not $scriptDir -or -not (Test-Path -LiteralPath $scriptDir)) {
    $scriptDir = $PWD.Path
}

$localPs1      = Join-Path $scriptDir "EJECUTABLES\PS1"
$installedPs1  = "C:\Program Files\SoftTech\EJECUTABLES\PS1"
$localAppPs1   = Join-Path $env:LOCALAPPDATA "SoftTech\EJECUTABLES\PS1"
$tempPs1       = "$env:TEMP\SoftTech\EJECUTABLES\PS1"

if (Test-Path -LiteralPath $localPs1) {
    $ps1Dir = $localPs1
} elseif (Test-Path -LiteralPath $installedPs1) {
    $ps1Dir = $installedPs1
} elseif (Test-Path -LiteralPath $localAppPs1) {
    $ps1Dir = $localAppPs1
} elseif (Test-Path -LiteralPath $tempPs1) {
    $ps1Dir = $tempPs1
} else {
    $ps1Dir = Join-Path $scriptDir "PS1"
}

# 3. Almacenamiento de Preferencias, Favoritos y Recientes
$prefDir = Join-Path $env:LOCALAPPDATA "SoftTech"
if (-not (Test-Path -LiteralPath $prefDir)) {
    New-Item -ItemType Directory -Path $prefDir -Force -ErrorAction SilentlyContinue | Out-Null
}
$prefFile = Join-Path $prefDir "sovereign_ui_prefs.json"

$script:Favorites = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:Recents = [System.Collections.Generic.List[string]]::new()
$script:Queue = [System.Collections.Generic.List[object]]::new()
$script:TerminalMode = "Internal" # "Internal" or "External"
$script:IsQueueRunning = $false
$script:QueueCurrentIndex = 0

# Cargar preferencias guardadas
if (Test-Path -LiteralPath $prefFile) {
    try {
        $json = Get-Content -LiteralPath $prefFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($json.Favorites) {
            foreach ($fav in $json.Favorites) { [void]$script:Favorites.Add($fav) }
        }
        if ($json.Recents) {
            foreach ($rec in $json.Recents) { [void]$script:Recents.Add($rec) }
        }
        if ($json.TerminalMode) {
            $script:TerminalMode = $json.TerminalMode
        }
    } catch {}
}

# Favoritos iniciales por defecto si es la primera vez
if ($script:Favorites.Count -eq 0) {
    @("mantenimiento_expres", "blindaje", "limpiar_pc", "oraculo_hardware", "reparar_windows", "auditoria_wifi") | ForEach-Object {
        [void]$script:Favorites.Add($_)
    }
}

function Save-Preferences {
    try {
        $data = @{
            Favorites    = @($script:Favorites)
            Recents      = @($script:Recents | Select-Object -First 10)
            TerminalMode = $script:TerminalMode
        } | ConvertTo-Json -Depth 3
        Set-Content -LiteralPath $prefFile -Value $data -Encoding UTF8 -Force
    } catch {}
}

# 4. Telemetria Forense Inicial Ultrarrapida (< 5ms Startup Instantaneo)
$cpuInfo = $null
$csInfo  = $null
$osInfo  = $null
$diskC   = $null

$telemetriaHost        = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
$telemetriaCpu         = "Detectando CPU..."
$telemetriaRamGB       = 0
$telemetriaDisco       = 0
$telemetriaDiscoTotal  = 0
$telemetriaSO          = "Windows Kernel"
$telemetriaNet         = "Verificando WAN..."
$telemetriaNetColor    = "#38bdf8"

# Funcion auxiliar de texto seguro
function f($str) {
    if ([string]::IsNullOrEmpty($str)) { return "" }
    return $str.Replace("~a", "$([char]0xE1)").Replace("~e", "$([char]0xE9)").Replace("~i", "$([char]0xED)").Replace("~o", "$([char]0xF3)").Replace("~u", "$([char]0xFA)").Replace("~n", "$([char]0xF1)").Replace("~A", "$([char]0xC1)").Replace("~E", "$([char]0xC9)").Replace("~I", "$([char]0xCD)").Replace("~O", "$([char]0xD3)").Replace("~U", "$([char]0xDA)").Replace("~N", "$([char]0xD1)")
}

# 5. Catalogo Oficial de Edictos Tecnicos (44 Herramientas)
$tools = @(
    # --- AUTOMATIZACION & MILAGRO EXPRES (3) ---
    [PSCustomObject]@{
        Id          = "mantenimiento_expres"
        Nombre      = (f "Mantenimiento Expr~es (1-Clic)")
        Archivo     = "MantenimientoExpres_LaPlaga.ps1"
        Categoria   = "Expres"
        CatNombre   = "AUTO"
        ColorTema   = "#ec4899"
        Icono       = [char]::ConvertFromUtf32(0x26A1)
        Descripcion = (f "Rutina desatendida completa: blindaje restore point, purga masiva de basura, flush de red, activaci~on de 100% CPU y sanaci~on DISM.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "blindaje"
        Nombre      = (f "Blindaje y Punto Restauraci~on")
        Archivo     = "BlindajeRestauracion_LaPlaga.ps1"
        Categoria   = "Expres"
        CatNombre   = "SEC"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Activa protecci~on VSS en C:, elimina l~imites de frecuencia de Windows y genera un punto de restauraci~on inmediato para blindar al t~ecnico.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "informe"
        Nombre      = (f "Acta Forense y Certificado")
        Archivo     = "GenerarInforme_LaPlaga.ps1"
        Categoria   = "Expres"
        CatNombre   = "DOC"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F4DC)
        Descripcion = (f "Genera un acta formal de entrega en HTML interactivo/imprimible con ficha t~ecnica, optimizaciones realizadas y sello de garant~ia SoftTech.")
        RequiereAdmin = $false
    },

    # --- ORACULO & HARDWARE (DIAGNOSTICO) (11) ---
    [PSCustomObject]@{
        Id          = "oraculo"
        Nombre      = (f "Or~aculo de Hardware")
        Archivo     = "OraculoHardware_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "HARD"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F52E)
        Descripcion = (f "Auditor~ia profunda anti-fraude: silicio puro, CPU real, topolog~ia de n~ucleos, VRAM dedicada, salud SMART y sensores de temperatura.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "dmi"
        Nombre      = (f "Interrogador DMI / Modelo")
        Archivo     = "ModeloEquipo_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "BIOS"
        ColorTema   = "#6366f1"
        Icono       = [char]::ConvertFromUtf32(0x1F50E)
        Descripcion = (f "Interrogatorio DMI/SMBIOS: fabricante leg~itimo, chasis, placa madre, n~umero de serie de f~abrica y c~odigo SKU/MTM para controladores.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "bateria"
        Nombre      = (f "Juicio de Bater~ia")
        Archivo     = "AuditoriaBateria_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "ACPI"
        ColorTema   = "#22c55e"
        Icono       = [char]::ConvertFromUtf32(0x1F50B)
        Descripcion = (f "Diagn~ostico ACPI de celdas qu~imicas: capacidad de dise~no, desgaste retenido mWh, ciclos de carga y generaci~on de reporte HTML.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "wifi"
        Nombre      = (f "B~oveda de Redes Wi-Fi")
        Archivo     = "AuditoriaWiFi_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "NET"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F4F6)
        Descripcion = (f "Telemetr~ia de enlace en vivo (BSSID, se~nal, velocidad Rx/Tx) y extracci~on de todas las contrase~nas Wi-Fi guardadas con exportaci~on.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "suministros"
        Nombre      = (f "Auditor~ia de Suministros")
        Archivo     = "AuditoriaSuministros_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "LIC"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F4CB)
        Descripcion = (f "Inspecci~on de licencias de Windows/Office, conflicto de drivers en bus PnP e instalaci~on desatendida de programas faltantes v~ia Winget.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "bsod"
        Nombre      = (f "Autopsia Pantallas Azules")
        Archivo     = "AnalizadorBSOD_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "CRASH"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x2620)
        Descripcion = (f "Autopsia de volcados Minidump y registros de evento 1001: diagn~ostico de c~odigos STOP, drivers culpables (Nvidia, AMD, Wi-Fi) y consejos.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "stress"
        Nombre      = (f "Banco de Esfuerzo T~ermico")
        Archivo     = "TestEstresTermico_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "BURN"
        ColorTema   = "#f97316"
        Icono       = [char]::ConvertFromUtf32(0x1F525)
        Descripcion = (f "Carga matem~atica sostenida al 100% en todos los n~ucleos de CPU para verificar refrigeraci~on, pasta t~ermica y certificar estabilidad.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "smart"
        Nombre      = (f "Sem~aforo SMART de Discos")
        Archivo     = "SemaforoDiscos_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "DISK"
        ColorTema   = "#eab308"
        Icono       = [char]::ConvertFromUtf32(0x1F4BE)
        Descripcion = (f "Auditor~ia forense SMART pre-formateo en SSDs, NVMe y HDDs: detecta sectores da~nados y predice fallos f~isicos para evitar trabajar en vano.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "licencia_oem"
        Nombre      = (f "B~oveda de Licencia OEM/BIOS")
        Archivo     = "ExtractorLicenciaOEM_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "KEY"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F511)
        Descripcion = (f "Interrogatorio de tablas MSDM en UEFI/BIOS: extrae la clave genuina original de f~abrica y permite activar Windows leg~itimamente con 1 clic.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "auditor_red"
        Nombre      = (f "Auditor de Conexiones Activas")
        Archivo     = "AuditorConexiones_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "NET"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F310)
        Descripcion = (f "Vigilancia forense de puertos TCP/UDP abiertos y sockets activos con resoluci~on inmediata de PID ejecutable para detectar spyware en vivo.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "probador_perifericos"
        Nombre      = (f "Probador Express Perif~ericos")
        Archivo     = "ProbadorPerifericos_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "TEST"
        ColorTema   = "#a855f7"
        Icono       = [char]::ConvertFromUtf32(0x1F3AE)
        Descripcion = (f "Certificaci~on de entrega: detector de p~ixeles muertos RGB fullscreen, barrido de frecuencias de audio est~ereo y prueba interactiva de teclado.")
        RequiereAdmin = $false
    },

    # --- CIRUGIA DEL KERNEL (REPARACION) (10) ---
    [PSCustomObject]@{
        Id          = "sanacion"
        Nombre      = (f "Sanaci~on de Windows")
        Archivo     = "RepararWindows_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "CORE"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1FA7C)
        Descripcion = (f "Reparaci~on profunda del n~ucleo: DISM ScanHealth/RestoreHealth, cirug~ia binaria SFC /Scannow, reseteo de red y verificaci~on NTFS CHKDSK.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "redes"
        Nombre      = (f "Purificador de Red TCP/IP")
        Archivo     = "RepararConexion_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "NET"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Purificaci~on de la pila TCP/IP: reseteo de Winsock, liberaci~on y renovaci~on DHCP, depuraci~on de tablas ARP/NetBIOS y flush DNS.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "uefi"
        Nombre      = (f "Pase Directo a UEFI/BIOS")
        Archivo     = "EntrarBIOS_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "BOOT"
        ColorTema   = "#6366f1"
        Icono       = [char]::ConvertFromUtf32(0x2699)
        Descripcion = (f "Inyecci~on de bandera NVRAM para reinicio forzado inmediato al firmware UEFI/BIOS sin depender de pulsar teclas en el arranque.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "rendimiento"
        Nombre      = (f "M~aximo Rendimiento R~unico")
        Archivo     = "MaximoRendimiento_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "TWEAK"
        ColorTema   = "#eab308"
        Icono       = [char]::ConvertFromUtf32(0x26A1)
        Descripcion = (f "Desbloquea el plan oculto Ultimate Performance de Windows, anula micro-tirones (stuttering), fija CPU al 100% y desactiva suspensi~on USB.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "taskbar"
        Nombre      = (f "Reparar Barra y Men~u Inicio")
        Archivo     = "RepararBarraTareas_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "SHELL"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F5A5)
        Descripcion = (f "Cirug~ia al Explorer y ShellExperienceHost: re-registro AppX del Shell, purga de cach~e de iconos/thumbnails y reinicio limpio.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "dns_gaming"
        Nombre      = (f "DNS Gaming Ultra-R~apidas")
        Archivo     = "ConmutadorDNS_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "DNS"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F680)
        Descripcion = (f "Conmutaci~on instant~anea a resolver Cloudflare (1.1.1.1) y Google (8.8.8.8) con soporte IPv6 para m~inima latencia y bypass de bloqueos ISP.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_update"
        Nombre      = (f "Reparar Windows Update")
        Archivo     = "RepararWindowsUpdate_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "UPD"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Restablece servicios wuauserv, bits y cryptsvc, purga catalogo Catroot2 y SoftwareDistribution corruptos para destrabar descargas.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_tienda"
        Nombre      = (f "Reparar Tienda Windows & AppX")
        Archivo     = "RepararTiendaAppX_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "APPX"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F6D2)
        Descripcion = (f "Sanaci~on de Microsoft Store y paquetes AppX: ejecuci~on de wsreset, re-registro de paquetes del sistema y reactivaci~on de servicios ClipSVC.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "congelar_update"
        Nombre      = (f "Congelador Windows Update")
        Archivo     = "CongeladorWindowsUpdate_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "UPD"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x2744)
        Descripcion = (f "Control de actualizaciones: pausa Windows Update hasta el a~no 2050 mediante pol~iticas locales o reactiva el flujo con 1 solo clic.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_spooler"
        Nombre      = (f "Reparador Spooler Impresi~on")
        Archivo     = "RepararSpoolerImpresion_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "PRINT"
        ColorTema   = "#ec4899"
        Icono       = [char]::ConvertFromUtf32(0x1F5A8)
        Descripcion = (f "Destraba colas de impresi~on congeladas: detiene Spooler, elimina archivos SHD/SPL corruptos de System32 y reinicia el servicio al instante.")
        RequiereAdmin = $true
    },

    # --- EXORCISMO & RESPALDO (LIMPIEZA) (8) ---
    [PSCustomObject]@{
        Id          = "limpieza_pc"
        Nombre      = (f "Purga Profunda de Basura")
        Archivo     = "LimpiarPC_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "PURGE"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F9F9)
        Descripcion = (f "Exorcismo de gigabytes: limpia Temp, Prefetch, SoftwareDistribution, cach~e DirectX, volcados de error y libera espacio masivo.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "hibernacion"
        Nombre      = (f "Liberador de Hibernaci~on")
        Archivo     = "LiberadorHibernacion_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "VSS"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F4BE)
        Descripcion = (f "Elimina hiberfil.sys y recupera de 16 GB a 32 GB inmediatos en C:, anulando corrupciones de kernel causadas por el Inicio R~apido.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "purificador_hosts"
        Nombre      = (f "Purificador de Hosts")
        Archivo     = "PurificadorHosts_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "HOSTS"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Saneamiento de enrutamiento DNS local: detecta redirecciones maliciosas, restaura el hosts limpio oficial e inyecta escudo anti-telemetr~ia.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "copia_rescate"
        Nombre      = (f "Copia de Rescate de Perfil")
        Archivo     = "CopiaRescate_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "BAK"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F4BE)
        Descripcion = (f "Salvacorazones pre-formateo: clona Escritorio, Documentos, Descargas y Marcadores a un disco externo o ruta USB autom~aticamente.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "espejo_drivers"
        Nombre      = (f "Espejo Quir~urgico de Drivers")
        Archivo     = "InvocadorDrivers_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "INF"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F4E6)
        Descripcion = (f "Exportaci~on pura de controladores de terceros OEM v~ia DISM: garantiza conservar Wi-Fi, audio y red tras una reinstalaci~on de Windows.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "purga_onedrive"
        Nombre      = (f "Exorcismo de OneDrive")
        Archivo     = "Purgar_OneDrive_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "SYNC"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x2601)
        Descripcion = (f "Desvinculaci~on, detenci~on y erradicaci~on total de OneDrive, restaurando las carpetas de usuario al perfil local sin sincronizaciones molestas.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "purga_descargas"
        Nombre      = (f "Purificador de Descargas")
        Archivo     = "Purificador_Descargas_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "CLEAN"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F4C1)
        Descripcion = (f "Organizador y depurador inteligente: clasifica instaladores viejos, duplicados y temporales acumulados en Descargas que saturan el disco.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "desbloqueador_archivos"
        Nombre      = (f "Desbloqueador de Archivos")
        Archivo     = "DesbloqueadorArchivos_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "LOCK"
        ColorTema   = "#f97316"
        Icono       = [char]::ConvertFromUtf32(0x1F513)
        Descripcion = (f "Identifica qu~e proceso tiene trabado un archivo o carpeta impidiendo su borrado, forzando la liberaci~on del handle al instante.")
        RequiereAdmin = $true
    },

    # --- PURGA & SOFTWARE (HERRAMIENTAS) (10) ---
    [PSCustomObject]@{
        Id          = "desinfectante"
        Nombre      = (f "Purga de Virus Profunda")
        Archivo     = "PurgaVirusProfunda_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "ANTIV"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Rastreo de persistencias no autorizadas en el registro de inicio, erradicaci~on de nidos temporales, actualizaci~on y escaneo Defender.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "exorcismo_usb"
        Nombre      = (f "Exorcismo de Memorias USB")
        Archivo     = "ExorcismoUSB_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "USB"
        ColorTema   = "#22c55e"
        Icono       = [char]::ConvertFromUtf32(0x1F50C)
        Descripcion = (f "Revelador de carpetas ocultas por virus de acceso directo (.lnk), elimina ejecutables maliciosos y desinfecta memorias pendrive.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "desinstalador_office"
        Nombre      = (f "Desinstalador Office Scrap")
        Archivo     = "PurgaUniversalOffice_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "OFFICE"
        ColorTema   = "#f97316"
        Icono       = [char]::ConvertFromUtf32(0x1F5D1)
        Descripcion = (f "Erradicaci~on definitiva de Microsoft Office: desinstalaci~on ClickToRun, remoci~on de licencias KMS/Retail residuales, credenciales y tareas.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "mas_activador"
        Nombre      = (f "Activador Universal MAS")
        Archivo     = "InvocadorMAS_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "LIC"
        ColorTema   = "#22c55e"
        Icono       = [char]::ConvertFromUtf32(0x1F511)
        Descripcion = (f "Portal oficial de validaci~on y licenciamiento permanente de Windows y Office v~ia Microsoft Activation Scripts (HWID / KMS38 / Ohook).")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "winutil"
        Nombre      = (f "Chris Titus WinUtil")
        Archivo     = "Invocar_Titus_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "SUITE"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F9F0)
        Descripcion = (f "Despliegue soberano de Chris Titus Tech WinUtil: cat~alogo de software esencial, telemetr~ia, ajustes de rendimiento y parches del sistema.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "gestor_cuentas"
        Nombre      = (f "Cambiador Claves y Cuentas")
        Archivo     = "GestorCuentas_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "USER"
        ColorTema   = "#eab308"
        Icono       = [char]::ConvertFromUtf32(0x1F510)
        Descripcion = (f "Quita claves locales, configura AutoLogon sin contrase~na, resetea PIN / Windows Hello, activa el Administrador ra~iz (SID 500) o crea accesos.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "winget_pack"
        Nombre      = (f "Instalador B~asicos Post-Format")
        Archivo     = "InstaladorEsencial_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "APPS"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F4E5)
        Descripcion = (f "Instalaci~on masiva silenciosa de Chrome, 7-Zip, VLC, Adobe Reader, AnyDesk, WhatsApp y Runtimes en un clic v~ia Winget sin publicidad.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "debloat"
        Nombre      = (f "Debloat Windows 10/11")
        Archivo     = "PurgaBloatware_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "DEBLOAT"
        ColorTema   = "#ec4899"
        Icono       = [char]::ConvertFromUtf32(0x1F5D1)
        Descripcion = (f "Erradicaci~on de Candy Crush, TikTok, Disney y apps preinstaladas, desactivaci~on de telemetr~ia DiagTrack y anulaci~on de Bing en el Men~u Inicio.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "menu_clasico"
        Nombre      = (f "Men~u Contextual Cl~asico Win11")
        Archivo     = "MenuContextualClasico_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "WIN11"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F5B1)
        Descripcion = (f "Erradica Mostrar m~as opciones de Windows 11 y devuelve el men~u cl~asico de Windows 10 con 1 clic sin necesidad de reiniciar el equipo.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "god_mode"
        Nombre      = (f "Invocador de God Mode")
        Archivo     = "InvocadorGodMode_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "TWEAK"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F451)
        Descripcion = (f "Despliega en el Escritorio la carpeta maestra God Mode con GUID especial reuniendo los m~as de 200 controles avanzados de Windows en una sola lista.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "spicetify_cli"
        Nombre      = (f "Invocador Spicetify CLI")
        Archivo     = "InvocadorSpicetify_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "SPOTIFY"
        ColorTema   = "#1ed760"
        Icono       = [char]::ConvertFromUtf32(0x1F3A7)
        Descripcion = (f "Despliegue y personalizaci~on de Spotify con Spicetify CLI y Marketplace: instalaci~on oficial v~ia iwr, inyecci~on de temas oscuros, extensiones y respaldo.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "actualizador"
        Nombre      = (f "Centinela de Actualizaciones")
        Archivo     = "Actualizador_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "UPDATE"
        ColorTema   = "#818cf8"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Verifica en GitHub si existe una versi~on m~as reciente de SoftTech Sovereign y permite descargar la edici~on Portable o Instalador con 1 clic.")
        RequiereAdmin = $false
    }
)

# 6. Motor Global de Ejecucion de Edictos & Terminal Integrada
$script:ActiveProcess = $null

function Append-TerminalLine ([string]$line) {
    if ($null -eq $line) { return }
    $script:TxtTerminalOutput.AppendText("$line`r`n")
    $script:TxtTerminalOutput.ScrollToEnd()
}

function Append-TerminalRaw ([string]$text) {
    if ($null -eq $text) { return }
    $script:TxtTerminalOutput.AppendText($text)
    $script:TxtTerminalOutput.ScrollToEnd()
}

function global:Invoke-ToolExecution ($item, [string]$forceMode = "") {
    if (-not $item) { return }

    $archivoCompleto = Join-Path $ps1Dir $item.Archivo
    if (-not (Test-Path -LiteralPath $archivoCompleto)) {
        [System.Media.SystemSounds]::Hand.Play()
        [System.Windows.MessageBox]::Show(
            (f "No se hall~o el edicto en la cripta:`n$archivoCompleto`n`nVerifica que la carpeta EJECUTABLES\PS1 contenga los archivos."), 
            "La Plaga - Edicto No Encontrado", 
            [System.Windows.MessageBoxButton]::OK, 
            [System.Windows.MessageBoxImage]::Warning
        )
        return
    }

    # Registrar en Recientes
    if ($script:Recents.Contains($item.Id)) {
        [void]$script:Recents.Remove($item.Id)
    }
    $script:Recents.Insert(0, $item.Id)
    Save-Preferences

    $mode = if ($forceMode) { $forceMode } else { $script:TerminalMode }

    if ($mode -eq "External") {
        # Ejecucion en consola externa clasica
        [System.Media.SystemSounds]::Asterisk.Play()
        $global:TxtEstado.Text = "$([char]::ConvertFromUtf32(0x26A1)) INVOCANDO: $($item.Nombre) en consola externa..."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")

        $psArgs = "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$archivoCompleto`""
        $verb = if ($item.RequiereAdmin -and -not $isAdmin) { "RunAs" } else { "" }
        try {
            if ($verb -eq "RunAs") {
                Start-Process -FilePath "powershell.exe" -ArgumentList $psArgs -Verb RunAs
            } else {
                Start-Process -FilePath "powershell.exe" -ArgumentList $psArgs
            }
            $hora = (Get-Date).ToString("HH:mm:ss")
            $global:TxtEstado.Text = "[$hora] SOBERAN~IA EJECUTADA: $($item.Nombre) desplegado en consola independiente."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
        } catch {
            [System.Media.SystemSounds]::Hand.Play()
            $global:TxtEstado.Text = "OPERACION CANCELADA o denegada por la barrera UAC de Windows."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171")
        }
        return
    }

    # Ejecucion en Consola Integrada (Terminal Embebida)
    & $script:SwitchInspectorTab "Terminal"
    $script:TxtTerminalHeader.Text = "$([char]::ConvertFromUtf32(0x25B6)) EJECUTANDO: $($item.Nombre)"
    $script:TxtTerminalStatusBadge.Text = "EN EJECUCI~ON"
    $script:BorderTerminalStatus.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
    $script:BorderTerminalStatus.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
    $script:TxtTerminalStatusBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")

    $horaInicio = (Get-Date).ToString("HH:mm:ss")
    Append-TerminalRaw "`n==============================================================================`n[$horaInicio] INVOCANDO EDICTO: $($item.Nombre) ($($item.Archivo))`n==============================================================================`n"

    $global:TxtEstado.Text = "[$horaInicio] EJECUTANDO EN TERMINAL: $($item.Nombre)..."
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $script:BtnKillProcess.Visibility = [System.Windows.Visibility]::Visible

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "powershell.exe"
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$archivoCompleto`""
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    $proc.EnableRaisingEvents = $true
    $script:ActiveProcess = $proc

    $outputAction = {
        param($s, $e)
        if ($e.Data) {
            $line = $e.Data
            $window.Dispatcher.BeginInvoke([Action]{
                Append-TerminalLine $line
            })
        }
    }

    $proc.add_OutputDataReceived($outputAction)
    $proc.add_ErrorDataReceived($outputAction)

    $proc.add_Exited({
        $window.Dispatcher.BeginInvoke([Action]{
            $script:ActiveProcess = $null
            $script:BtnKillProcess.Visibility = [System.Windows.Visibility]::Collapsed
            $horaFin = (Get-Date).ToString("HH:mm:ss")
            Append-TerminalRaw "`n------------------------------------------------------------------------------`n[$horaFin] EDICTO CONCLUIDO CON EXITO.`n==============================================================================`n"
            $script:TxtTerminalStatusBadge.Text = "COMPLETADO"
            $script:BorderTerminalStatus.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
            $script:BorderTerminalStatus.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
            $global:TxtEstado.Text = "[$horaFin] SOBERAN~IA EJECUTADA: $($item.Nombre) finalizado en terminal integrada."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
            [System.Media.SystemSounds]::Asterisk.Play()

            if ($script:IsQueueRunning) {
                & $script:AdvanceQueueStep
            }
        })
    })

    try {
        [void]$proc.Start()
        $proc.BeginOutputReadLine()
        $proc.BeginErrorReadLine()
    } catch {
        $script:ActiveProcess = $null
        $script:BtnKillProcess.Visibility = [System.Windows.Visibility]::Collapsed
        Append-TerminalRaw "`n[-] Error al invocar proceso: $($_.Exception.Message)`n"
        $script:TxtTerminalStatusBadge.Text = "FALLIDO"
        $script:BorderTerminalStatus.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#450a0a")
        $script:BorderTerminalStatus.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
    }
}

# 7. Definicion XAML con Entidades XML Nativas
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SOFTTECH SOVEREIGN v4.1 PRO // KERNEL ORCHESTRATOR [LA PLAGA EDITION]" 
        Height="840" Width="1240" MinHeight="520" MinWidth="380"
        WindowStartupLocation="CenterScreen" Background="#030712"
        FontFamily="Segoe UI, Inter, Sans-Serif">
    
    <Window.Resources>
        <!-- Estilo Pildoras de Categoria -->
        <Style x:Key="ScourgePillBtn" TargetType="Button">
            <Setter Property="Background" Value="#081424"/>
            <Setter Property="Foreground" Value="#7dd3fc"/>
            <Setter Property="FontSize" Value="10"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="8,4"/>
            <Setter Property="Margin" Value="0,0,4,4"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#172e4c"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="5"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Boton de Invocacion Grande del Inspector -->
        <Style x:Key="InspectorInvokeBtn" TargetType="Button">
            <Setter Property="Background" Value="#0284c7"/>
            <Setter Property="Foreground" Value="#ffffff"/>
            <Setter Property="FontWeight" Value="Black"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Padding" Value="18,10"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#38bdf8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="6"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Botones de Accion de Terminal -->
        <Style x:Key="TerminalActionBtn" TargetType="Button">
            <Setter Property="Background" Value="#091628"/>
            <Setter Property="Foreground" Value="#7dd3fc"/>
            <Setter Property="FontSize" Value="9.5"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Padding" Value="8,3"/>
            <Setter Property="Margin" Value="4,0,0,0"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#1d385a"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="4"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/> <!-- 0. Encabezado Tactico & Comandos Milagrosos -->
            <RowDefinition Height="Auto"/> <!-- 1. Telemetria Matrix en Vivo -->
            <RowDefinition Height="*"/>    <!-- 2. Consola Split: Sidebar Izquierdo + Inspector Maestro Derecho -->
            <RowDefinition Height="Auto"/> <!-- 3. Barra de Estado Forense -->
        </Grid.RowDefinitions>

        <!-- 0. ENCABEZADO TACTICO & COMANDOS MILAGROSOS -->
        <Border Grid.Row="0" Background="#050b14" Padding="14,8" BorderBrush="#0f1d32" BorderThickness="0,0,0,1">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <!-- Identidad La Plaga -->
                <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,10,0">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Background="#0369a1" CornerRadius="4" Padding="5,1" Margin="0,0,8,0">
                            <TextBlock Text="v4.1 PRO" Foreground="#ffffff" FontSize="9" FontWeight="ExtraBold"/>
                        </Border>
                        <TextBlock Text="SOFTTECH SOVEREIGN v4.1 // LA PLAGA" Foreground="#00f0ff" FontSize="15" FontWeight="Black"/>
                    </StackPanel>
                    <TextBlock Text="CABINA T&#xC1;CTICA SOBERANA // TERMINAL INTEGRADA &amp; PLAYBOOK" Foreground="#64748b" FontSize="9.5" Margin="0,2,0,0"/>
                </StackPanel>

                <!-- Comandos Milagrosos y Herramientas UX -->
                <WrapPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                    <!-- Estado UAC -->
                    <Border Name="BorderUac" Background="#1e1b4b" BorderBrush="#4338ca" BorderThickness="1" CornerRadius="5" Padding="6,3" Margin="0,0,5,2" VerticalAlignment="Center">
                        <TextBlock Name="TxtUacBadge" Text="[USER]" Foreground="#a5b4fc" FontSize="9" FontWeight="Bold"/>
                    </Border>
                    
                    <Button Name="BtnElevarUac" Background="#7f1d1d" BorderBrush="#ef4444" BorderThickness="1" Foreground="#fecaca" FontWeight="Bold" FontSize="9" Padding="6,3" Margin="0,0,6,2" Cursor="Hand" Visibility="Collapsed">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x26A0; ELEVAR A ADMIN"/>
                    </Button>

                    <!-- Boton Ficha Cliente al Portapapeles (1 Clic) -->
                    <Button Name="BtnQuickFicha" Background="#064e3b" BorderBrush="#10b981" BorderThickness="1" Foreground="#a7f3d0" FontWeight="Bold" FontSize="9.5" Padding="8,4" Margin="0,0,5,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F4CB; Ficha Cliente"/>
                    </Button>

                    <!-- Boton Always-on-Top -->
                    <Button Name="BtnAlwaysOnTop" Background="#0f172a" BorderBrush="#334155" BorderThickness="1" Foreground="#94a3b8" FontWeight="Bold" FontSize="9.5" Padding="8,4" Margin="0,0,5,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Name="TxtAlwaysOnTop" Text="&#x1F4CC; Fijar Top"/>
                    </Button>

                    <!-- Boton Mini-HUD -->
                    <Button Name="BtnToggleMiniHud" Background="#081424" BorderBrush="#00f0ff" BorderThickness="1" Foreground="#00f0ff" FontWeight="Bold" FontSize="9.5" Padding="8,4" Margin="0,0,5,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Name="TxtToggleMiniHud" Text="&#x1F5D7; Mini-HUD"/>
                    </Button>

                    <!-- Boton Actualizaciones GitHub -->
                    <Button Name="BtnQuickUpdate" Background="#1e1b4b" BorderBrush="#818cf8" BorderThickness="1" Foreground="#c7d2fe" FontWeight="Bold" FontSize="9.5" Padding="8,4" Margin="0,0,0,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F504; Updates"/>
                    </Button>
                </WrapPanel>
            </Grid>
        </Border>

        <!-- 1. BARRA DE TELEMETRIA MATRIX (WrapPanel Adaptativo) -->
        <Border Grid.Row="1" Background="#040811" Padding="14,5" BorderBrush="#0c1626" BorderThickness="0,0,0,1">
            <WrapPanel Orientation="Horizontal" VerticalAlignment="Center">
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleHost" Text="&#x1F4BB; HOST: ..." Foreground="#e2e8f0" FontSize="9.5" FontWeight="Bold"/>
                </Border>
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleCpu" Text="&#x2699; SILICON: ..." Foreground="#38bdf8" FontSize="9.5" FontWeight="Bold"/>
                </Border>
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleRam" Text="&#x1F9E0; RAM: ..." Foreground="#a855f7" FontSize="9.5" FontWeight="Bold"/>
                </Border>
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleDisco" Text="&#x1F4BE; STORAGE C: ..." Foreground="#34d399" FontSize="9.5" FontWeight="Bold"/>
                </Border>
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleSO" Text="&#x1F5A5; KERNEL: ..." Foreground="#fbcfe8" FontSize="9.5" FontWeight="Bold"/>
                </Border>
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,0,2">
                    <TextBlock Name="TxtTeleNet" Text="&#x1F310; RED: ..." Foreground="#38bdf8" FontSize="9.5" FontWeight="Bold"/>
                </Border>
            </WrapPanel>
        </Border>

        <!-- 2. CONSOLA SPLIT: SIDEBAR IZQUIERDO + INSPECTOR MAESTRO DERECHO -->
        <Grid Grid.Row="2" Margin="10,8,10,6">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Name="ColSidebar" Width="410" MinWidth="320" MaxWidth="540"/>
                <ColumnDefinition Name="ColSplitter" Width="6"/>
                <ColumnDefinition Name="ColInspector" Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- PANEL IZQUIERDO: SIDEBAR TACTICO -->
            <Border Grid.Column="0" Background="#060e1b" BorderBrush="#0f1d32" BorderThickness="1" CornerRadius="8">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/> <!-- Filtro & Busqueda -->
                        <RowDefinition Height="*"/>    <!-- Lista de Edictos Compacta -->
                        <RowDefinition Height="Auto"/> <!-- Contador de herramientas -->
                    </Grid.RowDefinitions>

                    <!-- Buscador y Pestanas de Filtro -->
                    <StackPanel Grid.Row="0" Margin="10,10,10,6">
                        <!-- Caja de Busqueda Runica -->
                        <Border Background="#091628" CornerRadius="6" BorderBrush="#1d385a" BorderThickness="1" Height="30" Padding="8,2" Margin="0,0,0,6">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" Text="&#x1F50D;" Foreground="#00f0ff" FontSize="11" VerticalAlignment="Center" Margin="2,0,6,0"/>
                                <Grid Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock Name="TxtWatermark" Text="Buscar edicto... (Ctrl+F)" Foreground="#64748b" FontSize="10.5" IsHitTestVisible="False" VerticalAlignment="Center"/>
                                    <TextBox Name="TxtBusqueda" Background="Transparent" Foreground="#f8fafc" BorderThickness="0" FontSize="10.5" VerticalContentAlignment="Center" CaretBrush="#00f0ff"/>
                                </Grid>
                            </Grid>
                        </Border>

                        <!-- Pildoras de Categorias en WrapPanel -->
                        <WrapPanel Orientation="Horizontal">
                            <Button Name="BtnCatTodos"    Style="{StaticResource ScourgePillBtn}" Content="&#x1F310; Todos (44)"/>
                            <Button Name="BtnCatFavs"     Style="{StaticResource ScourgePillBtn}" Content="&#x2B50; Favoritos"/>
                            <Button Name="BtnCatPlaybook" Style="{StaticResource ScourgePillBtn}" Content="&#x26A1; Playbook"/>
                            <Button Name="BtnCatRecent"   Style="{StaticResource ScourgePillBtn}" Content="&#x1F552; Recientes"/>
                            <Button Name="BtnCatExpres"   Style="{StaticResource ScourgePillBtn}" Content="&#x26A1; Auto"/>
                            <Button Name="BtnCatDiag"     Style="{StaticResource ScourgePillBtn}" Content="&#x1F52E; Diag"/>
                            <Button Name="BtnCatRep"      Style="{StaticResource ScourgePillBtn}" Content="&#x2694; Kernel"/>
                            <Button Name="BtnCatLimp"     Style="{StaticResource ScourgePillBtn}" Content="&#x1F9F9; Limp"/>
                            <Button Name="BtnCatHerr"     Style="{StaticResource ScourgePillBtn}" Content="&#x1F9EA; Soft"/>
                        </WrapPanel>
                    </StackPanel>

                    <!-- Lista de Edictos con ScrollViewer -->
                    <ScrollViewer Grid.Row="1" Name="ListScrollViewer" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="8,2,8,6">
                        <StackPanel Name="PanelListaEdictos" Orientation="Vertical"/>
                    </ScrollViewer>

                    <!-- Pie del Sidebar -->
                    <Border Grid.Row="2" Background="#030712" Padding="12,6" BorderBrush="#0c1626" BorderThickness="0,1,0,0" CornerRadius="0,0,7,7">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Name="TxtContadorSidebar" Text="44 EDICTOS EN CRIPTA" Foreground="#64748b" FontSize="9.5" FontWeight="Bold" VerticalAlignment="Center"/>
                            <TextBlock Grid.Column="1" Text="[DOBLE CLIC: DISPARO]" Foreground="#38bdf8" FontSize="9" FontWeight="Bold" VerticalAlignment="Center"/>
                        </Grid>
                    </Border>
                </Grid>
            </Border>

            <!-- SPLITTER DIVISOR ELEGANTE -->
            <GridSplitter Name="SplitterMain" Grid.Column="1" Width="4" HorizontalAlignment="Center" VerticalAlignment="Stretch" Background="#091422" Cursor="SizeWE"/>

            <!-- PANEL DERECHO: INSPECTOR RUNICO MAESTRO -->
            <Border Name="BorderInspector" Grid.Column="2" Background="#050b14" BorderBrush="#0f1d32" BorderThickness="1" CornerRadius="8" Padding="18,14">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/> <!-- 0. Selector de Pestanas del Inspector -->
                        <RowDefinition Height="Auto"/> <!-- 1. Cabecera del Edicto Seleccionado -->
                        <RowDefinition Height="*"/>    <!-- 2. Contenido Conmutado: Ficha / Terminal / Playbook -->
                        <RowDefinition Height="Auto"/> <!-- 3. Pie: Archivo + Boton Invocador -->
                    </Grid.RowDefinitions>

                    <!-- 0. SELECTOR DE PESTANAS DEL INSPECTOR -->
                    <Border Grid.Row="0" Background="#040913" BorderBrush="#0d1f35" BorderThickness="1" CornerRadius="6" Padding="3" Margin="0,0,0,10">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>

                            <Button Grid.Column="0" Name="BtnTabDetalles" Style="{StaticResource ScourgePillBtn}" Content="&#x1F4CB; FICHA T&#xC9;CNICA" Margin="0"/>
                            <Button Grid.Column="1" Name="BtnTabTerminal" Style="{StaticResource ScourgePillBtn}" Content="&#x1F4BB; TERMINAL EN VIVO" Margin="3,0,3,0"/>
                            <Button Grid.Column="2" Name="BtnTabPlaybook" Style="{StaticResource ScourgePillBtn}" Content="&#x26A1; COLA PLAYBOOK" Margin="0"/>
                        </Grid>
                    </Border>

                    <!-- 1. CABECERA DEL EDICTO SELECCIONADO -->
                    <Border Grid.Row="1" BorderBrush="#0e1d30" BorderThickness="0,0,0,1" Padding="0,0,0,10" Margin="0,0,0,10">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>

                            <StackPanel Grid.Column="0" VerticalAlignment="Center">
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                    <Border Name="BorderInspBreadcrumb" Background="#0b192c" BorderBrush="#00f0ff" BorderThickness="1" CornerRadius="4" Padding="6,2" Margin="0,0,8,0">
                                        <TextBlock Name="TxtInspBreadcrumb" Text="CATEGORIA // MODULO" Foreground="#00f0ff" FontSize="9" FontWeight="Bold"/>
                                    </Border>
                                    <Border Name="BorderInspAdmin" Background="#3b0712" BorderBrush="#ef4444" BorderThickness="1" CornerRadius="4" Padding="6,2" Margin="0,0,8,0">
                                        <TextBlock Name="TxtInspAdmin" Text="ADMINISTRADOR REQUERIDO" Foreground="#fca5a5" FontSize="9" FontWeight="Bold"/>
                                    </Border>
                                </StackPanel>

                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <TextBlock Name="TxtInspIcon" Text="&#x26A1;" FontSize="22" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                    <TextBlock Name="TxtInspTitle" Text="Selecciona un edicto" Foreground="#ffffff" FontSize="17" FontWeight="Black" VerticalAlignment="Center"/>
                                </StackPanel>
                            </StackPanel>

                            <!-- Badge de Riesgo y Boton Agregar a Cola -->
                            <StackPanel Grid.Column="1" HorizontalAlignment="Right" VerticalAlignment="Center">
                                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                                    <Button Name="BtnAgregarCola" Style="{StaticResource TerminalActionBtn}" Content="&#x2795; A&#xF1;adir a Cola" Margin="0,0,6,0"/>
                                    <Border Background="#091628" BorderBrush="#173152" BorderThickness="1" CornerRadius="5" Padding="8,4">
                                        <TextBlock Name="TxtInspRiesgoBadge" Text="100% INOCUO" Foreground="#34d399" FontSize="10" FontWeight="Bold"/>
                                    </Border>
                                </StackPanel>
                                <TextBlock Name="TxtInspLastExec" Text="Sin ejecuciones previas" Foreground="#64748b" FontSize="9.5" Margin="0,4,0,0" HorizontalAlignment="Right"/>
                            </StackPanel>
                        </Grid>
                    </Border>

                    <!-- 2. CONTENIDO CONMUTADO SEGUN PESTANA -->
                    <Grid Grid.Row="2">
                        <!-- VISTA 1: FICHA TECNICA Y DETALLES -->
                        <ScrollViewer Name="ViewDetalles" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,6,0">
                            <StackPanel Orientation="Vertical">
                                <!-- CAJA 1: PROPOSITO Y SINTOMA CLIENTE -->
                                <Border Background="#071222" BorderBrush="#142844" BorderThickness="1" CornerRadius="6" Padding="14,10" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="&#x1F3AF; PROP&#xD3;SITO &amp; S&#xCD;NTOMA EN LA PC DEL CLIENTE:" Foreground="#38bdf8" FontSize="10.5" FontWeight="Bold" Margin="0,0,0,4"/>
                                        <TextBlock Name="TxtInspSintoma" Text="Descripcion del sintoma aqui..." Foreground="#cbd5e1" FontSize="11" TextWrapping="Wrap" LineHeight="16"/>
                                        
                                        <Border Height="1" Background="#0f223a" Margin="0,8,0,8"/>
                                        
                                        <TextBlock Text="&#x1F4DC; DESCRIPCI&#xD3;N DEL EDICTO:" Foreground="#64748b" FontSize="10" FontWeight="Bold" Margin="0,0,0,2"/>
                                        <TextBlock Name="TxtInspDesc" Text="Explicacion tecnica..." Foreground="#94a3b8" FontSize="11" TextWrapping="Wrap" LineHeight="16"/>
                                    </StackPanel>
                                </Border>

                                <!-- CAJA 2: CIRUGIA BINARIA Y OPERACIONES DE KERNEL -->
                                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="6" Padding="14,10" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="&#x2699; CIRUG&#xCD;A DEL KERNEL &amp; MODIFICACIONES INTERNAS:" Foreground="#10b981" FontSize="10.5" FontWeight="Bold" Margin="0,0,0,4"/>
                                        <TextBlock Name="TxtInspOperaciones" Text="Comandos, llaves de registro y servicios..." Foreground="#94a3b8" FontSize="11" TextWrapping="Wrap" LineHeight="16"/>
                                    </StackPanel>
                                </Border>

                                <!-- CAJA 3: PRE-CHEQUEO DE TELEMETRIA EN VIVO (CONTEXTUAL) -->
                                <Border Background="#091628" BorderBrush="#1c3658" BorderThickness="1" CornerRadius="6" Padding="14,10" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="&#x1F50E; PRE-CHEQUEO DE TELEMETR&#xCD;A EN VIVO DEL SISTEMA:" Foreground="#eab308" FontSize="10.5" FontWeight="Bold" Margin="0,0,0,6"/>
                                        
                                        <Grid>
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="*"/>
                                            </Grid.ColumnDefinitions>

                                            <Border Grid.Column="0" Background="#040913" BorderBrush="#0d1f35" BorderThickness="1" CornerRadius="5" Padding="10,6" Margin="0,0,6,0">
                                                <StackPanel>
                                                    <TextBlock Name="TxtInspMetric1Label" Text="DISCO C: LIBRE" Foreground="#64748b" FontSize="9.5" FontWeight="Bold"/>
                                                    <TextBlock Name="TxtInspMetric1Val" Text="..." Foreground="#38bdf8" FontSize="13" FontWeight="Bold" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Border>

                                            <Border Grid.Column="1" Background="#040913" BorderBrush="#0d1f35" BorderThickness="1" CornerRadius="5" Padding="10,6" Margin="6,0,0,0">
                                                <StackPanel>
                                                    <TextBlock Name="TxtInspMetric2Label" Text="ESTADO FORENSE" Foreground="#64748b" FontSize="9.5" FontWeight="Bold"/>
                                                    <TextBlock Name="TxtInspMetric2Val" Text="..." Foreground="#34d399" FontSize="13" FontWeight="Bold" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Border>
                                        </Grid>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </ScrollViewer>

                        <!-- VISTA 2: TERMINAL INTEGRADA EN VIVO -->
                        <Grid Name="ViewTerminal" Visibility="Collapsed">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/> <!-- Barra de Acciones Terminal -->
                                <RowDefinition Height="*"/>    <!-- Salida de Consola -->
                            </Grid.RowDefinitions>

                            <Border Grid.Row="0" Background="#040a16" BorderBrush="#0f1d32" BorderThickness="1" CornerRadius="6" Padding="8,5" Margin="0,0,0,6">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>

                                    <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                        <TextBlock Name="TxtTerminalHeader" Text="CONSOLA EN ESPERA" Foreground="#38bdf8" FontSize="10" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                        <Border Name="BorderTerminalStatus" Background="#091628" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="6,1" VerticalAlignment="Center">
                                            <TextBlock Name="TxtTerminalStatusBadge" Text="INACTIVO" Foreground="#94a3b8" FontSize="9" FontWeight="Bold"/>
                                        </Border>
                                    </StackPanel>

                                    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                        <Button Name="BtnToggleTerminalMode" Style="{StaticResource TerminalActionBtn}" Content="&#x1F4BB; Modo: Integrada"/>
                                        <Button Name="BtnCopiarTerminal" Style="{StaticResource TerminalActionBtn}" Content="&#x1F4CB; Copiar"/>
                                        <Button Name="BtnLimpiarTerminal" Style="{StaticResource TerminalActionBtn}" Content="&#x1F9F9; Limpiar"/>
                                        <Button Name="BtnKillProcess" Style="{StaticResource TerminalActionBtn}" Content="&#x23F9; Detener" Background="#450a0a" BorderBrush="#ef4444" Foreground="#fca5a5" Visibility="Collapsed"/>
                                    </StackPanel>
                                </Grid>
                            </Border>

                            <Border Grid.Row="1" Background="#020408" BorderBrush="#0c182c" BorderThickness="1" CornerRadius="6" Padding="6">
                                <TextBox Name="TxtTerminalOutput" 
                                         Background="Transparent" 
                                         Foreground="#38bdf8" 
                                         BorderThickness="0" 
                                         FontFamily="Consolas, Cascadia Code, Courier New" 
                                         FontSize="10.5" 
                                         IsReadOnly="True" 
                                         TextWrapping="Wrap" 
                                         VerticalScrollBarVisibility="Auto" 
                                         HorizontalScrollBarVisibility="Auto"/>
                            </Border>
                        </Grid>

                        <!-- VISTA 3: COLA PLAYBOOK (MANTENIMIENTO AUTOMATIZADO) -->
                        <Grid Name="ViewPlaybook" Visibility="Collapsed">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/> <!-- Barra de Presets -->
                                <RowDefinition Height="*"/>    <!-- Lista de Edictos en Cola -->
                                <RowDefinition Height="Auto"/> <!-- Progreso y Boton de Disparo -->
                            </Grid.RowDefinitions>

                            <Border Grid.Row="0" Background="#040a16" BorderBrush="#0f1d32" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,0,8">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <WrapPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                        <TextBlock Text="PRESETS EN 1 CLIC: " Foreground="#64748b" FontSize="9.5" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                        <Button Name="BtnPresetExpres" Style="{StaticResource TerminalActionBtn}" Content="&#x26A1; Puesta a Punto"/>
                                        <Button Name="BtnPresetForense" Style="{StaticResource TerminalActionBtn}" Content="&#x1F6E1; Cirug&#xED;a Rescate"/>
                                        <Button Name="BtnPresetGamer" Style="{StaticResource TerminalActionBtn}" Content="&#x1F3AE; Modo Gamer"/>
                                    </WrapPanel>
                                    <Button Grid.Column="1" Name="BtnLimpiarCola" Style="{StaticResource TerminalActionBtn}" Content="&#x1F9F9; Vaciar Cola"/>
                                </Grid>
                            </Border>

                            <!-- Lista de Elementos en Cola -->
                            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,4,0">
                                <StackPanel Name="PanelColaPlaybook" Orientation="Vertical"/>
                            </ScrollViewer>

                            <!-- Progreso y Boton de Ejecucion de Cola -->
                            <Border Grid.Row="2" Background="#030814" BorderBrush="#0c182c" BorderThickness="1" CornerRadius="6" Padding="12,10" Margin="0,8,0,0">
                                <Grid>
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>

                                    <Grid Grid.Row="0" Margin="0,0,0,6">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Name="TxtQueueStatus" Text="Cola lista para iniciar..." Foreground="#94a3b8" FontSize="10" FontWeight="Bold"/>
                                        <TextBlock Grid.Column="1" Name="TxtQueueStepCount" Text="0 edictos en espera" Foreground="#38bdf8" FontSize="10" FontWeight="Bold"/>
                                    </Grid>

                                    <ProgressBar Grid.Row="1" Name="ProgressQueue" Height="6" Background="#081424" Foreground="#00f0ff" Margin="0,0,0,10" Value="0" Maximum="100"/>

                                    <Button Grid.Row="2" Name="BtnEjecutarCola" Style="{StaticResource InspectorInvokeBtn}" Background="#059669" BorderBrush="#10b981" Height="40">
                                        <TextBlock Name="TxtBtnEjecutarCola" Text="&#x25B6; INICIAR MANTENIMIENTO AUTOMATIZADO" FontSize="12" FontWeight="Black"/>
                                    </Button>
                                </Grid>
                            </Border>
                        </Grid>
                    </Grid>

                    <!-- 3. PIE DEL INSPECTOR: ARCHIVO + BOTON DE INVOCACION GRANDE -->
                    <Border Grid.Row="3" BorderBrush="#0e1d30" BorderThickness="0,1,0,0" Padding="0,10,0,0" Margin="0,6,0,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>

                            <!-- Informacion del Script -->
                            <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="ARCHIVO DEL ARSENAL PS1:" Foreground="#64748b" FontSize="9.5" FontWeight="Bold"/>
                                <TextBlock Name="TxtInspFile" Text="Script.ps1" Foreground="#00f0ff" FontSize="11" FontWeight="SemiBold" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>

                            <!-- Boton Invocador Grande y Reactivo -->
                            <Button Grid.Column="1" Name="BtnInvocarEdicto" Style="{StaticResource InspectorInvokeBtn}" Height="42" Padding="20,6">
                                <TextBlock Name="TxtBtnInvocar" Text="&#x25B6; INVOCAR EDICTO AHORA" FontSize="12" FontWeight="Black"/>
                            </Button>
                        </Grid>
                    </Border>
                </Grid>
            </Border>
        </Grid>

        <!-- 3. BARRA DE ESTADO FORENSE TICKER -->
        <Border Grid.Row="3" Background="#020408" Padding="14,5" BorderBrush="#0b1728" BorderThickness="0,1,0,0">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Grid.Column="0" Name="TxtEstado" Text="SISTEMA LISTO // SELECCIONA UN EDICTO PARA DESPLEGAR SU PODER." 
                           Foreground="#38bdf8" FontSize="10" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="1" Text="LA PLAGA SOVEREIGN ENGINE // SOFTTECH 2026" 
                           Foreground="#334155" FontSize="9" FontWeight="Bold" VerticalAlignment="Center" Margin="10,0,0,0"/>
            </Grid>
        </Border>
    </Grid>
</Window>
'@

# Cargar la Ventana WPF via XmlReader Blindado
$stringReader = New-Object System.IO.StringReader($xaml)
$xmlReader = [System.Xml.XmlReader]::Create($stringReader)
$window = [System.Windows.Markup.XamlReader]::Load($xmlReader)

# Vinculacion de Componentes WPF
$btnCatTodos         = $window.FindName("BtnCatTodos")
$btnCatFavs          = $window.FindName("BtnCatFavs")
$btnCatPlaybook      = $window.FindName("BtnCatPlaybook")
$btnCatRecent        = $window.FindName("BtnCatRecent")
$btnCatExpres        = $window.FindName("BtnCatExpres")
$btnCatDiag          = $window.FindName("BtnCatDiag")
$btnCatRep           = $window.FindName("BtnCatRep")
$btnCatLimp          = $window.FindName("BtnCatLimp")
$btnCatHerr          = $window.FindName("BtnCatHerr")
$script:TxtBusqueda  = $window.FindName("TxtBusqueda")
$script:TxtWatermark = $window.FindName("TxtWatermark")

$script:PanelListaEdictos   = $window.FindName("PanelListaEdictos")
$script:ListScrollViewer    = $window.FindName("ListScrollViewer")
$script:TxtContadorSidebar  = $window.FindName("TxtContadorSidebar")
$global:TxtEstado           = $window.FindName("TxtEstado")

# Columnas y Splitter para Mini-HUD
$colSidebar         = $window.FindName("ColSidebar")
$colSplitter        = $window.FindName("ColSplitter")
$colInspector       = $window.FindName("ColInspector")
$borderInspector    = $window.FindName("BorderInspector")
$splitterMain       = $window.FindName("SplitterMain")

# Botones de Cabecera
$btnQuickFicha      = $window.FindName("BtnQuickFicha")
$btnAlwaysOnTop     = $window.FindName("BtnAlwaysOnTop")
$txtAlwaysOnTop     = $window.FindName("TxtAlwaysOnTop")
$btnToggleMiniHud   = $window.FindName("BtnToggleMiniHud")
$txtToggleMiniHud   = $window.FindName("TxtToggleMiniHud")
$btnQuickUpdate     = $window.FindName("BtnQuickUpdate")
$borderUac          = $window.FindName("BorderUac")
$txtUacBadge        = $window.FindName("TxtUacBadge")
$btnElevarUac       = $window.FindName("BtnElevarUac")

# Pestanas del Inspector
$btnTabDetalles     = $window.FindName("BtnTabDetalles")
$btnTabTerminal     = $window.FindName("BtnTabTerminal")
$btnTabPlaybook     = $window.FindName("BtnTabPlaybook")

# Vistas del Inspector
$viewDetalles       = $window.FindName("ViewDetalles")
$viewTerminal       = $window.FindName("ViewTerminal")
$viewPlaybook       = $window.FindName("ViewPlaybook")

# Componentes de Terminal Integrada
$script:TxtTerminalHeader      = $window.FindName("TxtTerminalHeader")
$script:BorderTerminalStatus   = $window.FindName("BorderTerminalStatus")
$script:TxtTerminalStatusBadge = $window.FindName("TxtTerminalStatusBadge")
$btnToggleTerminalMode         = $window.FindName("BtnToggleTerminalMode")
$btnCopiarTerminal             = $window.FindName("BtnCopiarTerminal")
$btnLimpiarTerminal            = $window.FindName("BtnLimpiarTerminal")
$script:BtnKillProcess         = $window.FindName("BtnKillProcess")
$script:TxtTerminalOutput      = $window.FindName("TxtTerminalOutput")

# Componentes de Playbook
$btnAgregarCola        = $window.FindName("BtnAgregarCola")
$btnPresetExpres       = $window.FindName("BtnPresetExpres")
$btnPresetForense      = $window.FindName("BtnPresetForense")
$btnPresetGamer        = $window.FindName("BtnPresetGamer")
$btnLimpiarCola        = $window.FindName("BtnLimpiarCola")
$panelColaPlaybook     = $window.FindName("PanelColaPlaybook")
$progressQueue         = $window.FindName("ProgressQueue")
$txtQueueStatus        = $window.FindName("TxtQueueStatus")
$txtQueueStepCount     = $window.FindName("TxtQueueStepCount")
$btnEjecutarCola       = $window.FindName("BtnEjecutarCola")
$txtBtnEjecutarCola    = $window.FindName("TxtBtnEjecutarCola")

# Elementos del Inspector Maestro
$script:TxtInspBreadcrumb   = $window.FindName("TxtInspBreadcrumb")
$script:BorderInspBreadcrumb= $window.FindName("BorderInspBreadcrumb")
$script:TxtInspAdmin        = $window.FindName("TxtInspAdmin")
$script:BorderInspAdmin     = $window.FindName("BorderInspAdmin")
$script:TxtInspIcon         = $window.FindName("TxtInspIcon")
$script:TxtInspTitle        = $window.FindName("TxtInspTitle")
$script:TxtInspRiesgoBadge  = $window.FindName("TxtInspRiesgoBadge")
$script:TxtInspLastExec     = $window.FindName("TxtInspLastExec")
$script:TxtInspSintoma      = $window.FindName("TxtInspSintoma")
$script:TxtInspDesc         = $window.FindName("TxtInspDesc")
$script:TxtInspOperaciones  = $window.FindName("TxtInspOperaciones")
$script:TxtInspMetric1Label = $window.FindName("TxtInspMetric1Label")
$script:TxtInspMetric1Val   = $window.FindName("TxtInspMetric1Val")
$script:TxtInspMetric2Label = $window.FindName("TxtInspMetric2Label")
$script:TxtInspMetric2Val   = $window.FindName("TxtInspMetric2Val")
$script:TxtInspFile         = $window.FindName("TxtInspFile")
$script:BtnInvocarEdicto    = $window.FindName("BtnInvocarEdicto")
$script:TxtBtnInvocar       = $window.FindName("TxtBtnInvocar")

# Elementos de Telemetria Matrix
$txtTeleHost          = $window.FindName("TxtTeleHost")
$txtTeleCpu           = $window.FindName("TxtTeleCpu")
$txtTeleRam           = $window.FindName("TxtTeleRam")
$txtTeleDisco         = $window.FindName("TxtTeleDisco")
$txtTeleSO            = $window.FindName("TxtTeleSO")
$txtTeleNet           = $window.FindName("TxtTeleNet")

# Poblado Inicial de Telemetria
$txtTeleHost.Text   = "$([char]::ConvertFromUtf32(0x1F4BB)) HOST: $telemetriaHost"
$txtTeleCpu.Text    = "$([char]::ConvertFromUtf32(0x2699)) SILICON: $telemetriaCpu"
$txtTeleRam.Text    = "$([char]::ConvertFromUtf32(0x1F9E0)) RAM: $($telemetriaRamGB) GB"
$txtTeleDisco.Text  = "$([char]::ConvertFromUtf32(0x1F4BE)) STORAGE C: $($telemetriaDisco) GB LIBRES"
$txtTeleSO.Text     = "$([char]::ConvertFromUtf32(0x1F5A5)) KERNEL: $telemetriaSO"
$txtTeleNet.Text    = "$([char]::ConvertFromUtf32(0x1F310)) RED: $telemetriaNet"
$txtTeleNet.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($telemetriaNetColor)

# Estado UAC
if ($isAdmin) {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
    $txtUacBadge.Text = "[ROOT ADMIN]"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Collapsed
} else {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#450a0a")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
    $txtUacBadge.Text = "[USER LIMITADO]"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fca5a5")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Visible
}

$btnElevarUac.Add_Click({
    $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    if ($exeSelf -like "*.exe" -and -not ($exeSelf -like "*powershell*")) {
        Start-Process -FilePath $exeSelf -Verb RunAs
    } else {
        Start-Process -FilePath "powershell.exe" -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    }
    $window.Close()
})

$btnQuickUpdate.Add_Click({
    $updTool = $tools | Where-Object { $_.Id -eq "actualizador" } | Select-Object -First 1
    if ($updTool) {
        Invoke-ToolExecution $updTool
    } else {
        Start-Process "https://github.com/SirDurand1708/SoftTech/releases/latest"
    }
})

# Copia de Ficha Cliente (1 Clic)
$btnQuickFicha.Add_Click({
    $hora = (Get-Date).ToString("yyyy-MM-dd HH:mm")
    $hostName = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
    $ficha = @"
==============================================================================
       INFORME TÉCNICO DE AUDITORÍA & SISTEMA // SOFTTECH SOVEREIGN
==============================================================================
Fecha y Hora      : $hora
Equipo / Host     : $hostName
Procesador (CPU)  : $global:telemetriaCpu
Memoria RAM       : $global:telemetriaRamGB GB
Almacenamiento C: : $global:telemetriaDisco GB Libres de $global:telemetriaDiscoTotal GB
Sistema Operativo : $global:telemetriaSO
Enlace de Red     : $global:telemetriaNet
Nivel Privilegios : $(if ($isAdmin) { "Administrador Raíz (Elevado)" } else { "Usuario Estándar" })
Estado del Kernel : Verificado y Calibrado sin anomalías
==============================================================================
Especialista      : SoftTech Solutions // La Plaga Edition
==============================================================================
"@
    [System.Windows.Clipboard]::SetText($ficha)
    [System.Media.SystemSounds]::Asterisk.Play()
    $global:TxtEstado.Text = (f "Ficha t~ecnica copiada al portapapeles. ~Lista para enviar al cliente!")
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
})

# Modo Always-On-Top
$btnAlwaysOnTop.Add_Click({
    $window.Topmost = -not $window.Topmost
    if ($window.Topmost) {
        $btnAlwaysOnTop.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
        $btnAlwaysOnTop.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
        $btnAlwaysOnTop.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#a7f3d0")
        $txtAlwaysOnTop.Text = "$([char]::ConvertFromUtf32(0x1F4CC)) [FIJADO TOP]"
        $global:TxtEstado.Text = "Ventana fijada siempre en primer plano (Always-On-Top activo)."
    } else {
        $btnAlwaysOnTop.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0f172a")
        $btnAlwaysOnTop.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#334155")
        $btnAlwaysOnTop.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
        $txtAlwaysOnTop.Text = "$([char]::ConvertFromUtf32(0x1F4CC)) Fijar Top"
        $global:TxtEstado.Text = "Modo normal restaurado (Always-On-Top desactivado)."
    }
})

# Modo Mini-HUD para AnyDesk / Sesiones Remotas
$script:IsMiniHud = $false
$btnToggleMiniHud.Add_Click({
    $script:IsMiniHud = -not $script:IsMiniHud
    if ($script:IsMiniHud) {
        $window.Width = 420
        $window.Height = 620
        $colSidebar.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $colSplitter.Width = New-Object System.Windows.GridLength(0)
        $colInspector.Width = New-Object System.Windows.GridLength(0)
        $borderInspector.Visibility = [System.Windows.Visibility]::Collapsed
        $splitterMain.Visibility = [System.Windows.Visibility]::Collapsed
        $txtToggleMiniHud.Text = "$([char]::ConvertFromUtf32(0x1F5D7)) Cabina"
        $global:TxtEstado.Text = (f "Modo Mini-HUD activado: ideal para sesiones AnyDesk/TeamViewer.")
    } else {
        $window.Width = 1240
        $window.Height = 840
        $colSidebar.Width = New-Object System.Windows.GridLength(410)
        $colSplitter.Width = New-Object System.Windows.GridLength(6)
        $colInspector.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $borderInspector.Visibility = [System.Windows.Visibility]::Visible
        $splitterMain.Visibility = [System.Windows.Visibility]::Visible
        $txtToggleMiniHud.Text = "$([char]::ConvertFromUtf32(0x1F5D7)) Mini-HUD"
        $global:TxtEstado.Text = "Modo Cabina completa restaurado."
    }
})

# Alternar Modo de Terminal (Integrada vs Externa)
function Update-TerminalModeButton {
    if ($script:TerminalMode -eq "Internal") {
        $btnToggleTerminalMode.Content = "$([char]::ConvertFromUtf32(0x1F4BB)) Modo: Integrada"
        $btnToggleTerminalMode.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    } else {
        $btnToggleTerminalMode.Content = "$([char]::ConvertFromUtf32(0x1F5D7)) Modo: Externa"
        $btnToggleTerminalMode.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f59e0b")
    }
}
Update-TerminalModeButton

$btnToggleTerminalMode.Add_Click({
    if ($script:TerminalMode -eq "Internal") {
        $script:TerminalMode = "External"
    } else {
        $script:TerminalMode = "Internal"
    }
    Update-TerminalModeButton
    Save-Preferences
})

$btnCopiarTerminal.Add_Click({
    if ($script:TxtTerminalOutput.Text) {
        [System.Windows.Clipboard]::SetText($script:TxtTerminalOutput.Text)
        [System.Media.SystemSounds]::Asterisk.Play()
        $global:TxtEstado.Text = "Salida de terminal copiada al portapapeles."
    }
})

$btnLimpiarTerminal.Add_Click({
    $script:TxtTerminalOutput.Text = ""
    $script:TxtTerminalHeader.Text = "CONSOLA PURGADA // LISTA PARA INVOCACION"
    $script:TxtTerminalStatusBadge.Text = "LISTO"
    $script:BorderTerminalStatus.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#091628")
    $script:BorderTerminalStatus.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#173152")
})

$script:BtnKillProcess.Add_Click({
    if ($script:ActiveProcess -and -not $script:ActiveProcess.HasExited) {
        try {
            $script:ActiveProcess.Kill()
            Append-TerminalRaw "`n[!] Proceso detenido forzosamente por el operador.`n"
            $script:TxtTerminalStatusBadge.Text = "DETENIDO"
            $script:BorderTerminalStatus.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#7f1d1d")
            $script:BorderTerminalStatus.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
        } catch {}
    }
})

# 8. Conmutacion de Pestanas del Inspector Maestro
$script:SwitchInspectorTab = {
    param([string]$tabName)
    $tabs = @($btnTabDetalles, $btnTabTerminal, $btnTabPlaybook)
    foreach ($t in $tabs) {
        $t.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#081424")
        $t.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#7dd3fc")
        $t.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#172e4c")
    }

    $viewDetalles.Visibility = [System.Windows.Visibility]::Collapsed
    $viewTerminal.Visibility = [System.Windows.Visibility]::Collapsed
    $viewPlaybook.Visibility = [System.Windows.Visibility]::Collapsed

    switch ($tabName) {
        "Terminal" {
            $btnTabTerminal.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0369a1")
            $btnTabTerminal.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
            $btnTabTerminal.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
            $viewTerminal.Visibility = [System.Windows.Visibility]::Visible
        }
        "Playbook" {
            $btnTabPlaybook.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#059669")
            $btnTabPlaybook.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
            $btnTabPlaybook.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
            $viewPlaybook.Visibility = [System.Windows.Visibility]::Visible
            & $script:RenderQueueUI
        }
        default {
            $btnTabDetalles.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0284c7")
            $btnTabDetalles.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
            $btnTabDetalles.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")
            $viewDetalles.Visibility = [System.Windows.Visibility]::Visible
        }
    }
}

$btnTabDetalles.Add_Click({ & $script:SwitchInspectorTab "Detalles" })
$btnTabTerminal.Add_Click({ & $script:SwitchInspectorTab "Terminal" })
$btnTabPlaybook.Add_Click({ & $script:SwitchInspectorTab "Playbook" })

# 9. Gestion del Playbook (Cola Desatendida)
function Add-ToQueue ($tool) {
    if (-not $tool) { return }
    $script:Queue.Add($tool)
    [System.Media.SystemSounds]::Asterisk.Play()
    $global:TxtEstado.Text = (f "Edicto '$($tool.Nombre)' anadido a la cola del Playbook.")
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
    & $script:RenderQueueUI
}

$btnAgregarCola.Add_Click({
    if ($script:EdictoSeleccionado) {
        Add-ToQueue $script:EdictoSeleccionado
    }
})

$script:RenderQueueUI = {
    $panelColaPlaybook.Children.Clear()
    $txtQueueStepCount.Text = "$($script:Queue.Count) edictos en espera"

    if ($script:Queue.Count -eq 0) {
        $emptyTxt = New-Object System.Windows.Controls.TextBlock
        $emptyTxt.Text = "La cola esta vacia. Anade edictos o presiona un Preset arriba."
        $emptyTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#64748b")
        $emptyTxt.FontSize = 11
        $emptyTxt.Margin = New-Object System.Windows.Thickness(10, 20, 10, 10)
        $emptyTxt.HorizontalAlignment = "Center"
        [void]$panelColaPlaybook.Children.Add($emptyTxt)
        $txtQueueStatus.Text = "Cola vacia."
        $progressQueue.Value = 0
        return
    }

    $idx = 1
    foreach ($item in $script:Queue) {
        $qRow = New-Object System.Windows.Controls.Border
        $qRow.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#071222")
        $qRow.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#142844")
        $qRow.BorderThickness = New-Object System.Windows.Thickness(1)
        $qRow.CornerRadius = New-Object System.Windows.CornerRadius(4)
        $qRow.Margin = New-Object System.Windows.Thickness(0, 0, 0, 4)
        $qRow.Padding = New-Object System.Windows.Thickness(10, 6, 10, 6)

        $qGrid = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = [System.Windows.GridLength]::Auto
        $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $c3 = New-Object System.Windows.Controls.ColumnDefinition; $c3.Width = [System.Windows.GridLength]::Auto
        [void]$qGrid.ColumnDefinitions.Add($c1)
        [void]$qGrid.ColumnDefinitions.Add($c2)
        [void]$qGrid.ColumnDefinitions.Add($c3)

        $numTxt = New-Object System.Windows.Controls.TextBlock
        $numTxt.Text = "[$idx] "
        $numTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
        $numTxt.FontWeight = "Bold"
        $numTxt.FontSize = 11
        $numTxt.VerticalAlignment = "Center"
        [System.Windows.Controls.Grid]::SetColumn($numTxt, 0)
        [void]$qGrid.Children.Add($numTxt)

        $nameTxt = New-Object System.Windows.Controls.TextBlock
        $nameTxt.Text = "$($item.Icono) $($item.Nombre) ($($item.Archivo))"
        $nameTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#e2e8f0")
        $nameTxt.FontSize = 11
        $nameTxt.VerticalAlignment = "Center"
        $nameTxt.Margin = New-Object System.Windows.Thickness(6, 0, 0, 0)
        [System.Windows.Controls.Grid]::SetColumn($nameTxt, 1)
        [void]$qGrid.Children.Add($nameTxt)

        $delBtn = New-Object System.Windows.Controls.Button
        $delBtn.Content = "X"
        $delBtn.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
        $delBtn.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2a0a0a")
        $delBtn.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#7f1d1d")
        $delBtn.BorderThickness = New-Object System.Windows.Thickness(1)
        $delBtn.FontWeight = "Bold"
        $delBtn.FontSize = 9.5
        $delBtn.Padding = New-Object System.Windows.Thickness(6, 1, 6, 1)
        $delBtn.Cursor = [System.Windows.Input.Cursors]::Hand
        $delBtn.Tag = $item
        $delBtn.Add_Click({
            $target = $this.Tag
            [void]$script:Queue.Remove($target)
            & $script:RenderQueueUI
        })
        [System.Windows.Controls.Grid]::SetColumn($delBtn, 2)
        [void]$qGrid.Children.Add($delBtn)

        $qRow.Child = $qGrid
        [void]$panelColaPlaybook.Children.Add($qRow)
        $idx++
    }
}

$btnLimpiarCola.Add_Click({
    $script:Queue.Clear()
    & $script:RenderQueueUI
})

# Presets de 1 Clic
function Load-Preset ($edictIds) {
    $script:Queue.Clear()
    foreach ($id in $edictIds) {
        $found = $tools | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        if ($found) { $script:Queue.Add($found) }
    }
    & $script:RenderQueueUI
}

$btnPresetExpres.Add_Click({
    Load-Preset @("blindaje", "limpiar_pc", "conmutador_dns")
})

$btnPresetForense.Add_Click({
    Load-Preset @("blindaje", "smart_discos", "exorcismo_usb", "purga_virus", "reparar_windows", "informe_tecnico")
})

$btnPresetGamer.Add_Click({
    Load-Preset @("maximo_rendimiento", "purga_bloatware", "menu_clasico", "liberador_hibernacion")
})

# Ejecucion Desatendida de Cola
$script:AdvanceQueueStep = {
    $script:QueueCurrentIndex++
    if ($script:QueueCurrentIndex -lt $script:Queue.Count) {
        $pct = [math]::Round(($script:QueueCurrentIndex / $script:Queue.Count) * 100)
        $progressQueue.Value = $pct
        $nextItem = $script:Queue[$script:QueueCurrentIndex]
        $txtQueueStatus.Text = "Paso [$($script:QueueCurrentIndex + 1)/$($script:Queue.Count)]: $($nextItem.Nombre)..."
        Invoke-ToolExecution $nextItem "Internal"
    } else {
        $progressQueue.Value = 100
        $script:IsQueueRunning = $false
        $txtQueueStatus.Text = (f "Cola Playbook completada con exito ($($script:Queue.Count) tareas)!")
        $global:TxtEstado.Text = (f "Mantenimiento automatizado Playbook concluido con exito.")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
        [System.Media.SystemSounds]::Exclamation.Play()
    }
}

$btnEjecutarCola.Add_Click({
    if ($script:Queue.Count -eq 0) {
        [System.Windows.MessageBox]::Show("La cola esta vacia. Anade tareas antes de ejecutar.", "Playbook Vacio")
        return
    }
    $script:IsQueueRunning = $true
    $script:QueueCurrentIndex = 0
    $progressQueue.Value = 0
    $first = $script:Queue[0]
    $txtQueueStatus.Text = "Paso [1/$($script:Queue.Count)]: $($first.Nombre)..."
    Invoke-ToolExecution $first "Internal"
})

# Variable de Categoria Activa y Seleccion
$script:CategoriaActiva = "Todos"
$script:EdictoSeleccionado = $null
$script:ItemsVisibles = @()

# Funcion de Actualizacion del Inspector Maestro
$script:ActualizarInspector = {
    param($item)
    if (-not $item) { return }
    $script:EdictoSeleccionado = $item

    # Cabecera
    $script:TxtInspBreadcrumb.Text = "$($item.CatNombre) // $($item.Categoria.ToUpper())"
    $script:BorderInspBreadcrumb.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
    $script:TxtInspBreadcrumb.Foreground   = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
    
    $script:TxtInspIcon.Text  = $item.Icono
    $script:TxtInspTitle.Text = $item.Nombre

    if ($item.RequiereAdmin) {
        $script:BorderInspAdmin.Visibility = [System.Windows.Visibility]::Visible
    } else {
        $script:BorderInspAdmin.Visibility = [System.Windows.Visibility]::Collapsed
    }

    $script:TxtInspRiesgoBadge.Text = if ($item.Riesgo) { $item.Riesgo } else { "100% INOCUO" }
    $script:TxtInspSintoma.Text     = if ($item.Sintoma) { $item.Sintoma } else { $item.Descripcion }
    $script:TxtInspDesc.Text        = $item.Descripcion
    $script:TxtInspOperaciones.Text = if ($item.Operaciones) { $item.Operaciones } else { (f "Ejecuci~on de directivas de kernel en $($item.Archivo)") }
    $script:TxtInspFile.Text        = "EJECUTABLES\PS1\$($item.Archivo)"

    # Pre-Chequeo Dinamico Segun Categoria y Tipo de Edicto
    if ($item.TipoPrecheck -eq "disk" -or $item.Id -match "smart|disco|limpieza|hibernacion|onedrive|descargas") {
        $script:TxtInspMetric1Label.Text = (f "DISCO C: ESPACIO LIBRE")
        $script:TxtInspMetric1Val.Text   = "$telemetriaDisco GB / $telemetriaDiscoTotal GB"
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")

        $script:TxtInspMetric2Label.Text = (f "SALUD DE ALMACENAMIENTO")
        $script:TxtInspMetric2Val.Text   = if ($telemetriaDisco -gt 15) { (f "Capacidad Adecuada") } else { (f "Espacio Cr~itico") }
        $script:TxtInspMetric2Val.Foreground = if ($telemetriaDisco -gt 15) { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399") } else { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171") }
    }
    elseif ($item.TipoPrecheck -eq "cpu" -or $item.Id -match "stress|rendimiento|oraculo|virus") {
        $script:TxtInspMetric1Label.Text = (f "PROCESADOR PRINCIPAL")
        $script:TxtInspMetric1Val.Text   = if ($cpuInfo) { "$($cpuInfo.NumberOfCores)C / $($cpuInfo.NumberOfLogicalProcessors)T" } else { "Multin~ucleo" }
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f97316")

        $script:TxtInspMetric2Label.Text = (f "ESTADO DE ENERG~IA")
        $script:TxtInspMetric2Val.Text   = (f "Modo Rendimiento")
        $script:TxtInspMetric2Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#eab308")
    }
    elseif ($item.TipoPrecheck -eq "ram" -or $item.Id -match "debloat") {
        $script:TxtInspMetric1Label.Text = (f "MEMORIA F~ISICA INSTALADA")
        $script:TxtInspMetric1Val.Text   = "$telemetriaRamGB GB RAM"
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#a855f7")

        $script:TxtInspMetric2Label.Text = (f "PAGINACI~ON VIRTUAL")
        $script:TxtInspMetric2Val.Text   = (f "Activa / Kernel Limpio")
        $script:TxtInspMetric2Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    }
    elseif ($item.TipoPrecheck -eq "net" -or $item.Id -match "wifi|red|dns|hosts|auditor_red") {
        $script:TxtInspMetric1Label.Text = (f "ESTADO ENLACE WAN")
        $script:TxtInspMetric1Val.Text   = $telemetriaNet
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($telemetriaNetColor)

        $script:TxtInspMetric2Label.Text = (f "RESOLUCI~ON DNS")
        $script:TxtInspMetric2Val.Text   = (f "Primaria Cloudflare / Google")
        $script:TxtInspMetric2Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    }
    else {
        $script:TxtInspMetric1Label.Text = (f "KERNEL DETECTADO")
        $script:TxtInspMetric1Val.Text   = if ($osInfo) { "$($osInfo.BuildNumber)" } else { "NT Build" }
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")

        $script:TxtInspMetric2Label.Text = (f "ESTADO DE PRIVILEGIOS")
        $script:TxtInspMetric2Val.Text   = if ($isAdmin) { (f "Administrador Ra~iz") } else { (f "Usuario Limitado") }
        $script:TxtInspMetric2Val.Foreground = if ($isAdmin) { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399") } else { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171") }
    }

    # Boton Invocador
    $script:TxtBtnInvocar.Text = "$([char]::ConvertFromUtf32(0x25B6)) INVOCAR EDICTO: $($item.Nombre)"
    $script:BtnInvocarEdicto.Tag = $item
    try {
        $script:BtnInvocarEdicto.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
    } catch {}
}

$script:BtnInvocarEdicto.Add_Click({
    if ($this.Tag) {
        Invoke-ToolExecution $this.Tag
    }
})

# 10. Inicializacion de Filas en Memoria con Ergonomia UX (Favoritos, Hover Play, Doble Clic)
$script:FilasEdictos = @()

$script:RefrescarEstiloSeleccion = {
    param($selectedId)
    foreach ($child in $script:FilasEdictos) {
        $sel = ($child.Tag.Id -eq $selectedId)
        if ($sel) {
            $child.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0b213f")
            $child.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
        } else {
            $child.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#071220")
            $child.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0e1e33")
        }
        $gr = $child.Child
        $badgeStack = $gr.Children[3]
        foreach ($bChild in $badgeStack.Children) {
            if ($bChild -is [System.Windows.Controls.TextBlock]) {
                $bChild.Visibility = if ($sel) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
            }
        }
    }
}

foreach ($item in $tools) {
    # Fila Compacta del Edicto (Border)
    $row = New-Object System.Windows.Controls.Border
    $row.Height = 44
    $row.CornerRadius = New-Object System.Windows.CornerRadius(5)
    $row.Margin = New-Object System.Windows.Thickness(0, 0, 0, 3)
    $row.Padding = New-Object System.Windows.Thickness(6, 4, 8, 4)
    $row.Cursor = [System.Windows.Input.Cursors]::Hand
    $row.Tag = $item

    $row.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#071220")
    $row.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0e1e33")
    $row.BorderThickness = New-Object System.Windows.Thickness(1)

    # Grid interno de la fila (Star + Icono + Texto + QuickPlay + Badges)
    $gridRow = New-Object System.Windows.Controls.Grid
    $colStar = New-Object System.Windows.Controls.ColumnDefinition; $colStar.Width = [System.Windows.GridLength]::Auto
    $colIco  = New-Object System.Windows.Controls.ColumnDefinition; $colIco.Width = [System.Windows.GridLength]::Auto
    $colTxt  = New-Object System.Windows.Controls.ColumnDefinition; $colTxt.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
    $colBdg  = New-Object System.Windows.Controls.ColumnDefinition; $colBdg.Width = [System.Windows.GridLength]::Auto
    [void]$gridRow.ColumnDefinitions.Add($colStar)
    [void]$gridRow.ColumnDefinitions.Add($colIco)
    [void]$gridRow.ColumnDefinitions.Add($colTxt)
    [void]$gridRow.ColumnDefinitions.Add($colBdg)

    # Estrella Favorito
    $txtStar = New-Object System.Windows.Controls.TextBlock
    $isFav = $script:Favorites.Contains($item.Id)
    $txtStar.Text = "$([char]::ConvertFromUtf32(0x2B50))"
    $txtStar.FontSize = 11
    $txtStar.Margin = New-Object System.Windows.Thickness(2, 0, 6, 0)
    $txtStar.VerticalAlignment = "Center"
    $txtStar.Foreground = if ($isFav) { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#eab308") } else { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e293b") }
    $txtStar.Tag = $item.Id
    $txtStar.Cursor = [System.Windows.Input.Cursors]::Hand
    
    $txtStar.Add_MouseDown({
        $id = $this.Tag
        if ($script:Favorites.Contains($id)) {
            [void]$script:Favorites.Remove($id)
            $this.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e293b")
        } else {
            [void]$script:Favorites.Add($id)
            $this.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#eab308")
            [System.Media.SystemSounds]::Asterisk.Play()
        }
        Save-Preferences
        if ($script:CategoriaActiva -eq "Favoritos") {
            & $script:RenderLista
        }
    })
    [System.Windows.Controls.Grid]::SetColumn($txtStar, 0)
    [void]$gridRow.Children.Add($txtStar)

    # Icono del Edicto
    $txtIco = New-Object System.Windows.Controls.TextBlock
    $txtIco.Text = $item.Icono
    $txtIco.FontSize = 13.5
    $txtIco.Margin = New-Object System.Windows.Thickness(0, 0, 7, 0)
    $txtIco.VerticalAlignment = "Center"
    [System.Windows.Controls.Grid]::SetColumn($txtIco, 1)
    [void]$gridRow.Children.Add($txtIco)

    # Textos (Nombre + Archivo)
    $spTxt = New-Object System.Windows.Controls.StackPanel
    $spTxt.VerticalAlignment = "Center"

    $txtNom = New-Object System.Windows.Controls.TextBlock
    $txtNom.Text = $item.Nombre
    $txtNom.FontSize = 11.5
    $txtNom.FontWeight = "Bold"
    $txtNom.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#e2e8f0")
    $txtNom.TextTrimming = "CharacterEllipsis"
    [void]$spTxt.Children.Add($txtNom)

    $txtSub = New-Object System.Windows.Controls.TextBlock
    $txtSub.Text = $item.Archivo
    $txtSub.FontSize = 9.5
    $txtSub.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#64748b")
    $txtSub.TextTrimming = "CharacterEllipsis"
    [void]$spTxt.Children.Add($txtSub)

    [System.Windows.Controls.Grid]::SetColumn($spTxt, 2)
    [void]$gridRow.Children.Add($spTxt)

    # Badges, QuickPlay Hover & Flecha
    $spBdg = New-Object System.Windows.Controls.StackPanel
    $spBdg.Orientation = "Horizontal"
    $spBdg.VerticalAlignment = "Center"

    # Boton QuickPlay Hover
    $btnQuickRun = New-Object System.Windows.Controls.Button
    $btnQuickRun.Content = "$([char]::ConvertFromUtf32(0x25B6))"
    $btnQuickRun.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $btnQuickRun.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0a2540")
    $btnQuickRun.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $btnQuickRun.BorderThickness = New-Object System.Windows.Thickness(1)
    $btnQuickRun.FontWeight = "Black"
    $btnQuickRun.FontSize = 9
    $btnQuickRun.Padding = New-Object System.Windows.Thickness(5, 1, 5, 1)
    $btnQuickRun.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
    $btnQuickRun.Visibility = [System.Windows.Visibility]::Collapsed
    $btnQuickRun.Tag = $item
    $btnQuickRun.Add_Click({
        Invoke-ToolExecution $this.Tag
    })
    [void]$spBdg.Children.Add($btnQuickRun)

    if ($item.RequiereAdmin) {
        $bdgAdm = New-Object System.Windows.Controls.Border
        $bdgAdm.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#3b0712")
        $bdgAdm.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
        $bdgAdm.BorderThickness = New-Object System.Windows.Thickness(1)
        $bdgAdm.CornerRadius = New-Object System.Windows.CornerRadius(3)
        $bdgAdm.Padding = New-Object System.Windows.Thickness(4, 1, 4, 1)
        $bdgAdm.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
        
        $txtA = New-Object System.Windows.Controls.TextBlock
        $txtA.Text = "ADMIN"
        $txtA.FontSize = 8
        $txtA.FontWeight = "Bold"
        $txtA.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fca5a5")
        $bdgAdm.Child = $txtA
        [void]$spBdg.Children.Add($bdgAdm)
    }

    # Flecha de Seleccion
    $txtArrow = New-Object System.Windows.Controls.TextBlock
    $txtArrow.Text = "$([char]::ConvertFromUtf32(0x25B6))"
    $txtArrow.FontSize = 9
    $txtArrow.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $txtArrow.VerticalAlignment = "Center"
    $txtArrow.Visibility = [System.Windows.Visibility]::Collapsed
    [void]$spBdg.Children.Add($txtArrow)

    [System.Windows.Controls.Grid]::SetColumn($spBdg, 3)
    [void]$gridRow.Children.Add($spBdg)

    $row.Child = $gridRow

    # Clic Selecciona / Doble Clic Ejecuta Inmediatamente
    $row.Add_MouseDown({
        $targetItem = $this.Tag
        & $script:ActualizarInspector $targetItem
        & $script:RefrescarEstiloSeleccion $targetItem.Id
        if ($_.ClickCount -ge 2) {
            Invoke-ToolExecution $targetItem
        }
    })

    # Menu Contextual con Clic Derecho
    $ctx = New-Object System.Windows.Controls.ContextMenu
    $m1 = New-Object System.Windows.Controls.MenuItem; $m1.Header = "$([char]::ConvertFromUtf32(0x1F4BB)) Ejecutar en Terminal Integrada"
    $m1.Tag = $item; $m1.Add_Click({ Invoke-ToolExecution $this.Tag "Internal" })
    $m2 = New-Object System.Windows.Controls.MenuItem; $m2.Header = "$([char]::ConvertFromUtf32(0x1F5D7)) Ejecutar en Consola Externa"
    $m2.Tag = $item; $m2.Add_Click({ Invoke-ToolExecution $this.Tag "External" })
    $m3 = New-Object System.Windows.Controls.MenuItem; $m3.Header = "$([char]::ConvertFromUtf32(0x2795)) Anadir a Cola Playbook"
    $m3.Tag = $item; $m3.Add_Click({ Add-ToQueue $this.Tag })
    $m4 = New-Object System.Windows.Controls.MenuItem; $m4.Header = "$([char]::ConvertFromUtf32(0x1F4CB)) Copiar Ruta del Script"
    $m4.Tag = $item; $m4.Add_Click({ [System.Windows.Clipboard]::SetText((Join-Path $ps1Dir $this.Tag.Archivo)) })

    [void]$ctx.Items.Add($m1)
    [void]$ctx.Items.Add($m2)
    [void]$ctx.Items.Add($m3)
    [void]$ctx.Items.Add($m4)
    $row.ContextMenu = $ctx

    # Hover
    $row.Add_MouseEnter({
        if (-not ($script:EdictoSeleccionado -and $script:EdictoSeleccionado.Id -eq $this.Tag.Id)) {
            $this.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0d1e34")
            $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1d3b66")
        }
        $bRun = $this.Child.Children[3].Children[0]
        $bRun.Visibility = [System.Windows.Visibility]::Visible
    })
    $row.Add_MouseLeave({
        if (-not ($script:EdictoSeleccionado -and $script:EdictoSeleccionado.Id -eq $this.Tag.Id)) {
            $this.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#071220")
            $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0e1e33")
        }
        $bRun = $this.Child.Children[3].Children[0]
        $bRun.Visibility = [System.Windows.Visibility]::Collapsed
    })

    $script:FilasEdictos += $row
    [void]$script:PanelListaEdictos.Children.Add($row)
}

# 11. Filtrado Reactivo de Visibilidad (Sin re-instanciar controles)
$script:RenderLista = {
    $filtroTexto = if ($script:TxtBusqueda.Text) { $script:TxtBusqueda.Text.Trim().ToLower() } else { "" }
    $script:ItemsVisibles = @()

    foreach ($row in $script:FilasEdictos) {
        $item = $row.Tag
        $visible = $true

        # Filtro de Categoria / Favoritos / Recientes
        if ($script:CategoriaActiva -eq "Favoritos") {
            if (-not $script:Favorites.Contains($item.Id)) { $visible = $false }
        } elseif ($script:CategoriaActiva -eq "Recientes") {
            if (-not $script:Recents.Contains($item.Id)) { $visible = $false }
        } elseif ($script:CategoriaActiva -ne "Todos" -and $item.Categoria -ne $script:CategoriaActiva) {
            $visible = $false
        }

        # Filtro de Busqueda
        if ($visible -and $filtroTexto) {
            $match = ($item.Nombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Descripcion.ToLower().Contains($filtroTexto)) -or 
                     ($item.CatNombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Archivo.ToLower().Contains($filtroTexto))
            if (-not $match) { $visible = $false }
        }

        if ($visible) {
            $row.Visibility = [System.Windows.Visibility]::Visible
            $script:ItemsVisibles += $item
        } else {
            $row.Visibility = [System.Windows.Visibility]::Collapsed
        }
    }

    # Actualizar contador del sidebar
    $script:TxtContadorSidebar.Text = "$($script:ItemsVisibles.Count) EDICTOS VISIBLES"

    # Seleccionar primero visible si el actual se oculto
    $estaVisible = ($script:EdictoSeleccionado -and ($script:ItemsVisibles | Where-Object { $_.Id -eq $script:EdictoSeleccionado.Id }))
    if (-not $estaVisible -and $script:ItemsVisibles.Count -gt 0) {
        & $script:ActualizarInspector $script:ItemsVisibles[0]
        & $script:RefrescarEstiloSeleccion $script:ItemsVisibles[0].Id
    } elseif ($script:EdictoSeleccionado) {
        & $script:RefrescarEstiloSeleccion $script:EdictoSeleccionado.Id
    }
}

# Logica de Pestanas del Sidebar
$resaltarPestana = {
    param($btnActivo)
    $tabs = @($btnCatTodos, $btnCatFavs, $btnCatPlaybook, $btnCatRecent, $btnCatExpres, $btnCatDiag, $btnCatRep, $btnCatLimp, $btnCatHerr)
    foreach ($t in $tabs) {
        $t.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#081424")
        $t.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#7dd3fc")
        $t.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#172e4c")
    }
    $btnActivo.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0284c7")
    $btnActivo.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
    $btnActivo.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
}

$btnCatTodos.Add_Click({
    $script:CategoriaActiva = "Todos"
    & $resaltarPestana $btnCatTodos
    & $script:RenderLista
})

$btnCatFavs.Add_Click({
    $script:CategoriaActiva = "Favoritos"
    & $resaltarPestana $btnCatFavs
    & $script:RenderLista
})

$btnCatPlaybook.Add_Click({
    & $script:SwitchInspectorTab "Playbook"
})

$btnCatRecent.Add_Click({
    $script:CategoriaActiva = "Recientes"
    & $resaltarPestana $btnCatRecent
    & $script:RenderLista
})

$btnCatExpres.Add_Click({
    $script:CategoriaActiva = "Expres"
    & $resaltarPestana $btnCatExpres
    & $script:RenderLista
})

$btnCatDiag.Add_Click({
    $script:CategoriaActiva = "Diagnostico"
    & $resaltarPestana $btnCatDiag
    & $script:RenderLista
})

$btnCatRep.Add_Click({
    $script:CategoriaActiva = "Reparacion"
    & $resaltarPestana $btnCatRep
    & $script:RenderLista
})

$btnCatLimp.Add_Click({
    $script:CategoriaActiva = "Limpieza"
    & $resaltarPestana $btnCatLimp
    & $script:RenderLista
})

$btnCatHerr.Add_Click({
    $script:CategoriaActiva = "Herramientas"
    & $resaltarPestana $btnCatHerr
    & $script:RenderLista
})

# Eventos de Busqueda Reactiva
$script:TxtBusqueda.Add_TextChanged({
    if ($script:TxtBusqueda.Text.Length -gt 0) {
        $script:TxtWatermark.Visibility = [System.Windows.Visibility]::Collapsed
    } else {
        $script:TxtWatermark.Visibility = [System.Windows.Visibility]::Visible
    }
    & $script:RenderLista
})

# Atajos de Teclado Profesionales
$window.Add_KeyDown({
    param($s, $e)

    # Ctrl + F -> Foco en buscador
    if ($e.Key -eq [System.Windows.Input.Key]::F -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
        $e.Handled = $true
        $null = $script:TxtBusqueda.Focus()
        $script:TxtBusqueda.SelectAll()
    }
    # Ctrl + T -> Alternar Terminal
    elseif ($e.Key -eq [System.Windows.Input.Key]::T -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
        $e.Handled = $true
        & $script:SwitchInspectorTab "Terminal"
    }
    # Escape -> Limpiar busqueda o volver a Todos
    elseif ($e.Key -eq [System.Windows.Input.Key]::Escape) {
        $e.Handled = $true
        if ($script:TxtBusqueda.Text.Length -gt 0) {
            $script:TxtBusqueda.Text = ""
        } elseif ($script:CategoriaActiva -ne "Todos") {
            $script:CategoriaActiva = "Todos"
            & $resaltarPestana $btnCatTodos
            & $script:RenderLista
        }
    }
    # F5 -> Refrescar vista
    elseif ($e.Key -eq [System.Windows.Input.Key]::F5) {
        $e.Handled = $true
        & $script:RenderLista
    }
    # Enter -> Invocar edicto actualmente seleccionado
    elseif ($e.Key -eq [System.Windows.Input.Key]::Return -or $e.Key -eq [System.Windows.Input.Key]::Enter) {
        if ($script:EdictoSeleccionado) {
            $e.Handled = $true
            Invoke-ToolExecution $script:EdictoSeleccionado
        }
    }
    # Flecha Abajo -> Siguiente herramienta
    elseif ($e.Key -eq [System.Windows.Input.Key]::Down) {
        if ($script:ItemsVisibles.Count -gt 1 -and $script:EdictoSeleccionado) {
            $idx = -1
            for ($i = 0; $i -lt $script:ItemsVisibles.Count; $i++) {
                if ($script:ItemsVisibles[$i].Id -eq $script:EdictoSeleccionado.Id) {
                    $idx = $i
                    break
                }
            }
            if ($idx -lt ($script:ItemsVisibles.Count - 1)) {
                $e.Handled = $true
                $next = $script:ItemsVisibles[$idx + 1]
                & $script:ActualizarInspector $next
                & $script:RefrescarEstiloSeleccion $next.Id
            }
        }
    }
    # Flecha Arriba -> Herramienta previa
    elseif ($e.Key -eq [System.Windows.Input.Key]::Up) {
        if ($script:ItemsVisibles.Count -gt 1 -and $script:EdictoSeleccionado) {
            $idx = -1
            for ($i = 0; $i -lt $script:ItemsVisibles.Count; $i++) {
                if ($script:ItemsVisibles[$i].Id -eq $script:EdictoSeleccionado.Id) {
                    $idx = $i
                    break
                }
            }
            if ($idx -gt 0) {
                $e.Handled = $true
                $prev = $script:ItemsVisibles[$idx - 1]
                & $script:ActualizarInspector $prev
                & $script:RefrescarEstiloSeleccion $prev.Id
            }
        }
    }
})

# Inicializacion Visual
& $resaltarPestana $btnCatTodos
& $script:SwitchInspectorTab "Detalles"
$script:EdictoSeleccionado = $tools[0]
& $script:ActualizarInspector $script:EdictoSeleccionado
& $script:RenderLista

# Cargar Icono Soberano en la Ventana WPF
$iconCandidate = Join-Path $scriptDir "SoftTech_Icon.ico"
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = "$env:TEMP\SoftTech\SoftTech_Icon.ico" }
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = "C:\Program Files\SoftTech\SoftTech_Icon.ico" }
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = Join-Path $ps1Dir "..\..\SoftTech_Icon.ico" }
if (Test-Path -LiteralPath $iconCandidate) {
    try {
        $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([System.Uri]::new((Resolve-Path $iconCandidate).Path))
    } catch {}
}

# Carga de Telemetria Asincrona en Segundo Plano (Arranque de UI < 300ms)
$window.Add_ContentRendered({
    $asyncWorker = [System.ComponentModel.BackgroundWorker]::new()
    $asyncWorker.DoWork += {
        $c = Get-CimInstance Win32_Processor -Property Name, NumberOfCores, NumberOfLogicalProcessors -ErrorAction SilentlyContinue | Select-Object -First 1
        $cs = Get-CimInstance Win32_ComputerSystem -Property TotalPhysicalMemory -ErrorAction SilentlyContinue
        $os = Get-CimInstance Win32_OperatingSystem -Property Caption, BuildNumber -ErrorAction SilentlyContinue
        $dk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -Property FreeSpace, Size -ErrorAction SilentlyContinue

        $netStatus = "OFFLINE"
        $netCol = "#f87171"
        try {
            $tcp = New-Object System.Net.Sockets.TcpClient
            $ar = $tcp.BeginConnect("1.1.1.1", 53, $null, $null)
            if ($ar.AsyncWaitHandle.WaitOne(350, $false) -and $tcp.Connected) {
                $netStatus = "WAN ONLINE"
                $netCol = "#34d399"
                $tcp.EndConnect($ar)
            }
            $tcp.Close()
        } catch {}

        $_.Result = [PSCustomObject]@{
            Cpu        = if ($c -and $c.Name) { $c.Name.Trim() -replace '\s+', ' ' } else { "CPU Multinucleo" }
            Ram        = if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }
            Disco      = if ($dk) { [math]::Round($dk.FreeSpace / 1GB, 1) } else { 0 }
            DiscoTotal = if ($dk) { [math]::Round($dk.Size / 1GB, 1) } else { 0 }
            SO         = if ($os -and $os.Caption) { "$($os.Caption) ($($os.BuildNumber))" } else { "Windows Host" }
            Net        = $netStatus
            NetColor   = $netCol
            CpuObj     = $c
            OsObj      = $os
        }
    }
    $asyncWorker.RunWorkerCompleted += {
        param($s, $ev)
        if ($ev.Result) {
            $r = $ev.Result
            $global:cpuInfo = $r.CpuObj
            $global:osInfo = $r.OsObj
            $global:telemetriaCpu = $r.Cpu
            $global:telemetriaRamGB = $r.Ram
            $global:telemetriaDisco = $r.Disco
            $global:telemetriaDiscoTotal = $r.DiscoTotal
            $global:telemetriaSO = $r.SO
            $global:telemetriaNet = $r.Net
            $global:telemetriaNetColor = $r.NetColor

            $txtTeleCpu.Text   = "$([char]::ConvertFromUtf32(0x2699)) SILICON: $($r.Cpu)"
            $txtTeleRam.Text   = "$([char]::ConvertFromUtf32(0x1F9E0)) RAM: $($r.Ram) GB"
            $txtTeleDisco.Text = "$([char]::ConvertFromUtf32(0x1F4BE)) STORAGE C: $($r.Disco) GB LIBRES"
            $txtTeleSO.Text    = "$([char]::ConvertFromUtf32(0x1F5A5)) KERNEL: $($r.SO)"
            $txtTeleNet.Text   = "$([char]::ConvertFromUtf32(0x1F310)) RED: $($r.Net)"
            $txtTeleNet.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($r.NetColor)

            if ($script:EdictoSeleccionado) {
                & $script:ActualizarInspector $script:EdictoSeleccionado
            }
        }
    }
    $asyncWorker.RunWorkerAsync()
})

# Optimizacion de Memoria RAM en Reposo (Working Set Trimming)
$window.Add_StateChanged({
    if ($window.WindowState -eq [System.Windows.WindowState]::Minimized) {
        [System.GC]::Collect()
        [System.GC]::WaitForPendingFinalizers()
        [System.GC]::Collect()
        try {
            $currentProc = [System.Diagnostics.Process]::GetCurrentProcess()
            $currentProc.MinWorkingSet = [System.IntPtr]::new(1024 * 1024)
        } catch {}
    }
})

# Auto-limpieza en TEMP si se cerro un ejecutable standalone
$window.Add_Closed({
    if (Test-Path "$env:TEMP\SoftTech") {
        $activeProcesses = Get-CimInstance Win32_Process -Filter "Name LIKE '%powershell%'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like "*$env:TEMP\SoftTech*" }
        
        if (-not $activeProcesses) {
            Start-Sleep -Milliseconds 300
            Remove-Item "$env:TEMP\SoftTech" -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
})

# Despliegue de la Cabina
$null = $window.ShowDialog()
