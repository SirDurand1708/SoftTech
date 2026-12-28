<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // PROBADOR EXPRESS DE PERIFÉRICOS [LA PLAGA] ⚔️
================================================================================
  Suite Táctica de Inspección de Entrada/Salida para Recepción y Entrega de PCs.
  Incluye prueba de audio estéreo por frecuencias, pantalla completa RGB para
  caza de píxeles muertos y sangrado IPS, y detector de teclas trabadas.
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "SOFTTECH // PROBADOR EXPRESS DE PERIFÉRICOS"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "SOFTTECH // PROBADOR EXPRESS DE PERIFÉRICOS" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if ($isUnattended) {
    Write-Warning "[ABORTADO] ProbadorPerifericos_LaPlaga es una herramienta interactiva (pantalla/audio/teclado) y no se ejecuta en modo desatendido."
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "ProbadorPerifericos_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "UnattendedNotAllowed" }
    }
    exit 2
}

$banner = @"
╔══════════════════════════════════════════════════════════════════════════════╗
║         ⚔️  SOFTTECH SOVEREIGN // PROBADOR EXPRESS DE PERIFÉRICOS ⚔️          ║
║            Certificación de Pantalla, Audio y Teclado para Entrega           ║
╚══════════════════════════════════════════════════════════════════════════════╝
"@

function Mostrar-Banner {
    Clear-Host
    Write-Host $banner -ForegroundColor Cyan
    Write-Host ""
}

function Wait-PerfPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`n  Presiona Enter para continuar..."
    } else {
        [void](Read-Host "`n  Presiona Enter para continuar...")
    }
}

function Iniciar-PruebaPantalla {
    if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
        $psSta = $null
        $rsSta = $null
        try {
            $rsSta = [runspacefactory]::CreateRunspace()
            $rsSta.ApartmentState = [System.Threading.ApartmentState]::STA
            $rsSta.ThreadOptions = "ReuseThread"
            $rsSta.Open()
            $psSta = [powershell]::Create()
            $psSta.Runspace = $rsSta
            [void]$psSta.AddScript(${function:Iniciar-PruebaPantalla})
            [void]$psSta.Invoke()
            foreach ($infoRec in $psSta.Streams.Information) {
                Write-Host ([string]$infoRec.MessageData) -ForegroundColor Cyan
            }
            if ($psSta.Streams.Error.Count -gt 0) {
                Write-Host "  [-] Error en prueba WPF: $($psSta.Streams.Error[0].Exception.Message)" -ForegroundColor Red
            }
        } catch {
            Write-Host "  [-] No se pudo iniciar la ventana RGB: $($_.Exception.Message)" -ForegroundColor Red
        } finally {
            if ($psSta) { $psSta.Dispose() }
            if ($rsSta) { $rsSta.Close(); $rsSta.Dispose() }
        }
        return
    }

    try {
        Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase -ErrorAction Stop

        $colores = @(
            @{ Nombre = "ROJO PURO"; Hex = "#FF0000" },
            @{ Nombre = "VERDE PURO"; Hex = "#00FF00" },
            @{ Nombre = "AZUL PURO"; Hex = "#0000FF" },
            @{ Nombre = "BLANCO PURO"; Hex = "#FFFFFF" },
            @{ Nombre = "NEGRO PURO"; Hex = "#000000" },
            @{ Nombre = "MAGENTA PURO"; Hex = "#FF00FF" },
            @{ Nombre = "CIAN PURO"; Hex = "#00FFFF" }
        )

        $win = New-Object System.Windows.Window
        $win.Title = "SoftTech Dead Pixel Hunter"
        $win.WindowStyle = [System.Windows.WindowStyle]::None
        $win.WindowState = [System.Windows.WindowState]::Maximized
        $win.Topmost = $true
        $win.Cursor = [System.Windows.Input.Cursors]::None

        $script:idxColor = 0
        $brushConv = [System.Windows.Media.BrushConverter]::new()
        $win.Background = $brushConv.ConvertFromString($colores[0].Hex)

        $cambiarColor = {
            $script:idxColor++
            if ($script:idxColor -ge $colores.Count) {
                $win.Close()
                return
            }
            $win.Background = $brushConv.ConvertFromString($colores[$script:idxColor].Hex)
        }

        $win.Add_KeyDown({
            param($sender, $e)
            if ($e.Key -eq [System.Windows.Input.Key]::Escape) {
                $win.Close()
            } else {
                & $cambiarColor
            }
        })

        $win.Add_MouseDown({ & $cambiarColor })

        Write-Host "  [*] Iniciando Pantalla Completa RGB..." -ForegroundColor Cyan
        Write-Host "      - Haz CLIC o presiona ESPACIO para cambiar de color." -ForegroundColor Yellow
        Write-Host "      - Presiona ESC en cualquier momento para salir." -ForegroundColor Gray
        Start-Sleep -Milliseconds 600
        $null = $win.ShowDialog()
        Write-Host "  [✓] Prueba de pantalla finalizada." -ForegroundColor Green
    } catch {
        Write-Error "Error en interfaz WPF: $($_.Exception.Message)"
    }
}

