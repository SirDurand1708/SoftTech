# Changelog

Todos los cambios notables de **SoftTech Sovereign** se documentan en este archivo.
El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Semantic Versioning](https://semver.org/).

## [Unreleased]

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
