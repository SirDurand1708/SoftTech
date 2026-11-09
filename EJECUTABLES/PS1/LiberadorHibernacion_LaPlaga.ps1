<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // LIBERADOR DE HIBERNACIÓN (HIBERFIL) [LA PLAGA] ⚔️
================================================================================
  Purga el archivo C:\hiberfil.sys y desactiva el problemático Inicio Rápido.
  Recupera de 16 GB a 32 GB de almacenamiento puro de forma instantánea en
  el disco C: y elimina micro-cuelgues causados por estados de suspensión corruptos.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // LIBERADOR DE MEMORIA DE HIBERNACIÓN"

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // LIBERADOR DE HIBERNACIÓN (HIBERFIL) ⚔️       ║
║             Recuperación Inmediata de 16 a 32 GB en la Unidad C:             ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Obtener-EstadoHiberfil {
    $rutaHiber = "C:\hiberfil.sys"
    $existe = Test-Path -LiteralPath $rutaHiber
    $tamGB = 0
    if ($existe) {
        try {
            $f = Get-Item -LiteralPath $rutaHiber -Force -ErrorAction SilentlyContinue
            if ($f) {
                $tamGB = [math]::Round($f.Length / 1GB, 2)
            }
        } catch {}
    }

    $diskC = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
    $libreGB = if ($diskC) { [math]::Round($diskC.FreeSpace / 1GB, 2) } else { 0 }

    return [PSCustomObject]@{
        ExisteArchivo = $existe
        TamanoGB      = $tamGB
        EspacioLibreC = $libreGB
    }
}

do {
    Mostrar-Banner
    $estado = Obtener-EstadoHiberfil
    Write-Host "  ╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor DarkCyan
    Write-Host "  ║               DIAGNÓSTICO DEL ARCHIVO HIBERFIL.SYS             ║" -ForegroundColor DarkCyan
    Write-Host "  ╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor DarkCyan
    Write-Host "    Estado de Hibernación : " -NoNewline
    if ($estado.ExisteArchivo) {
        Write-Host "ACTIVA (Consumiendo espacio en disco)" -ForegroundColor Yellow
        Write-Host "    Espacio Ocupado       : $($estado.TamanoGB) GB" -ForegroundColor Red
    } else {
        Write-Host "DESACTIVADA (Espacio liberado al 100%)" -ForegroundColor Green
        Write-Host "    Espacio Ocupado       : 0 GB (Cero desperdicio)" -ForegroundColor Green
    }
    Write-Host "    Espacio Libre en C:   : $($estado.EspacioLibreC) GB Disponibles" -ForegroundColor White
    Write-Host "  ──────────────────────────────────────────────────────────────────`n" -ForegroundColor DarkGray

    Write-Host "  [1] ⚡ DESACTIVAR HIBERNACIÓN COMPLETAMENTE (powercfg -h off)" -ForegroundColor Green
    Write-Host "      -> Recupera 16 a 32 GB de inmediato y anula cuelgues de Fast Startup." -ForegroundColor Gray
    Write-Host "  [2] 📉 MODO REDUCIDO (powercfg -h /type reduced)" -ForegroundColor Cyan
    Write-Host "      -> Conserva Inicio Rápido pero reduce el archivo al 20% de la RAM." -ForegroundColor Gray
    Write-Host "  [3] 🔄 RESTAURAR HIBERNACIÓN COMPLETA (powercfg -h on)" -ForegroundColor Yellow
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-3]"

    switch ($opcion) {
        "1" {
            Mostrar-Banner
            Write-Host "  [*] Desactivando hibernación y destruyendo hiberfil.sys..." -ForegroundColor Cyan
            $p = Start-Process -FilePath "powercfg.exe" -ArgumentList "-h off" -Wait -PassThru -NoNewWindow
            Start-Sleep -Seconds 1

            $nuevo = Obtener-EstadoHiberfil
            $recuperado = [math]::Round($nuevo.EspacioLibreC - $estado.EspacioLibreC, 2)
            Write-Host "`n  [✓] ¡Hibernación desactivada exitosamente!" -ForegroundColor Green
            Write-Host "      Espacio libre antes : $($estado.EspacioLibreC) GB" -ForegroundColor Gray
            Write-Host "      Espacio libre ahora  : $($nuevo.EspacioLibreC) GB" -ForegroundColor Yellow
            if ($recuperado -gt 0) {
                Write-Host "      ¡Se han liberado $recuperado GB reales en C:!" -ForegroundColor Green
            }
            Pause
        }

        "2" {
            Mostrar-Banner
            Write-Host "  [*] Configurando hibernación en modo reducido..." -ForegroundColor Cyan
            Start-Process -FilePath "powercfg.exe" -ArgumentList "-h on" -Wait -NoNewWindow
            Start-Process -FilePath "powercfg.exe" -ArgumentList "-h /type reduced" -Wait -NoNewWindow
            Start-Sleep -Seconds 1

            $nuevo = Obtener-EstadoHiberfil
            Write-Host "`n  [✓] Modo reducido activado. Nuevo tamaño: $($nuevo.TamanoGB) GB." -ForegroundColor Green
            Pause
        }

        "3" {
            Mostrar-Banner
            Write-Host "  [*] Reactivando hibernación en modo completo..." -ForegroundColor Cyan
            Start-Process -FilePath "powercfg.exe" -ArgumentList "-h on" -Wait -NoNewWindow
            Start-Process -FilePath "powercfg.exe" -ArgumentList "-h /type full" -Wait -NoNewWindow
            Start-Sleep -Seconds 1

            $nuevo = Obtener-EstadoHiberfil
            Write-Host "`n  [✓] Hibernación completa restaurada ($($nuevo.TamanoGB) GB)." -ForegroundColor Yellow
            Pause
        }
    }
} while ($opcion -ne "0")