function Iniciar-PruebaAudio {
    Write-Host "  [*] Iniciando barrido de frecuencias acústicas en altavoces..." -ForegroundColor Cyan
    Write-Host "      Asegúrate de tener el volumen del equipo a nivel medio.`n" -ForegroundColor Yellow

    $tonos = @(
        @{ Freq = 440; Dur = 400; Desc = "Tono La (440 Hz) - Medios" },
        @{ Freq = 880; Dur = 400; Desc = "Tono Agudo (880 Hz)" },
        @{ Freq = 220; Dur = 500; Desc = "Tono Grave (220 Hz) - Graves" },
        @{ Freq = 1200; Dur = 300; Desc = "Tono Alto (1.2 kHz) - Tweeter" }
    )

    $okBeeps = 0
    foreach ($t in $tonos) {
        Write-Host "    -> Emitiendo $($t.Desc)..." -NoNewline
        try {
            [System.Console]::Beep($t.Freq, $t.Dur)
            $okBeeps++
            Write-Host " [OK]" -ForegroundColor Green
        } catch {
            Write-Host " [NO DISPONIBLE]" -ForegroundColor DarkYellow
        }
        Start-Sleep -Milliseconds 150
    }

    if ($okBeeps -gt 0) {
        Write-Host "`n  [✓] Prueba acústica completada ($okBeeps/$($tonos.Count) tonos emitidos)." -ForegroundColor Green
    } else {
        Write-Host "`n  [!] Ningún tono pudo emitirse en esta consola/dispositivo de audio." -ForegroundColor Yellow
    }
}

function Iniciar-PruebaTeclado {
    Mostrar-Banner
    if ([Console]::IsInputRedirected) {
        Write-Host "  [!] La entrada de consola está redirigida; la prueba interactiva de teclado requiere una consola real." -ForegroundColor Yellow
        return
    }

    Write-Host "  === PROBADOR INTERACTIVO DE TECLADO EN VIVO ===" -ForegroundColor Yellow
    Write-Host "  Presiona cualquier tecla para comprobar su respuesta y código." -ForegroundColor Cyan
    Write-Host "  Presiona [ESC] para finalizar la prueba.`n" -ForegroundColor DarkGray

    while ($true) {
        if ([System.Console]::KeyAvailable) {
            $keyInfo = [System.Console]::ReadKey($true)
            if ($keyInfo.Key -eq [System.ConsoleKey]::Escape) {
                Write-Host "`n  [✓] Prueba de teclado finalizada por el técnico." -ForegroundColor Green
                break
            }
            $caracter = if ($keyInfo.KeyChar -ge 32) { "'$($keyInfo.KeyChar)'" } else { "[Control]" }
            Write-Host "  Tecla Detectada: " -NoNewline
            Write-Host "$($keyInfo.Key.ToString().PadRight(15))" -ForegroundColor Green -NoNewline
            Write-Host " | Carácter: $caracter | Código Virtual: $([int]$keyInfo.Key)" -ForegroundColor Gray
        }
        Start-Sleep -Milliseconds 20
    }
}

