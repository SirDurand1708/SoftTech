# Contributing to SoftTech Sovereign

Gracias por contribuir a **SoftTech Sovereign**. Para mantener el repositorio estable y verificable:

## Requisitos de Desarrollo

- Windows 10/11 con PowerShell 5.1 o PowerShell 7+.
- Módulo `ps2exe` para compilar `SoftTech_Suite.exe` / `SoftTech_Setup.exe`.
- WiX Toolset v5–v7 (`wix.exe`) para compilar `SoftTech_Setup.msi`.
- Opcional: `PSScriptAnalyzer` (`Install-Module PSScriptAnalyzer -Scope CurrentUser`).

## Convenciones Obligatorias

1. **Codificación UTF-8 con BOM y CRLF** en todos los scripts `.ps1` (ver `.editorconfig` y `.gitattributes`).
2. **Fuente única de versión**: actualiza únicamente el archivo `VERSION` y ejecuta `./Generar_Manifiesto_SHA256.ps1`.
3. **Verificación local antes de abrir PR / push**:
   ```powershell
   ./Test_Suite_SoftTech.ps1 -SkipRuntime
   ./Generar_Manifiesto_SHA256.ps1 -CheckOnly
   ```
4. **No incrustes secretos ni tokens** en código o logs. Usa variables de entorno (`GITHUB_TOKEN`, `SOFTTECH_CERT_THUMBPRINT`).
5. **Empaquetado de release**: usa `./Package_Release.ps1` para regenerar manifiesto, EXE, Setup y MSI en orden.

## Flujo de Pull Request

- Mantén los cambios enfocados y documenta el impacto en `CHANGELOG.md`.
- Asegúrate de que el workflow `SoftTech CI` termine en verde.
