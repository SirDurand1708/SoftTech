# Changelog

Todos los cambios notables de **SoftTech Sovereign** se documentan en este archivo.
El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [4.6.0] - 2026-12-28

### Added
- **Micro-librería compartida (`EJECUTABLES/LIB/SoftTech.Common.psm1`):** 7 primitivas centralizadas (`Initialize-SoftTechConsole`, `Test-SoftTechAdmin`, `Assert-SoftTechAdmin`, `Wait-SoftTechExit`, `Test-SoftTechWan`, `Get-SoftTechFolder`, `Write-SoftTechModuleResult`), selladas bajo `libraries` en `SoftTech_Manifest.json` con validación *fail-closed* en el lanzador.
- **Pruebas unitarias y de regresión Pester 5 (`tests/`):** Suites `Common.Tests.ps1`, `Stage2.Tests.ps1`, `Stage3.Tests.ps1`, `Stage4.Tests.ps1`, `Stage5.Tests.ps1` (invariante global **28/28** en `BeforeDiscovery`) y `Stage6.Tests.ps1` (aborto desatendido en vivo y sincronización de versión).
- **Verificación criptográfica obligatoria en `Actualizador_LaPlaga.ps1`:** Descarga y validación estricta de `SHA256SUMS.txt` (`Get-FileHash`) + Authenticode endurecido (`HashMismatch`/`NotTrusted` rechazados, `UnknownError`/`Valid` exigen thumbprint/publicador fijado y vigente, confirmación explícita si `NotSigned`).
- **Desbloqueador Restart Manager (`SoftTechRestartManager`):** P/Invoke seguro sobre `rstrtmgr.dll` con `DefaultDllImportSearchPaths(System32)` en `PurgaVirusProfunda_LaPlaga.ps1`.

### Changed
- **Migración completa 28/28 módulos:** Los 28 módulos de `EJECUTABLES/PS1/*.ps1` importan defensivamente `SoftTech.Common.psm1`, soportan `SOFTTECH_UNATTENDED=1` y `SOFTTECH_RESULT_FILE`, propagan códigos de salida reales (`0`/`1`/`2`) y eliminan `Get-WmiObject`, `[wmiclass]`, `Pause`, `$Host.UI.RawUI.ReadKey()`, `Invoke-Expression`/`iex` y `-AsPlainText`.
- **Fase 6 de `Test_Suite_SoftTech.ps1` sin `Invoke-Expression`:** Ejecuta pruebas funcionales en vivo mediante `-File`, `SOFTTECH_UNATTENDED=1` y validación JSON de `SOFTTECH_RESULT_FILE` (9 diagnósticos de solo lectura + 5 abortos seguros `exit 2`).
- **Hardening del Launcher (`SoftTech_Launcher.ps1`):** Ruta `$ps1Dir` determinista, propagación de `ExitCode`, cancelación de `shutdown.exe` si falla la cola Playbook, bloqueo de mutación en cola activa, limpieza asíncrona en `AutoRestore` y `btnBackupDrivers` conectado a `InvocadorDrivers_LaPlaga.ps1 -BackupOem`.
- **Cierre de puerta CI en PS 7 (`.github/workflows/ci.yml`):** Comprobación explícita de `$LASTEXITCODE` tras `Test_Suite_SoftTech.ps1` y `Generar_Manifiesto_SHA256.ps1 -CheckOnly` en ambos runtimes (PS 7 y PS 5.1).

