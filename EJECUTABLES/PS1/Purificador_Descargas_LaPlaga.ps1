# ==============================================================================
#    CENTINELA FANTASMA DE DESCARGAS - REINO DE LA PLAGA
# ==============================================================================

param(
    [switch]$Daemon,
    [switch]$UnaVez,
    [switch]$Instalar,
    [switch]$Desinstalar
)

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "PURIFICADOR Y CENTINELA DE DESCARGAS - LA PLAGA"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "PURIFICADOR Y CENTINELA DE DESCARGAS - LA PLAGA" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if (-not $isUnattended -and -not $Daemon) { Clear-Host }

function Wait-PurificadorPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`nPresiona Enter para cerrar..."
    } elseif (-not $isUnattended) {
        [void](Read-Host "`nPresiona Enter para cerrar...")
    }
}

# 1. Obtencion certera de la carpeta Descargas vía SoftTech.Common (sin fuga COM)
$CarpetaDescargas = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
    Get-SoftTechFolder -Name "Downloads"
} else {
    Join-Path $env:USERPROFILE "Downloads"
}

if (-not $CarpetaDescargas -or -not (Test-Path -LiteralPath $CarpetaDescargas)) {
    $CarpetaDescargas = Join-Path $env:USERPROFILE "Downloads"
}

if (-not (Test-Path -LiteralPath $CarpetaDescargas)) {
    Write-Host "  Error: No se localizo la carpeta de Descargas del usuario." -ForegroundColor Red
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode 1 -Status "ERROR" -Data @{ reason = "DownloadsNotFound" }
    }
    exit 1
}

# 2. Extensiones provisionales a ignorar durante descargas activas
$ExtensionesIgnoradas = @(
    ".tmp", ".crdownload", ".part", ".download", ".opdownload",
    ".partial", ".!ut", ".torrent"
)

# 3. Funcion de Normalizacion y Renombrado (reutilizable y sin fugas globales)
$NormalizarScriptBlock = {
    param(
        [Parameter(Mandatory = $true)][System.IO.FileInfo]$Archivo,
        [string[]]$IgnoredExts = @(".tmp", ".crdownload", ".part", ".download", ".opdownload", ".partial", ".!ut", ".torrent")
    )

    if (-not (Test-Path -LiteralPath $Archivo.FullName)) { return $false }
    if ($IgnoredExts -contains $Archivo.Extension.ToLowerInvariant()) { return $false }
    if (($Archivo.Attributes -band [System.IO.FileAttributes]::Hidden) -ne 0) { return $false }

    $directorio = $Archivo.DirectoryName
    $extension  = $Archivo.Extension.ToLowerInvariant()
    $nombrePuro = [System.IO.Path]::GetFileNameWithoutExtension($Archivo.Name)

    $limpio = $nombrePuro -replace '%20', ' '
    $limpio = $limpio -replace '[_]+', ' '
    $limpio = $limpio -replace '\s*\(\d+\)$', ''
    $limpio = $limpio -replace '[^\w\s\.-]', ''
    $limpio = $limpio.Trim() -replace '\s+', '-'

    if (-not $limpio) { $limpio = "Descarga" }

    $fechaPrefijo = $Archivo.LastWriteTime.ToString("yyyy-MM-dd")
    $nombreFinal = if ($limpio -notmatch '^\d{4}-\d{2}-\d{2}') {
        "$fechaPrefijo-$limpio$extension"
    } else {
        "$limpio$extension"
    }

    if ($Archivo.Name -ieq $nombreFinal) { return $false }

    $destino = Join-Path $directorio $nombreFinal
    $contador = 1
    $baseSinExt = [System.IO.Path]::GetFileNameWithoutExtension($nombreFinal)

    while ((Test-Path -LiteralPath $destino) -and $contador -le 999) {
        $nombreFinal = "$baseSinExt-$contador$extension"
        $destino = Join-Path $directorio $nombreFinal
        $contador++
    }
    if (Test-Path -LiteralPath $destino) {
        Write-Host "  [AVISO]: Demasiadas colisiones para '$($Archivo.Name)' (limite 999)." -ForegroundColor DarkYellow
        return $false
    }

    $reintentos = 6
    $renombrado = $false
    while ($reintentos -gt 0) {
        if (-not (Test-Path -LiteralPath $Archivo.FullName)) { return $false }
        try {
            Rename-Item -LiteralPath $Archivo.FullName -NewName $nombreFinal -ErrorAction Stop
            Write-Host "  [ORGANIZADO]: $($Archivo.Name) -> $nombreFinal" -ForegroundColor Green
            $renombrado = $true
            break
        } catch {
            Start-Sleep -Milliseconds 600
            $reintentos--
        }
    }
    if (-not $renombrado) {
        Write-Host "  [AVISO]: No se pudo renombrar '$($Archivo.Name)' tras 6 intentos (archivo en uso)." -ForegroundColor DarkYellow
    }
    return $renombrado
}

