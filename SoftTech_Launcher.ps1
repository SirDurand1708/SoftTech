Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# Helper de Decodificacion Unificada (Garantiza 0% Mojibake y 100% Compatibilidad)
function f ($t) {
    if (-not $t) { return "" }
    return ($t `
        -replace '~a', [char]0x00E1 `
        -replace '~e', [char]0x00E9 `
        -replace '~i', [char]0x00ED `
        -replace '~o', [char]0x00F3 `
        -replace '~u', [char]0x00FA `
        -replace '~n', [char]0x00F1 `
        -replace '~A', [char]0x00C1 `
        -replace '~E', [char]0x00C9 `
        -replace '~I', [char]0x00CD `
        -replace '~O', [char]0x00D3 `
        -replace '~U', [char]0x00DA `
        -replace '~N', [char]0x00D1)
}

# 1. Verificacion de Soberania (Administrador)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# 2. Localizacion Inteligente de la Cripta de Scripts
$tempPs1 = "$env:TEMP\SoftTech\EJECUTABLES\PS1"
if (Test-Path -LiteralPath $tempPs1) {
    # Modo Ejecutable Autonomo (PS2EXE extrajo los 42 scripts en TEMP)
    $ps1Dir = $tempPs1
} else {
    # Modo Desarrollo / Carpeta Local / USB
    $scriptDir = if ($PSScriptRoot) { 
        $PSScriptRoot 
    } elseif ($PSCommandPath) { 
        Split-Path -Parent $PSCommandPath 
    } elseif ($MyInvocation.MyCommand.Path) { 
        Split-Path -Parent $MyInvocation.MyCommand.Path 
    } else { 
        (Get-Location).Path 
    }
    $ps1Dir = Join-Path $scriptDir "EJECUTABLES\PS1"
    if (-not (Test-Path -LiteralPath $ps1Dir)) {
        $ps1Dir = Join-Path $scriptDir "PS1"
    }
}

# 3. Telemetria Forense en Vivo del Sistema
$cpuInfo = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$csInfo  = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
$osInfo  = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
$diskC   = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue

$telemetriaHost   = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
$telemetriaCpu    = if ($cpuInfo -and $cpuInfo.Name) { $cpuInfo.Name.Trim() -replace '\s+', ' ' } else { "CPU Multihilo" }
$telemetriaRamGB  = if ($csInfo.TotalPhysicalMemory) { [math]::Round($csInfo.TotalPhysicalMemory / 1GB, 1) } else { 0 }
$telemetriaDisco  = if ($diskC) { [math]::Round($diskC.FreeSpace / 1GB, 1) } else { 0 }
$telemetriaSO     = if ($osInfo -and $osInfo.Caption) { "$($osInfo.Caption) ($($osInfo.BuildNumber))" } else { "Windows Host" }

# Verificacion ultrarrapida de conectividad WAN (400ms)
$telemetriaNet = "OFFLINE"
$telemetriaNetColor = "#f87171"
try {
    $tcp = New-Object System.Net.Sockets.TcpClient
    $ar = $tcp.BeginConnect("1.1.1.1", 53, $null, $null)
    $ok = $ar.AsyncWaitHandle.WaitOne(400, $false)
    if ($ok -and $tcp.Connected) {
        $telemetriaNet = "WAN ONLINE"
        $telemetriaNetColor = "#34d399"
        $tcp.EndConnect($ar)
    }
    $tcp.Close()
} catch {
    $telemetriaNet = "OFFLINE"
    $telemetriaNetColor = "#f87171"
}

# 4. Catalogo Oficial de Edictos Tecnicos (42 Herramientas)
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
    }
)

# 5. Funcion Global de Ejecucion de Edictos
function global:Invoke-ToolExecution ($item) {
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

    [System.Media.SystemSounds]::Asterisk.Play()
    $global:TxtEstado.Text = "$([char]::ConvertFromUtf32(0x26A1)) INVOCANDO EDICTO: $($item.Nombre) ($($item.Archivo))..."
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
        $global:TxtEstado.Text = (f "[$hora] SOBERAN~IA EJECUTADA: $($item.Nombre) desplegado en consola independiente.")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    } catch {
        [System.Media.SystemSounds]::Hand.Play()
        $global:TxtEstado.Text = (f "OPERACI~ON CANCELADA o denegada por la barrera UAC de Windows.")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171")
    }
}

