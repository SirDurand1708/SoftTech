# SOFTTECH SOVEREIGN v4.1.1 // KERNEL ORCHESTRATOR
### *LA PLAGA EDITION — ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL*

![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-00f0ff?style=for-the-badge&logo=windows)
![Engine](https://img.shields.io/badge/Engine-PowerShell%205.1%20%2F%207%2B-10b981?style=for-the-badge&logo=powershell)
![Architecture](https://img.shields.io/badge/UI-Split--Console%20WPF%20XAML-6366f1?style=for-the-badge)
![Edicts](https://img.shields.io/badge/Edicts-44%20Tactical%20Tools-ec4899?style=for-the-badge)
![Distribution](https://img.shields.io/badge/Editions-Portable%20%2B%20Setup%20Installer-eab308?style=for-the-badge)
![Dependencies](https://img.shields.io/badge/Dependencies-Zero%20External-10b981?style=for-the-badge)

---

## ⚡ Descripción General

**SoftTech Sovereign v4.1.1** es una suite técnica integral y orquestador táctico para técnicos de soporte, administradores de sistemas y especialistas en mantenimiento forense de Windows. Diseñada bajo la estética de *La Plaga de Warcraft* (Obsidian `#030712`, Frost Cyan `#00f0ff`, Necrotic Emerald `#10b981`), reúne **44 herramientas avanzadas (edictos)** en una arquitectura gráfica **Split-Console Sovereign** nativa en WPF de alta reactividad.

Ofrece dos modalidades oficiales de distribución:
1. **Edición Portable Standalone (`SoftTech_Suite.exe`)**: Un único binario ultraliviano (~667 KB) ideal para asistencias remotas por AnyDesk o memorias USB. Desempaqueta en memoria/temporal con espejo resiliente en LocalAppData y al cerrarse auto-elimina cualquier residuo sin dejar huellas.
2. **Edición Instalable de Sistema (`SoftTech_Setup.exe` / `Instalar_SoftTech.ps1`)**: Instalador permanente que despliega el arsenal en `Program Files` o `LocalAppData`, genera accesos directos en Menú Inicio y Escritorio con el icono soberano oficial (`SoftTech_Icon.ico`), y se registra formalmente en *Agregar o quitar programas* de Windows con desinstalador limpio (`Desinstalar_SoftTech.ps1`).

---

## 🛡️ Arquitectura Split-Console Sovereign

La interfaz abandona el mosaico disperso de tarjetas para adoptar un diseño de cabina de control profesional dividido en dos zonas reactivas:

- **Panel Maestro Izquierdo (~410px)**:
  - Buscador reactivo en tiempo real con atajo `Ctrl + F`.
  - Píldoras de filtrado por categoría (Todos, Automatización, Diagnóstico, Cirugía, Limpieza, Redes, Utilidades).
  - Listado compacto de alta densidad (12-14 edictos visibles simultáneamente sin scroll) con código numérico, nombre, descripción concisa e indicador de nivel de riesgo (`SEGURO`, `ATENCIÓN`, `CRÍTICO`).
  - Navegación fluida por teclado (flechas `Arriba` / `Abajo`, `Enter` para ejecutar, `Esc` para limpiar búsqueda).

- **Inspector Maestro Derecho (Zona de Análisis Contextual)**:
  - Tarjeta de detalle profundo del edicto seleccionado.
  - Indicador visual de riesgo y credenciales UAC requeridas.
  - Descripción técnica ampliada y ruta física del script ejecutable.
  - **Gauge de Telemetría Contextual en Vivo**: Muestra instantáneamente el estado del recurso del sistema afectado antes del disparo (uso de CPU, memoria RAM disponible, espacio libre en C:, conectividad de red y versión del SO).
  - Botón de disparo con iluminación cian de alta potencia y acelerador por tecla `Enter`.

- **Telemetría de Cabecera**:
  - Monitor en vivo de CPU, RAM, Disco C:, versión del Kernel y ping de conectividad.
  - Detección automática de privilegios de Administrador con botón de elevación en 1 clic.

---

## 📦 Estructura del Repositorio

```
SoftTech/
│
├── SoftTech_Suite.exe               # Versión Portable Standalone (Todo en 1 binario)
├── SoftTech_Setup.exe               # Instalador Oficial para Windows
├── SoftTech_Launcher.ps1            # Interfaz gráfica Split-Console Sovereign (WPF)
├── SoftTech_Launcher.bat            # Lanzador rápido con auto-elevación UAC
├── SoftTech_Icon.ico                # Icono soberano multi-resolución (16px a 256px)
│
├── Instalar_SoftTech.ps1            # Script de instalación permanente en el sistema
├── Desinstalar_SoftTech.ps1         # Desinstalador limpio con purga total de residuos
├── Compilar_SoftTech_Exe.ps1        # Compilador a binario portable único (.EXE)
├── Compilar_SoftTech_Setup.ps1      # Compilador de instalador de sistema (.EXE)
│
├── EJECUTABLES/
│   ├── Purificador_Descargas.exe    # Binario centinela de organización en segundo plano
│   └── PS1/                         # Cripta de los 42 scripts tácticos de la suite
│       ├── AnalizadorBSOD_LaPlaga.ps1
│       ├── AuditorConexiones_LaPlaga.ps1
│       ├── AuditoriaBateria_LaPlaga.ps1
│       ├── AuditoriaSuministros_LaPlaga.ps1
│       ├── AuditoriaWiFi_LaPlaga.ps1
│       ├── BlindajeRestauracion_LaPlaga.ps1
│       ├── CongeladorWindowsUpdate_LaPlaga.ps1
│       ├── ConmutadorDNS_LaPlaga.ps1
│       ├── CopiaRescate_LaPlaga.ps1
│       ├── DesbloqueadorArchivos_LaPlaga.ps1
│       ├── EntrarBIOS_LaPlaga.ps1
│       ├── ExorcismoUSB_LaPlaga.ps1
│       ├── ExtractorLicenciaOEM_LaPlaga.ps1
│       ├── GenerarInforme_LaPlaga.ps1
│       ├── GestorCuentas_LaPlaga.ps1
│       ├── InstaladorEsencial_LaPlaga.ps1
│       ├── InvocadorDrivers_LaPlaga.ps1
│       ├── InvocadorGodMode_LaPlaga.ps1
│       ├── InvocadorMAS_LaPlaga.ps1
│       ├── InvocadorSpicetify_LaPlaga.ps1
│       ├── Invocar_Titus_LaPlaga.ps1
│       ├── LiberadorHibernacion_LaPlaga.ps1
│       ├── LimpiarPC_LaPlaga.ps1
│       ├── MantenimientoExpres_LaPlaga.ps1
│       ├── MaximoRendimiento_LaPlaga.ps1
│       ├── MenuContextualClasico_LaPlaga.ps1
│       ├── ModeloEquipo_LaPlaga.ps1
│       ├── OraculoHardware_LaPlaga.ps1
│       ├── ProbadorPerifericos_LaPlaga.ps1
│       ├── PurgaBloatware_LaPlaga.ps1
│       ├── Purgar_OneDrive_LaPlaga.ps1
│       ├── PurgaUniversalOffice_LaPlaga.ps1
│       ├── PurgaVirusProfunda_LaPlaga.ps1
│       ├── PurificadorHosts_LaPlaga.ps1
│       ├── Purificador_Descargas_LaPlaga.ps1
│       ├── RepararBarraTareas_LaPlaga.ps1
│       ├── RepararConexion_LaPlaga.ps1
│       ├── RepararSpoolerImpresion_LaPlaga.ps1
│       ├── RepararTiendaAppX_LaPlaga.ps1
│       ├── RepararWindowsUpdate_LaPlaga.ps1
│       ├── Actualizador_LaPlaga.ps1
│       ├── RepararWindows_LaPlaga.ps1
│       ├── SemaforoDiscos_LaPlaga.ps1
│       └── TestEstresTermico_LaPlaga.ps1
│
└── README.md                        # Documentación técnica maestra del proyecto
```

---

## 🔮 Los 44 Edictos Tácticos (Módulos)

### 1. ⚡ Automatización & Comandos Milagrosos (3 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Mantenimiento Exprés Automatizado** | `MantenimientoExpres_LaPlaga.ps1` | Orquestación encadenada: DISM, SFC, purga temporal profunda, reseteo de red y optimización de inicio sin intervención. |
| **Blindaje Inmediato (Restore Point)** | `BlindajeRestauracion_LaPlaga.ps1` | Crea un punto de restauración del sistema con sello de tiempo forense antes de cualquier intervención crítica. |
| **Generador de Acta Técnica / Certificado** | `GenerarInforme_LaPlaga.ps1` | Genera un informe estético HTML/PDF con la auditoría completa del trabajo realizado listo para entregar al cliente. |

### 2. 🔍 Oráculo & Diagnóstico Forense (11 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Oráculo de Hardware y Componentes** | `OraculoHardware_LaPlaga.ps1` | Radiografía integral de placa madre, slots RAM libres, socket CPU, GPU, buses PCIe y estado térmico. |
| **Analizador Forense BSOD / Minidump** | `AnalizadorBSOD_LaPlaga.ps1` | Lee volcados de memoria `C:\Windows\Minidump`, identifica el driver responsable (Nvidia, AMD, etc.) y código de parada. |
| **Auditor de Salud de Batería Laptop** | `AuditoriaBateria_LaPlaga.ps1` | Diagnóstico de degradación química: capacidad de fábrica vs actual, ciclos de carga e historial de autonomía. |
| **Auditor de Suministros e Impresoras** | `AuditoriaSuministros_LaPlaga.ps1` | Niveles exactos de tinta/tóner, páginas impresas de por vida, números de serie y estado del Spooler. |
| **Buscador de Drivers por ID de Hardware** | `InvocadorDrivers_LaPlaga.ps1` | Detecta periféricos con error en el Administrador de Dispositivos (código 28/43) y genera enlaces directos al catálogo. |
| **Detector de Modelo y Serial del Equipo** | `ModeloEquipo_LaPlaga.ps1` | Consulta BIOS/SMBIOS para extraer marca, modelo comercial, Service Tag o número de serie exacto para repuestos. |
| **Auditor Forense de Redes Wi-Fi** | `AuditoriaWiFi_LaPlaga.ps1` | Revela todas las contraseñas Wi-Fi guardadas en el equipo, tipos de cifrado y calidad de señal RSSI en dBm. |
| **Banco de Esfuerzo Térmico CPU** | `TestEstresTermico_LaPlaga.ps1` | Carga matemática sostenida al 100% en todos los núcleos de CPU para verificar disipación y estabilidad térmica. |
| **Semáforo SMART de Discos** | `SemaforoDiscos_LaPlaga.ps1` | Auditoría SMART pre-formateo en SSDs, NVMe y HDDs: detecta sectores defectuosos y predice fallos físicos. |
| **Bóveda de Licencia OEM/BIOS** | `ExtractorLicenciaOEM_LaPlaga.ps1` | Extrae de las tablas MSDM en UEFI la clave genuina original de fábrica y permite activar Windows en 1 clic. |
| **Auditor de Conexiones Activas** | `AuditorConexiones_LaPlaga.ps1` | Vigilancia forense de puertos TCP/UDP abiertos y sockets activos con resolución inmediata de PID ejecutable. |

### 3. 🛠️ Cirugía del Kernel & Reparación (10 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Sanación Profunda de Windows** | `RepararWindows_LaPlaga.ps1` | DISM ScanHealth / RestoreHealth, comprobación SFC /scannow, reseteo de componentes de red y chequeo NTFS. |
| **Purificador de Red TCP/IP** | `RepararConexion_LaPlaga.ps1` | Reseteo completo de Winsock, liberación y renovación DHCP, depuración de tablas ARP/NetBIOS y flush DNS. |
| **Pase Directo a UEFI/BIOS** | `EntrarBIOS_LaPlaga.ps1` | Inyección de bandera NVRAM para reinicio forzado inmediato al firmware UEFI sin pulsar teclas en arranque. |
| **Máximo Rendimiento Rúnico** | `MaximoRendimiento_LaPlaga.ps1` | Desbloquea el plan oculto *Ultimate Performance*, anula stuttering, fija CPU al 100% y anula suspensión USB. |
| **Reparar Barra y Menú Inicio** | `RepararBarraTareas_LaPlaga.ps1` | Cirugía al Explorer y ShellExperienceHost: re-registro AppX del Shell, purga de caché de iconos y reinicio limpio. |
| **DNS Gaming Ultra-Rápidas** | `ConmutadorDNS_LaPlaga.ps1` | Aplica servidores DNS de baja latencia con ping ultra-rápido (Cloudflare 1.1.1.1, Google 8.8.8.8, Quad9 9.9.9.9). |
| **Resurrección Windows Update** | `RepararWindowsUpdate_LaPlaga.ps1` | Detención de servicios wuauserv/bits, purga total de `SoftwareDistribution` y re-registro completo de librerías DLL. |
| **Restaurar Spooler de Impresión** | `RepararSpoolerImpresion_LaPlaga.ps1` | Purga forzada de la cola trabada `System32\spool\PRINTERS` y reactivación automática del servicio spooler. |
| **Reparación Microsoft Store / AppX** | `RepararTiendaAppX_LaPlaga.ps1` | Re-registro universal masivo de todos los paquetes AppX y reseteo del catálogo WSReset. |
| **Menú Clásico Windows 11** | `MenuContextualClasico_LaPlaga.ps1` | Restaura el menú contextual clásico de Windows 10 en Windows 11 sin recortes ("Mostrar más opciones"). |

### 4. 🧹 Limpieza & Exorcismo de Residuos (7 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Limpieza Profunda de Temporales** | `LimpiarPC_LaPlaga.ps1` | Purgado profundo de `%TEMP%`, `Prefetch`, volcados de error, papeleras de reciclaje y cachés de navegadores. |
| **Desbloqueador de Archivos en Uso** | `DesbloqueadorArchivos_LaPlaga.ps1` | Identifica qué proceso tiene secuestrado un archivo o carpeta, cierra el bloqueo y permite borrarlo. |
| **Purga de Bloatware de Fábrica** | `PurgaBloatware_LaPlaga.ps1` | Remoción limpia de software basura preinstalado (Candy Crush, Xbox Game Bar, telemetría y apps innecesarias). |
| **Purga Universal de Microsoft Office** | `PurgaUniversalOffice_LaPlaga.ps1` | Erradicación forzada de cualquier versión instalada o corrupta de Office (Click-to-Run / MSI) con purga de licencias. |
| **Purgar OneDrive y Respaldar** | `Purgar_OneDrive_LaPlaga.ps1` | Desvincula OneDrive, restaura las rutas locales del usuario (Documentos, Escritorio, Imágenes) y remueve el binario. |
| **Liberador de Espacio Hibernación** | `LiberadorHibernacion_LaPlaga.ps1` | Deshabilita o compacta `hiberfil.sys`, liberando inmediatamente entre 8 GB y 32 GB de espacio en SSD/C:. |
| **Centinela Fantasma de Descargas** | `Purificador_Descargas_LaPlaga.ps1` | Servicio que renombra descargas con formato estándar ISO cronológico y elimina inmundicias en tiempo real. |

### 5. 🛡️ Desinfección, Seguridad & Redes (5 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Purga de Virus Profunda** | `PurgaVirusProfunda_LaPlaga.ps1` | Análisis y purga de persistencias maliciosas en Registro (Run/RunOnce), tareas programadas y carpetas Startup. |
| **Exorcismo de Memorias USB** | `ExorcismoUSB_LaPlaga.ps1` | Revela archivos ocultos por troyanos de acceso directo (.lnk), elimina ejecutables maliciosos y vacuna la raíz. |
| **Purificador de Archivo Hosts** | `PurificadorHosts_LaPlaga.ps1` | Restaura `hosts` original de Windows, eliminando redirecciones maliciosas inyectadas por malware o cracks. |
| **Congelador de Windows Update** | `CongeladorWindowsUpdate_LaPlaga.ps1` | Pausa o deshabilita Windows Update indefinidamente para evitar reinicios forzados en servidores o puestos críticos. |
| **Gestor Forense de Cuentas Locales** | `GestorCuentas_LaPlaga.ps1` | Creación de cuentas de emergencia, reseteo de contraseñas olvidadas y habilitación del Administrador nativo. |

### 6. 🚀 Periféricos, Invocadores & Scripts Clave (7 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Probador Integral de Teclado y Audio** | `ProbadorPerifericos_LaPlaga.ps1` | Herramienta interactiva para verificar pulsación de teclas, respuesta de mouse, prueba estéreo y micrófono. |
| **Copia de Rescate de Emergencia** | `CopiaRescate_LaPlaga.ps1` | Respaldo selectivo ultrarrápido de carpetas de usuario (Escritorio, Documentos, Fotos, etc.) a disco externo. |
| **Instalador de Software Esencial** | `InstaladorEsencial_LaPlaga.ps1` | Despliegue automatizado vía Winget de Chrome, 7-Zip, VLC, AnyDesk, LibreOffice y herramientas técnicas. |
| **Invocador de Spicetify CLI (Spotify)** | `InvocadorSpicetify_LaPlaga.ps1` | Despliegue oficial de Spicetify CLI y Marketplace para personalizar Spotify con temas, extensiones y respaldo. |
| **Invocador de Chris Titus Tool** | `Invocar_Titus_LaPlaga.ps1` | Descarga y ejecuta en memoria el reconocido toolkit de optimización de Chris Titus Tech (`winutil`). |
| **Invocador de MAS (Microsoft Activation Scripts)** | `InvocadorMAS_LaPlaga.ps1` | Acceso directo al orquestador oficial abierto de activación de Windows y Office vía HWID/KMS38. |
| **Invocador de Modo Dios (GodMode)** | `InvocadorGodMode_LaPlaga.ps1` | Crea en el Escritorio la carpeta maestra con acceso directo a las 200+ opciones del Panel de Control de Windows. |

---

## 🚀 Guía de Uso Rápido

### Modalidad 1: Asistencia Remota o USB (Portable)
1. Copia `SoftTech_Suite.exe` en el Escritorio del equipo cliente o ejecútalo directamente desde una memoria USB.
2. Haz doble clic en `SoftTech_Suite.exe` (solicitará privilegios de Administrador UAC).
3. Utiliza el buscador o las categorías para seleccionar el edicto deseado, revisa la telemetría en el inspector derecho y pulsa **Invocar Edicto** o presiona `Enter`.
4. Al cerrar la ventana, la aplicación limpiará automáticamente todos los archivos temporales generados en `%TEMP%\SoftTech`.

### Modalidad 2: Instalación Permanente en el Taller / Puesto Técnico
1. Ejecuta `SoftTech_Setup.exe` (o ejecuta `Instalar_SoftTech.ps1` desde PowerShell como Administrador).
2. El instalador copiará toda la suite a `C:\Program Files\SoftTech`, generará accesos directos en el **Menú Inicio** y en el **Escritorio** con el icono oficial, y registrará la aplicación en *Configuración > Aplicaciones > Aplicaciones instaladas*.
3. Para desinstalarla por completo en cualquier momento, usa *Desinstalar* desde Windows o ejecuta `Desinstalar_SoftTech.ps1`.

---

## ⚙️ Requisitos Técnicos

- **Sistema Operativo**: Windows 10 (1809 o superior) / Windows 11 (todas las ediciones: Home, Pro, Enterprise, LTSC).
- **Consola**: PowerShell 5.1 (incluido de fábrica en Windows) o PowerShell 7+.
- **Arquitectura**: x86 / x64 / ARM64.
- **Permisos**: Privilegios de Administrador recomendados para operaciones que modifican el Kernel o registros del sistema.

---

## 📜 Licencia & Créditos

Desarrollado para la comunidad de técnicos y especialistas de soporte por **SoftTech Solutions** // SirDurand1708.  
*La Plaga Edition* — Diseñado para ser rápido, certero y soberano.
