# Security Policy

## Supported Versions

| Version | Supported |
| :--- | :---: |
| `4.5.x` | Yes |
| `< 4.5.0` | No |

## Reporting a Vulnerability

If you discover a security vulnerability in **SoftTech Sovereign** (for example: path traversal, manifest bypass, unsafe elevation, or tampered download handling), do **not** open a public issue with exploit details.

Instead, report it privately via GitHub Security Advisories on `https://github.com/SirDurand1708/SoftTech/security/advisories/new`.

Please include:
1. Affected version (`VERSION` / release tag) and edition (`SoftTech_Suite.exe`, `SoftTech_Setup.exe`, or `SoftTech_Setup.msi`).
2. Minimal reproduction steps.
3. Expected vs actual behavior and potential impact.

## Integrity & Code Signing Notes

- Tactical modules under `EJECUTABLES/PS1/` are integrity-checked at runtime against `SoftTech_Manifest.json` (SHA-256).
- Development mode bypass applies only when running uncompiled `.ps1` files from a `.git` working tree.
- Release binaries signed with a self-signed certificate provide local integrity/pinning only; they do **not** establish external SmartScreen reputation unless signed by a publicly trusted Certificate Authority (`SOFTTECH_CERT_THUMBPRINT`).
- Modules that download external community scripts (`InvocadorSpicetify_LaPlaga.ps1`, `Invocar_Titus_LaPlaga.ps1`) require explicit user selection and internet access; review upstream scripts before executing in sensitive environments.