# 6. Definicion XAML con Entidades XML Nativas (Cero Mojibake garantizado)
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SOFTTECH SOVEREIGN v4.0 // KERNEL ORCHESTRATOR [LA PLAGA EDITION]" 
        Height="840" Width="1200" MinHeight="620" MinWidth="780"
        WindowStartupLocation="CenterScreen" Background="#030712"
        FontFamily="Segoe UI, Inter, Sans-Serif">
    
    <Window.Resources>
        <!-- Estilo Pestanas Tacticas -->
        <Style x:Key="ScourgeTabBtn" TargetType="Button">
            <Setter Property="Background" Value="#091322"/>
            <Setter Property="Foreground" Value="#7dd3fc"/>
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="11,6"/>
            <Setter Property="Margin" Value="0,0,6,6"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#172e4c"/>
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

        <!-- Boton Runico de Invocacion -->
        <Style x:Key="RunicActionBtn" TargetType="Button">
            <Setter Property="Background" Value="#0284c7"/>
            <Setter Property="Foreground" Value="#ffffff"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="Padding" Value="12,5"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#38bdf8"/>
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
    </Window.Resources>

    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/> <!-- 0. Encabezado Tactico & Comandos Milagrosos -->
            <RowDefinition Height="Auto"/> <!-- 1. Telemetria Matrix en Vivo -->
            <RowDefinition Height="Auto"/> <!-- 2. Pestanas de Filtro y Busqueda -->
            <RowDefinition Height="*"/>    <!-- 3. Cripta de Tarjetas Responsiva -->
            <RowDefinition Height="Auto"/> <!-- 4. Barra de Estado Forense -->
        </Grid.RowDefinitions>

        <!-- 0. ENCABEZADO TACTICO & COMANDOS MILAGROSOS -->
        <Border Grid.Row="0" Background="#050b14" Padding="16,10" BorderBrush="#0f1d32" BorderThickness="0,0,0,1">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <!-- Identidad La Plaga -->
                <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,10,0">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Background="#0369a1" CornerRadius="4" Padding="5,1" Margin="0,0,8,0">
                            <TextBlock Text="v4.0 PRO" Foreground="#ffffff" FontSize="9" FontWeight="ExtraBold"/>
                        </Border>
                        <TextBlock Text="SOFTTECH SOVEREIGN v4.0 // LA PLAGA" Foreground="#00f0ff" FontSize="16" FontWeight="Black"/>
                    </StackPanel>
                    <TextBlock Text="ARSENAL T&#xC1;CTICO DE SOBERAN&#xCD;A &amp; CIRUG&#xCD;A DEL KERNEL [42 EDICTOS]" Foreground="#64748b" FontSize="10" Margin="0,2,0,0"/>
                </StackPanel>

                <!-- Triada de Comandos Milagrosos (Acceso Inmediato 1-Clic) -->
                <WrapPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                    <!-- Estado UAC -->
                    <Border Name="BorderUac" Background="#1e1b4b" BorderBrush="#4338ca" BorderThickness="1" CornerRadius="5" Padding="7,3" Margin="0,0,6,2" VerticalAlignment="Center">
                        <TextBlock Name="TxtUacBadge" Text="[USER]" Foreground="#a5b4fc" FontSize="9.5" FontWeight="Bold"/>
                    </Border>
                    
                    <Button Name="BtnElevarUac" Background="#7f1d1d" BorderBrush="#ef4444" BorderThickness="1" Foreground="#fecaca" FontWeight="Bold" FontSize="9.5" Padding="7,4" Margin="0,0,8,2" Cursor="Hand" Visibility="Collapsed">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x26A0; ELEVAR A ADMIN"/>
                    </Button>

                    <!-- Boton Milagroso: Mantenimiento Expres -->
                    <Button Name="BtnQuickExpres" Background="#831843" BorderBrush="#ec4899" BorderThickness="1" Foreground="#fbcfe8" FontWeight="Bold" FontSize="10" Padding="9,5" Margin="0,0,5,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x26A1; Mantenimiento Expr&#xE9;s"/>
                    </Button>

                    <!-- Boton Blindaje: Restore Point -->
                    <Button Name="BtnQuickBlindaje" Background="#064e3b" BorderBrush="#10b981" BorderThickness="1" Foreground="#a7f3d0" FontWeight="Bold" FontSize="10" Padding="9,5" Margin="0,0,5,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F6E1; Blindaje Restore"/>
                    </Button>

                    <!-- Boton Informe: Certificado Cliente -->
                    <Button Name="BtnQuickInforme" Background="#0c4a6e" BorderBrush="#38bdf8" BorderThickness="1" Foreground="#bae6fd" FontWeight="Bold" FontSize="10" Padding="9,5" Margin="0,0,0,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F4DC; Acta Cliente"/>
                    </Button>
                </WrapPanel>
            </Grid>
        </Border>

        <!-- 1. BARRA DE TELEMETRIA MATRIX (WrapPanel Adaptativo) -->
        <Border Grid.Row="1" Background="#040811" Padding="16,6" BorderBrush="#0c1626" BorderThickness="0,0,0,1">
            <WrapPanel Orientation="Horizontal" VerticalAlignment="Center">
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleHost" Text="&#x1F4BB; HOST: ..." Foreground="#38bdf8" FontSize="10" FontWeight="SemiBold"/>
                </Border>
                
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleCpu" Text="&#x2699; SILICON: ..." Foreground="#cbd5e1" FontSize="10"/>
                </Border>
                
                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleRam" Text="&#x1F9E0; RAM: ..." Foreground="#cbd5e1" FontSize="10"/>
                </Border>

                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleDisco" Text="&#x1F4BE; STORAGE: ... GB" Foreground="#cbd5e1" FontSize="10"/>
                </Border>

                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleSO" Text="&#x1F5A5; KERNEL: ..." Foreground="#94a3b8" FontSize="10"/>
                </Border>

                <Border Background="#081424" BorderBrush="#173152" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,2,6,2">
                    <TextBlock Name="TxtTeleNet" Text="&#x1F310; RED: ..." Foreground="#34d399" FontSize="10" FontWeight="SemiBold"/>
                </Border>
            </WrapPanel>
        </Border>

        <!-- 2. PESTANAS TACTICAS Y BUSQUEDA RUNICA RESPONSIVAS -->
        <Border Grid.Row="2" Background="#060e1b" Padding="16,8,16,2" BorderBrush="#0f1d32" BorderThickness="0,0,0,1">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <!-- Pestanas Tacticas en WrapPanel -->
                <WrapPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button Name="BtnCatTodos"   Style="{StaticResource ScourgeTabBtn}" Content="&#x1F310; Todos los Edictos (42)"/>
                    <Button Name="BtnCatExpres"  Style="{StaticResource ScourgeTabBtn}" Content="&#x26A1; Automatizaci&#xF3;n (3)"/>
                    <Button Name="BtnCatDiag"    Style="{StaticResource ScourgeTabBtn}" Content="&#x1F52E; Or&#xE1;culo &amp; Diagn&#xF3;stico (11)"/>
                    <Button Name="BtnCatRep"     Style="{StaticResource ScourgeTabBtn}" Content="&#x2694; Cirug&#xED;a del Kernel (10)"/>
                    <Button Name="BtnCatLimp"    Style="{StaticResource ScourgeTabBtn}" Content="&#x1F9F9; Exorcismo &amp; Respaldo (8)"/>
                    <Button Name="BtnCatHerr"    Style="{StaticResource ScourgeTabBtn}" Content="&#x1F9EA; Purga &amp; Software (10)"/>
                </WrapPanel>

                <!-- Caja de Busqueda Runica Protegida con Watermark (Alineada Arriba) -->
                <Border Grid.Column="1" Background="#091628" CornerRadius="6" BorderBrush="#1d385a" BorderThickness="1" 
                        Width="240" Height="30" Margin="10,0,0,6" VerticalAlignment="Top" Padding="8,2">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <TextBlock Grid.Column="0" Text="&#x1F50D;" Foreground="#00f0ff" FontSize="11" VerticalAlignment="Center" Margin="2,0,6,0"/>
                        <Grid Grid.Column="1" VerticalAlignment="Center">
                            <TextBlock Name="TxtWatermark" Text="Buscar edicto o herramienta... (Ctrl+F)" Foreground="#64748b" FontSize="10.5" IsHitTestVisible="False" VerticalAlignment="Center"/>
                            <TextBox Name="TxtBusqueda" Background="Transparent" Foreground="#f8fafc"
                                     BorderThickness="0" FontSize="10.5" VerticalContentAlignment="Center"
                                     CaretBrush="#00f0ff"/>
                        </Grid>
                    </Grid>
                </Border>
            </Grid>
        </Border>

        <!-- 3. CRIPTA DE TARJETAS (100% SIMETRICA Y RESPONSIVA) -->
        <ScrollViewer Grid.Row="3" Name="MainScrollViewer" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="16,12">
            <WrapPanel Name="PanelTarjetas" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,-12,0"/>
        </ScrollViewer>

        <!-- 4. TICKER DE ESTADO FORENSE -->
        <Border Grid.Row="4" Background="#020408" Padding="16,6" BorderBrush="#0b1728" BorderThickness="0,1,0,0">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Grid.Column="0" Name="TxtEstado" Text="SISTEMA LISTO // SELECCIONA UN EDICTO PARA DESPLEGAR SU PODER FORENSE." 
                           Foreground="#38bdf8" FontSize="10.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="1" Text="LA PLAGA SOVEREIGN ENGINE // SOFTTECH 2026" 
                           Foreground="#334155" FontSize="9.5" FontWeight="Bold" VerticalAlignment="Center" Margin="10,0,0,0"/>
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
$btnCatTodos       = $window.FindName("BtnCatTodos")
$btnCatExpres      = $window.FindName("BtnCatExpres")
$btnCatDiag        = $window.FindName("BtnCatDiag")
$btnCatRep         = $window.FindName("BtnCatRep")
$btnCatLimp        = $window.FindName("BtnCatLimp")
$btnCatHerr        = $window.FindName("BtnCatHerr")
$script:TxtBusqueda       = $window.FindName("TxtBusqueda")
$script:TxtWatermark      = $window.FindName("TxtWatermark")
$script:PanelTarjetas     = $window.FindName("PanelTarjetas")
$script:MainScrollViewer  = $window.FindName("MainScrollViewer")
$global:TxtEstado         = $window.FindName("TxtEstado")