### Security & Fixed
- **Seguridad de datos (Etapa 2):** Protección recursiva de OneDrive *Files On-Demand* (`LimpiarPC`), eliminación segura sin seguir junctions, rutas raíz y nombres únicos en `CopiaRescate`, `attrib /L` y exclusión de sistema en `PurgaVirusProfunda`, argumentos ARP oficiales de C2R sin matar OneDrive en `PurgaUniversalOffice`, y parada `Ctrl+C` segura con telemetría CIM en `TestEstresTermico`.
- **Reparación y diagnóstico (Etapa 3):** `DISM`/`SFC` sin deadlock (`ReadToEndAsync()`, OEM/UTF-16LE), planes de energía agnósticos de idioma + GUID USB oficial + detección S0ix (`MaximoRendimiento`), regex anclada `^(?:conectado|connected)$` + exportación XML UTF-8 (`AuditoriaWiFi`), SMART multi-disco + multi-batería + `batteryreport` (`OraculoHardware`), `SystemRestore` vía CIM restaurando registro en `finally` (`BlindajeRestauracion`), detección UEFI real y aborto desatendido (`EntrarBIOS`), UAC y conteo honesto en `RepararSpoolerImpresion`, y WER Event 1001 + lectura acotada de 4 MB en `AnalizadorBSOD`.
- **Seguridad OWASP y cadena de suministro (Etapa 4):** Eliminación de `iex`/`ScriptBlock::Create` en scripts remotos (`ExtractorLicenciaOEM`, `InvocadorSpicetify`, `Invocar_Titus`) con ACL privada en `%TEMP%`, allowlist HTTPS, SHA-256 + confirmación + re-verificación anti-TOCTOU y ejecución vía `-File`; alfabeto Base24 completo con `N` para claves Windows 8/10/11; `--source winget` y firma anclada `^CN=Microsoft Corporation,\s` en `AuditoriaSuministros`; `Win32_Volume.DriveLetter` raíz + ID Intel corregido en `InvocadorDrivers`; `Read-Host -AsSecureString`, `ZeroFreeBSTR`, comparación BSTR y `icacls /setowner` por SID en `GestorCuentas`; `System32\runas.exe` preservando `` \`"$scriptSelf\`" `` en `InvocadorSpicetify`.
- **Cierre 28/28 (Etapa 5):** Escape HTML completo en `GenerarInforme`, apertura `shell:::` en `InvocadorGodMode`, GUID USB `48e6b7a6-50f5-4782-a5d4-53bb8f07e226` + verificación de ancestros `ReparsePoint` en `MantenimientoExpres`, streams STA en `ProbadorPerifericos`, VBS UTF-16 LE y detección de daemons `powershell.exe` en `Purificador_Descargas`, timeout de `wsreset.exe` y AppX en `RepararBarraTareas`, fail-closed `ReparsePoint` en `hosts` (`RepararConexion`), y restauración correcta de `msiserver=Manual` en `RepararWindowsUpdate`.

## [4.5.1] - 2026-12-26

### Fixed
- **Error Winget `0x8a15005e` (`-1978335138`) en equipos sin configurar:** Todas las llamadas `winget install` en `AuditoriaSuministros_LaPlaga.ps1` (Auto-Piloto y Packs A/B) e `InvocadorDrivers_LaPlaga.ps1` ahora especifican `--source winget` para evitar el bloqueo cuando `msstore` falla por certificado del servidor.
- **Reintento automático de índice `winget`:** Si `AuditoriaSuministros_LaPlaga.ps1` recibe `-1978335138`, actualiza el índice de la fuente `winget` y reintenta la instalación una vez.

### Added
- Fuente única de versión en `VERSION`, `Build_Helpers.ps1`, CI dual PS 7 + PS 5.1 (`.github/workflows/ci.yml`), `Pester 5` (`tests/Build.Tests.ps1`), `PSScriptAnalyzer 1.23.0` y archivos estándar (`LICENSE`, `SECURITY.md`, `CONTRIBUTING.md`, `CHANGELOG.md`).
- Helper compartido de build y firma Authenticode (`Build_Helpers.ps1`) con soporte para `SOFTTECH_CERT_THUMBPRINT`.
- Modo `-CheckOnly` en `Generar_Manifiesto_SHA256.ps1`.
- Workflow de CI en `.github/workflows/ci.yml` (AST, catálogo, manifiesto SHA-256, UTF-8 BOM y `PSScriptAnalyzer`).
- Configuración `PSScriptAnalyzerSettings.psd1`, `.gitattributes`, `.editorconfig`, `LICENSE`, `SECURITY.md`, `CONTRIBUTING.md` y `CHANGELOG.md`.

### Changed
- Endurecidos `Compilar_SoftTech_Exe.ps1`, `Compilar_SoftTech_Setup.ps1`, `Compilar_SoftTech_Msi.ps1` y `Package_Release.ps1` con códigos de salida reales (`exit 1` en fallos) y lectura desde `VERSION`.
- Fortalecido `Test_Suite_SoftTech.ps1` con fases de integridad SHA-256, BOM y PSScriptAnalyzer, más `-SkipRuntime` y código de salida `!= 0` ante fallos.
- Regenerado `SoftTech_Manifest.json` tras normalizar finales de línea (`*.ps1 text eol=crlf`).
- Sincronizados `README.md` y `RELEASE_NOTES.md` a `v4.5.0` con la lista real de 28 módulos.

## [4.5.0] - 2026-12-13

### Added
- Instalador nativo Windows MSI (`SoftTech_Setup.msi` / `Compilar_SoftTech_Msi.ps1`) con WiX Toolset.
- Actualizador dual (MSI + reemplazo portable in-place) en `Actualizador_LaPlaga.ps1`.
- Pipeline unificado `Package_Release.ps1` con soporte EXE + Setup + MSI.

### Changed
- Mejoras de interfaz en `SoftTech_Launcher.ps1`: botón Play unificado, favoritos visibles y barra responsiva.

## [4.3.1] - 2026-12-11

### Changed
- Endurecimiento del actualizador y auditoría profunda de drivers/suministros con auto-elevación UAC.

## [4.3.0] - 2026-12-01

### Changed
- Consolidación de 44 scripts dispersos en 28 módulos unificados.
- Reparado actualizador de GitHub Releases con fallback automático vía `gh` CLI / `GITHUB_TOKEN`.
