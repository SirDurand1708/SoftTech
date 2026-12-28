# ⚔️ SOFTTECH SOVEREIGN v4.6.0 // LA PLAGA EDITION
### *ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL DE WINDOWS*

## 🚀 Novedades en v4.6.0 (Endurecimiento Integral 28/28, OWASP & Suite en Vivo)

> [!IMPORTANT]
> **Actualización mayor de calidad, seguridad y confiabilidad en las 28 herramientas:**
> Todas las **28 herramientas** (`EJECUTABLES\PS1\*.ps1`) fueron auditadas y migradas a la micro-librería compartida `SoftTech.Common.psm1`, con soporte completo de modo desatendido (`SOFTTECH_UNATTENDED=1`), códigos de salida reales y verificación continua en **Windows PowerShell 5.1 + PowerShell 7 + Pester 5.6.1 + PSScriptAnalyzer 1.23.0**.

> [!NOTE]
> **Firma Authenticode fijada (pinning local):** Los artefactos de `v4.6.0` están firmados con el certificado autofirmado oficial `CN=SoftTech Sovereign Code Signing` (`D260F3272A8F3F35ADA246F52D3D2780293D5387`, vigente hasta `26/12/2031`). Tanto `Actualizador_LaPlaga.ps1` como `Instalar_SoftTech.ps1` exigen coincidencia de thumbprint/publicador y vigencia (`NotBefore`/`NotAfter`) en estados `UnknownError` y `Valid`. Para reputación SmartScreen pública se requiere un certificado de CA pública mediante `SOFTTECH_CERT_THUMBPRINT`.

- **Micro-librería `SoftTech.Common.psm1` sellada en `SoftTech_Manifest.json`:** Consola UTF-8, UAC seguro, sonda WAN sin fuga de sockets, carpetas redirigidas (`OneDrive`/`Desktop`/`Downloads`) y contrato JSON `SOFTTECH_RESULT_FILE`.
- **Seguridad OWASP & cadena de suministro:**
  - `Actualizador_LaPlaga.ps1` exige verificación **`SHA256SUMS.txt`** + Authenticode endurecido antes de instalar o reemplazar ejecutables.
  - Eliminados **todos** los `Invoke-Expression` / `iex` remotos (`ExtractorLicenciaOEM`, `InvocadorSpicetify`, `Invocar_Titus`): ahora descargan a directorio temporal con ACL privada, validan HTTPS/allowlist, muestran SHA-256, exigen confirmación, re-verifican anti-TOCTOU y ejecutan vía `-File`.
  - `GestorCuentas_LaPlaga.ps1`: `Read-Host -AsSecureString`, `ZeroFreeBSTR`, comparación BSTR directa, `icacls /setowner` por SID `S-1-5-32-544` y confirmación explícita para cuentas Admin sin clave.
  - `AuditoriaSuministros_LaPlaga.ps1`: `--source winget` en todas las llamadas `winget install` y firma anclada `^CN=Microsoft Corporation,\s`.
- **Correcciones críticas de datos y diagnóstico (28/28):**
  - Protección recursiva de OneDrive *Files On-Demand* (`LimpiarPC`), `attrib /L` y Restart Manager (`PurgaVirusProfunda`), C2R ARP (`PurgaUniversalOffice`), parada `Ctrl+C` segura (`TestEstresTermico`).
  - `DISM`/`SFC` sin deadlocks (`RepararWindows`), GUID USB oficial y `Win32_PowerPlan` (`MaximoRendimiento`), regex anclada `^(?:conectado|connected)$` + XML UTF-8 (`AuditoriaWiFi`), SMART multi-disco + multi-batería (`OraculoHardware`), `SystemRestore` CIM (`BlindajeRestauracion`), UEFI real + aborto desatendido (`EntrarBIOS`), UAC (`RepararSpoolerImpresion`), WER 1001 + lectura acotada de 4 MB (`AnalizadorBSOD`).
  - Alfabeto Base24 con `N` para claves OEM Windows 8/10/11 (`ExtractorLicenciaOEM`), `Win32_Volume.DriveLetter` raíz + Intel Winget ID (`InvocadorDrivers`), escape HTML completo (`GenerarInforme`), VBS UTF-16 LE y detección de daemons `powershell.exe` (`Purificador_Descargas`), `msiserver=Manual` (`RepararWindowsUpdate`), timeout `wsreset.exe` (`RepararBarraTareas`) y `hosts` fail-closed (`RepararConexion`).