$txtTeleHost       = $window.FindName("TxtTeleHost")
$txtTeleCpu        = $window.FindName("TxtTeleCpu")
$txtTeleRam        = $window.FindName("TxtTeleRam")
$txtTeleDisco      = $window.FindName("TxtTeleDisco")
$txtTeleSO         = $window.FindName("TxtTeleSO")
$txtTeleNet        = $window.FindName("TxtTeleNet")

$borderUac         = $window.FindName("BorderUac")
$txtUacBadge       = $window.FindName("TxtUacBadge")
$btnElevarUac      = $window.FindName("BtnElevarUac")

$btnQuickExpres    = $window.FindName("BtnQuickExpres")
$btnQuickBlindaje  = $window.FindName("BtnQuickBlindaje")
$btnQuickInforme   = $window.FindName("BtnQuickInforme")

$runicBtnStyle     = $window.Resources["RunicActionBtn"]

# Asignar Telemetria al Encabezado
$txtTeleHost.Text  = "$([char]::ConvertFromUtf32(0x1F4BB)) HOST: $telemetriaHost"
$txtTeleCpu.Text   = "$([char]::ConvertFromUtf32(0x2699)) SILICON: $telemetriaCpu"
$txtTeleRam.Text   = "$([char]::ConvertFromUtf32(0x1F9E0)) RAM: $($telemetriaRamGB) GB"
$txtTeleDisco.Text = "$([char]::ConvertFromUtf32(0x1F4BE)) STORAGE C: $($telemetriaDisco) GB LIBRES"
$txtTeleSO.Text    = "$([char]::ConvertFromUtf32(0x1F5A5)) KERNEL: $telemetriaSO"
$txtTeleNet.Text   = "$([char]::ConvertFromUtf32(0x1F310)) RED: $telemetriaNet"
$txtTeleNet.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($telemetriaNetColor)

