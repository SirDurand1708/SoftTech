# ==============================================================================
# SUITE DE LIMPIEZA PROFUNDA, ESPACIO, BLOATWARE Y ONEDRIVE - LA PLAGA
# (Fusiona: LimpiarPC + LiberadorHibernacion + PurgaBloatware + Purgar_OneDrive)
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LIMPIEZA PROFUNDA Y RECUPERACION DE ESPACIO - SOFTTECH"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LIMPIEZA PROFUNDA Y RECUPERACION DE ESPACIO - SOFTTECH" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        exit 2
    }
} else {
    $isAdminFallback = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdminFallback) {
        if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
            Write-Warning "Se requieren privilegios de Administrador."
            exit 2
        }
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $p = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
            exit $(if ($p) { $p.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
            exit 2
        }
    }
}

function Clear-DirectoryFast {
    param(
        [Parameter(Mandatory = $true)][string]$DirPath
    )
    if (-not (Test-Path -LiteralPath $DirPath)) { return $false }
    $hasProtected = $false
    try {
        $entries = [System.IO.Directory]::EnumerateFileSystemEntries($DirPath)
        foreach ($entry in $entries) {
            if ($entry -match '(?i)[\\/]SoftTech($|[\\/])') {
                $hasProtected = $true
                continue
            }
            try {
                $attrs = [System.IO.File]::GetAttributes($entry)
                if (($attrs -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                    continue
                }
                if ([System.IO.Directory]::Exists($entry)) {
                    $childProtected = Clear-DirectoryFast -DirPath $entry
                    if ($childProtected) {
                        $hasProtected = $true
                    } else {
                        try {
                            $dAttr = [System.IO.File]::GetAttributes($entry)
                            if (($dAttr -band [System.IO.FileAttributes]::ReadOnly) -ne 0) {
                                [System.IO.File]::SetAttributes($entry, ($dAttr -band (-bnot [System.IO.FileAttributes]::ReadOnly)))
                            }
                            [System.IO.Directory]::Delete($entry, $false)
                        } catch {
                            $hasProtected = $true
                            Write-Verbose "No se pudo borrar directorio '$entry': $($_.Exception.Message)"
                        }
                    }
                } else {
                    if (($attrs -band [System.IO.FileAttributes]::ReadOnly) -ne 0) {
                        [System.IO.File]::SetAttributes($entry, ($attrs -band (-bnot [System.IO.FileAttributes]::ReadOnly)))
                    }
                    [System.IO.File]::Delete($entry)
                }
            } catch {
                $hasProtected = $true
                Write-Verbose "Elemento omitido (en uso o protegido) '$entry': $($_.Exception.Message)"
            }
        }
    } catch {
        $hasProtected = $true
        Write-Verbose "Error enumerando '$DirPath': $($_.Exception.Message)"
    }
    return $hasProtected
}

function Invoke-TempCleanup {
    $sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
    $discoIni = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$sysDrive'" -ErrorAction SilentlyContinue
    $libreIni = if ($discoIni) { [int64]$discoIni.FreeSpace } else { [int64]0 }

    Write-Host "`n[1/4] Deteniendo servicios temporales (wuauserv, bits, Spooler, DoSvc)..." -ForegroundColor Yellow
    $detenidos = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($srv in @("wuauserv", "bits", "Spooler", "DoSvc")) {
            $s = Get-Service -Name $srv -ErrorAction SilentlyContinue
            if ($s -and $s.Status -eq "Running") {
                try {
                    Stop-Service -Name $srv -Force -ErrorAction Stop
                    $detenidos.Add($srv)
                } catch {
                    Write-Host "  [AVISO] No se pudo detener '$srv': $($_.Exception.Message)" -ForegroundColor DarkYellow
                }
            }
        }

        Write-Host "[2/4] Purgando temporales, Prefetch, SoftwareDistribution, CrashDumps y caches..." -ForegroundColor Yellow
        $rutas = @(
            $env:TEMP,
            "$env:windir\Temp",
            "$env:windir\Prefetch",
            "$env:windir\SoftwareDistribution\Download",
            "$env:windir\SoftwareDistribution\DeliveryOptimization",
            "$env:LOCALAPPDATA\Microsoft\Windows\INetCache",
            "$env:LOCALAPPDATA\CrashDumps",
            "$env:windir\Minidump",
            "$env:ProgramData\Microsoft\Windows\WER\ReportArchive",
            "$env:ProgramData\Microsoft\Windows\WER\ReportQueue",
            "$env:windir\System32\spool\PRINTERS",
            "$env:LOCALAPPDATA\D3DSCache",
            "$env:LOCALAPPDATA\NVIDIA\DXCache",
            "$env:LOCALAPPDATA\AMD\DxCache"
        ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique
        foreach ($r in $rutas) { [void](Clear-DirectoryFast -DirPath $r) }
    } finally {
        Write-Host "[3/4] Reactivando servicios detenidos y vaciando Papelera + DNS..." -ForegroundColor Yellow
        foreach ($srv in $detenidos) {
            try {
                Start-Service -Name $srv -ErrorAction Stop
            } catch {
                Write-Host "  [AVISO] No se pudo reactivar '$srv': $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
    }

    try { Clear-RecycleBin -Force -ErrorAction Stop } catch { Write-Verbose "Papelera ya vacia o no accesible: $($_.Exception.Message)" }
    try { Clear-DnsClientCache -ErrorAction Stop } catch { Write-Verbose "Dnscache no disponible: $($_.Exception.Message)" }

    $discoFin = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$sysDrive'" -ErrorAction SilentlyContinue
    $libreFin = if ($discoFin) { [int64]$discoFin.FreeSpace } else { [int64]0 }
    $deltaMB = [math]::Round(([math]::Max([int64]0, $libreFin - $libreIni)) / 1MB, 2)
    Write-Host "[4/4] [OK] Espacio recuperado en ${sysDrive}: $deltaMB MB." -ForegroundColor Green

    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "limpieza_pc" -ExitCode 0 -Status "OK" -Data @{ freedMB = $deltaMB; drive = $sysDrive }
    }
}

function Invoke-HibernationControl {
    $hiberFile = "$env:SystemDrive\hiberfil.sys"
    try {
        if (Test-Path -LiteralPath $hiberFile) {
            $gb = [math]::Round((Get-Item -LiteralPath $hiberFile -Force -ErrorAction Stop).Length / 1GB, 2)
            Write-Host "`n  Archivo hiberfil.sys actual: $gb GB" -ForegroundColor Yellow
        } else {
            Write-Host "`n  La hibernacion parece desactivada actualmente." -ForegroundColor Gray
        }
    } catch {
        Write-Host "`n  [AVISO] No se pudo leer hiberfil.sys: $($_.Exception.Message)" -ForegroundColor DarkYellow
    }
    Write-Host "  [1] Desactivar Hibernacion por completo (libera maximo espacio)" -ForegroundColor Green
    Write-Host "  [2] Compactar Hibernacion al 40% (powercfg /h /type reduced)" -ForegroundColor Cyan
    Write-Host "  [3] Reactivar Hibernacion completa" -ForegroundColor White
    $opH = (Read-Host "Elige opcion (1-3)").Trim()
    switch ($opH) {
        "1" {
            & powercfg.exe /hibernate off
            if ($LASTEXITCODE -eq 0) { Write-Host "  [OK] Hibernacion desactivada." -ForegroundColor Green }
            else { Write-Host "  [AVISO] powercfg retorno codigo $LASTEXITCODE (posible VM/Modern Standby)." -ForegroundColor Yellow }
        }
        "2" {
            & powercfg.exe /hibernate on
            $e1 = $LASTEXITCODE
            & powercfg.exe /hibernate /type reduced
            $e2 = $LASTEXITCODE
            if ($e1 -eq 0 -and $e2 -eq 0) { Write-Host "  [OK] Hibernacion reducida." -ForegroundColor Green }
            else { Write-Host "  [AVISO] powercfg retorno codigos $e1/$e2 (posible VM/Modern Standby)." -ForegroundColor Yellow }
        }
        "3" {
            & powercfg.exe /hibernate on
            $e1 = $LASTEXITCODE
            & powercfg.exe /hibernate /type full
            $e2 = $LASTEXITCODE
            if ($e1 -eq 0 -and $e2 -eq 0) { Write-Host "  [OK] Hibernacion restaurada." -ForegroundColor Green }
            else { Write-Host "  [AVISO] powercfg retorno codigos $e1/$e2 (posible VM/Modern Standby)." -ForegroundColor Yellow }
        }
        default {
            Write-Host "  [-] Opcion invalida o cancelada." -ForegroundColor DarkYellow
        }
    }
}

function Invoke-BloatwarePurge {
    $bloatPatterns = @(
        "*CandyCrush*", "*BubbleWitch*", "*Solitaire*", "*Disney*", "*SpotifyAB*",
        "*TikTok*", "*Instagram*", "*Facebook*", "*Clipchamp*", "*BingNews*",
        "*BingWeather*", "*XboxGamingOverlay*", "*XboxApp*", "*YourPhone*", "*ZuneMusic*", "*ZuneVideo*"
    )
    Write-Host "`n[*] Patrones bloatware a remover ($($bloatPatterns.Count)):" -ForegroundColor Yellow
    Write-Host ("  " + ($bloatPatterns -join ", ")) -ForegroundColor Gray

    if ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected) {
        $conf = Read-Host "¿Confirmar eliminacion de estas apps UWP (incluye Disney/Spotify/Xbox/YourPhone)? (S/N)"
        if ($conf -notmatch '^[sSyY]') {
            Write-Host "  [-] Purga de bloatware cancelada." -ForegroundColor DarkYellow
            return
        }
    }

    if ($PSVersionTable.PSVersion.Major -ge 6) {
        try { Import-Module Appx -UseWindowsPowerShell -ErrorAction Stop } catch {
            Write-Host "  [AVISO] No se pudo cargar modulo Appx en PS 7+: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    $removed = 0
    foreach ($pat in $bloatPatterns) {
        $pkgs = @(Get-AppxPackage -AllUsers -Name $pat -ErrorAction SilentlyContinue)
        foreach ($pkg in $pkgs) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                $removed++
                Write-Host "  [OK] Removido: $($pkg.Name)" -ForegroundColor DarkGreen
            } catch {
                Write-Host "  [AVISO] No se pudo remover $($pkg.Name): $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
        foreach ($prov in ($provisioned | Where-Object { $_.DisplayName -like $pat })) {
            try {
                Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                Write-Host "  [OK] Desprovisionado: $($prov.DisplayName)" -ForegroundColor DarkGreen
            } catch {
                Write-Host "  [AVISO] No se pudo desprovisionar $($prov.DisplayName): $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
    }
    Write-Host "  [OK] Purga de bloatware UWP completada ($removed paquetes removidos)." -ForegroundColor Green
}

function Invoke-OneDriveExorcism {
    Write-Host "`n[*] Inspeccionando OneDrive antes de desvincular..." -ForegroundColor Yellow

    $odCandidates = @()
    if (-not [string]::IsNullOrWhiteSpace($env:OneDrive)) { $odCandidates += $env:OneDrive }
    try {
        $regOd = (Get-ItemProperty -Path "HKCU:\Software\Microsoft\OneDrive\Accounts\Personal" -Name "UserFolder" -ErrorAction SilentlyContinue).UserFolder
        if (-not [string]::IsNullOrWhiteSpace($regOd)) { $odCandidates += $regOd }
    } catch {
        Write-Verbose "Sin UserFolder personal de OneDrive: $($_.Exception.Message)"
    }
    $odCandidates += (Join-Path $env:USERPROFILE "OneDrive")
    $odPaths = @($odCandidates | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)

    # Detectar archivos Files On-Demand (solo en la nube) antes de detener OneDrive
    $cloudOnlyCount = 0
    foreach ($odPath in $odPaths) {
        try {
            $odFiles = Get-ChildItem -LiteralPath $odPath -Recurse -File -Force -ErrorAction SilentlyContinue
            foreach ($f in $odFiles) {
                $attrInt = [int]$f.Attributes
                if (($attrInt -band 0x1000) -ne 0 -or ($attrInt -band 0x00400000) -ne 0) {
                    $cloudOnlyCount++
                }
            }
        } catch {
            Write-Verbose "Error escaneando Files On-Demand en '$odPath': $($_.Exception.Message)"
        }
    }
    if ($cloudOnlyCount -gt 0) {
        Write-Host "  [ALERTA] Se detectaron $cloudOnlyCount archivo(s) SOLO EN LA NUBE (Files On-Demand)." -ForegroundColor Red
        Write-Host "           Esos archivos NO se moveran ni borraran para evitar perdida de datos." -ForegroundColor Yellow
        if ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected) {
            $cont = Read-Host "  ¿Continuar rescatando solo archivos locales? (S/N)"
            if ($cont -notmatch '^[sSyY]') { return }
        }
    }

    Stop-Process -Name "OneDrive" -Force -ErrorAction SilentlyContinue

    # Destinos reales siempre bajo %USERPROFILE% (no usar GetFolderPath porque con KFM apunta a OneDrive)
    $destMap = @{
        "Desktop"   = @{ Local = (Join-Path $env:USERPROFILE "Desktop");   Names = @("Desktop", "Escritorio"); RegName = "Desktop" }
        "Documents" = @{ Local = (Join-Path $env:USERPROFILE "Documents"); Names = @("Documents", "Documentos"); RegName = "Personal" }
        "Pictures"  = @{ Local = (Join-Path $env:USERPROFILE "Pictures");  Names = @("Pictures", "Imagenes", "Imágenes"); RegName = "My Pictures" }
    }

    function Move-OneDriveFolderSafe {
        param(
            [Parameter(Mandatory = $true)][string]$SrcDir,
            [Parameter(Mandatory = $true)][string]$DestDir
        )
        $normS = [System.IO.Path]::GetFullPath($SrcDir).TrimEnd('\')
        $normD = [System.IO.Path]::GetFullPath($DestDir).TrimEnd('\')
        if ($normS -ieq $normD) { return }
        if (-not (Test-Path -LiteralPath $DestDir)) {
            New-Item -ItemType Directory -Path $DestDir -Force -ErrorAction Stop | Out-Null
        }
        $items = @(Get-ChildItem -LiteralPath $SrcDir -Force -ErrorAction Stop)
        foreach ($item in $items) {
            $itemAttrs = [int]$item.Attributes
            if (($itemAttrs -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0 -and -not $item.PSIsContainer) {
                continue
            }
            $target = Join-Path $DestDir $item.Name
            if ($item.PSIsContainer) {
                Move-OneDriveFolderSafe -SrcDir $item.FullName -DestDir $target
                $remaining = @(Get-ChildItem -LiteralPath $item.FullName -Force -ErrorAction Stop)
                if ($remaining.Count -eq 0) {
                    Remove-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
                } else {
                    Write-Host "  [CONSERVADO] '$($item.Name)' conserva elementos solo-nube o colisiones." -ForegroundColor DarkYellow
                }
            } else {
                if (($itemAttrs -band 0x1000) -ne 0 -or ($itemAttrs -band 0x00400000) -ne 0) {
                    Write-Host "  [OMITIDO - SOLO NUBE] $($item.FullName)" -ForegroundColor DarkYellow
                    continue
                }
                if (Test-Path -LiteralPath $target) {
                    Write-Host "  [CONSERVADO - COLISION] $($item.Name) ya existe en $DestDir." -ForegroundColor DarkYellow
                    continue
                }
                Move-Item -LiteralPath $item.FullName -Destination $target -Force -ErrorAction Stop
            }
        }
    }

    $usfKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
    foreach ($odPath in $odPaths) {
        $normOd = [System.IO.Path]::GetFullPath($odPath).TrimEnd('\')
        foreach ($k in $destMap.Keys) {
            $dest = $destMap[$k].Local
            if (-not (Test-Path -LiteralPath $dest)) {
                New-Item -ItemType Directory -Path $dest -Force -ErrorAction SilentlyContinue | Out-Null
            }
            foreach ($srcName in $destMap[$k].Names) {
                $src = Join-Path $odPath $srcName
                if (-not (Test-Path -LiteralPath $src)) { continue }
                try {
                    Move-OneDriveFolderSafe -SrcDir $src -DestDir $dest
                } catch {
                    Write-Host "  [!] Se conserva contenido pendiente en '$src' por error: $($_.Exception.Message)" -ForegroundColor Red
                }
            }

            # Restaurar User Shell Folders hacia %USERPROFILE% si apuntaba a OneDrive
            try {
                $curVal = (Get-ItemProperty -Path $usfKey -Name $destMap[$k].RegName -ErrorAction SilentlyContinue).($destMap[$k].RegName)
                if ($curVal -and $curVal.StartsWith($normOd, [System.StringComparison]::OrdinalIgnoreCase)) {
                    Set-ItemProperty -Path $usfKey -Name $destMap[$k].RegName -Value $dest -ErrorAction Stop
                    Write-Host "  [OK] Ruta shell '$($destMap[$k].RegName)' restaurada a $dest." -ForegroundColor Green
                }
            } catch {
                Write-Host "  [AVISO] No se pudo restaurar '$($destMap[$k].RegName)': $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    }

    $setupCandidates = @(
        "$env:SystemRoot\SysWOW64\OneDriveSetup.exe",
        "$env:SystemRoot\System32\OneDriveSetup.exe"
    )
    foreach ($rootDir in @("$env:LOCALAPPDATA\Microsoft\OneDrive", "$env:ProgramFiles\Microsoft OneDrive")) {
        if (Test-Path -LiteralPath $rootDir) {
            $setupCandidates += @(Get-ChildItem -Path $rootDir -Filter "OneDriveSetup.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
        }
    }

    $uninstalled = $false
    foreach ($odSetup in ($setupCandidates | Select-Object -Unique)) {
        if ($odSetup -and (Test-Path -LiteralPath $odSetup)) {
            $proc = Start-Process -FilePath $odSetup -ArgumentList "/uninstall" -Wait -PassThru -NoNewWindow -ErrorAction SilentlyContinue
            if ($proc) {
                if ($proc.ExitCode -eq 0) {
                    Write-Host "  [OK] OneDriveSetup desinstalado correctamente." -ForegroundColor Green
                } else {
                    Write-Host "  [AVISO] OneDriveSetup retorno codigo $($proc.ExitCode)." -ForegroundColor Yellow
                }
                $uninstalled = $true
            }
            break
        }
    }
    if (-not $uninstalled) {
        Write-Host "  [AVISO] No se encontro OneDriveSetup.exe para desinstalacion." -ForegroundColor DarkYellow
    }
}

# Modo Playbook desatendido o stdin redirigido
if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
    Invoke-TempCleanup
    exit 0
}

do {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "     LIMPIEZA PROFUNDA, ESPACIO, BLOATWARE Y ONEDRIVE - SOFTTECH              " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Purga Profunda de Temporales, Prefetch y Caches" -ForegroundColor Green
    Write-Host "  [2] Liberador de Hibernacion (hiberfil.sys)" -ForegroundColor Cyan
    Write-Host "  [3] Purga de Bloatware UWP de Fabrica" -ForegroundColor Yellow
    Write-Host "  [4] Exorcismo de OneDrive (Respaldo Seguro de Carpetas)" -ForegroundColor White
    Write-Host "  [5] Limpieza Completa (1 + 2 + 3)" -ForegroundColor Magenta
    Write-Host "  [0] Salir" -ForegroundColor DarkGray
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    $opRaw = Read-Host "Elige una opcion"
    $op = if ($null -ne $opRaw) { $opRaw.Trim() } else { "0" }
    switch ($op) {
        "1" { Invoke-TempCleanup; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "2" { Invoke-HibernationControl; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "3" { Invoke-BloatwarePurge; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "4" { Invoke-OneDriveExorcism; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "5" { Invoke-TempCleanup; Invoke-HibernationControl; Invoke-BloatwarePurge; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } else { Write-Host "  [-] Opcion invalida." -ForegroundColor Red; Start-Sleep -Seconds 1 } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
