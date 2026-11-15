# ==============================================================================
#    CENTINELA FANTASMA DE DESCARGAS - REINO DE LA PLAGA   
# ==============================================================================

param(
    [switch]$Daemon,
    [switch]$UnaVez,
    [switch]$Instalar,
    [switch]$Desinstalar
)

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "   PURIFICADOR Y CENTINELA DE DESCARGAS - LA PLAGA   "
Clear-Host

# 1. Obtencion certera de la carpeta Descargas (incluso si fue redirigida)
$CarpetaDescargas = $null
try {
    $shellApp = New-Object -ComObject Shell.Application
    $CarpetaDescargas = $shellApp.Namespace('shell:Downloads').Self.Path
} catch {}

if (-not $CarpetaDescargas -or -not (Test-Path -LiteralPath $CarpetaDescargas)) {
    $CarpetaDescargas = Join-Path $HOME "Downloads"
}

if (-not (Test-Path -LiteralPath $CarpetaDescargas)) {
    Write-Host "  Error: No se localizo la carpeta de Descargas del usuario." -ForegroundColor Red
    exit
}

# 2. Extensiones provisionales a ignorar durante descargas activas
$global:ExtensionesIgnoradas = @(
    ".tmp", ".crdownload", ".part", ".download", ".opdownload", 
    ".partial", ".!ut", ".torrent"
)

# 3. Funcion de Normalizacion y Renombrado
function global:Normalizar-NombreArchivo {
    param (
        [Parameter(Mandatory=$true)][System.IO.FileInfo]$Archivo
    )

    if ($global:ExtensionesIgnoradas -contains $Archivo.Extension.ToLower()) { return }
    if ($Archivo.Attributes -band [System.IO.FileAttributes]::Hidden) { return }

    $directorio = $Archivo.DirectoryName
    $extension  = $Archivo.Extension.ToLower()
    $nombrePuro = [System.IO.Path]::GetFileNameWithoutExtension($Archivo.Name)

    # Limpieza de inmundicias y normalizacion
    $limpio = $nombrePuro -replace '%20', ' '
    $limpio = $limpio -replace '[_]+', ' '
    $limpio = $limpio -replace '\s*\(\d+\)$', ''
    $limpio = $limpio -replace '[^\w\s\.-]', ''
    $limpio = $limpio.Trim() -replace '\s+', '-'

    if (-not $limpio) {
        $limpio = "Descarga"
    }

    # Inyeccion cronologica ISO (AAAA-MM-DD)
    $fechaPrefijo = $Archivo.LastWriteTime.ToString("yyyy-MM-dd")
    if ($limpio -notmatch '^\d{4}-\d{2}-\d{2}') {
        $nombreFinal = "$fechaPrefijo-$limpio$extension"
    } else {
        $nombreFinal = "$limpio$extension"
    }

    if ($Archivo.Name -ieq $nombreFinal) { return }

    # Control de colisiones
    $destino = Join-Path $directorio $nombreFinal
    $contador = 1
    $baseSinExt = [System.IO.Path]::GetFileNameWithoutExtension($nombreFinal)

    while (Test-Path -LiteralPath $destino) {
        $nombreFinal = "$baseSinExt-$contador$extension"
        $destino = Join-Path $directorio $nombreFinal
        $contador++
    }

    # Asestar el golpe de renombre
    $reintentos = 6
    while ($reintentos -gt 0) {
        try {
            Rename-Item -LiteralPath $Archivo.FullName -NewName $nombreFinal -ErrorAction Stop
            Write-Host "  [ORGANIZADO]: $($Archivo.Name) -> $nombreFinal" -ForegroundColor Green
            break
        } catch {
            Start-Sleep -Milliseconds 600
            $reintentos--
        }
    }
}