# Cargar Icono Soberano en la Ventana WPF
$iconCandidate = "$env:TEMP\SoftTech\SoftTech_Icon.ico"
if (-not (Test-Path -LiteralPath $iconCandidate)) {
    $iconCandidate = Join-Path $scriptDir "SoftTech_Icon.ico"
}
if (Test-Path -LiteralPath $iconCandidate) {
    try {
        $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([System.Uri]::new((Resolve-Path $iconCandidate).Path))
    } catch {}
}

# Configurar Estado de Elevacion
if ($isAdmin) {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
    $txtUacBadge.Text = "$([char]::ConvertFromUtf32(0x1F6E1)) SOBERANO (ADMIN)"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#6ee7b7")
} else {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#450a0a")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
    $txtUacBadge.Text = "$([char]::ConvertFromUtf32(0x26A0)) RESTRINGIDO (USER)"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fca5a5")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Visible
}

# Boton Elevar Privilegios
$btnElevarUac.Add_Click({
    $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    try {
        if ($exeSelf -match '\.exe$') {
            Start-Process -FilePath $exeSelf -Verb RunAs
        } else {
            Start-Process -FilePath "powershell.exe" -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
        }
        $window.Close()
    } catch {
        [System.Windows.MessageBox]::Show((f "Elevaci~on cancelada por el usuario."), "UAC", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information)
    }
})

