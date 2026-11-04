# SOFTTECH SOVEREIGN v4.0 // KERNEL ORCHESTRATOR
### *LA PLAGA EDITION — ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL*

![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-00f0ff?style=for-the-badge&logo=windows)
![Engine](https://img.shields.io/badge/Engine-PowerShell%205.1%20%2F%207%2B-10b981?style=for-the-badge&logo=powershell)
![Architecture](https://img.shields.io/badge/UI-WPF%20Native%20XAML-6366f1?style=for-the-badge)
![Edicts](https://img.shields.io/badge/Edicts-42%20Tactical%20Tools-ec4899?style=for-the-badge)
![Dependencies](https://img.shields.io/badge/Dependencies-Zero%20External-eab308?style=for-the-badge)

---

## ⚡ Descripción General

**SoftTech Sovereign v4.0** es una suite técnica integral y orquestador táctico para técnicos de soporte, administradores de sistemas y especialistas en mantenimiento forense de Windows. Diseñada bajo la estética oscura de *La Plaga de Warcraft* (Obsidian `#030712`, Frost Cyan `#00f0ff`, Necrotic Emerald `#10b981`), reúne **42 herramientas avanzadas (edictos)** en una única interfaz gráfica nativa WPF de alta reactividad o en un ejecutable binario autónomo de solo ~500 KB sin dependencias externas.

---

## 🛡️ Características Principales

- **Zero Dependencias**: Se ejecuta directamente en cualquier instalación estándar de Windows 10 o Windows 11 sin necesidad de instalar .NET SDK, módulos de PowerShell externos o runtimes pesados.
- **Cero Mojibake (100% Blindado)**: Código fuente estructurado en 7-bit ASCII estricto con decodificación dinámica en memoria y entidades XML nativas en XAML. Garantiza que ningún carácter o tilde se corrompa sin importar la versión o codificación regional del sistema operativo cliente.
- **Modo AnyDesk / Remoto Ultraliviano**: Solo basta copiar `SoftTech_Suite.exe` al escritorio del cliente vía AnyDesk o USB. Al cerrar la ventana, la suite elimina automáticamente cualquier rastro o archivo temporal generado en `%TEMP%`.
- **Telemetría en Tiempo Real**: Monitor de hardware integrado en la cabecera (CPU, memoria RAM utilizada/total, espacio libre en almacenamiento C:, versión exacta de compilación del Kernel y verificación de conexión WAN activa con baja latencia).
- **Control de Privilegios UAC**: Detección inteligente de elevación. Si se inicia como usuario estándar, muestra la advertencia y habilita el botón de elevación inmediata con 1 clic (`RunAs`).

---

## 🏛️ Los 42 Edictos Tácticos (Módulos)

### 1. ⚡ Automatización & Comandos Milagrosos (3 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Mantenimiento Exprés Automatizado** | `MantenimientoExpres_LaPlaga.ps1` | Orquestación encadenada: DISM, SFC, purga temporal profunda, reseteo de red y optimización de inicio sin intervención. |
| **Blindaje Inmediato (Restore Point)** | `BlindajeRestauracion_LaPlaga.ps1` | Crea un punto de restauración del sistema con sello de tiempo forense antes de cualquier intervención crítica. |
| **Generador de Acta Técnica / Certificado** | `GenerarInforme_LaPlaga.ps1` | Genera un informe estético HTML/PDF con la auditoría completa del trabajo realizado listo para entregar al cliente. |

### 2. 🔮 Oráculo & Diagnóstico Forense (11 Edictos)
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

### 3. ⚔️ Cirugía del Kernel & Reparación (10 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Sanación Profunda de Windows** | `RepararWindows_LaPlaga.ps1` | DISM ScanHealth / RestoreHealth, comprobación SFC /scannow, reseteo de componentes de red y chequeo NTFS. |
| **Purificador de Red TCP/IP** | `RepararConexion_LaPlaga.ps1` | Reseteo completo de Winsock, liberación y renovación DHCP, depuración de tablas ARP/NetBIOS y flush DNS. |
| **Pase Directo a UEFI/BIOS** | `EntrarBIOS_LaPlaga.ps1` | Inyección de bandera NVRAM para reinicio forzado inmediato al firmware UEFI sin pulsar teclas en arranque. |
| **Máximo Rendimiento Rúnico** | `MaximoRendimiento_LaPlaga.ps1` | Desbloquea el plan oculto *Ultimate Performance*, anula stuttering, fija CPU al 100% y anula suspensión USB. |
| **Reparar Barra y Menú Inicio** | `RepararBarraTareas_LaPlaga.ps1` | Cirugía al Explorer y ShellExperienceHost: re-registro AppX del Shell, purga de caché de iconos y reinicio limpio. |
| **DNS Gaming Ultra-Rápidas** | `ConmutadorDNS_LaPlaga.ps1` | Aplica servidores DNS de baja latencia con ping ultra-rápido (Cloudflare 1.1.1.1, Google 8.8.8.8, Quad9 9.9.9.9). |
| **Reseteo Total de Windows Update** | `RepararWindowsUpdate_LaPlaga.ps1` | Detiene wuauserv/BITS, purga `SoftwareDistribution` y `Catroot2`, re-registra DLLs de actualización y limpia cola. |
| **Purga de Cola de Impresión Bloqueada** | `RepararSpoolerImpresion_LaPlaga.ps1` | Detiene Spooler, elimina archivos `.SHD` y `.SPL` atascados en `System32\spool\PRINTERS` y reactiva el servicio. |
| **Sanador de Microsoft Store y AppX** | `RepararTiendaAppX_LaPlaga.ps1` | Ejecuta WSReset, registra de nuevo todos los manifiestos AppX corruptos y restaura la tienda nativa. |
| **Desbloqueador de Archivos en Uso** | `DesbloqueadorArchivos_LaPlaga.ps1` | Identifica qué proceso tiene bloqueado un archivo o carpeta mediante RestartManager y fuerza su liberación. |

### 4. 🧹 Exorcismo, Limpieza & Respaldo (8 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Purga Profunda de Basura y Caché** | `LimpiarPC_LaPlaga.ps1` | Erradica temporales del sistema y de usuarios, volcados de memoria, logs obsoletos y archivos residuales. |
| **Rescate Exprés de Perfiles de Usuario** | `CopiaRescate_LaPlaga.ps1` | Respaldo en 1 clic de Escritorio, Documentos, Descargas, Fotos, Videos y marcadores de Chrome/Edge a USB. |
| **Purga Universal de Malware y Mineros** | `PurgaVirusProfunda_LaPlaga.ps1` | Rastreo forense en `%APPDATA%`, tareas programadas dudosas, entradas RUN en el Registro y puertos de minería. |
| **Inmunizador y Vacunador USB** | `ExorcismoUSB_LaPlaga.ps1` | Erradica accesos directos maliciosos (.lnk) en memorias USB, desoculta carpetas legítimas y bloquea Autorun. |
| **Centinela Purificador de Descargas** | `Purificador_Descargas_LaPlaga.ps1` | Servicio centinela en segundo plano que vigila Descargas y clasifica automáticamente instaladores, zips e imágenes. |
| **Restaurador de Archivo Hosts** | `PurificadorHosts_LaPlaga.ps1` | Desinfecta secuestros de DNS en `C:\Windows\System32\drivers\etc\hosts` y restaura la plantilla pura de fábrica. |
| **Liberador de Espacio por Hibernación** | `LiberadorHibernacion_LaPlaga.ps1` | Elimina o comprime el archivo `hiberfil.sys` recuperando de 8 GB a 32 GB inmediatos en la unidad C:. |
| **Congelador Táctico de Actualizaciones** | `CongeladorWindowsUpdate_LaPlaga.ps1` | Pausa selectivamente Windows Update por 30 a 365 días en máquinas de clientes con hardware crítico o drivers delicados. |

### 5. 🧪 Purga, Debloat & Software Esencial (10 Edictos)
| Edicto | Archivo | Descripción |
| :--- | :--- | :--- |
| **Invocador de Activación MAS** | `InvocadorMAS_LaPlaga.ps1` | Lanzador del script de activación legítima HWID / KMS38 (Microsoft Activation Scripts) libre de virus. |
| **Caja de Herramientas Chris Titus** | `Invocar_Titus_LaPlaga.ps1` | Despliega la utilidad táctica `ctt` (Chris Titus Tech Windows Utility) para tweaks avanzados del sistema operativo. |
| **Erradicador Total de OneDrive** | `Purgar_OneDrive_LaPlaga.ps1` | Desinstalación profunda de OneDrive, remoción del árbol en el Explorador y detención de sincronizaciones indeseadas. |
| **Desinstalador Quirúrgico de Office** | `PurgaUniversalOffice_LaPlaga.ps1` | Limpieza nuclear de restos de Office (2013-2024 / 365), licencias residuales vNext y entradas de registro obsoletas. |
| **Gestor Maestro de Cuentas y Contraseñas** | `GestorCuentas_LaPlaga.ps1` | Quita claves locales, configura AutoLogon sin contraseña, resetea PIN / Windows Hello o activa el Administrador raíz. |
| **Instalador Básicos Post-Formateo** | `InstaladorEsencial_LaPlaga.ps1` | Instalación masiva silenciosa de Chrome, 7-Zip, VLC, Adobe Reader, AnyDesk y Runtimes en un clic vía Winget. |
| **Debloat Windows 10/11** | `PurgaBloatware_LaPlaga.ps1` | Erradica apps preinstaladas (Candy Crush, TikTok, etc.), telemetría DiagTrack y búsquedas de Bing en el menú Inicio. |
| **Menú Contextual Clásico Win11** | `MenuContextualClasico_LaPlaga.ps1` | Elimina "Mostrar más opciones" de Windows 11 y devuelve el menú clásico de Windows 10 al instante sin reiniciar. |
| **Invocador de God Mode** | `InvocadorGodMode_LaPlaga.ps1` | Despliega en el Escritorio la carpeta maestra con GUID especial con los 200+ controles avanzados de Windows. |
| **Probador Express de Periféricos** | `ProbadorPerifericos_LaPlaga.ps1` | Certificación de entrega: detector de píxeles muertos RGB fullscreen, barrido estéreo de audio y test de teclado. |

---

## 🚀 Cómo Usar y Compilar

### Opción 1: Ejecución Directa (PowerShell)
Puedes ejecutar directamente el script orquestador:
```powershell
powershell -ExecutionPolicy Bypass -File .\SoftTech_Launcher.ps1
```
O simplemente hacer doble clic en `SoftTech_Launcher.bat`.

### Opción 2: Compilar en Ejecutable Único (.EXE)
El repositorio incluye el compilador automatizado `Compilar_SoftTech_Exe.ps1` que utiliza PS2EXE para empaquetar los 42 scripts, el launcher y el icono `SoftTech_Icon.ico` en un único binario portátil:
```powershell
powershell -ExecutionPolicy Bypass -File .\Compilar_SoftTech_Exe.ps1
```
Resultado: `SoftTech_Suite.exe` (~500 KB, listo para llevar en USB o enviar a clientes por AnyDesk).

---

## ⌨️ Atajos de Teclado Rúnicos

| Atajo | Acción |
| :--- | :--- |
| `Ctrl + F` | Enfocar inmediatamente la barra de búsqueda táctica. |
| `Esc` | Limpiar el texto de búsqueda o volver a la vista general *"Todos los Edictos"*. |
| `F5` | Refrescar cuadrícula de tarjetas, estado de red WAN y cálculo de simetría. |

---

## 📄 Licencia

Desarrollado para propósitos técnicos independientes y optimización avanzada de sistemas Windows.  
**Autor:** SirDurand1708  
**Edición:** Sovereign v4.0 // La Plaga Edition