function Invoke-NormalizarArchivo {
    param([Parameter(Mandatory = $true)][System.IO.FileInfo]$Archivo)
    return (& $NormalizarScriptBlock -Archivo $Archivo -IgnoredExts $ExtensionesIgnoradas)
}

function Start-DownloadsWatcher {
    $watcher = New-Object System.IO.FileSystemWatcher
    $watcher.Path = $CarpetaDescargas
    $watcher.Filter = "*.*"
    $watcher.IncludeSubdirectories = $false
    $watcher.EnableRaisingEvents = $true

    $msgData = @{
        Exts      = $ExtensionesIgnoradas
        Normalize = $NormalizarScriptBlock
    }

    $accion = {
        $path = $Event.SourceEventArgs.FullPath
        if (Test-Path -LiteralPath $path) {
            $file = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
            if ($file -and -not $file.PSIsContainer) {
                Start-Sleep -Milliseconds 800
                [void](& $Event.MessageData.Normalize -Archivo $file -IgnoredExts $Event.MessageData.Exts)
            }
        }
    }

    $createdEvent = $null
    $renamedEvent = $null
    try {
        $createdEvent = Register-ObjectEvent -InputObject $watcher -EventName 'Created' -Action $accion -MessageData $msgData
        $renamedEvent = Register-ObjectEvent -InputObject $watcher -EventName 'Renamed' -Action $accion -MessageData $msgData
        while ($true) { Start-Sleep -Seconds 2 }
    } finally {
        if ($createdEvent) {
            Unregister-Event -SourceIdentifier $createdEvent.Name -ErrorAction SilentlyContinue
            Remove-Job -Id $createdEvent.Id -Force -ErrorAction SilentlyContinue
        }
        if ($renamedEvent) {
            Unregister-Event -SourceIdentifier $renamedEvent.Name -ErrorAction SilentlyContinue
            Remove-Job -Id $renamedEvent.Id -Force -ErrorAction SilentlyContinue
        }
        $watcher.Dispose()
    }
}