# Acciones Rapidas Milagrosas
$btnQuickExpres.Add_Click({
    $item = $tools | Where-Object { $_.Id -eq "mantenimiento_expres" } | Select-Object -First 1
    Invoke-ToolExecution $item
})

$btnQuickBlindaje.Add_Click({
    $item = $tools | Where-Object { $_.Id -eq "blindaje" } | Select-Object -First 1
    Invoke-ToolExecution $item
})

$btnQuickInforme.Add_Click({
    $item = $tools | Where-Object { $_.Id -eq "informe" } | Select-Object -First 1
    Invoke-ToolExecution $item
})

# Variable de Categoria Activa
$script:CategoriaActiva = "Todos"

# Algoritmo de Calculo Dinamico de Ancho de Tarjetas (Simetria Perfecta y Cobertura 100%)
$script:AjustarSimetriaTarjetas = {
    if (-not $script:PanelTarjetas -or -not $script:MainScrollViewer) { return }

    $availWidth = if ($script:MainScrollViewer.ViewportWidth -gt 100) {
        $script:MainScrollViewer.ViewportWidth
    } elseif ($script:MainScrollViewer.ActualWidth -gt 100) {
        $script:MainScrollViewer.ActualWidth - 40
    } elseif ($window -and $window.ActualWidth -gt 100) {
        $window.ActualWidth - 56
    } else { 940 }

    $gap = 12
    $colCount = if ($availWidth -ge 1140) { 4 } elseif ($availWidth -ge 840) { 3 } elseif ($availWidth -ge 540) { 2 } else { 1 }
    $cardWidth = [Math]::Floor(($availWidth - (($colCount - 1) * $gap)) / $colCount)
    if ($cardWidth -lt 260) { $cardWidth = 260 }

    foreach ($child in $script:PanelTarjetas.Children) {
        $child.Width = $cardWidth
    }
}