- **Suite de pruebas en vivo real:** `Test_Suite_SoftTech.ps1` Fase 6 reemplaza `Invoke-Expression` por ejecución real `-File` + `SOFTTECH_UNATTENDED=1` + validación JSON `SOFTTECH_RESULT_FILE`, respaldado por las suites Pester 5 (`Build`, `Common`, `Stage2`–`Stage6`).

| Paquete | Archivo | Propósito |
| :--- | :--- | :--- |
| 🚀 **Portable Standalone** | `SoftTech_Suite.exe` | 1 solo ejecutable para soporte remoto/USB. |
| 📦 **Instalador Nativo MSI** | `SoftTech_Setup.msi` | Despliegue gestionado/empresarial con `MajorUpgrade`. |
| 🧰 **Instalador EXE** | `SoftTech_Setup.exe` | Instalador interactivo PS2EXE alternativo. |
| 🔐 **Checksums SHA-256** | `SHA256SUMS.txt` | Verificación de integridad de los artefactos del release. |

## 🔒 Sumas de Verificación Criptográfica (SHA-256)

Descarga `SHA256SUMS.txt` junto con los artefactos y verifica cada hash en PowerShell:

```powershell
Get-Content .\SHA256SUMS.txt
Get-FileHash -Algorithm SHA256 .\SoftTech_Suite.exe, .\SoftTech_Setup.msi, .\SoftTech_Setup.exe |
    Format-Table -AutoSize Algorithm, Hash, @{Name='File';Expression={Split-Path $_.Path -Leaf}}
```

## 🛠️ Instrucciones de Despliegue Rápido

### Modo AnyDesk / Asistencia Remota (Zero Traces)
1. Descarga o copia `SoftTech_Suite.exe` al Escritorio del cliente.
2. Haz doble clic y concede permisos UAC de Administrador si se solicita.
3. Utiliza los **28 módulos unificados**, genera el **Acta de Entrega HTML** y ejecuta el mantenimiento desatendido.
4. Al cerrar la ventana, SoftTech limpiará automáticamente su cripta temporal (`%TEMP%\SoftTech`).

### Modo Taller / Instalación Permanente (MSI o EXE)
- **MSI (Recomendado para despliegue gestionado):** Ejecuta `SoftTech_Setup.msi` o despliega silenciosamente con `msiexec /i SoftTech_Setup.msi /qn`.
- **EXE interactivo:** Ejecuta `SoftTech_Setup.exe` como Administrador y selecciona `[1] Proceder con la instalacion en el sistema`.
- Para desinstalar, usa *Agregar o quitar programas* o ejecuta `Desinstalar_SoftTech.ps1`.

---

## Historial Anterior: SOFTTECH SOVEREIGN v4.5.1 // LA PLAGA EDITION
### *ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL DE WINDOWS*

## 🛠️ Novedades en v4.5.1 (Fix Winget `0x8a15005e` / `msstore` en Equipos Sin Configurar)

> [!IMPORTANT]
> **Corrección crítica para servicio técnico en laptops recién formateadas o sin configurar:**
> Se corrige el error `0x8a15005e : The server certificate did not match any of the expected values` (código `-1978335138`) que impedía instalar `.NET Desktop Runtime 8`, `SumatraPDF`, `Google Chrome`, `VLC`, `7-Zip` y asistentes de drivers cuando la fuente `msstore` fallaba por validación de certificado.

