# Elephant Persistent Project Memory
> last_verified_commit: `5277402`
> last_updated: `2026-12-28`

## 1. Arquitectura y Mapa de Verdad
- **Stack y Toolchain Real:** Windows 10/11, PowerShell 5.1 (incluido) / PowerShell 7+, WPF XAML nativo, SQLite (`winsqlite3.dll` con `DefaultDllImportSearchPaths(System32)`), PS2EXE (`Invoke-ps2exe`), WiX Toolset v5–v7 (`wix.exe`).
- **Puntos de Entrada y Módulos Críticos:**
  - `SoftTech_Launcher.ps1`: UI Split-Console Sovereign, motor de integridad SHA-256 (`Test-EdictoIntegrity` + `Test-SoftTechLibrariesIntegrity` fail-closed), SQLite (`Add-Type` C#), catálogo de 28 módulos, contrato Playbook (`SOFTTECH_UNATTENDED=1`, `ExitCode`, `QueueFailures`, cancelación de `shutdown.exe`, bloqueo de mutación en cola activa) y `AutoRestore` síncrono con timeout asíncrono de limpieza.
  - `EJECUTABLES/LIB/SoftTech.Common.psm1`: micro-librería compartida (<180 líneas, 7 funciones: `Initialize-SoftTechConsole`, `Test-SoftTechAdmin`, `Assert-SoftTechAdmin`, `Wait-SoftTechExit`, `Test-SoftTechWan`, `Get-SoftTechFolder`, `Write-SoftTechModuleResult`).
  - `EJECUTABLES/PS1/*.ps1` (28/28 módulos migrados a `SoftTech.Common.psm1` y `SOFTTECH_UNATTENDED=1`) y `EJECUTABLES/Purificador_Descargas.exe`. `InvocadorDrivers_LaPlaga.ps1` soporta `-BackupOem`.
  - `Build_Helpers.ps1`: helpers compartidos `Get-SoftTechVersion`, `Get-SoftTechBaseFiles` (incluye `Build_Helpers.ps1` en `-IncludeInstallerExtras`), `Test-FileLocked`, `Invoke-SoftTechAuthenticodeSign`.
  - `Generar_Manifiesto_SHA256.ps1`: genera o valida (`-CheckOnly`) `files` (28 módulos) y `libraries` (`EJECUTABLES/LIB/*.psm1`) en `SoftTech_Manifest.json`.
  - `Compilar_SoftTech_Exe.ps1`, `Compilar_SoftTech_Setup.ps1`, `Compilar_SoftTech_Msi.ps1`, `Package_Release.ps1` (con `-FailIfLocked`, `-SkipManifestRegen`, `-SkipMsi`, `SHA256SUMS.txt`).
  - `Test_Suite_SoftTech.ps1`: AST (`*.ps1`/`*.psm1`/`*.psd1`), catálogo (rotos/duplicados/huérfanos), manifiesto SHA-256 vía `-CheckOnly`, UTF-8 BOM (`*.ps1`/`*.psm1`) + JSON válido, `PSScriptAnalyzer` y Fase 6 en vivo real vía `-File` + `SOFTTECH_UNATTENDED=1` + JSON `SOFTTECH_RESULT_FILE` (cero `Invoke-Expression`).
  - `tests/Build.Tests.ps1`, `tests/Common.Tests.ps1`, `tests/Stage2.Tests.ps1`, `tests/Stage3.Tests.ps1`, `tests/Stage4.Tests.ps1`, `tests/Stage5.Tests.ps1` (invariante global 28/28 en `BeforeDiscovery`) y `tests/Stage6.Tests.ps1` (aborto desatendido en vivo + sincronía de `VERSION`): pruebas unitarias Pester 5 ejecutadas en CI (`Invoke-Pester -Path ./tests -CI`).
- **Archivos con Versión Sincronizada:** `VERSION` (`4.6.0`), `SoftTech_Manifest.json`, `SoftTech_Launcher.ps1`, `Instalar_SoftTech.ps1`, `Actualizador_LaPlaga.ps1`, `CHANGELOG.md`, `README.md`, `RELEASE_NOTES.md`.

## 2. Decisiones Arquitectónicas Vigentes (Mini-ADRs)
- **[ADR-01] EOL determinista CRLF para `.ps1`/`.psm1` (`.gitattributes`):** Los hashes SHA-256 se calculan sobre bytes crudos en disco (`*.ps1 text eol=crlf`, `*.psm1 text eol=crlf`).
- **[ADR-02] Helper compartido de build, lista base y firma (`Build_Helpers.ps1`):** Centraliza `VERSION`, `$baseFiles` (incluyendo `Build_Helpers.ps1` en extras de instalador), lock checks y firma Authenticode (`SOFTTECH_CERT_THUMBPRINT`, `SOFTTECH_TIMESTAMP_SERVER`).
- **[ADR-03] CI dual-runtime en GitHub Actions (`.github/workflows/ci.yml`):** Steps explícitos `pwsh` (PS 7) + `powershell` (PS 5.1), validación `tag == VERSION`, `Pester 5.6.1` (`./tests`) y `PSScriptAnalyzer 1.23.0` (`Severity=Error`).
- **[ADR-04] Seguridad en descargas, P/Invoke, Winget y scripts remotos:** No reenviar `Authorization: Bearer` a `browser_download_url` (`-MaximumRedirection 0` en API); verificación obligatoria de `SHA256SUMS.txt` + Authenticode en `Actualizador_LaPlaga.ps1` (confirmación explícita si `NotSigned`); ACLs privadas y re-verificación SHA-256 anti-TOCTOU antes de ejecutar scripts remotos vía `-File` (cero `iex`/`Invoke-Expression`); firma anclada `^CN=Microsoft Corporation,\s` en paquetes Winget/VC++; `DefaultDllImportSearchPaths(System32)` en `winsqlite3.dll`; `WebUtility.HtmlEncode` en Acta; `--source winget` explícito en todas las llamadas `winget install`.
- **[ADR-05] Micro-librería fuera de `EJECUTABLES/PS1`:** `EJECUTABLES/LIB/SoftTech.Common.psm1` se sella bajo `libraries` en `SoftTech_Manifest.json`, se valida fail-closed en `Test-SoftTechLibrariesIntegrity` (incluyendo `.psm1` no registrados y path traversal) y se embebe en EXE, Setup y MSI sin alterar el catálogo de 28 edictos.

## 3. Invariantes Intocables y Trampas Conocidas (Gotchas)
- **Invariantes:**
  - Todo `.ps1` y `.psm1` debe mantenerse en **UTF-8 con BOM + CRLF**.
  - En producción (`SoftTech_Suite.exe` o `Program Files\SoftTech`), `Test-EdictoIntegrity` y `Test-SoftTechLibrariesIntegrity` bloquean archivos sin hash coincidente.
  - En funciones de `.psm1`, usar `$global:OutputEncoding` (no `$OutputEncoding` local).
  - En `runas.exe /trustlevel:0x20000 "..."` desde PowerShell, usar `` \`"$scriptSelf\`" ``.
  - No modificar proyectos fuera de `C:\Users\DURANTHIR\Documents\GitHub\SoftTech`.
- **Gotchas:**
  - En PS 5.1, no anidar comillas con barra invertida final dentro de `"$($x.Replace("$root\", ""))"`.
  - `$psRestore.Dispose()` en Runspace activo bloquea el hilo WPF; usar `BeginStop` + `DispatcherTimer` de limpieza si vence timeout.
  - `$LASTEXITCODE` nulo en PS evalúa `$null -ne 0` como `$true`.
  - `PSScriptAnalyzer` no está instalado localmente; `Pester` local es `3.4.0` (CI usa `5.6.1`).

## 4. Checklist de Verificación Local Antes de Cerrar Cambios
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Generar_Manifiesto_SHA256.ps1 -CheckOnly
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test_Suite_SoftTech.ps1 -SkipRuntime
```