# Renderizador de Tarjetas Runicas
$script:RenderTarjetas = {
    $script:PanelTarjetas.Children.Clear()
    $filtroTexto = if ($script:TxtBusqueda.Text) { $script:TxtBusqueda.Text.Trim().ToLower() } else { "" }

    if ($script:MainScrollViewer) {
        $script:MainScrollViewer.ScrollToTop()
    }

    $availWidth = if ($script:MainScrollViewer -and $script:MainScrollViewer.ViewportWidth -gt 100) {
        $script:MainScrollViewer.ViewportWidth
    } elseif ($script:MainScrollViewer -and $script:MainScrollViewer.ActualWidth -gt 100) {
        $script:MainScrollViewer.ActualWidth - 40
    } elseif ($window -and $window.ActualWidth -gt 100) {
        $window.ActualWidth - 56
    } else { 940 }

    $gap = 12
    $colCount = if ($availWidth -ge 1140) { 4 } elseif ($availWidth -ge 840) { 3 } elseif ($availWidth -ge 540) { 2 } else { 1 }
    $calcCardWidth = [Math]::Floor(($availWidth - (($colCount - 1) * $gap)) / $colCount)
    if ($calcCardWidth -lt 260) { $calcCardWidth = 260 }

    foreach ($item in $tools) {
        # Filtro de Categoria
        if ($script:CategoriaActiva -ne "Todos" -and $item.Categoria -ne $script:CategoriaActiva) {
            continue
        }

        # Filtro de Busqueda
        if ($filtroTexto) {
            $match = ($item.Nombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Descripcion.ToLower().Contains($filtroTexto)) -or 
                     ($item.CatNombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Archivo.ToLower().Contains($filtroTexto))
            if (-not $match) { continue }
        }

        # Marco de la Tarjeta
        $card = New-Object System.Windows.Controls.Border
        $card.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#081220")
        $card.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#152b47")
        $card.BorderThickness = New-Object System.Windows.Thickness(1)
        $card.CornerRadius = New-Object System.Windows.CornerRadius(7)
        $card.Margin = New-Object System.Windows.Thickness(0, 0, 12, 12)
        $card.Height = 175
        $card.Width  = $calcCardWidth

        # Estructura Interna: Grid de 4 filas
        $gridCard = New-Object System.Windows.Controls.Grid
        
        $rowStripe = New-Object System.Windows.Controls.RowDefinition; $rowStripe.Height = New-Object System.Windows.GridLength(3)
        $rowHead   = New-Object System.Windows.Controls.RowDefinition; $rowHead.Height   = New-Object System.Windows.GridLength(36)
        $rowDesc   = New-Object System.Windows.Controls.RowDefinition; $rowDesc.Height   = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $rowFoot   = New-Object System.Windows.Controls.RowDefinition; $rowFoot.Height   = New-Object System.Windows.GridLength(38)

        [void]$gridCard.RowDefinitions.Add($rowStripe)
        [void]$gridCard.RowDefinitions.Add($rowHead)
        [void]$gridCard.RowDefinitions.Add($rowDesc)
        [void]$gridCard.RowDefinitions.Add($rowFoot)

        # 0. Tira Superior Runica
        $stripe = New-Object System.Windows.Controls.Border
        $stripe.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
        $stripe.CornerRadius = New-Object System.Windows.CornerRadius(7, 7, 0, 0)
        [System.Windows.Controls.Grid]::SetRow($stripe, 0)
        [void]$gridCard.Children.Add($stripe)

        # 1. Encabezado de la Tarjeta (Icono, Titulo y Badges)
        $headGrid = New-Object System.Windows.Controls.Grid
        $headGrid.Margin = New-Object System.Windows.Thickness(12, 8, 12, 0)
        
        $colIconTitle = New-Object System.Windows.Controls.ColumnDefinition; $colIconTitle.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $colBadges    = New-Object System.Windows.Controls.ColumnDefinition; $colBadges.Width    = [System.Windows.GridLength]::Auto
        [void]$headGrid.ColumnDefinitions.Add($colIconTitle)
        [void]$headGrid.ColumnDefinitions.Add($colBadges)

        $titleStack = New-Object System.Windows.Controls.StackPanel
        $titleStack.Orientation = "Horizontal"
        $titleStack.VerticalAlignment = "Center"

        # Icono
        $txtIcono = New-Object System.Windows.Controls.TextBlock
        $txtIcono.Text = $item.Icono
        $txtIcono.FontSize = 14
        $txtIcono.Margin = New-Object System.Windows.Thickness(0, 0, 7, 0)
        $txtIcono.VerticalAlignment = "Center"
        [void]$titleStack.Children.Add($txtIcono)

        # Titulo
        $txtNombre = New-Object System.Windows.Controls.TextBlock
        $txtNombre.Text = $item.Nombre
        $txtNombre.FontSize = 12
        $txtNombre.FontWeight = "Bold"
        $txtNombre.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f1f5f9")
        $txtNombre.VerticalAlignment = "Center"
        $txtNombre.TextTrimming = "CharacterEllipsis"
        [void]$titleStack.Children.Add($txtNombre)

        [System.Windows.Controls.Grid]::SetColumn($titleStack, 0)
        [void]$headGrid.Children.Add($titleStack)

        # Badges (UAC / Categoria)
        $badgeStack = New-Object System.Windows.Controls.StackPanel
        $badgeStack.Orientation = "Horizontal"
        $badgeStack.VerticalAlignment = "Center"

        # Badge Categoria
        $badgeCat = New-Object System.Windows.Controls.Border
        $badgeCat.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0b192c")
        $badgeCat.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
        $badgeCat.BorderThickness = New-Object System.Windows.Thickness(1)
        $badgeCat.CornerRadius = New-Object System.Windows.CornerRadius(3)
        $badgeCat.Padding = New-Object System.Windows.Thickness(5, 1, 5, 1)
        $badgeCat.Margin = New-Object System.Windows.Thickness(4, 0, 0, 0)

        $txtCat = New-Object System.Windows.Controls.TextBlock
        $txtCat.Text = $item.CatNombre
        $txtCat.FontSize = 8.5
        $txtCat.FontWeight = "Bold"
        $txtCat.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
        $badgeCat.Child = $txtCat
        [void]$badgeStack.Children.Add($badgeCat)

        # Badge UAC
        if ($item.RequiereAdmin) {
            $badgeAdmin = New-Object System.Windows.Controls.Border
            $badgeAdmin.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#3b0712")
            $badgeAdmin.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
            $badgeAdmin.BorderThickness = New-Object System.Windows.Thickness(1)
            $badgeAdmin.CornerRadius = New-Object System.Windows.CornerRadius(3)
            $badgeAdmin.Padding = New-Object System.Windows.Thickness(5, 1, 5, 1)
            $badgeAdmin.Margin = New-Object System.Windows.Thickness(4, 0, 0, 0)

            $txtAdm = New-Object System.Windows.Controls.TextBlock
            $txtAdm.Text = "ADMIN"
            $txtAdm.FontSize = 8.5
            $txtAdm.FontWeight = "ExtraBold"
            $txtAdm.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fca5a5")
            $badgeAdmin.Child = $txtAdm
            [void]$badgeStack.Children.Add($badgeAdmin)
        }

        [System.Windows.Controls.Grid]::SetColumn($badgeStack, 1)
        [void]$headGrid.Children.Add($badgeStack)

        [System.Windows.Controls.Grid]::SetRow($headGrid, 1)
        [void]$gridCard.Children.Add($headGrid)

        # 2. Cuerpo de la Tarjeta (Descripcion)
        $txtDesc = New-Object System.Windows.Controls.TextBlock
        $txtDesc.Text = $item.Descripcion
        $txtDesc.FontSize = 10.5
        $txtDesc.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
        $txtDesc.TextWrapping = "Wrap"
        $txtDesc.LineHeight = 15
        $txtDesc.Margin = New-Object System.Windows.Thickness(12, 4, 12, 4)
        $txtDesc.VerticalAlignment = "Top"
        $txtDesc.TextTrimming = "CharacterEllipsis"
        [System.Windows.Controls.Grid]::SetRow($txtDesc, 2)
        [void]$gridCard.Children.Add($txtDesc)

        # 3. Pie de la Tarjeta (Archivo y Boton Invocar)
        $footGrid = New-Object System.Windows.Controls.Grid
        $footGrid.Margin = New-Object System.Windows.Thickness(12, 0, 12, 8)
        
        $colArch = New-Object System.Windows.Controls.ColumnDefinition; $colArch.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $colBtn  = New-Object System.Windows.Controls.ColumnDefinition; $colBtn.Width  = [System.Windows.GridLength]::Auto
        [void]$footGrid.ColumnDefinitions.Add($colArch)
        [void]$footGrid.ColumnDefinitions.Add($colBtn)

        # Etiqueta de Archivo PS1
        $archBorder = New-Object System.Windows.Controls.Border
        $archBorder.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#040a14")
        $archBorder.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0e1e33")
        $archBorder.BorderThickness = New-Object System.Windows.Thickness(1)
        $archBorder.CornerRadius = New-Object System.Windows.CornerRadius(4)
        $archBorder.Padding = New-Object System.Windows.Thickness(6, 3, 6, 3)
        $archBorder.VerticalAlignment = "Center"
        $archBorder.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0)

        $archTxt = New-Object System.Windows.Controls.TextBlock
        $archTxt.Text = $item.Archivo
        $archTxt.FontSize = 9.5
        $archTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#64748b")
        $archTxt.TextTrimming = "CharacterEllipsis"
        $archBorder.Child = $archTxt
        [System.Windows.Controls.Grid]::SetColumn($archBorder, 0)
        [void]$footGrid.Children.Add($archBorder)

        # Boton Invocacion
        $btnInvocar = New-Object System.Windows.Controls.Button
        $btnInvocar.Content = "$([char]::ConvertFromUtf32(0x25B6)) INVOCAR"
        $btnInvocar.Style = $runicBtnStyle
        $btnInvocar.Tag = $item

        $btnInvocar.Add_Click({
            Invoke-ToolExecution $this.Tag
        })

        [System.Windows.Controls.Grid]::SetColumn($btnInvocar, 1)
        [void]$footGrid.Children.Add($btnInvocar)

        [System.Windows.Controls.Grid]::SetRow($footGrid, 3)
        [void]$gridCard.Children.Add($footGrid)

        # Efecto de Brillo Scourge al pasar el mouse
        $card.Add_MouseEnter({
            $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
            $this.Background  = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0c1b30")
        })
        $card.Add_MouseLeave({
            $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#152b47")
            $this.Background  = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#081220")
        })

        $card.Child = $gridCard
        [void]$script:PanelTarjetas.Children.Add($card)
    }

    # Aplicar simetria inmediata a todas las tarjetas recien creadas
    & $script:AjustarSimetriaTarjetas
}