# 4. Funcion de Rastreo de Instalaciones Activas del Centinela
function Buscar-InstalacionesCentinela {
    $hallazgos = [System.Collections.Generic.List[PSCustomObject]]::new()

    $procs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        ($_.ProcessName -match "Purificador_Descargas" -or $_.Name -match "Purificador_Descargas") -and $_.Id -ne $PID
    })
    foreach ($p in $procs) {
        $hallazgos.Add([PSCustomObject]@{
            Tipo    = "Proceso en Memoria Activo"
            Detalle = "PID: $($p.Id) ($($p.ProcessName))"
            Target  = $p
            Accion  = "MatarProceso"
        })
    }

    # Detectar tambien daemons ejecutados mediante powershell.exe / pwsh.exe
    $psDaemons = @(Get-CimInstance -ClassName Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -Property ProcessId, Name, CommandLine -ErrorAction SilentlyContinue |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'Purificador_Descargas_LaPlaga\.ps1' })
    foreach ($dp in $psDaemons) {
        $procObj = Get-Process -Id $dp.ProcessId -ErrorAction SilentlyContinue
        if ($procObj) {
            $hallazgos.Add([PSCustomObject]@{
                Tipo    = "Proceso Script Daemon Activo"
                Detalle = "PID: $($dp.ProcessId) ($($dp.Name))"
                Target  = $procObj
                Accion  = "MatarProceso"
            })
        }
    }

    foreach ($regInfo in @(
        @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"; Label = "Registro Auto-Arranque (HKCU)" },
        @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"; Label = "Registro Auto-Arranque (HKLM)" }
    )) {
        $propReg = Get-ItemProperty -Path $regInfo.Path -ErrorAction SilentlyContinue
        if ($propReg) {
            $propReg.PSObject.Properties | Where-Object {
                $_.Name -notmatch '^(PSPath|PSParentPath|PSChildName|PSDrive|PSProvider)$' -and (
                    ($_.Name -match "Purificador|CentinelaDescargas|DescargasWatcher") -or
                    ($_.Value -and $_.Value.ToString() -match "Purificador_Descargas")
                )
            } | ForEach-Object {
                $hallazgos.Add([PSCustomObject]@{
                    Tipo    = $regInfo.Label
                    Detalle = "$($regInfo.Path) -> $($_.Name)"
                    Target  = @{ Path = $regInfo.Path; Name = $_.Name }
                    Accion  = "BorrarRegistro"
                })
            }
        }
    }

    foreach ($stInfo in @(
        @{ Dir = [Environment]::GetFolderPath('Startup'); Label = "Acceso Directo en Inicio (Usuario)" },
        @{ Dir = [Environment]::GetFolderPath('CommonStartup'); Label = "Acceso Directo en Inicio (Todos los Usuarios)" }
    )) {
        if ($stInfo.Dir -and (Test-Path -LiteralPath $stInfo.Dir)) {
            Get-ChildItem -LiteralPath $stInfo.Dir -File -ErrorAction SilentlyContinue | Where-Object {
                $_.Name -match "Purificador|Centinela.*Descarga|DescargasWatcher"
            } | ForEach-Object {
                $hallazgos.Add([PSCustomObject]@{
                    Tipo    = $stInfo.Label
                    Detalle = $_.FullName
                    Target  = $_.FullName
                    Accion  = "BorrarArchivo"
                })
            }
        }
    }

    $tareas = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
        $_.TaskName -match "Purificador|Centinela.*Descarga|DescargasWatcher"
    })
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