- **Fuente explícita `--source winget`:** Aplicada en el **Modo Auto-Piloto (`[5/5]`)** y los **Packs A/B** de `AuditoriaSuministros_LaPlaga.ps1`, así como en los 3 instaladores de GPU/CPU de `InvocadorDrivers_LaPlaga.ps1`.
- **Reintento automático inteligente:** Si `winget` devuelve `-1978335138`, actualiza automáticamente el índice `winget` (`source update --name winget`) y reintenta la instalación.
- **Control de calidad y seguridad v4.5.x:** CI dual **PowerShell 7 + Windows PowerShell 5.1**, pruebas unitarias **Pester 5**, `PSScriptAnalyzer`, `DefaultDllImportSearchPaths(System32)` en SQLite, escape HTML en Acta de Servicio, eliminación de fuga de `GITHUB_TOKEN` en descargas `WebClient` y generación de `SHA256SUMS.txt`.

| Paquete | Archivo | Propósito |
| :--- | :--- | :--- |
| 🚀 **Portable Standalone** | `SoftTech_Suite.exe` | 1 solo ejecutable para soporte remoto/USB. |
| 📦 **Instalador Nativo MSI** | `SoftTech_Setup.msi` | Despliegue gestionado/empresarial con `MajorUpgrade`. |
| 🧰 **Instalador EXE** | `SoftTech_Setup.exe` | Instalador interactivo PS2EXE alternativo. |
| 🔐 **Checksums SHA-256** | `SHA256SUMS.txt` | Verificación de integridad de los artefactos del release. |

---

## Historial Anterior: SOFTTECH SOVEREIGN v4.5.0 // LA PLAGA EDITION

## 🚀 Novedades en v4.5.0 (MSI Nativo, Actualizador Dual & Calidad CI)

- **Instalador Nativo Windows MSI (`SoftTech_Setup.msi`):** Nuevo compilador `Compilar_SoftTech_Msi.ps1` basado en WiX Toolset (`MajorUpgrade`, `perMachine`, accesos directos e icono oficial).
- **Actualizador Dual (`Actualizador_LaPlaga.ps1`):** Soporte para actualización vía MSI y reemplazo portable *in-place* desde GitHub Releases.
- **Pipeline de Release & Fuente Única de Versión:** `VERSION` (`4.5.0`), `Build_Helpers.ps1` (firma Authenticode centralizada con soporte `SOFTTECH_CERT_THUMBPRINT`), `Package_Release.ps1` y `Generar_Manifiesto_SHA256.ps1 -CheckOnly`.
- **Integridad CI/CD:** Workflow `.github/workflows/ci.yml` con validación AST, catálogo, manifiesto SHA-256, UTF-8 BOM y `PSScriptAnalyzer`.
- **Mejoras de Interfaz (`SoftTech_Launcher.ps1`):** Botón Play unificado, favoritos visibles y barra responsiva.

| Paquete | Archivo | Propósito |
| :--- | :--- | :--- |
| 🚀 **Portable Standalone** | `SoftTech_Suite.exe` | 1 solo ejecutable para soporte remoto/USB. |
| 📦 **Instalador Nativo MSI** | `SoftTech_Setup.msi` | Despliegue gestionado/empresarial con `MajorUpgrade`. |
| 🧰 **Instalador EXE** | `SoftTech_Setup.exe` | Instalador interactivo PS2EXE alternativo. |

---

## Historial Anterior: SOFTTECH SOVEREIGN v4.3.0 PRO // LA PLAGA EDITION
### *ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL DE WINDOWS*

```
  ███████╗ ██████╗ ███████╗████████╗████████╗███████╗ ██████╗██╗  ██╗
  ██╔════╝██╔═══██╗██╔════╝╚══██╔══╝╚══██╔══╝██╔════╝██╔════╝██║  ██║
  ███████╗██║   ██║█████╗     ██║      ██║   █████╗  ██║     ███████║
  ╚════██║██║   ██║██╔══╝     ██║      ██║   ██╔══╝  ██║     ██╔══██║
  ███████║╚██████╔╝██║        ██║      ██║   ███████╗╚██████╗██║  ██║
  ╚══════╝ ╚═════╝ ╚═╝        ╚═╝      ╚═╝   ╚══════╝ ╚═════╝╚═╝  ╚═╝
  SOVEREIGN v4.3.0 PRO // 28 MODULOS UNIFICADOS, WINGET AUTONOMO & ACTUALIZADOR GITHUB
```