# 7. Logica de Pestanas y Resaltado Runico
$resaltarPestana = {
    param($btnActivo)
    $tabs = @($btnCatTodos, $btnCatExpres, $btnCatDiag, $btnCatRep, $btnCatLimp, $btnCatHerr)
    foreach ($t in $tabs) {
        $t.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#091322")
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
    & $script:RenderTarjetas
})

$btnCatExpres.Add_Click({
    $script:CategoriaActiva = "Expres"
    & $resaltarPestana $btnCatExpres
    & $script:RenderTarjetas
})

$btnCatDiag.Add_Click({
    $script:CategoriaActiva = "Diagnostico"
    & $resaltarPestana $btnCatDiag
    & $script:RenderTarjetas
})

$btnCatRep.Add_Click({
    $script:CategoriaActiva = "Reparacion"
    & $resaltarPestana $btnCatRep
    & $script:RenderTarjetas
})

$btnCatLimp.Add_Click({
    $script:CategoriaActiva = "Limpieza"
    & $resaltarPestana $btnCatLimp
    & $script:RenderTarjetas
})

$btnCatHerr.Add_Click({
    $script:CategoriaActiva = "Herramientas"
    & $resaltarPestana $btnCatHerr
    & $script:RenderTarjetas
})

# Eventos de Busqueda y Redimensionamiento Adaptativo en Tiempo Real
$script:TxtBusqueda.Add_TextChanged({
    if ($script:TxtWatermark) {
        if ($script:TxtBusqueda.Text.Length -gt 0) {
            $script:TxtWatermark.Visibility = [System.Windows.Visibility]::Collapsed
        } else {
            $script:TxtWatermark.Visibility = [System.Windows.Visibility]::Visible
        }
    }
    & $script:RenderTarjetas
})

