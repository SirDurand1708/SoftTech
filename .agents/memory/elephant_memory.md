# Elephant Persistent Project Memory
> last_verified_commit: `eca7145`
> last_updated: `2026-12-25`

## 1. Arquitectura y Mapa de Verdad
- **Stack y Toolchain Real:** Windows 10/11, PowerShell 5.1 (incluido) / PowerShell 7+, WPF XAML nativo, SQLite (`winsqlite3.dll` con `DefaultDllImportSearchPaths(System32)`), PS2EXE (`Invoke-ps2exe`), WiX Toolset v5–v7 (`wix.exe`).
- **Puntos de Entrada y Módulos Críticos:**
  - `SoftTech_Launcher.ps1` (~4,185 líneas): UI Split-Console Sovereign, motor de integridad SHA-256 (`Test-EdictoIntegrity`), SQLite (`Add-Type` C#), catálogo de 28 módulos y telemetría vía Runspaces.
  - `EJECUTABLES/PS1/*.ps1` (28 módulos unificados) y `EJECUTABLES/Purificador_Descargas.exe`.
  - `Build_Helpers.ps1`: helpers compartidos `Get-SoftTechVersion`, `Get-SoftTechBaseFiles`, `Test-FileLocked`, `Invoke-SoftTechAuthenticodeSign` (con `-TimestampServer` opcional).
  - `Generar_Manifiesto_SHA256.ps1`: genera o valida (`-CheckOnly`, incluye detección de claves huérfanas) `SoftTech_Manifest.json`.
  - `Compilar_SoftTech_Exe.ps1`, `Compilar_SoftTech_Setup.ps1`, `Compilar_SoftTech_Msi.ps1`, `Package_Release.ps1` (con `-FailIfLocked`, `-SkipManifestRegen`, propagación de `-CertificateThumbprint`/`-TimestampServer` y generación de `SHA256SUMS.txt`).
  - `Test_Suite_SoftTech.ps1`: AST (`*.ps1`/`*.psm1`/`*.psd1`), catálogo (rotos/duplicados/huérfanos), manifiesto SHA-256 vía `-CheckOnly`, UTF-8 BOM + JSON válido, `PSScriptAnalyzer` y runtime opcional (`-SkipRuntime`) con `ReadToEndAsync()`.
  - `tests/Build.Tests.ps1`: pruebas unitarias Pester 5 para `Build_Helpers.ps1` y `Generar_Manifiesto_SHA256.ps1 -CheckOnly`.
- **Archivos con Versión Sincronizada:** `VERSION` (`4.5.0`) es la fuente única de verdad en build/CI/manifiesto.

## 2. Decisiones Arquitectónicas Vigentes (Mini-ADRs)
- **[ADR-01] EOL determinista CRLF para `.ps1` (`.gitattributes`):** Los hashes SHA-256 de `SoftTech_Manifest.json` se calculan sobre bytes crudos en disco. Se fijó `*.ps1 text eol=crlf`.
- **[ADR-02] Helper compartido de build, lista base y firma (`Build_Helpers.ps1`):** Centraliza `VERSION`, `$baseFiles`, detección de archivos bloqueados y firma Authenticode (`SOFTTECH_CERT_THUMBPRINT`, `SOFTTECH_TIMESTAMP_SERVER`).
- **[ADR-03] CI dual-runtime en GitHub Actions (`.github/workflows/ci.yml`):** Matriz `pwsh` (PS 7) + `powershell` (PS 5.1), validación `tag == VERSION`, `Pester 5.6.1` y `PSScriptAnalyzer 1.23.0` (`Severity=Error`).
- **[ADR-04] Seguridad en descargas y P/Invoke:** No reenviar `Authorization: Bearer` a `browser_download_url` en `WebClient`; usar `[DefaultDllImportSearchPaths(DllImportSearchPath.System32)]` en `winsqlite3.dll`; escapar salidas HTML con `WebUtility.HtmlEncode`.

## 3. Invariantes Intocables y Trampas Conocidas (Gotchas)
- **Invariantes:**
  - Todo archivo `.ps1` debe mantenerse en **UTF-8 con BOM + CRLF** (PS 5.1 falla al parsear emojis/UTF-8 sin BOM).
  - En producción (`SoftTech_Suite.exe` o `Program Files\SoftTech`), `Test-EdictoIntegrity` bloquea scripts cuyo SHA-256 no coincida con `SoftTech_Manifest.json`. Regenerar siempre tras editar cualquier módulo.
  - En `runas.exe /trustlevel:0x20000 "..."` desde PowerShell, usar `` \`"$scriptSelf\`" `` (emite `\"` literal para `CommandLineToArgvW`), nunca `""`.
  - No modificar proyectos fuera de `C:\Users\DURANTHIR\Documents\GitHub\SoftTech`.
- **Gotchas:**
  - En PowerShell 5.1, no anidar comillas con barra invertida final dentro de `"$($x.Replace("$root\", ""))"`; extraer a variable antes.
  - En PowerShell, `$null -ne 0` evalúa a `$true`. Usar `if ($LASTEXITCODE -and $LASTEXITCODE -ne 0)`.
  - `PSScriptAnalyzer` no está instalado localmente; `Pester` local es `3.4.0` (CI usa `5.6.1`).
- **Backlog arquitectónico / seguridad de fases futuras:**
  - Modularizar `SoftTech_Launcher.ps1` (separar XAML, SQLite, catálogo y helpers; eliminar `f()`, IDs fantasma y reducir `$global:`).
  - Reducir `109` `catch {}` vacíos y `262` `SilentlyContinue`.
  - Revisar ejecución remota `iex` en `InvocadorSpicetify_LaPlaga.ps1` / `Invocar_Titus_LaPlaga.ps1`, pinning SHA-256 en `AuditoriaSuministros_LaPlaga.ps1`, contraseñas en claro en `GestorCuentas_LaPlaga.ps1`, `cmd.exe rmdir` en `Desinstalar_SoftTech.ps1`, TOCTOU `%TEMP%` y migración de cert autofirmado a CA confiable.
  - Sacar binarios compilados (`SoftTech_Suite.exe`, `SoftTech_Setup.exe`, `SoftTech_Setup.msi`) del árbol Git hacia GitHub Releases.

## 4. Checklist de Verificación Local Antes de Cerrar Cambios
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Generar_Manifiesto_SHA256.ps1 -CheckOnly
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test_Suite_SoftTech.ps1 -SkipRuntime
```