[![Release](https://img.shields.io/badge/Release-v4.3.0%20PRO-00f0ff?style=for-the-badge&logo=github&logoColor=white)](https://github.com/SirDurand1708/SoftTech/releases/tag/v4.3.0)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-10b981?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/SirDurand1708/SoftTech)
[![Engine](https://img.shields.io/badge/Engine-PowerShell%205.1%20%2F%207%2B-6366f1?style=for-the-badge&logo=powershell&logoColor=white)](https://github.com/SirDurand1708/SoftTech)
[![Architecture](https://img.shields.io/badge/UI-Split--Console%20WPF%20XAML-ec4899?style=for-the-badge)](https://github.com/SirDurand1708/SoftTech)
[![Edicts](https://img.shields.io/badge/Arsenal-28%20Unified%20Modules-eab308?style=for-the-badge)](https://github.com/SirDurand1708/SoftTech)
[![Status](https://img.shields.io/badge/AST%20Integrity-100%25%20Verified%20(28%2F28)-00f0ff?style=for-the-badge)](https://github.com/SirDurand1708/SoftTech)

---

## ⚡ Descargas Oficiales del Release v4.3.0

> [!IMPORTANT]
> **Edición Recomendada para Asistencia Remota (AnyDesk / TeamViewer / USB):**
> Utiliza `SoftTech_Suite.exe`. Es un único binario autónomo. Al cerrar la ventana, se purgan los scripts temporales en `%TEMP%\SoftTech` (solo se conservan preferencias, logs y base SQLite local en `%LOCALAPPDATA%\SoftTech`).

| Paquete | Archivo | Tamaño | Arquitectura | Propósito / Caso de Uso |
| :--- | :--- | :--- | :--- | :--- |
| 🚀 **Edición Portable Standalone** | [`SoftTech_Suite.exe`](https://github.com/SirDurand1708/SoftTech/releases/download/v4.3.0/SoftTech_Suite.exe) | **~730 KB** | x64 / x86 Standalone | **Portable**: 1 solo archivo `.exe`. Contiene los 28 módulos unificados, manifiesto SHA-256, firma Authenticode y motor Runspaces + SQLite. |
| 📦 **Instalador Oficial para Windows** | [`SoftTech_Setup.exe`](https://github.com/SirDurand1708/SoftTech/releases/download/v4.3.0/SoftTech_Setup.exe) | **~1.50 MB** | Inno / PS2EXE Setup | **Despliegue Permanente en Taller**: Despliega en `Program Files` o `LocalAppData`, con aislamiento UAC de datos mutables en `LocalApplicationData\SoftTech`. |

---

## 🚀 Novedades en v4.3.0 (Fusión 44 → 28 Módulos & Actualizador Reparado)

1. **Consolidación en 9 Bloques (`44 → 28` Módulos Unificados):**
   - **Hardware Integral (`OraculoHardware`)**: DMI/BIOS + CPU/RAM/GPU + SMART Discos + Batería en 1 clic.
   - **Centro Forense de Red (`RepararConexion`)**: Winsock/TCP-IP + DNS + Archivo Hosts + Auditoría TCP.
   - **Limpieza Profunda (`LimpiarPC`)**: Temporales/Cachés + Hibernación + Bloatware + OneDrive seguro.
   - **Suministros & Winget (`AuditoriaSuministros`)**: Winget sin Store + Visual C++ x64/x86 + DirectX 9 + Packs Oficina/Gaming.
   - **Gestor Windows Update (`RepararWindowsUpdate`)**: Reparación completa + Congelar/Reactivar actualizaciones.
   - **Interfaz & Shell (`RepararBarraTareas`)**: Barra de Tareas + Microsoft Store AppX + Menú Clásico Win11.
   - **Seguridad & Desbloqueo (`PurgaVirusProfunda`)**: Malware/Defender + Exorcismo USB (`.lnk`) + Desbloqueador de archivos.
   - **Licencias & Activación (`ExtractorLicenciaOEM`)**: Claves UEFI/BIOS + Lanzador MAS integrado.
   - **Drivers + DISM (`InvocadorDrivers`)**: Diagnóstico PnP/WHQL/GPU + Exportación OEM DISM.
2. **Actualizador Reparado para Repositorios Públicos y Privados (`Actualizador_LaPlaga.ps1` & `Instalar_SoftTech.ps1`):** Resuelve el error `403/404` mediante soporte automático de `gh` CLI / `GITHUB_TOKEN` con validación Authenticode para actualizar tanto la edición Portable como la Instalable.

### Mejoras Heredadas de v4.2.3 (Estabilidad Goldfish)

1. **Sanación DISM/SFC, OneDrive & Centinela (`RepararWindows`, `Purgar_OneDrive`, `Purificador_Descargas`):** Corrección de ejecución real de DISM/SFC sin fallo ThreadPool, fusión segura de carpetas OneDrive sin pérdida de datos y escape `""` en VBScript del Centinela.
2. **Protección Escalar `@(...)` & Bilingüismo:** Blindaje contra errores de índice cuando hay un solo adaptador/perfil/USB/driver (`ConmutadorDNS`, `CopiaRescate`, `ExorcismoUSB`, `InvocadorDrivers`), lectura bilingüe en `AuditoriaBateria` y `AuditoriaWiFi`, y mejoras en `GestorCuentas`, `OraculoHardware` y `ProbadorPerifericos`.
3. **Instalador & Desinstalador UAC Limpio:** `Instalar_SoftTech.ps1` y `Desinstalar_SoftTech.ps1` con auto-elevación UAC, detención previa de procesos bloqueantes y preservación opcional de `softtech_telemetry.db`.
4. **Higiene y Rendimiento del Launcher:** `BrushConverter` centralizado, referencias `UiRefs` sin indexación frágil, `IsQueueStep` en cola Playbook y estado `TxtInspLastExec` dinámico.

### Mejoras Heredadas de v4.2.0 – v4.2.2

* **Instalación Autónoma de Winget sin Microsoft Store (`AuditoriaSuministros_LaPlaga.ps1`):** Detecta si `winget.exe` responde realmente y descarga `DesktopAppInstaller_Dependencies.zip` + `.msixbundle` desde `microsoft/winget-cli`, además de auditar e instalar Visual C++ x64/x86 y DirectX 9.0c (`Microsoft.DirectX` / `dxwebsetup.exe`).
* **Rediseño Stitch Dark Forest + Icono Oficial (`SoftTech_Icon.ico`):** Cabecera plana sin barra blanca nativa (`WindowStyle="None"` + `WindowChrome` con `WM_GETMINMAXINFO`), barra de telemetría en 1 línea, pestañas underline, scrollbar fino y nuevo icono multi-resolución.
* **Modo Mini-HUD Compacto (`400x760`):** Cabecera `SoftTech HUD v4.2.3`, botones Fijar/Expandir, 6 píldoras en 1 fila, estrella de favoritos y botón Play `30x30` por fila ideal para sesiones remotas.
* **Historial SQLite (`winsqlite3.dll`) & Spicetify sin Admin:** Corrección de lectura `[PSCustomObject]` en `Get-HardwareAuditHistory`, autocierre de consola tras pulsar Enter y des-elevación automática (`runas /trustlevel:0x20000`) para `InvocadorSpicetify_LaPlaga.ps1`.
* **Integridad Criptográfica SHA-256 (`SoftTech_Manifest.json`):** Validación previa a la ejecución de cada edicto con bloqueo en producción y bypass restringido a entorno de desarrollo `.git`.
* **Telemetría WPF en Tiempo Real vía RunspacePool:** Recolección asíncrona de CPU, GPU, RAM, disco, SMART y red WAN con `Hashtable.Synchronized`, `$window.Dispatcher.Invoke` y fallbacks seguros.

---

## 🛡️ Novedades Anteriores en v4.1.1: Blindaje Resiliente Standalone

> [!NOTE]
> Esta actualización soluciona de raíz el problema reportado al trasladar el ejecutable portable `.exe` a otras laptops o equipos de clientes donde ciertas funciones reportaban *"No se halló el edicto en la cripta"*.

```mermaid
flowchart LR
    A["SoftTech_Suite.exe"] --> B["Extracción en %TEMP%"]
    B --> C["Espejo Resiliente LocalAppData"]
    C --> D["Resolve-EdictoPath"]
    E["Mantenimiento / Limpieza PC"] -.->|"Intento de purga"| F["Escudo Regex SoftTech"]
    F -->|"Protegido"| B
    C -.->|"Rehidratación en caliente"| B
    D --> G["Ejecución Exitosa del Edicto (100%)"]
```

### 1. Escudo de Auto-Exclusión en Purgas del Sistema
* **Inmunidad ante Purgas de Temporales**: Se blindaron los motores de `LimpiarPC_LaPlaga.ps1`, `MantenimientoExpres_LaPlaga.ps1` y `PurgaVirusProfunda_LaPlaga.ps1` con exclusión regex `(?i)[\\/]SoftTech($|[\\/])`.
* **Cero Colisiones Internas**: Ahora las herramientas de limpieza profunda pueden demoler gigabytes de basura en `%TEMP%`, `Temp` de Windows y cachés de DirectX sin destruir jamás los scripts de la propia suite en ejecución.

### 2. Espejo Resiliente en LocalAppData & Auto-Hidratación en Caliente
* Al iniciar la versión portable, la suite genera automáticamente un clon sincronizado de seguridad en `%LOCALAPPDATA%\SoftTech\EJECUTABLES\PS1`.
* Si un optimizador de terceros (CCleaner, Sensor de Almacenamiento de Windows o antivirus) vacía la carpeta `%TEMP%`, el motor detecta la ausencia y **rehidrata instantáneamente los scripts al vuelo**, garantizando una disponibilidad ininterrumpida.

### 3. Motor Inteligente de Resolución Multi-Ruta (`Resolve-EdictoPath`)
* Se sustituyó la comprobación estática de ruta única por un resolvedor dinámico jerárquico que audita en tiempo real:
  1. Directorio activo con mayor densidad de scripts.
  2. Cripta temporal `%TEMP%\SoftTech\EJECUTABLES\PS1`.
  3. Espejo de contingencia `%LOCALAPPDATA%\SoftTech\EJECUTABLES\PS1`.
  4. Carpeta local del ejecutable `EJECUTABLES\PS1`.
  5. Instalación oficial de sistema `C:\Program Files\SoftTech\EJECUTABLES\PS1`.
* Si en el equipo existía una versión anterior incompleta, el launcher jamás se queda bloqueado con scripts faltantes.

### 4. Corrección de Enlaces en Favoritos y Diccionario de Búsqueda
* Se corrigieron los identificadores por defecto de la pestaña de Favoritos (`limpieza_pc`, `oraculo`, `sanacion`, `wifi`).
* Se sincronizó el diccionario de búsqueda por síntomas técnicos (`lento`, `bsod`, `impresora`, `virus`, `wifi`, `driver`, `licencia`, `smart`, `espacio`, etc.) para resolución directa en 1 clic.

---

## 🌟 Arsenal Táctico v4.2.3 PRO: 12 Capacidades Clave

### 🩺 1. Telemetría de Hardware Enriquecida & HUD de Salud SMART
* **Auditoría Forense Automática**: Detección instantánea de Marca y Modelo exacto del equipo (Lenovo, ASUS, Dell, HP, MSI, etc.), procesador, tarjeta gráfica dedicada o integrada (NVIDIA GeForce, AMD Radeon, Intel Iris), memoria RAM instalada y estado de batería (desgaste, porcentaje y modo de carga).
* **Diagnóstico SMART del Disco en Tiempo Real**: Telemetría visual en cabecera con el estado físico de la unidad principal (`[SMART OK]` o alerta) y tipo de almacenamiento (`SSD NVMe` / `SATA` / `HDD`).

### 📜 2. Acta de Servicio Técnico Imprimible (`📜 Acta HTML`)
* **Generación en 1 Clic**: Genera un documento HTML forense profesional listo para entregar al cliente o archivar.
* **Estilo Cyber & Adaptación para Impresión / PDF**: Incluye ficha completa de componentes, lista de chequeo de 5 protocolos de mantenimiento ejecutados, diagnóstico técnico y casillas de firma del especialista y del cliente. Al imprimir (`Ctrl+P` o botón en pantalla) conmuta automáticamente a estilo blanco/negro nítido.

### 📦 3. Exportador de Controladores OEM en 1 Clic (`📦 Drivers`)
* **Extracción Nativa DISM**: Respalda en un solo clic todos los drivers originales y de terceros instalados en el equipo hacia `C:\SoftTech_Drivers_Backup_<Host>`, garantizando reinstalaciones rápidas sin pérdida de hardware tras formateos.

### 🛡️ 4. Blindaje Automático Preventivo (`🛡️ Blindaje: ON/OFF`)
* **Protección ante Tareas Críticas**: Conmutador táctico en la barra superior. Al estar activado (`ON`), crea automáticamente un Punto de Restauración de Windows (`Checkpoint-Computer`) antes de ejecutar edictos de riesgo moderado o alto (reparaciones profundas, purgas, etc.).

### 📋 5. Ficha Técnica Integral para el Cliente
* Copia instantánea al portapapeles con formato profesional para enviar por WhatsApp, Telegram o correo: incluye Modelo, CPU, GPU, RAM, Disco C (tipo, libres y salud SMART), Batería, Sistema Operativo, WAN y Privilegios UAC.

### 🌙 6. Modo Nocturno / Apagado Automático en Playbook
* Conmutador post-ejecución en la cola Playbook: permite elegir entre `💤 Mantener Encendida`, `🛑 Apagar PC (en 60s)` o `🔄 Reiniciar PC (en 60s)` tras concluir todas las tareas desatendidas.

### 💾 7. Presets Personalizados de Playbook (`💾 Guardar...` y `📂 Mis Presets`)
* Posibilidad de crear y guardar rutinas propias con nombre personalizado (guardadas en `sovereign_custom_presets.json`) y cargarlas rápidamente desde un menú desplegable.

### 🔍 8. Motor de Búsqueda Inteligente con Diccionario Técnico y Síntomas
* Búsqueda reactiva no solo por nombre de archivo, sino por **síntomas del usuario y códigos de avería**: indexa términos como `lento`, `bsod`, `pantallazo azul`, `wifi`, `internet`, `impresora`, `spooler`, `virus`, `office`, `word`, `calor`, `temperatura`, `driver`, `licencia`, `activar`, `bateria`, etc.

### ⚡ 9. Badge Reactivo `[⚡ EN CURSO]` en Tiempo Real
* Indicador visual en la tarjeta del edicto mientras su consola externa se encuentra ejecutando operaciones, regresando a su estado base al finalizar.

### ⌨️ 10. Navegación Fluida por Teclado con Auto-Scroll
* Flechas `Arriba` y `Abajo` para recorrer el arsenal con desplazamiento automático (`BringIntoView`), `Enter` para invocar, `Ctrl+F` para enfocar el buscador y `Ctrl+T` para alternar entre Ficha Técnica y Playbook.

### 🔇 11. Conmutador Táctico de Audio Mute (`🔊 Sonido` / `🔇 Silencio`)
* Control de volumen en cabecera para silenciar las confirmaciones acústicas durante sesiones de trabajo silenciosas o de noche.

### 🗗 12. Modo Mini-HUD para AnyDesk & Always-On-Top
* Reducción a control remoto vertical de 400x760 px para sesiones remotas sin obstruir la pantalla del cliente, con fijación Always-On-Top (`📌`).

---

**SoftTech Sovereign Solutions** // *La Plaga Edition*  
*Desarrollado con orgullo, rigor técnico y soberanía por SirDurand1708.*