function Generar-ChecklistEntrega {
    Mostrar-Banner
    $cliente = Read-Host "  Nombre del Cliente (Default: Cliente Particular)"
    if ([string]::IsNullOrWhiteSpace($cliente)) { $cliente = "Cliente Particular" }
    $equipo = Read-Host "  Marca y Modelo del Equipo (Default: Equipo Revisado)"
    if ([string]::IsNullOrWhiteSpace($equipo)) { $equipo = "Equipo Revisado" }

    $okPantalla = Read-Host "  ¿Pantalla / Display aprobó la inspección? (S/N, Default: S)"
    $okAudio    = Read-Host "  ¿Sistema de Sonido aprobó la inspección? (S/N, Default: S)"
    $okTeclado  = Read-Host "  ¿Teclado / Touchpad aprobó la inspección? (S/N, Default: S)"
    $okUsb      = Read-Host "  ¿Puertos USB y Carga aprobaron la inspección? (S/N, Default: S)"
    $okKernel   = Read-Host "  ¿Mantenimiento Kernel completado? (S/N, Default: S)"

    $fmtItem = { param($ans) if ([string]::IsNullOrWhiteSpace($ans) -or $ans.Trim() -match '^(?i)(?:s|si|sí|y|yes)$') { "[✓]" } else { "[PENDIENTE/REVISAR]" } }

    $desktopDir = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
        Get-SoftTechFolder -Name "Desktop"
    } else {
        [Environment]::GetFolderPath("Desktop")
    }
    $fecha = Get-Date -Format "yyyy-MM-dd_HH-mm"
    $rutaDoc = Join-Path $desktopDir "Checklist_Inspeccion_$fecha.txt"

    $doc = @"
================================================================================
  SOFTTECH SOVEREIGN // ACTA DE INSPECCIÓN Y CERTIFICACIÓN DE HARDWARE
================================================================================
  Cliente        : $cliente
  Equipo         : $equipo
  Fecha / Hora   : $(Get-Date -Format "dd/MM/yyyy HH:mm:ss")
  Técnico Resp.  : SoftTech Tactical Engine
--------------------------------------------------------------------------------
  CHECKLIST DE INTEGRIDAD OPERATIVA:
  $(& $fmtItem $okPantalla) Pantalla / Display   : Inspección de píxeles, líneas y fugas de luz.
  $(& $fmtItem $okAudio) Sistema de Sonido    : Altavoces estéreo y conector de audio.
  $(& $fmtItem $okTeclado) Teclado / Touchpad   : Respuesta táctil de teclas.
  $(& $fmtItem $okUsb) Puertos USB & Carga  : Detección y entrega de voltaje estable.
  $(& $fmtItem $okKernel) Mantenimiento Kernel : Limpieza, optimización térmica y respaldo.
--------------------------------------------------------------------------------
  Firma de Conformidad del Cliente: ___________________________________________
================================================================================
"@
    $utf8 = New-Object System.Text.UTF8Encoding($true)
    [System.IO.File]::WriteAllText($rutaDoc, $doc, $utf8)

    Write-Host "`n  [✓] Acta de inspección generada en el Escritorio:" -ForegroundColor Green
    Write-Host "      $rutaDoc" -ForegroundColor Yellow
    $notepadExe = Join-Path $env:SystemRoot "System32\notepad.exe"
    Start-Process -FilePath $notepadExe -ArgumentList "`"$rutaDoc`""
}

do {
    Mostrar-Banner
    Write-Host "  [1] 🖥️ PROBADOR DE PANTALLA & PÍXELES MUERTOS (RGB Fullscreen)" -ForegroundColor Cyan
    Write-Host "  [2] 🎵 PROBADOR DE ALTAVOCES Y FRECUENCIAS DE AUDIO (Beep Test)" -ForegroundColor Green
    Write-Host "  [3] ⌨️ PROBADOR EN VIVO DE TECLADO (Detector de Teclas Trabadas)" -ForegroundColor Yellow
    Write-Host "  [4] 📋 GENERAR ACTA DE INSPECCIÓN Y ENTREGA FORMAL (.txt)" -ForegroundColor Magenta
    Write-Host "  [0] 🚪 Regresar a la Consola Principal" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Selecciona un edicto [0-4]"

    switch ($opcion) {
        "1" { Mostrar-Banner; Iniciar-PruebaPantalla; Wait-PerfPause }
        "2" { Mostrar-Banner; Iniciar-PruebaAudio; Wait-PerfPause }
        "3" { Iniciar-PruebaTeclado; Wait-PerfPause }
        "4" { Generar-ChecklistEntrega; Wait-PerfPause }
    }
} while ($opcion -ne "0" -and -not [string]::IsNullOrEmpty($opcion))

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "ProbadorPerifericos_LaPlaga" -ExitCode 0 -Status "OK" -Data @{}
}
exit 0
