<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // RESTAURADOR DE MENÚ CLÁSICO WINDOWS 11 [LA PLAGA] ⚔️
================================================================================
  Elimina el restrictivo menú moderno de Windows 11 y devuelve el menú clásico
  de Windows 10 (con acceso directo a WinRAR, 7-Zip, Imprimir, etc.) en 1 clic
  sin necesidad de reiniciar la computadora.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // MENÚ CONTEXTUAL CLÁSICO WIN11"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // MENÚ CONTEXTUAL CLÁSICO DE WIN11 ⚔️        ║
║            Erradicación de 'Mostrar más opciones' (Shift + F10)              ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

$clsidKey = "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}"
$inprocKey = "$clsidKey\InprocServer32"

function Obtener-EstadoMenu {
    if (Test-Path -LiteralPath $inprocKey) {
        $val = (Get-ItemProperty -Path $inprocKey -Name "(Default)" -ErrorAction SilentlyContinue)."(Default)"
        if ($val -eq "") {
            return "CLÁSICO (Windows 10 completo activo)"
        }
    }
    return "MODERNO (Windows 11 por defecto con 'Mostrar más opciones')"
}

function Reiniciar-Explorer {
    Write-Host "  [*] Reiniciando el explorador de Windows (explorer.exe)..." -ForegroundColor Cyan
    Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 800
    if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) {
        Start-Process explorer.exe
    }
    Write-Host "  [✓] Explorador reiniciado con éxito. Cambio visual activo." -ForegroundColor Green
}

do {
    Mostrar-Banner
    $estadoActual = Obtener-EstadoMenu
    Write-Host "  Estado actual del menú: " -NoNewline
    Write-Host "$estadoActual" -ForegroundColor $(if ($estadoActual -like "*CLÁSICO*") { "Green" } else { "Yellow" })
    Write-Host "  ──────────────────────────────────────────────────────────────────`n" -ForegroundColor DarkGray

    Write-Host "  [1] ⚡ ACTIVAR MENÚ CLÁSICO (Estilo Windows 10 - Sin restricciones)" -ForegroundColor Green
    Write-Host "  [2] 🔄 RESTAURAR MENÚ MODERNO (Volver al menú original de Windows 11)" -ForegroundColor Yellow
    Write-Host "  [3] 🔄 Solo reiniciar explorer.exe" -ForegroundColor Cyan
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-3]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Write-Host "  [*] Inyectando clave CLSID de omisión de shell moderna..." -ForegroundColor Cyan
            if (-not (Test-Path -LiteralPath $clsidKey)) {
                New-Item -Path $clsidKey -Force -ErrorAction SilentlyContinue | Out-Null
            }
            if (-not (Test-Path -LiteralPath $inprocKey)) {
                New-Item -Path $inprocKey -Force -ErrorAction SilentlyContinue | Out-Null
            }
            Set-ItemProperty -Path $inprocKey -Name "(Default)" -Value "" -Type String -Force
            
            Write-Host "  [✓] Clave CLSID inyectada exitosamente." -ForegroundColor Green
            Reiniciar-Explorer
            Pause
        }

        "2" {
            Mostrar-Banner
            Write-Host "  [*] Removiendo clave CLSID para restaurar menú moderno..." -ForegroundColor Cyan
            if (Test-Path -LiteralPath $clsidKey) {
                Remove-Item -Path $clsidKey -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "  [✓] Clave removida con éxito." -ForegroundColor Green
            } else {
                Write-Host "  [i] El sistema ya tenía el menú moderno por defecto." -ForegroundColor DarkGray
            }
            Reiniciar-Explorer
            Pause
        }

        "3" {
            Mostrar-Banner
            Reiniciar-Explorer
            Pause
        }
    }
} while ($opcion -ne "0")
