<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // PURIFICADOR DEL ARCHIVO HOSTS [LA PLAGA] ⚔️
================================================================================
  Defensa de Enrutamiento DNS Local y Restaurador del Archivo Hosts.
  Inspecciona C:\Windows\System32\drivers\etc\hosts, detecta secuestros de DNS
  por malware o adware, restaura la plantilla oficial limpia de Microsoft e
  inyecta bloqueo preventivo 'Escudo de la Plaga' contra dominios de telemetría.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // PURIFICADOR DEL ARCHIVO HOSTS"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // PURIFICADOR DEL ARCHIVO HOSTS ⚔️            ║
║              Saneamiento de DNS Local y Erradicación de Secuestros           ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

$hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"

function Crear-RespaldoHosts {
    if (Test-Path -LiteralPath $hostsPath) {
        $fecha = Get-Date -Format "yyyyMMdd_HHmmss"
        $backupPath = "$env:SystemRoot\System32\drivers\etc\hosts.backup_$fecha"
        Copy-Item -LiteralPath $hostsPath -Destination $backupPath -Force -ErrorAction SilentlyContinue
        Write-Host "  [✓] Respaldo preventivo creado: $backupPath" -ForegroundColor DarkGray
    }
}

function Ver-EntradasActivas {
    Write-Host "  [*] Leyendo entradas activas en $hostsPath...`n" -ForegroundColor Cyan
    if (Test-Path -LiteralPath $hostsPath) {
        $lineas = Get-Content -LiteralPath $hostsPath -Encoding utf8
        $activas = $lineas | Where-Object { $_ -match "^\s*[^#\s]" }

        if ($activas) {
            Write-Host "  ENTRADAS ACTIVAS ENCONTRADAS:" -ForegroundColor Yellow
            Write-Host "  ──────────────────────────────────────────────────────────────────" -ForegroundColor DarkGray
            foreach ($l in $activas) {
                # Alertar si redirige sitios conocidos
                $color = "Cyan"
                if ($l -match "(google|microsoft|live|windowsupdate|antivirus|bank|paypal)") {
                    $color = "Red"
                    Write-Host "  ⚠️ SOSPECHOSO: " -ForegroundColor Red -NoNewline
                } else {
                    Write-Host "     " -NoNewline
                }
                Write-Host $l -ForegroundColor $color
            }
            Write-Host "  ──────────────────────────────────────────────────────────────────" -ForegroundColor DarkGray
        } else {
            Write-Host "  [✓] El archivo hosts no contiene redirecciones activas (Está completamente limpio)." -ForegroundColor Green
        }
    } else {
        Write-Host "  [!] El archivo hosts no existe en la ruta esperada." -ForegroundColor Red
    }
}

function Restaurar-HostsLimpio {
    Write-Host "  [*] Restaurando archivo hosts a su estado original de fábrica Microsoft..." -ForegroundColor Cyan
    Crear-RespaldoHosts

    $plantillaOficial = @"
# Copyright (c) 1993-2009 Microsoft Corp.
#
# This is a sample HOSTS file used by Microsoft TCP/IP for Windows.
#
# This file contains the mappings of IP addresses to host names. Each
# entry should be kept on an individual line. The IP address should
# be placed in the first column followed by the corresponding host name.
# The IP address and the host name should be separated by at least one
# space.
#
# Additionally, comments (such as these) may be inserted on individual
# lines or following the machine name denoted by a '#' symbol.
#
# For example:
#
#      102.54.94.97     rhino.acme.com          # source server
#       38.25.63.10     x.acme.com              # x client host

# localhost name resolution is handled within DNS itself.
#	127.0.0.1       localhost
#	::1             localhost
"@

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($hostsPath, $plantillaOficial, $utf8NoBom)

    # Quitar atributos de sólo lectura si los tuviera
    Set-ItemProperty -Path $hostsPath -Name Attributes -Value "Normal" -ErrorAction SilentlyContinue

    # Flush DNS
    Start-Process -FilePath "ipconfig.exe" -ArgumentList "/flushdns" -Wait -NoNewWindow
    Write-Host "  [✓] ¡Archivo hosts purificado al 100% y caché DNS vaciada!" -ForegroundColor Green
    Write-Host "      Cero redirecciones fraudulentas activas." -ForegroundColor Yellow
}

function Inyectar-EscudoPlaga {
    Write-Host "  [*] Inyectando reglas de bloqueo 'Escudo de la Plaga'..." -ForegroundColor Cyan
    Crear-RespaldoHosts

    $reglasBloqueo = @"

# ==============================================================================
# SOFTTECH SOVEREIGN // ESCUDO DE LA PLAGA (BLOQUEO DE TELEMETRÍA Y SPYWARE)
# ==============================================================================
0.0.0.0 telemetry.microsoft.com
0.0.0.0 vortex.data.microsoft.com
0.0.0.0 settings-win.data.microsoft.com
0.0.0.0 watson.telemetry.microsoft.com
0.0.0.0 diagtrack.telemetry.microsoft.com
0.0.0.0 feedback.windows.com
0.0.0.0 oca.telemetry.microsoft.com
0.0.0.0 sqm.telemetry.microsoft.com
0.0.0.0 telemetry.urs.microsoft.com
0.0.0.0 ad.doubleclick.net
0.0.0.0 pagead2.googlesyndication.com
0.0.0.0 tracker.coinhive.com
0.0.0.0 coin-hive.com
"@

    [System.IO.File]::AppendAllText($hostsPath, $reglasBloqueo, [System.Text.Encoding]::UTF8)
    Start-Process -FilePath "ipconfig.exe" -ArgumentList "/flushdns" -Wait -NoNewWindow

    Write-Host "  [✓] Inmunización aplicada con éxito." -ForegroundColor Green
    Write-Host "      Se han silenciado los principales servidores de telemetría y minería oculta." -ForegroundColor Yellow
}

do {
    Mostrar-Banner
    Ver-EntradasActivas
    Write-Host ""
    Write-Host "  [1] ⚡ RESTAURAR HOSTS ORIGINAL DE FÁBRICA (Limpieza Total de Redirecciones)" -ForegroundColor Green
    Write-Host "  [2] 🛡️ INYECTAR ESCUDO ANTI-TELEMETRÍA (Bloquear Rastreadores y Spyware)" -ForegroundColor Cyan
    Write-Host "  [3] 🔄 VACIAR CACHÉ DE RESOLUCIÓN DNS (ipconfig /flushdns)" -ForegroundColor Yellow
    Write-Host "  [4] 📝 ABRIR ARCHIVO HOSTS EN EL BLOC DE NOTAS" -ForegroundColor Magenta
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-4]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Restaurar-HostsLimpio
            Pause
        }

        "2" {
            Mostrar-Banner
            Inyectar-EscudoPlaga
            Pause
        }

        "3" {
            Mostrar-Banner
            Write-Host "  [*] Vaciando caché de resolución DNS del sistema..." -ForegroundColor Cyan
            Start-Process -FilePath "ipconfig.exe" -ArgumentList "/flushdns" -Wait -NoNewWindow
            Write-Host "  [✓] Caché DNS purgada exitosamente." -ForegroundColor Green
            Pause
        }

        "4" {
            Start-Process notepad.exe -ArgumentList "`"$hostsPath`""
        }
    }
} while ($opcion -ne "0")