# 4. Funcion de Rastreo de Instalaciones Activas del Centinela
function Buscar-InstalacionesCentinela {
    $hallazgos = [System.Collections.Generic.List[PSCustomObject]]::new()

    # A. Procesos en Memoria (distintos al proceso actual)
    $procs = Get-Process -ErrorAction SilentlyContinue | Where-Object {
        ($_.ProcessName -match "Purificador_Descargas" -or $_.Name -match "Purificador_Descargas") -and $_.Id -ne $PID
    }
    foreach ($p in $procs) {
        $hallazgos.Add([PSCustomObject]@{
            Tipo    = "Proceso en Memoria Activo"
            Detalle = "PID: $($p.Id) ($($p.ProcessName))"
            Target  = $p
            Accion  = "MatarProceso"
        })
    }

    # B. Auto-arranque en Registro (HKCU)
    $regHKCU = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
    $propHKCU = Get-ItemProperty -Path $regHKCU -ErrorAction SilentlyContinue
    if ($propHKCU) {
        $propHKCU.PSObject.Properties | Where-Object { 
            ($_.Name -match "Purificador|CentinelaDescargas|DescargasWatcher") -or 
            ($_.Value -and $_.Value.ToString() -match "Purificador_Descargas")
        } | ForEach-Object {
            $hallazgos.Add([PSCustomObject]@{
                Tipo    = "Registro Auto-Arranque (HKCU)"
                Detalle = "$regHKCU -> $($_.Name)"
                Target  = @{ Path = $regHKCU; Name = $_.Name }
                Accion  = "BorrarRegistro"
            })
        }
    }

    # C. Auto-arranque en Registro (HKLM)
    $regHKLM = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
    $propHKLM = Get-ItemProperty -Path $regHKLM -ErrorAction SilentlyContinue
    if ($propHKLM) {
        $propHKLM.PSObject.Properties | Where-Object { 
            ($_.Name -match "Purificador|CentinelaDescargas|DescargasWatcher") -or 
            ($_.Value -and $_.Value.ToString() -match "Purificador_Descargas")
        } | ForEach-Object {
            $hallazgos.Add([PSCustomObject]@{
                Tipo    = "Registro Auto-Arranque (HKLM)"
                Detalle = "$regHKLM -> $($_.Name)"
                Target  = @{ Path = $regHKLM; Name = $_.Name }
                Accion  = "BorrarRegistro"
            })
        }
    }

    # D. Carpeta de Inicio de Usuario (Startup)
    $startupUser = [Environment]::GetFolderPath('Startup')
    if (Test-Path -LiteralPath $startupUser) {
        Get-ChildItem -LiteralPath $startupUser -File -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -match "Purificador|Centinela.*Descarga|DescargasWatcher"
        } | ForEach-Object {
            $hallazgos.Add([PSCustomObject]@{
                Tipo    = "Acceso Directo en Inicio (Usuario)"
                Detalle = $_.FullName
                Target  = $_.FullName
                Accion  = "BorrarArchivo"
            })
        }
    }

    # E. Carpeta de Inicio Comun (CommonStartup)
    $startupCommon = [Environment]::GetFolderPath('CommonStartup')
    if (Test-Path -LiteralPath $startupCommon) {
        Get-ChildItem -LiteralPath $startupCommon -File -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -match "Purificador|Centinela.*Descarga|DescargasWatcher"
        } | ForEach-Object {
            $hallazgos.Add([PSCustomObject]@{
                Tipo    = "Acceso Directo en Inicio (Todos los Usuarios)"
                Detalle = $_.FullName
                Target  = $_.FullName
                Accion  = "BorrarArchivo"
            })
        }
    }

    # F. Tareas Programadas de Windows
    $tareas = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
        $_.TaskName -match "Purificador|Centinela.*Descarga|DescargasWatcher"
    }
    foreach ($t in $tareas) {
        $hallazgos.Add([PSCustomObject]@{
            Tipo    = "Tarea Programada de Windows"
            Detalle = "$($t.TaskPath)$($t.TaskName)"
            Target  = $t
            Accion  = "BorrarTarea"
        })
    }

    return $hallazgos
}