# Atajos de Teclado Tacticos (Hotkeys Globales)
$window.Add_KeyDown({
    param($sender, $e)
    # Ctrl + F -> Enfocar barra de busqueda
    if ($e.Key -eq [System.Windows.Input.Key]::F -and [System.Windows.Input.Keyboard]::Modifiers -eq [System.Windows.Input.ModifierKeys]::Control) {
        $e.Handled = $true
        $null = $script:TxtBusqueda.Focus()
        $script:TxtBusqueda.SelectAll()
    }
    # Escape -> Limpiar busqueda o volver a Todos
    elseif ($e.Key -eq [System.Windows.Input.Key]::Escape) {
        $e.Handled = $true
        if ($script:TxtBusqueda.Text.Length -gt 0) {
            $script:TxtBusqueda.Text = ""
        } elseif ($script:CategoriaActiva -ne "Todos") {
            $script:CategoriaActiva = "Todos"
            & $resaltarPestana $btnCatTodos
            & $script:RenderTarjetas
        }
    }
    # F5 -> Refrescar vista y simetria
    elseif ($e.Key -eq [System.Windows.Input.Key]::F5) {
        $e.Handled = $true
        & $script:RenderTarjetas
        & $script:AjustarSimetriaTarjetas
    }
})

$window.Add_ContentRendered({
    & $script:AjustarSimetriaTarjetas
})

$window.Add_Loaded({
    & $script:AjustarSimetriaTarjetas
})

$window.Add_SizeChanged({
    & $script:AjustarSimetriaTarjetas
})

$script:MainScrollViewer.Add_SizeChanged({
    & $script:AjustarSimetriaTarjetas
})

# Inicializacion
& $resaltarPestana $btnCatTodos
& $script:RenderTarjetas

# Auto-limpieza en TEMP si se cerro un ejecutable standalone
$window.Add_Closed({
    if (Test-Path "$env:TEMP\SoftTech") {
        Start-Sleep -Milliseconds 300
        Remove-Item "$env:TEMP\SoftTech" -Recurse -Force -ErrorAction SilentlyContinue
    }
})

# Despliegue de la Ciudadela
$null = $window.ShowDialog()
