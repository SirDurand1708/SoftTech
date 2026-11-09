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
| 🚀 **Edición Portable Standalone** | [`SoftTech_Suite.exe`](https://github.com/SirDurand1708/SoftTech/releases/download/v4.1.0/SoftTech_Suite.exe) | ~590 KB | **Zero Traces**: 1 solo archivo `.exe`. Ideal para soporte remoto (AnyDesk/TeamViewer) y memorias USB. Desempaqueta en memoria y auto-limpia temporales al salir. |
| 📦 **Instalador Oficial para Windows** | [`SoftTech_Setup.exe`](https://github.com/SirDurand1708/SoftTech/releases/download/v4.1.0/SoftTech_Setup.exe) | ~1.2 MB | **Despliegue de Taller**: Instala en `Program Files` o `LocalAppData`, crea accesos directos en Menú Inicio/Escritorio con icono soberano e integra desinstalador formal. |

---

## 🛡️ Novedades y Mejoras Principales de la v4.1

### 🔄 1. Centinela de Actualizaciones & Sincronización (Edicto #44)
- **Nuevo Edicto #44**: `Actualizador_LaPlaga.ps1` incorporado al arsenal de utilidades.
- **Acceso Rápido en Launcher**: Botón `🔄 Buscar Actualizaciones` integrado en la barra de control del launcher visual WPF.
- **Opción en Instalador de Sistema**: Opción `[2]` en `SoftTech_Setup.exe` y `Instalar_SoftTech.ps1` para verificar el estado de versión y descargar la última compilación directamente desde GitHub con un solo clic.

### ⚡ 2. Optimizaciones Críticas de Rendimiento en WPF
- **Búsqueda Instantánea con Caché Visual**: Filtrado reactivo en tiempo real mediante manipulación de visibilidad en memoria (`Visibility.Visible` / `Visibility.Collapsed`), eliminando por completo la latencia y la destrucción/reconstrucción iterativa del árbol visual.
- **Cierre Seguro y Race-Condition Free**: Temporizador de telemetría desacoplado limpiamente en el evento `Closed`, previniendo errores de acceso concurrente a recursos liberados al cerrar la interfaz.
- **Resolución Inteligente de Directorios**: Jerarquía de búsqueda de scripts priorizada (`.\EJECUTABLES\PS1` > `Program Files` > `LocalAppData` > `%TEMP%`), permitiendo ejecutar tanto en modo portable como instalado sin desincronización de rutas.

### 🛡️ 3. Barreras de Seguridad y Prevención de Daños
- **Confirmaciones Interactivas en Purgas**: `PurgaUniversalOffice_LaPlaga.ps1` y `PurgaBloatware_LaPlaga.ps1` ahora exigen confirmación explícita del operador antes de proceder (con soporte del parámetro no interactivo `-Force` para pipelines automatizados).
- **Cuarentena Forense Aislada en USB**: `ExorcismoUSB_LaPlaga.ps1` ya no elimina archivos a ciegas; traslada elementos sospechosos a un directorio de cuarentena protegido en `%TEMP%\Quarantine_USB`, garantizando trazabilidad y recuperación ante falsos positivos.

### 🩺 4. Diagnóstico de Hardware y Sensores de Última Generación
- **Alerta Temprana SMART**: `SemaforoDiscos_LaPlaga.ps1` ahora lee `MSStorageDriver_FailurePredictStatus` desde WMI para alertar inmediatamente si el controlador físico de la unidad predice una avería inminente antes de formatear o intervenir.
- **Protección Térmica para Laptops**: `MaximoRendimiento_LaPlaga.ps1` y `MantenimientoExpres_LaPlaga.ps1` detectan automáticamente si el equipo es un portátil (`Win32_Battery`), limitando el umbral de energía al 99% para desactivar el boost agresivo y prevenir throttling por sobrecalentamiento.

---

## 🔒 Sumas de Verificación Criptográfica (SHA-256)

Para verificar la integridad y autenticidad de los binarios descargados:

```powershell
Get-FileHash -Algorithm SHA256 .\SoftTech_Suite.exe
Get-FileHash -Algorithm SHA256 .\SoftTech_Setup.exe
```

| Archivo | Hash SHA-256 |
| :--- | :--- |
| `SoftTech_Suite.exe` | `b54b67ce156510f37d6dedffb34d867518c37ddbb300ad977d482789fef896c7` |
| `SoftTech_Setup.exe` | `9294a58144c79d12169e105522142fc56416b03fa8e349379a81cd1054dd12f1` |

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
