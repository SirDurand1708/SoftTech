<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: InstaladorEsencial_LaPlaga.ps1
  PROPÓSITO: Kit de despliegue post-formateo desatendido de software esencial
             (Navegadores, Compresores, Multimedia, PDF, AnyDesk y Runtimes).
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            if ([System.Console]::Title) {
                [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            }
        } catch {}
    }
} catch {}

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios de nigromante a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
}

Clear-Host
Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "      🚀 LA PLAGA: KIT POST-FORMATEO Y SOFTWARE ESENCIAL 🚀         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Instalación silenciosa y desatendida vía Winget oficial.           " -ForegroundColor DarkGray
Write-Host "   Sin barras de publicidad, sin instaladores basura ni clics manuales." -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Comprobar presencia de Winget
$wingetCmd = Get-Command "winget.exe" -ErrorAction SilentlyContinue
if (-not $wingetCmd) {
    Write-Host " [-] Winget no está instalado o no se encuentra en el PATH del sistema." -ForegroundColor Red
    Write-Host "     Recomendación: Actualiza la Tienda de Microsoft o ejecuta 'AuditoriaSuministros_LaPlaga.ps1'." -ForegroundColor Yellow
    pause
    exit
}

# 2. Catálogo Oficial de Software Esencial
$catalogo = @(
    @{ Num = "1";  Nombre = "Google Chrome";       Id = "Google.Chrome";                    Cat = "Navegador" },
    @{ Num = "2";  Nombre = "Brave Browser";       Id = "Brave.Brave";                      Cat = "Navegador" },
    @{ Num = "3";  Nombre = "Mozilla Firefox";     Id = "Mozilla.Firefox";                  Cat = "Navegador" },
    @{ Num = "4";  Nombre = "7-Zip (64-bit)";      Id = "7zip.7zip";                        Cat = "Compresor" },
    @{ Num = "5";  Nombre = "WinRAR";              Id = "RARLab.WinRAR";                    Cat = "Compresor" },
    @{ Num = "6";  Nombre = "VLC Media Player";    Id = "VideoLAN.VLC";                     Cat = "Multimedia" },
    @{ Num = "7";  Nombre = "K-Lite Codec Pack";   Id = "CodecGuide.K-LiteCodecPack.Standard"; Cat = "Multimedia" },
    @{ Num = "8";  Nombre = "Adobe Acrobat Reader";Id = "Adobe.Acrobat.Reader.64-bit";      Cat = "Ofimática" },
    @{ Num = "9";  Nombre = "Foxit PDF Reader";    Id = "Foxit.FoxitReader";                Cat = "Ofimática" },
    @{ Num = "10"; Nombre = "AnyDesk";             Id = "AnyDeskSoftwareGmbH.AnyDesk";      Cat = "Soporte Remoto" },
    @{ Num = "11"; Nombre = "WhatsApp Desktop";    Id = "WhatsApp.WhatsApp";                Cat = "Mensajería" },
    @{ Num = "12"; Nombre = "Telegram Desktop";    Id = "Telegram.TelegramDesktop";         Cat = "Mensajería" },
    @{ Num = "13"; Nombre = "Discord";             Id = "Discord.Discord";                  Cat = "Comunicación" },
    @{ Num = "14"; Nombre = "Visual C++ Runtimes"; Id = "Microsoft.VCRedist.2015+.x64";     Cat = "Librerías / Gaming" }
)

Write-Host "`n Perfiles Rápidos de Instalación:" -ForegroundColor Yellow
Write-Host "   [A] ⚡ PACK ESENCIAL OFICINA / HOGAR (Chrome + 7-Zip + VLC + Adobe Reader + AnyDesk)" -ForegroundColor Green
Write-Host "   [B] 🎮 PACK GAMING / STREAM (Chrome + 7-Zip + Discord + Visual C++ Runtimes)" -ForegroundColor Cyan
Write-Host "   [C] 🛠️ SELECCIÓN MANUAL PERSONALIZADA" -ForegroundColor White
Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray

$perfil = Read-Host "`n Elija una opción (A / B / C / 0)"

$seleccionados = @()

switch ($perfil) {
    "A" {
        $seleccionados = $catalogo | Where-Object { $_.Num -in @("1", "4", "6", "8", "10") }
    }
    "B" {
        $seleccionados = $catalogo | Where-Object { $_.Num -in @("1", "4", "13", "14") }
    }
    "C" {
        Write-Host "`n Catálogo Completo Disponible:" -ForegroundColor Yellow
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
        foreach ($c in $catalogo) {
            Write-Host ("   [{0,2}] {1,-24} | {2}" -f $c.Num, $c.Nombre, $c.Cat) -ForegroundColor White
        }
        Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
        $inputNums = Read-Host "`n Ingrese los números a instalar separados por comas (ej. 1, 4, 6, 10)"
        $nums = $inputNums -split ',' | ForEach-Object { $_.Trim() }
        $seleccionados = $catalogo | Where-Object { $nums -contains $_.Num }
    }
    default {
        exit
    }
}

if (-not $seleccionados -or $seleccionados.Count -eq 0) {
    Write-Host " [-] No se seleccionó ningún software." -ForegroundColor Red
    pause
    exit
}

Write-Host "`n ====================================================================" -ForegroundColor Cyan
Write-Host "   📦 INSTALANDO $($seleccionados.Count) PROGRAMAS EN MODO SILENCIOSO...      " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan

$exitosos = 0
$fallidos = 0

for ($i = 0; $i -lt $seleccionados.Count; $i++) {
    $item = $seleccionados[$i]
    Write-Host "`n [$($i + 1)/$($seleccionados.Count)] ⏳ Descargando e instalando: $($item.Nombre)..." -ForegroundColor Yellow
    
    $proc = Start-Process winget.exe -ArgumentList "install --id $($item.Id) -e --silent --accept-source-agreements --accept-package-agreements" -Wait -NoNewWindow -PassThru
    
    if ($proc.ExitCode -eq 0) {
        Write-Host "   [OK] $($item.Nombre) instalado exitosamente." -ForegroundColor Green
        $exitosos++
    } else {
        Write-Host "   [!] $($item.Nombre) finalizó con código $($proc.ExitCode) (puede ya estar instalado o requerir reinicio)." -ForegroundColor DarkYellow
        $fallidos++
    }
}

Write-Host "`n ====================================================================" -ForegroundColor Green
Write-Host "        ✅ DESPLIEGUE DE SOFTWARE COMPLETADO                         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Green
Write-Host " Instalados con éxito : $exitosos" -ForegroundColor Green
Write-Host " Con advertencias     : $fallidos" -ForegroundColor $(if ($fallidos -gt 0) { "Yellow" } else { "DarkGray" })
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

Write-Host "`n Presiona cualquier tecla para finalizar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
