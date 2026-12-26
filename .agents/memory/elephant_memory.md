# Elephant Persistent Project Memory
> last_verified_commit: `a4e4780`
> last_updated: `2026-12-25`

## 1. Arquitectura y Mapa de Verdad
- **Stack y Toolchain Real:** Windows 10/11, PowerShell 5.1 (incluido) / PowerShell 7+, WPF XAML nativo, SQLite (`winsqlite3.dll`), PS2EXE (`Invoke-ps2exe`), WiX Toolset v5–v7 (`wix.exe`).
- **Puntos de Entrada y Módulos Críticos:**
  - `SoftTech_Launcher.ps1` (4,160 líneas): UI Split-Console Sovereign, motor de integridad SHA-256 (`Test-EdictoIntegrity`), SQLite (`Add-Type` C#), catálogo de 28 módulos y telemetría vía Runspaces.
  - `EJECUTABLES/PS1/*.ps1` (28 módulos unificados) y `EJECUTABLES/Purificador_Descargas.exe`.
  - `Build_Helpers.ps1`: helpers compartidos `Get-SoftTechVersion` e `Invoke-SoftTechAuthenticodeSign`.
  - `Generar_Manifiesto_SHA256.ps1`: genera o valida (`-CheckOnly`) `SoftTech_Manifest.json`.
  - `Compilar_SoftTech_Exe.ps1`, `Compilar_SoftTech_Setup.ps1`, `Compilar_SoftTech_Msi.ps1`, `Package_Release.ps1`.
  - `Test_Suite_SoftTech.ps1`: verificación AST, catálogo, manifiesto SHA-256, UTF-8 BOM, PSScriptAnalyzer opcional y runtime opcional (`-SkipRuntime`).
- **Archivos con Versión Sincronizada:** `VERSION` (`4.5.0`) es la fuente única de verdad leída por `Generar_Manifiesto_SHA256.ps1`, `Build_Helpers.ps1`, `Compilar_SoftTech_*.ps1`, `Package_Release.ps1` y verificada por `Test_Suite_SoftTech.ps1`.
  - Aún con versión literal en código de runtime: `SoftTech_Launcher.ps1`, `Instalar_SoftTech.ps1`, `EJECUTABLES/PS1/Actualizador_LaPlaga.ps1`.

## 2. Decisiones Arquitectónicas Vigentes (Mini-ADRs)
- **[ADR-01] EOL determinista CRLF para `.ps1` (`.gitattributes`):** Los hashes SHA-256 de `SoftTech_Manifest.json` se calculan sobre bytes crudos en disco. Antes de `.gitattributes`, 6 scripts estaban hasheados con LF y 22 con CRLF, causando fallos de integridad en checkout de Windows. Se fijó `*.ps1 text eol=crlf`.
- **[ADR-02] Helper compartido de build y firma (`Build_Helpers.ps1`):** Centraliza `Get-SoftTechVersion` y firma Authenticode (`SOFTTECH_CERT_THUMBPRINT` opcional para certificados CA confiables). Los certificados autofirmados solo aportan integridad/pinning local y no eliminan SmartScreen en equipos externos.
- **[ADR-03] CI no destructivo en GitHub Actions (`.github/workflows/ci.yml`):** Ejecuta `Test_Suite_SoftTech.ps1 -SkipRuntime`, `Generar_Manifiesto_SHA256.ps1 -CheckOnly` y `PSScriptAnalyzer` (`Severity=Error`) sobre `windows-latest`.

## 3. Invariantes Intocables y Trampas Conocidas (Gotchas)
- **Invariantes:**
  - Todo archivo `.ps1` debe mantenerse en **UTF-8 con BOM + CRLF** (PowerShell 5.1 falla al parsear emojis/UTF-8 sin BOM).
  - En producción (`SoftTech_Suite.exe` o `Program Files\SoftTech`), `Test-EdictoIntegrity` bloquea scripts cuyo SHA-256 no coincida con `SoftTech_Manifest.json`. Regenerar siempre tras editar cualquier módulo.
  - No modificar proyectos fuera de `C:\Users\DURANTHIR\Documents\GitHub\SoftTech`.
- **Gotchas:**
  - En PowerShell, `$null -ne 0` evalúa a `$true`. Al verificar `$LASTEXITCODE` tras scripts `.ps1` sin `exit`, usar `if ($LASTEXITCODE -and $LASTEXITCODE -ne 0)`.
  - `PSScriptAnalyzer` no está instalado localmente en esta máquina (solo en CI); `Pester` instalado es `3.4.0`.
- **Backlog profesional pendiente (no bloqueante en esta fase):**
  - Modularizar `SoftTech_Launcher.ps1` (separar XAML, SQLite, catálogo y helpers; reducir 110 `$global:`).
  - Reducir `109` `catch {}` vacíos y `249` `SilentlyContinue`.
  - Migrar binarios compilados (`SoftTech_Suite.exe`, `SoftTech_Setup.exe`, `SoftTech_Setup.msi`) fuera del árbol Git hacia GitHub Releases.
  - Firmar `EJECUTABLES/Purificador_Descargas.exe` y evaluar certificado CA confiable si se distribuye públicamente.

## 4. Checklist de Verificación Local Antes de Cerrar Cambios
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Generar_Manifiesto_SHA256.ps1 -CheckOnly
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test_Suite_SoftTech.ps1 -SkipRuntime
```