# 5. Funcion de Desinstalacion y Erradicacion Total (conteo honesto)
function Desinstalar-Centinela ($hallazgos) {
    Write-Host "`n  Iniciando desinstalacion y erradicacion del Centinela..." -ForegroundColor Cyan
    $eliminados = 0
    $fallidos = 0

    if ($hallazgos) {
        foreach ($item in $hallazgos) {
            try {
                switch ($item.Accion) {
                    "MatarProceso" {
                        Stop-Process -Id $item.Target.Id -Force -ErrorAction Stop
                        Write-Host "  [OK] Proceso en segundo plano detenido: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                    "BorrarRegistro" {
                        Remove-ItemProperty -Path $item.Target.Path -Name $item.Target.Name -Force -ErrorAction Stop
                        Write-Host "  [OK] Clave de auto-arranque eliminada: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                    "BorrarArchivo" {
                        Remove-Item -LiteralPath $item.Target -Force -ErrorAction Stop
                        Write-Host "  [OK] Acceso directo de inicio purgado: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                    "BorrarTarea" {
                        Unregister-ScheduledTask -TaskName $item.Target.TaskName -TaskPath $item.Target.TaskPath -Confirm:$false -ErrorAction Stop
                        Write-Host "  [OK] Tarea programada erradicada: $($item.Detalle)" -ForegroundColor Green
                        $eliminados++
                    }
                }
            } catch {
                $fallidos++
                Write-Host "  [ERROR] No se pudo remover $($item.Detalle): $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }

    $localSoftTechDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
    $rutasInstaladas = @(
        (Join-Path $localSoftTechDir "Purificador_Descargas.exe"),
        (Join-Path $env:APPDATA "SoftTech\Purificador_Descargas.exe"),
        (Join-Path $localSoftTechDir "Purificador_Descargas_LaPlaga.ps1"),
        (Join-Path $localSoftTechDir "Centinela_Runner.vbs")
    )
    foreach ($r in $rutasInstaladas) {
        if (Test-Path -LiteralPath $r) {
            try {
                Remove-Item -LiteralPath $r -Force -ErrorAction Stop
                Write-Host "  [OK] Binario residente eliminado: $r" -ForegroundColor Green
                $eliminados++
            } catch {
                $fallidos++
                Write-Host "  [ERROR] No se pudo eliminar '$r': $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }

    if ($fallidos -eq 0) {
        Write-Host "   [EXITO]: Centinela desinstalado ($eliminados eliminados, $fallidos fallidos)." -ForegroundColor Green
    } else {
        Write-Host "   [AVISO]: Desinstalacion incompleta ($eliminados eliminados, $fallidos fallidos)." -ForegroundColor Yellow
    }
    return [PSCustomObject]@{ Deleted = $eliminados; Failed = $fallidos }
}

# 6. Funcion de Instalacion Permanente en el Cliente (rutas completas + VBS escapado)
function Instalar-CentinelaPermanente {
    Write-Host "`n   Instalando Centinela en este equipo (Auto-arranque silencioso con Windows)..." -ForegroundColor Yellow

    $installDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
    if (-not (Test-Path -LiteralPath $installDir)) {
        New-Item -ItemType Directory -Path $installDir -Force -ErrorAction Stop | Out-Null
    }

    $scriptParent = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }

    $candidatos = @()
    if ($scriptParent) {
        $candidatos += (Join-Path $scriptParent "..\Purificador_Descargas.exe")
        $candidatos += (Join-Path $scriptParent "Purificador_Descargas.exe")
    }
    $candidatos += @(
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

    $regKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
    if ($origenExe -and (Test-Path -LiteralPath $origenExe)) {
        $destExe = Join-Path $installDir "Purificador_Descargas.exe"
        Copy-Item -LiteralPath $origenExe -Destination $destExe -Force -ErrorAction Stop
        Set-ItemProperty -Path $regKey -Name "PurificadorDescargas" -Value "`"$destExe`"" -Force -ErrorAction Stop
        Write-Host "  [OK] Ejecutable instalado en: $destExe" -ForegroundColor Green
        Write-Host "  [OK] Auto-arranque registrado en HKCU\Run." -ForegroundColor Green
        Start-Process -FilePath $destExe
        Write-Host "  [OK] Centinela iniciado en segundo plano." -ForegroundColor Green
    } else {
        $selfScript = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        if (-not $selfScript) { $selfScript = Join-Path $scriptParent "Purificador_Descargas_LaPlaga.ps1" }

        $destPs1 = Join-Path $installDir "Purificador_Descargas_LaPlaga.ps1"
        if ($selfScript -ine $destPs1) {
            Copy-Item -LiteralPath $selfScript -Destination $destPs1 -Force -ErrorAction Stop
        }

        $psExeFull = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        $wscriptExeFull = Join-Path $env:SystemRoot "System32\wscript.exe"
        $vbsPs1 = $destPs1.Replace('"', '""')
        $vbsPsExe = $psExeFull.Replace('"', '""')
        $runnerVbs = Join-Path $installDir "Centinela_Runner.vbs"
        $vbsCode = "CreateObject(`"WScript.Shell`").Run `"`"`"$vbsPsExe`"`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"`"$vbsPs1`"`" -Daemon`", 0, False"
        # UTF-16 LE con BOM para preservar rutas con acentos/Unicode en wscript.exe
        [System.IO.File]::WriteAllText($runnerVbs, $vbsCode, [System.Text.Encoding]::Unicode)

        Set-ItemProperty -Path $regKey -Name "PurificadorDescargas" -Value "`"$wscriptExeFull`" `"$runnerVbs`"" -Force -ErrorAction Stop

        Write-Host "  [OK] Script instalado en: $destPs1" -ForegroundColor Green
        Write-Host "  [OK] Lanzador invisible registrado en el auto-arranque." -ForegroundColor Green
        Start-Process -FilePath $wscriptExeFull -ArgumentList "`"$runnerVbs`""
        Write-Host "  [OK] Centinela iniciado en segundo plano." -ForegroundColor Green
    }
}

# ==============================================================================
# FLUJO PRINCIPAL DE EJECUCION
# ==============================================================================

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "          PURIFICACION Y GESTION DEL CENTINELA DE DESCARGAS - ARTHAS          " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Carpeta de Descargas supervisada: $CarpetaDescargas" -ForegroundColor DarkGray
Write-Host ""

if ($Desinstalar) {
    $hallazgosDirectos = Buscar-InstalacionesCentinela
    $resDes = Desinstalar-Centinela $hallazgosDirectos
    $rc = if ($resDes.Failed -eq 0) { 0 } else { 1 }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode $rc -Status $(if ($rc -eq 0) { "OK" } else { "ERROR" }) -Data @{ deleted = $resDes.Deleted; failed = $resDes.Failed }
    }
    exit $rc
}

if ($Instalar) {
    try {
        Instalar-CentinelaPermanente
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode 0 -Status "OK" -Data @{ installed = $true }
        }
        exit 0
    } catch {
        Write-Host "  [ERROR] No se pudo instalar el Centinela: $($_.Exception.Message)" -ForegroundColor Red
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode 1 -Status "ERROR" -Data @{ error = $_.Exception.Message }
        }
        exit 1
    }
}

if ($UnaVez) {
    Write-Host "  Realizando barrido unico de archivos..." -ForegroundColor Yellow
    $archivos = @(Get-ChildItem -LiteralPath $CarpetaDescargas -File -ErrorAction SilentlyContinue)
    $renombrados = 0
    foreach ($a in $archivos) {
        if (Invoke-NormalizarArchivo -Archivo $a) { $renombrados++ }
    }
    Write-Host "  [OK] Se auditaron $($archivos.Count) archivos ($renombrados organizados)." -ForegroundColor Green
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode 0 -Status "OK" -Data @{ audited = $archivos.Count; renamed = $renombrados }
    }
    exit 0
}

if ($Daemon) {
    Write-Host "    Centinela activo y vigilando en tiempo real (Modo Daemon)..." -ForegroundColor Cyan
    Start-DownloadsWatcher
    exit 0
}

$hallazgosExistentes = Buscar-InstalacionesCentinela

# Modo desatendido sin switches: solo diagnostico de instalaciones activas
if ($isUnattended) {
    Write-Host "  [INFO] Instalaciones/rastros activos del Centinela: $($hallazgosExistentes.Count)" -ForegroundColor Cyan
    foreach ($h in $hallazgosExistentes) {
        Write-Host "    * [$($h.Tipo)]: $($h.Detalle)" -ForegroundColor Gray
    }
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode 0 -Status "OK" -Data @{ activeArtifacts = $hallazgosExistentes.Count }
    }
    exit 0
}

if ($hallazgosExistentes.Count -gt 0) {
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "      CENTINELA PREVIAMENTE ACTIVO / CONFIGURADO EN ESTE EQUIPO" -ForegroundColor Yellow
    Write-Host "==============================================================================" -ForegroundColor DarkYellow
    Write-Host "Se detectaron $($hallazgosExistentes.Count) rastro(s) de configuracion en esta maquina:" -ForegroundColor White
    foreach ($h in $hallazgosExistentes) {
        Write-Host "  * [$($h.Tipo)]: $($h.Detalle)" -ForegroundColor Cyan
    }
    Write-Host ""

    $respQuitar = Read-Host "Deseas DESINSTALAR y QUITAR el Centinela por completo de esta computadora? (S/N)"
    if ($respQuitar -match '^[sSyY]') {
        $resPre = Desinstalar-Centinela $hallazgosExistentes
        Write-Host ""
        $respBarrido = Read-Host "Deseas realizar un barrido unico para organizar los archivos actuales antes de salir? (S/N)"
        if ($respBarrido -notmatch '^[sSyY]') {
            $preRc = if ($resPre.Failed -eq 0) { 0 } else { 1 }
            if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
                Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode $preRc -Status $(if ($preRc -eq 0) { "OK" } else { "ERROR" }) -Data @{ deleted = $resPre.Deleted; failed = $resPre.Failed }
            }
            Write-Host "   Operacion concluida. Cerrando..." -ForegroundColor Cyan
            Start-Sleep -Seconds 1
            exit $preRc
        }
    }
}

Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "SELECCIONA LA ACCION A REALIZAR EN ESTE EQUIPO:" -ForegroundColor Yellow
Write-Host "  [1] Barrido Unico        : Organizar y renombrar descargas actuales y salir." -ForegroundColor White
Write-Host "  [2] Centinela en Vivo    : Mantener vigilando en esta consola activa (Ctrl+C)." -ForegroundColor White
Write-Host "  [3] Instalar Permanente  : Configurar para iniciar silencioso con Windows." -ForegroundColor White
Write-Host "  [4] Desinstalar Centinela: Neutralizar y borrar cualquier rastro en el equipo." -ForegroundColor White
Write-Host "  [5] Salir sin cambios." -ForegroundColor DarkGray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray

$opcion = Read-Host "Ingresa el numero de tu eleccion (1-5)"
if ($null -eq $opcion) { $opcion = "" }
$finalExit = 0

switch ($opcion.Trim()) {
    "1" {
        Write-Host "`n  Realizando barrido unico de archivos..." -ForegroundColor Yellow
        $archivos = @(Get-ChildItem -LiteralPath $CarpetaDescargas -File -ErrorAction SilentlyContinue)
        $renombrados = 0
        foreach ($a in $archivos) {
            if (Invoke-NormalizarArchivo -Archivo $a) { $renombrados++ }
        }
        Write-Host "  [OK] Se auditaron $($archivos.Count) archivos ($renombrados organizados)." -ForegroundColor Green
        Wait-PurificadorPause
    }
    "2" {
        Write-Host "`n  Realizando barrido inicial..." -ForegroundColor Yellow
        Get-ChildItem -LiteralPath $CarpetaDescargas -File -ErrorAction SilentlyContinue | ForEach-Object {
            [void](Invoke-NormalizarArchivo -Archivo $_)
        }
        Write-Host "    Centinela en guardia activa. Presiona Ctrl + C en cualquier momento para detener." -ForegroundColor Cyan
        Start-DownloadsWatcher
    }
    "3" {
        try {
            Instalar-CentinelaPermanente
        } catch {
            $finalExit = 1
            Write-Host "  [ERROR] No se pudo instalar: $($_.Exception.Message)" -ForegroundColor Red
        }
        Wait-PurificadorPause
    }
    "4" {
        $todosLosHallazgos = Buscar-InstalacionesCentinela
        $resDes = Desinstalar-Centinela $todosLosHallazgos
        if ($resDes.Failed -gt 0) { $finalExit = 1 }
        Wait-PurificadorPause
    }
    default {
        Write-Host "`nOperacion cancelada. El santuario permanece intacto." -ForegroundColor DarkGray
        Start-Sleep -Milliseconds 500
    }
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "Purificador_Descargas_LaPlaga" -ExitCode $finalExit -Status $(if ($finalExit -eq 0) { "OK" } else { "ERROR" }) -Data @{}
}
exit $finalExit
