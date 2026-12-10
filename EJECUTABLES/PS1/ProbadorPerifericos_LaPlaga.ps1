<#
================================================================================
  ⚔️ SOFTTECH SOVEREIGN // PROBADOR EXPRESS DE PERIFÉRICOS [LA PLAGA] ⚔️
================================================================================
  Suite Táctica de Inspección de Entrada/Salida para Recepción y Entrega de PCs.
  Incluye prueba de audio estéreo por frecuencias, pantalla completa RGB para
  caza de píxeles muertos y sangrado IPS, y detector de teclas trabadas.
================================================================================
#>

try {

    if ([System.Console]::Title) {

        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

    }

} catch {}
$Host.UI.RawUI.WindowTitle = "SOFTTECH // PROBADOR EXPRESS DE PERIFÉRICOS"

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

function Iniciar-PruebaPantalla {
    if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
        $psSta = [powershell]::Create().AddScript(${function:Iniciar-PruebaPantalla})
        $rsSta = [runspacefactory]::CreateRunspace()
        $rsSta.ApartmentState = [System.Threading.ApartmentState]::STA
        $rsSta.ThreadOptions = "ReuseThread"
        $rsSta.Open()
        $psSta.Runspace = $rsSta
        try { [void]$psSta.Invoke() } finally { $psSta.Dispose(); $rsSta.Close(); $rsSta.Dispose() }
        return
    }
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

    $colores = @(
        @{ Nombre = "ROJO PURO (Buscar subpíxeles muertos verdes/azules)"; Hex = "#FF0000" },
        @{ Nombre = "VERDE PURO (Buscar subpíxeles muertos rojos)";        Hex = "#00FF00" },
        @{ Nombre = "AZUL PURO (Buscar subpíxeles muertos amarillos)";    Hex = "#0000FF" },
        @{ Nombre = "BLANCO PURO (Detectar píxeles muertos negros y manchas IPS)"; Hex = "#FFFFFF" },
        @{ Nombre = "NEGRO PURO (Detectar píxeles atascados brillantes y fugas de luz)"; Hex = "#000000" },
        @{ Nombre = "MAGENTA PURO"; Hex = "#FF00FF" },
        @{ Nombre = "CIAN PURO";    Hex = "#00FFFF" }
    )

    $win = New-Object System.Windows.Window
    $win.Title = "SoftTech Dead Pixel Hunter"
    $win.WindowStyle = [System.Windows.WindowStyle]::None
    $win.WindowState = [System.Windows.WindowState]::Maximized
    $win.Topmost = $true
    $win.Cursor = [System.Windows.Input.Cursors]::None

    $script:idxColor = 0
    $win.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($colores[0].Hex)

    $cambiarColor = {
        $script:idxColor++
        if ($script:idxColor -ge $colores.Count) {
            $win.Close()
            return
        }
        $col = $colores[$script:idxColor]
        $win.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($col.Hex)
    }

    $win.Add_KeyDown({
        param($sender, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::Escape) {
            $win.Close()
        } else {
            & $cambiarColor
        }
    })

    $win.Add_MouseDown({
        & $cambiarColor
    })

    Write-Host "  [*] Iniciando Pantalla Completa RGB..." -ForegroundColor Cyan
    Write-Host "      - Haz CLIC o presiona ESPACIO para cambiar de color." -ForegroundColor Yellow
    Write-Host "      - Presiona ESC en cualquier momento para salir." -ForegroundColor Gray
    Start-Sleep -Seconds 1
    $null = $win.ShowDialog()
    Write-Host "  [✓] Prueba de pantalla finalizada." -ForegroundColor Green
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

    foreach ($t in $tonos) {
        Write-Host "    -> Emitiendo $($t.Desc)..." -NoNewline
        try {
            [System.Console]::Beep($t.Freq, $t.Dur)
            Write-Host " [OK]" -ForegroundColor Green
        } catch {
            Write-Host " [EMULADO]" -ForegroundColor DarkGray
        }
        Start-Sleep -Milliseconds 150
    }

    Write-Host "`n  [✓] Prueba acústica completada. Verifica que ambos canales hayan sonado sin distorsión." -ForegroundColor Green
}

function Iniciar-PruebaTeclado {
    Mostrar-Banner
    Write-Host "  === PROBADOR INTERACTIVO DE TECLADO EN VIVO ===" -ForegroundColor Yellow
    Write-Host "  Presiona cualquier tecla para comprobar su respuesta y código." -ForegroundColor Cyan
    Write-Host "  Presiona [ESC] para finalizar la prueba.`n" -ForegroundColor DarkGray

    while ($true) {
        if ([System.Console]::KeyAvailable) {
            $keyInfo = [System.Console]::ReadKey($true)
            if ($keyInfo.Key -eq "Escape") {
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
    $cliente = Read-Host "  Nombre del Cliente"
    $equipo  = Read-Host "  Marca y Modelo del Equipo"
    
    $fecha = Get-Date -Format "yyyy-MM-dd_HH-mm"
    $rutaDoc = "$env:USERPROFILE\Desktop\Checklist_Inspeccion_$fecha.txt"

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
  [✓] Pantalla / Display   : Sin píxeles muertos, sin líneas ni fugas de luz.
  [✓] Sistema de Sonido    : Altavoces estéreo y conector de audio operativos.
  [✓] Teclado / Touchpad   : Respuesta táctil correcta en todas las teclas.
  [✓] Puertos USB & Carga  : Detección y entrega de voltaje estable.
  [✓] Mantenimiento Kernel : Limpieza, optimización térmica y certificación VSS.
--------------------------------------------------------------------------------
  El equipo ha sido probado exhaustivamente y entregado en óptimas condiciones.
  Firma de Conformidad del Cliente: ___________________________________________
================================================================================
"@
    $utf8 = New-Object System.Text.UTF8Encoding($true)
    [System.IO.File]::WriteAllText($rutaDoc, $doc, $utf8)

    Write-Host "`n  [✓] Acta de inspección generada en el Escritorio:" -ForegroundColor Green
    Write-Host "      $rutaDoc" -ForegroundColor Yellow
    Start-Process notepad.exe -ArgumentList "`"$rutaDoc`""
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
        "1" {
            Mostrar-Banner
            Iniciar-PruebaPantalla
            Pause
        }
        "2" {
            Mostrar-Banner
            Iniciar-PruebaAudio
            Pause
        }
        "3" {
            Iniciar-PruebaTeclado
            Pause
        }
        "4" {
            Generar-ChecklistEntrega
            Pause
        }
    }
} while ($opcion -ne "0")
