# ⚔️ SOFTTECH SOVEREIGN v4.1.0 // LA PLAGA EDITION
### *ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL DE WINDOWS*

![Release](https://img.shields.io/badge/Release-v4.1.0-00f0ff?style=for-the-badge&logo=github)
![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-10b981?style=for-the-badge&logo=windows)
![Engine](https://img.shields.io/badge/Engine-PowerShell%205.1%20%2F%207%2B-6366f1?style=for-the-badge&logo=powershell)
![Architecture](https://img.shields.io/badge/UI-Split--Console%20WPF%20XAML-ec4899?style=for-the-badge)
![Status](https://img.shields.io/badge/Stability-100%25%20Verified%20(44%2F44)-00f0ff?style=for-the-badge)

---

## ⚡ Descargas Oficiales del Release

| Paquete | Archivo | Tamaño | Propósito / Caso de Uso |
| :--- | :--- | :--- | :--- |
| 🚀 **Edición Portable Standalone** | [`SoftTech_Suite.exe`](https://github.com/SirDurand1708/SoftTech/releases/download/v4.1.0/SoftTech_Suite.exe) | ~596 KB | **Zero Traces**: 1 solo archivo `.exe`. Ideal para soporte remoto (AnyDesk/TeamViewer) y memorias USB. Desempaqueta en memoria y auto-limpia temporales al salir. |
| 📦 **Instalador Oficial para Windows** | [`SoftTech_Setup.exe`](https://github.com/SirDurand1708/SoftTech/releases/download/v4.1.0/SoftTech_Setup.exe) | ~1.2 MB | **Despliegue de Taller**: Instala en `Program Files` o `LocalAppData`, crea accesos directos en Menú Inicio/Escritorio con icono soberano e integra desinstalador formal. |

---

## 🛡️ Novedades y Mejoras Principales de la v4.1

### 🚀 1. Optimizaciones Críticas de Rendimiento & Eficacia
* **Arranque Instantáneo de la UI (<300 ms)**: La interfaz WPF ahora se renderiza de inmediato en pantalla. La telemetría pesada del sistema (CPU, RAM, Disco C: y enlace WAN) se calcula en segundo plano mediante un hilo asíncrono no bloqueante (`BackgroundWorker`), eliminando los 2 segundos de congelamiento al inicio.
* **Caché DISM 10x en Purga de Bloatware**: `PurgaBloatware_LaPlaga.ps1` indexa una sola vez los paquetes aprovisionados en memoria, reduciendo el tiempo de desaprovisionamiento de ~45s a **menos de 3.5 segundos**.
* **Filtrado Server-Side WQL en Drivers PnP**: `AuditoriaSuministros_LaPlaga.ps1` delega el filtrado de dispositivos con error directamente al kernel de WMI, acelerando la verificación de 7.5s a **1.9 segundos**.
* **Purga Masiva de Alto Caudal (.NET Nativo)**: `LimpiarPC_LaPlaga.ps1` utiliza APIs directas de `[System.IO.Directory]` y `[System.IO.File]`, eliminando el overhead del pipeline de PowerShell al borrar cientos de miles de temporales.
* **Sondas WAN de Baja Latencia**: Reemplazo de `Test-Connection` lento por sockets TCP asíncronos (`1.1.1.1:53`) con timeout estricto de 350 ms en auditorías Wi-Fi y reparación de red.
* **Gestión de Memoria en Reposo (RAM Trimming)**: Al minimizar la suite, se dispara un recorte de Working Set (`EmptyWorkingSet`) y recolección de basura forzada, reduciendo el consumo a **menos de 30 MB de RAM**.

### 🔄 2. Centinela de Actualizaciones & Sincronización (Edicto #44)
* **Nuevo Edicto #44**: `Actualizador_LaPlaga.ps1` incorporado al arsenal de utilidades.
* **Acceso Rápido en Launcher**: Botón `🔄 Buscar Actualizaciones` integrado en la barra de control del launcher visual WPF.
* **Opción en Instalador de Sistema**: Opción `[2]` en `SoftTech_Setup.exe` y `Instalar_SoftTech.ps1` para verificar el estado de versión y descargar la última compilación directamente desde GitHub con un solo clic.

### ⚡ 3. Arquitectura Split-Console WPF
* **Búsqueda Instantánea con Caché Visual**: Filtrado reactivo en tiempo real mediante manipulación de visibilidad en memoria (`Visibility.Visible` / `Visibility.Collapsed`), eliminando por completo la latencia y la destrucción/reconstrucción iterativa del árbol visual.
* **Cierre Seguro y Race-Condition Free**: Temporizador de telemetría desacoplado limpiamente en el evento `Closed`.
* **Resolución Inteligente de Directorios**: Jerarquía de búsqueda de scripts priorizada (`.\EJECUTABLES\PS1` > `Program Files` > `LocalAppData` > `%TEMP%`).

### 🛡️ 4. Barreras de Seguridad y Prevención de Daños
* **Confirmaciones Interactivas en Purgas**: `PurgaUniversalOffice_LaPlaga.ps1` y `PurgaBloatware_LaPlaga.ps1` ahora exigen confirmación explícita del operador (con soporte del parámetro no interactivo `-Force`).
* **Cuarentena Forense Aislada en USB**: `ExorcismoUSB_LaPlaga.ps1` traslada elementos sospechosos a un directorio de cuarentena protegido en `%TEMP%\Quarantine_USB`.
* **Alerta Temprana SMART**: `SemaforoDiscos_LaPlaga.ps1` lee `MSStorageDriver_FailurePredictStatus` desde WMI para alertar inmediatamente si el controlador físico de la unidad predice una avería inminente.
* **Protección Térmica para Laptops**: `MaximoRendimiento_LaPlaga.ps1` y `MantenimientoExpres_LaPlaga.ps1` detectan si el equipo es un portátil (`Win32_Battery`), limitando el umbral de energía al 99% para evitar sobrecalentamiento.

---

## 🔒 Sumas de Verificación Criptográfica (SHA-256)

Para verificar la integridad y autenticidad de los binarios descargados:

```powershell
Get-FileHash -Algorithm SHA256 .\SoftTech_Suite.exe
Get-FileHash -Algorithm SHA256 .\SoftTech_Setup.exe
```

| Archivo | Hash SHA-256 |
| :--- | :--- |
| `SoftTech_Suite.exe` | `093723537ea8df815fa7526482bca60a3876169b2ad39e268355982e8823236d` |
| `SoftTech_Setup.exe` | `d0312d738eb37bef99a99024dc1fef86b3d79a2441d14f8833ca9454be1cc65a` |

---

## 🚀 Guía de Inicio Rápido

### Modo Asistencia Remota (AnyDesk / TeamViewer / USB)
1. Descarga **`SoftTech_Suite.exe`** y ejecútalo en el equipo cliente con permisos de Administrador.
2. Utiliza el arsenal de 44 herramientas tácticas directamente desde la interfaz Split-Console.
3. Al terminar, cierra la suite: se purgarán automáticamente todos los archivos temporales generados sin dejar rastro en el sistema.

### Modo Taller / Instalación Fija
1. Descarga **`SoftTech_Setup.exe`** y selecciona la opción `[1] Instalar SoftTech en este equipo`.
2. El sistema creará los accesos directos soberanos en Menú Inicio y Escritorio.
3. Puedes verificar si hay nuevas actualizaciones en cualquier momento seleccionando la opción `[2]` del instalador o desde el botón `🔄 Buscar Actualizaciones` dentro de la suite.

---

**SoftTech Sovereign Solutions** // *La Plaga Edition*  
*Desarrollado con orgullo y soberanía por SirDurand1708.*
