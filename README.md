# SOFTTECH SOVEREIGN v4.6.0 // KERNEL ORCHESTRATOR
### *LA PLAGA EDITION — ARSENAL TÁCTICO FORENSE & CIRUGÍA DEL KERNEL*

![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-00f0ff?style=for-the-badge&logo=windows)
![Engine](https://img.shields.io/badge/Engine-PowerShell%205.1%20%2F%207%2B-10b981?style=for-the-badge&logo=powershell)
![Architecture](https://img.shields.io/badge/UI-Split--Console%20WPF%20XAML-6366f1?style=for-the-badge)
![Modules](https://img.shields.io/badge/Modules-28%20Unified%20Edicts-ec4899?style=for-the-badge)
![Distribution](https://img.shields.io/badge/Editions-Portable%20%7C%20Setup%20EXE%20%7C%20MSI-eab308?style=for-the-badge)
![License](https://img.shields.io/badge/License-MIT-10b981?style=for-the-badge)

---

## ⚡ Descripción General

**SoftTech Sovereign v4.6.0** es una suite técnica y orquestador de mantenimiento para técnicos de soporte, administradores de sistemas y especialistas en diagnóstico de Windows. Diseñada bajo la estética **Stitch Dark Forest** (`#0F1511`, `#121814`, `#68DBA9` Mint), consolida **28 módulos unificados** (antes 44 scripts dispersos) en una interfaz gráfica **Split-Console Sovereign** nativa en WPF.

Ofrece tres modalidades oficiales de distribución:
1. **Edición Portable Standalone (`SoftTech_Suite.exe`)**: Binario único (~889 KB) para asistencias remotas o memorias USB. Extrae temporalmente los recursos en `%TEMP%\SoftTech` y los limpia al cerrar.
2. **Instalador Nativo Windows (`SoftTech_Setup.msi`)**: Paquete MSI generado con WiX Toolset (`Scope="perMachine"`) con soporte de `MajorUpgrade` limpio, accesos directos e integración nativa en *Aplicaciones instaladas*.
3. **Instalador Script/EXE (`SoftTech_Setup.exe` / `Instalar_SoftTech.ps1`)**: Despliega en `Program Files` o `LocalAppData` según privilegios, registra desinstalador (`Desinstalar_SoftTech.ps1`) y conserva opcionalmente `softtech_telemetry.db`.

---

## 🛡️ Arquitectura Split-Console Sovereign

- **Panel Maestro Izquierdo (`390px`)**:
  - Buscador reactivo en tiempo real (`Ctrl + F`).
  - Píldoras de filtrado por estado y categoría (`Todos (28)`, `Favoritos`, `Cola`, `Recientes` + `Auto`, `Diag`, `Kernel`, `Limpieza`, `Software`).
  - Listado compacto con nombre, archivo fuente `.ps1`, badge `ADMIN` y botón Play unificado.
  - Navegación por teclado (`Arriba` / `Abajo`, `Enter`, `Esc`).

- **Inspector Maestro Derecho (3 Pestañas Underline)**:
  - **Ficha Técnica**: propósito, descripción, pre-chequeo de telemetría en vivo y botón **Ejecutar módulo**.
  - **Cola de Ejecución**: presets (`Puesta a Punto`, `Rescate del Sistema`, `Modo Gamer`), presets personalizados y ejecución secuencial.
  - **Historial SQLite**: base local `softtech_telemetry.db` (`winsqlite3.dll`) indexada por serial de placa madre.

- **Integridad Criptográfica (`SoftTech_Manifest.json`)**:
  - En producción (`SoftTech_Suite.exe` o `Program Files\SoftTech`), `SoftTech_Launcher.ps1` verifica el hash SHA-256 de cada módulo antes de ejecutarlo.
  - En desarrollo local (`.ps1` dentro de un repo `.git`), el bypass de desarrollo se habilita únicamente para pruebas.

---

## 📦 Estructura del Repositorio

```text
SoftTech/
├── .github/workflows/ci.yml           # CI: AST, catálogo, manifiesto SHA-256, BOM y PSScriptAnalyzer
├── VERSION                            # Fuente única de versión SemVer (4.6.0)
├── SoftTech_Manifest.json             # Manifiesto SHA-256 de los 28 módulos y librerías
├── SHA256SUMS.txt                     # Checksums SHA-256 de los artefactos de release
├── tests/                             # Suites Pester 5 (Build, Common, Stage2..Stage6)
├── PSScriptAnalyzerSettings.psd1      # Configuración de análisis estático
├── .editorconfig                      # Reglas de codificación y formato
├── .gitattributes                     # Normalización CRLF/LF determinista para hashes
│
├── SoftTech_Suite.exe                 # Binario Portable Standalone
├── SoftTech_Setup.exe                 # Instalador EXE (PS2EXE)
├── SoftTech_Setup.msi                 # Instalador nativo Windows (WiX)
├── SoftTech_Launcher.ps1              # Interfaz gráfica Split-Console Sovereign (WPF)
├── SoftTech_Launcher.bat              # Lanzador rápido
├── SoftTech_Icon.ico                  # Icono multi-resolución
│
├── Build_Helpers.ps1                  # Helpers compartidos de versión y firma Authenticode
├── Generar_Manifiesto_SHA256.ps1      # Generador/verificador (-CheckOnly) de SoftTech_Manifest.json
├── Compilar_SoftTech_Exe.ps1          # Compilador portable único (.exe)
├── Compilar_SoftTech_Setup.ps1        # Compilador instalador (.exe)
├── Compilar_SoftTech_Msi.ps1          # Compilador instalador nativo (.msi via WiX)
├── Package_Release.ps1                # Pipeline de empaquetado y verificación de firmas
├── Instalar_SoftTech.ps1              # Script de instalación permanente
├── Desinstalar_SoftTech.ps1           # Desinstalador limpio
├── Test_Suite_SoftTech.ps1            # Suite de verificación AST, catálogo, SHA-256, BOM y runtime
│
├── EJECUTABLES/
│   ├── LIB/
│   │   └── SoftTech.Common.psm1       # Micro-librería compartida (consola, UAC, red, JSON)
│   ├── Purificador_Descargas.exe      # Binario centinela en segundo plano
│   └── PS1/                           # 28 módulos unificados
│
├── CHANGELOG.md                       # Historial de versiones (Keep a Changelog)
├── CONTRIBUTING.md                    # Guía de contribución y convenciones
├── SECURITY.md                        # Política de seguridad y reporte privado
├── LICENSE                            # Licencia MIT
├── RELEASE_NOTES.md                   # Notas de publicación
└── README.md                          # Documentación principal
```

---

## 🔮 Los 28 Módulos Unificados (`EJECUTABLES/PS1/`)

| # | Archivo | Función Principal |
| :-: | :--- | :--- |
| 1 | `Actualizador_LaPlaga.ps1` | Actualizador dual (MSI + reemplazo portable in-place) desde GitHub Releases. |
| 2 | `AnalizadorBSOD_LaPlaga.ps1` | Análisis de volcados `Minidump` e identificación de drivers responsables. |
| 3 | `AuditoriaSuministros_LaPlaga.ps1` | Impresoras/suministros, instalación autónoma de Winget, Visual C++ y DirectX 9. |
| 4 | `AuditoriaWiFi_LaPlaga.ps1` | Perfiles Wi-Fi guardados, cifrado y señal RSSI. |
| 5 | `BlindajeRestauracion_LaPlaga.ps1` | Creación de puntos de restauración del sistema. |
| 6 | `CopiaRescate_LaPlaga.ps1` | Respaldo selectivo de carpetas de usuario. |
| 7 | `EntrarBIOS_LaPlaga.ps1` | Reinicio directo a firmware UEFI/BIOS. |
| 8 | `ExtractorLicenciaOEM_LaPlaga.ps1` | Claves OEM/UEFI (MSDM) y utilidades de licenciamiento. |
| 9 | `GenerarInforme_LaPlaga.ps1` | Generación de informe técnico HTML de intervención. |
| 10 | `GestorCuentas_LaPlaga.ps1` | Administración de cuentas locales de soporte. |
| 11 | `InvocadorDrivers_LaPlaga.ps1` | Diagnóstico PnP/WHQL/GPU, enlaces por Hardware ID y exportación OEM DISM. |
| 12 | `InvocadorGodMode_LaPlaga.ps1` | Acceso al Panel de Control completo (GodMode). |
| 13 | `InvocadorSpicetify_LaPlaga.ps1` | Instalación de Spicetify CLI / Marketplace (con des-elevación automática). |
| 14 | `Invocar_Titus_LaPlaga.ps1` | Lanzador de Chris Titus Tech `winutil`. |
| 15 | `LimpiarPC_LaPlaga.ps1` | Limpieza profunda: temporales, hibernación, bloatware y OneDrive seguro. |
| 16 | `MantenimientoExpres_LaPlaga.ps1` | Orquestación encadenada de mantenimiento automático. |
| 17 | `MaximoRendimiento_LaPlaga.ps1` | Plan de energía *Ultimate Performance* y ajustes de respuesta. |
| 18 | `OraculoHardware_LaPlaga.ps1` | Hardware integral: DMI/BIOS, CPU/RAM/GPU, SMART de discos y batería. |
| 19 | `ProbadorPerifericos_LaPlaga.ps1` | Pruebas interactivas de teclado, mouse, audio y micrófono. |
| 20 | `PurgaUniversalOffice_LaPlaga.ps1` | Desinstalación y limpieza de instalaciones Office (C2R/MSI). |
| 21 | `PurgaVirusProfunda_LaPlaga.ps1` | Seguridad y persistencias, exorcismo USB (`.lnk`) y desbloqueo de archivos. |
| 22 | `Purificador_Descargas_LaPlaga.ps1` | Servicio de organización cronológica de Descargas. |
| 23 | `RepararBarraTareas_LaPlaga.ps1` | Reparación de Shell/barra de tareas, Store AppX y menú clásico Win11. |
| 24 | `RepararConexion_LaPlaga.ps1` | Centro de red: Winsock/TCP-IP, DNS, Hosts y auditoría de conexiones. |
| 25 | `RepararSpoolerImpresion_LaPlaga.ps1` | Purga de cola y reactivación del servicio Spooler. |
| 26 | `RepararWindows_LaPlaga.ps1` | DISM ScanHealth/RestoreHealth y SFC `/scannow`. |
| 27 | `RepararWindowsUpdate_LaPlaga.ps1` | Reparación, congelamiento y reactivación de Windows Update. |
| 28 | `TestEstresTermico_LaPlaga.ps1` | Prueba de carga sostenida en CPU para verificar estabilidad térmica. |

---

## 🛠️ Desarrollo, Verificación y Empaquetado

```powershell
# Verificación rápida local (sin ejecutar módulos destructivos)
./Test_Suite_SoftTech.ps1 -SkipRuntime

# Validar que SoftTech_Manifest.json coincida con VERSION y archivos en disco
./Generar_Manifiesto_SHA256.ps1 -CheckOnly

# Regenerar manifiesto SHA-256 tras editar módulos
./Generar_Manifiesto_SHA256.ps1

# Compilar y firmar release completo (EXE + Setup + MSI)
./Package_Release.ps1
```

> **Nota sobre firma digital:** sin `SOFTTECH_CERT_THUMBPRINT`, los scripts generan un certificado autofirmado local para pruebas e integridad interna. Para eliminar advertencias de Microsoft SmartScreen en equipos externos se requiere un certificado emitido por una Autoridad Certificadora (CA) confiable.

---

## ⚙️ Requisitos Técnicos

- **Sistema Operativo:** Windows 10 (1809+) o Windows 11.
- **Motor:** PowerShell 5.1 (incluido en Windows) o PowerShell 7+.
- **Arquitectura:** x64 (compatible con x86/ARM64 en modo script).
- **Permisos:** Privilegios de Administrador recomendados para tareas de kernel, DISM, red y servicios.

---

## 📜 Licencia & Seguridad

Distribuido bajo licencia [MIT](LICENSE).  
Para reportar vulnerabilidades, consulta [SECURITY.md](SECURITY.md).  
Para contribuir, consulta [CONTRIBUTING.md](CONTRIBUTING.md).