# 5. Funcion de Desinstalacion y Erradicacion Total
function Desinstalar-Centinela ($hallazgos) {
    Write-Host "`n  Iniciando desinstalacion y erradicacion del Centinela..." -ForegroundColor Cyan
    $eliminados = 0

    if ($hallazgos) {
        foreach ($item in $hallazgos) {
            try {
                switch ($item.Accion) {
                    "MatarProceso" {
                        Stop-Process -Id $item.Target.Id -Force -ErrorAction SilentlyContinue
                        Write-Host "  [OK] Proceso en segundo plano detenido: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                    "BorrarRegistro" {
                        Remove-ItemProperty -Path $item.Target.Path -Name $item.Target.Name -Force -ErrorAction SilentlyContinue
                        Write-Host "  [OK] Clave de auto-arranque eliminada: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                    "BorrarArchivo" {
                        Remove-Item -LiteralPath $item.Target -Force -ErrorAction SilentlyContinue
                        Write-Host "  [OK] Acceso directo de inicio purgado: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                    "BorrarTarea" {
                        Unregister-ScheduledTask -TaskName $item.Target.TaskName -Confirm:$false -ErrorAction SilentlyContinue
                        Write-Host "  [OK] Tarea programada erradicada: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                }
            } catch {
                Write-Host "  [AVISO] No se pudo remover $($item.Detalle): $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
    }

    # Purgar archivos residentes habituales en AppData / LocalApplicationData
    $localSoftTechDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
    $rutasInstaladas = @(
        (Join-Path $localSoftTechDir "Purificador_Descargas.exe"),
        "$env:APPDATA\SoftTech\Purificador_Descargas.exe",
        (Join-Path $localSoftTechDir "Purificador_Descargas_LaPlaga.ps1"),
        (Join-Path $localSoftTechDir "Centinela_Runner.vbs")
    )
    foreach ($r in $rutasInstaladas) {
        if (Test-Path -LiteralPath $r) {
            Remove-Item -LiteralPath $r -Force -ErrorAction SilentlyContinue
            Write-Host "  [OK] Binario residente eliminado: $r" -ForegroundColor Green
            $eliminados++
        }
    }

    Write-Host "   [EXITO]: Centinela completamente desinstalado de esta maquina ($eliminados rastros neutralizados)." -ForegroundColor Green
}

# 6. Funcion de Instalacion Permanente en el Cliente
function Instalar-CentinelaPermanente {
    Write-Host "`n   Instalando Centinela en este equipo (Auto-arranque silencioso con Windows)..." -ForegroundColor Yellow

    $installDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
    if (-not (Test-Path -LiteralPath $installDir)) {
        New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    }

    $scriptParent = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { Split-Path -Parent $MyInvocation.MyCommand.Definition }

    $candidatos = @(
        (Join-Path $scriptParent "..\Purificador_Descargas.exe"),
        (Join-Path $scriptParent "Purificador_Descargas.exe"),
        "$env:TEMP\SoftTech\EJECUTABLES\Purificador_Descargas.exe",
        (Join-Path $installDir "EJECUTABLES\Purificador_Descargas.exe"),
        (Join-Path $env:ProgramFiles "SoftTech\EJECUTABLES\Purificador_Descargas.exe")
    )
    $origenExe = $null
    foreach ($cand in $candidatos) {
        if ($cand -and (Test-Path -LiteralPath $cand)) {
            $origenExe = (Resolve-Path -LiteralPath $cand).Path
            break
        }
    }

    if ($origenExe -and (Test-Path -LiteralPath $origenExe)) {
        # Si existe el binario .EXE, copiarlo y registrarlo
        $destExe = Join-Path $installDir "Purificador_Descargas.exe"
        Copy-Item -LiteralPath $origenExe -Destination $destExe -Force
        
        $regKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
        Set-ItemProperty -Path $regKey -Name "PurificadorDescargas" -Value "`"$destExe`"" -Force
        
        Write-Host "  [OK] Ejecutable instalado en: $destExe" -ForegroundColor Green
        Write-Host "  [OK] Auto-arranque registrado en HKCU\Run." -ForegroundColor Green
        
        # Iniciar proceso en segundo plano de inmediato
        Start-Process -FilePath $destExe
        Write-Host "  [OK] Centinela iniciado y vigilando en segundo plano." -ForegroundColor Green
    } else {
        # Si es el script .PS1, copiarlo y generar lanzador invisible VBScript
        $selfScript = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
        if (-not $selfScript) { $selfScript = "$scriptParent\Purificador_Descargas_LaPlaga.ps1" }

        $destPs1 = Join-Path $installDir "Purificador_Descargas_LaPlaga.ps1"
        Copy-Item -LiteralPath $selfScript -Destination $destPs1 -Force
        
        $runnerVbs = Join-Path $installDir "Centinela_Runner.vbs"
        $vbsCode = "CreateObject(`"Wscript.Shell`").Run `"powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `\`"$destPs1`\`" -Daemon`", 0, False"
        [System.IO.File]::WriteAllText($runnerVbs, $vbsCode, [System.Text.Encoding]::ASCII)

        $regKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
        Set-ItemProperty -Path $regKey -Name "PurificadorDescargas" -Value "wscript.exe `"$runnerVbs`"" -Force

        Write-Host "  [OK] Script instalado en: $destPs1" -ForegroundColor Green
        Write-Host "  [OK] Lanzador invisible registrado en el auto-arranque." -ForegroundColor Green
        
        # Iniciar en segundo plano
        Start-Process wscript.exe -ArgumentList "`"$runnerVbs`""
        Write-Host "  [OK] Centinela iniciado y vigilando en segundo plano." -ForegroundColor Green
    }

    Write-Host "   Centinela activo permanentemente. Vigilara la carpeta Descargas de forma transparente." -ForegroundColor Cyan
}

# ==============================================================================
# FLUJO PRINCIPAL DE EJECUCION
# ==============================================================================

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "          PURIFICACION Y GESTION DEL CENTINELA DE DESCARGAS - ARTHAS          " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Carpeta de Descargas supervisada: $CarpetaDescargas" -ForegroundColor DarkGray
Write-Host ""

# Parametro explicito de Desinstalacion directa
if ($Desinstalar) {
    $hallazgosDirectos = Buscar-InstalacionesCentinela
    Desinstalar-Centinela $hallazgosDirectos
    exit
}

# Parametro explicito de Instalacion directa
if ($Instalar) {
    Instalar-CentinelaPermanente
    exit
}

# 1. RASTREO PREVENTIVO DE INSTALACIONES PREVIAS DEL CLIENTE
$hallazgosExistentes = Buscar-InstalacionesCentinela

if ($hallazgosExistentes.Count -gt 0 -and -not $UnaVez -and -not $Daemon) {
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "      CENTINELA PREVIAMENTE ACTIVO / CONFIGURADO EN ESTE EQUIPO" -ForegroundColor Yellow
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "Se detectaron $($hallazgosExistentes.Count) rastro(s) de configuracion en esta maquina:" -ForegroundColor White
    foreach ($h in $hallazgosExistentes) {
        Write-Host "  * [$($h.Tipo)]: $($h.Detalle)" -ForegroundColor Cyan
    }
    Write-Host ""
    
    $respQuitar = Read-Host "Deseas DESINSTALAR y QUITAR el Centinela por completo de esta computadora? (S/N)"
    if ($respQuitar -match "^[sS]") {
        Desinstalar-Centinela $hallazgosExistentes
        Write-Host ""
        $respBarrido = Read-Host "Deseas realizar un barrido unico para organizar los archivos actuales antes de salir? (S/N)"
        if ($respBarrido -notmatch "^[sS]") {
            Write-Host "   Operacion concluida. Cerrando..." -ForegroundColor Cyan
            Start-Sleep -Seconds 2
            exit
        }
    }
}

# Parametro explicito de Barrido Unico
if ($UnaVez) {
    Write-Host "  Realizando barrido unico de archivos..." -ForegroundColor Yellow
    $archivos = Get-ChildItem -LiteralPath $CarpetaDescargas -File -ErrorAction SilentlyContinue
    $total = 0
    foreach ($a in $archivos) {
        Normalizar-NombreArchivo -Archivo $a
        $total++
    }
    Write-Host "  [OK] Se auditaron $total archivos en Descargas." -ForegroundColor Green
    Write-Host "   Barrido concluido." -ForegroundColor Cyan
    exit
}

# Parametro explicito de Vigilancia en Vivo (Daemon)
if ($Daemon) {
    Write-Host "    Centinela activo y vigilando en tiempo real (Modo Daemon)..." -ForegroundColor Cyan
    $watcher = New-Object System.IO.FileSystemWatcher
    $watcher.Path = $CarpetaDescargas
    $watcher.Filter = "*.*"
    $watcher.IncludeSubdirectories = $false
    $watcher.EnableRaisingEvents = $true

    $accion = {
        $path = $Event.SourceEventArgs.FullPath
        if (Test-Path -LiteralPath $path) {
            $file = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
            if ($file -and -not $file.PSIsContainer) {
                Start-Sleep -Milliseconds 800
                Normalizar-NombreArchivo -Archivo $file
            }
        }
    }

    $createdEvent = Register-ObjectEvent $watcher 'Created' -Action $accion
    $renamedEvent = Register-ObjectEvent $watcher 'Renamed' -Action $accion

    try {
        while ($true) { Start-Sleep -Seconds 2 }
    } finally {
        Unregister-Event -SourceIdentifier $createdEvent.Name -ErrorAction SilentlyContinue
        Unregister-Event -SourceIdentifier $renamedEvent.Name -ErrorAction SilentlyContinue
        $watcher.Dispose()
    }
    exit
}

# MENU INTERACTIVO PARA EL TECNICO
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "SELECCIONA LA ACCION A REALIZAR EN ESTE EQUIPO:" -ForegroundColor Yellow
Write-Host "  [1] Barrido Unico      : Organizar y renombrar descargas actuales y salir." -ForegroundColor White
Write-Host "  [2] Centinela en Vivo  : Mantener vigilando en esta consola activa (Ctrl+C)." -ForegroundColor White
Write-Host "  [3] Instalar Permanente: Configurar para iniciar silencioso con Windows." -ForegroundColor White
Write-Host "  [4] Desinstalar Centinela: Neutralizar y borrar cualquier rastro en el equipo." -ForegroundColor White
Write-Host "  [5] Salir sin cambios." -ForegroundColor DarkGray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray

$opcion = Read-Host "Ingresa el numero de tu eleccion (1-5)"

switch ($opcion.Trim()) {
    "1" {
        Write-Host "`n  Realizando barrido unico de archivos..." -ForegroundColor Yellow
        $archivos = Get-ChildItem -LiteralPath $CarpetaDescargas -File -ErrorAction SilentlyContinue
        $total = 0
        foreach ($a in $archivos) {
            Normalizar-NombreArchivo -Archivo $a
            $total++
        }
        Write-Host "  [OK] Se auditaron $total archivos en Descargas." -ForegroundColor Green
        Write-Host "   Barrido completado." -ForegroundColor Cyan
        Read-Host "`nPresiona Enter para cerrar..."
    }
    "2" {
        Write-Host "`n  Realizando barrido inicial..." -ForegroundColor Yellow
        Get-ChildItem -LiteralPath $CarpetaDescargas -File -ErrorAction SilentlyContinue | ForEach-Object {
            Normalizar-NombreArchivo -Archivo $_
        }
        Write-Host "    Centinela en guardia activa. Presiona Ctrl + C en cualquier momento para detener." -ForegroundColor Cyan
        
        $watcher = New-Object System.IO.FileSystemWatcher
        $watcher.Path = $CarpetaDescargas
        $watcher.Filter = "*.*"
        $watcher.IncludeSubdirectories = $false
        $watcher.EnableRaisingEvents = $true

        $accion = {
            $path = $Event.SourceEventArgs.FullPath
            if (Test-Path -LiteralPath $path) {
                $file = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
                if ($file -and -not $file.PSIsContainer) {
                    Start-Sleep -Milliseconds 800
                    Normalizar-NombreArchivo -Archivo $file
                }
            }
        }

        $createdEvent = Register-ObjectEvent $watcher 'Created' -Action $accion
        $renamedEvent = Register-ObjectEvent $watcher 'Renamed' -Action $accion

        try {
            while ($true) { Start-Sleep -Seconds 2 }
        } finally {
            Unregister-Event -SourceIdentifier $createdEvent.Name -ErrorAction SilentlyContinue
            Unregister-Event -SourceIdentifier $renamedEvent.Name -ErrorAction SilentlyContinue
            $watcher.Dispose()
        }
    }
    "3" {
        Instalar-CentinelaPermanente
        Read-Host "`nPresiona Enter para cerrar..."
    }
    "4" {
        $todosLosHallazgos = Buscar-InstalacionesCentinela
        Desinstalar-Centinela $todosLosHallazgos
        Read-Host "`nPresiona Enter para cerrar..."
    }
    default {
        Write-Host "`nOperacion cancelada. El santuario permanece intacto." -ForegroundColor DarkGray
        Start-Sleep -Seconds 1
    }
}
