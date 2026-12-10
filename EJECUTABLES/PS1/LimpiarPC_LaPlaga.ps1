# ==============================================================================
# SUITE DE LIMPIEZA PROFUNDA, ESPACIO, BLOATWARE Y ONEDRIVE - LA PLAGA
# (Fusiona: LimpiarPC + LiberadorHibernacion + PurgaBloatware + Purgar_OneDrive)
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "LIMPIEZA PROFUNDA Y RECUPERACION DE ESPACIO - SOFTTECH"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

function Purge-DirectoryFast ([string]$dirPath) {
    if (-not (Test-Path -LiteralPath $dirPath)) { return }
    try {
        $entries = [System.IO.Directory]::EnumerateFileSystemEntries($dirPath)
        foreach ($entry in $entries) {
            if ($entry -match '(?i)[\\/]SoftTech($|[\\/])') { continue }
            try {
                if ([System.IO.Directory]::Exists($entry)) {
                    [System.IO.Directory]::Delete($entry, $true)
                } else {
                    [System.IO.File]::Delete($entry)
                }
            } catch {}
        }
    } catch {
        Get-ChildItem -LiteralPath $dirPath -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '(?i)[\\/]SoftTech($|[\\/])' } |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-TempCleanup {
    $discoIni = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
    $libreIni = if ($discoIni) { $discoIni.FreeSpace } else { 0 }

    Write-Host "`n[1/4] Deteniendo servicios temporales (wuauserv, bits, Spooler)..." -ForegroundColor Yellow
    $detenidos = @()
    foreach ($srv in @("wuauserv", "bits", "Spooler")) {
        $s = Get-Service -Name $srv -ErrorAction SilentlyContinue
        if ($s -and $s.Status -eq "Running") {
            Stop-Service -Name $srv -Force -ErrorAction SilentlyContinue
            $detenidos += $srv
        }
    }

    Write-Host "[2/4] Purgando temporales, SoftwareDistribution, CrashDumps y caches..." -ForegroundColor Yellow
    $rutas = @(
        $env:TEMP, "$env:windir\Temp", "$env:windir\SoftwareDistribution\Download",
        "$env:windir\SoftwareDistribution\DeliveryOptimization", "$env:LOCALAPPDATA\Microsoft\Windows\INetCache",
        "$env:LOCALAPPDATA\CrashDumps", "$env:windir\Minidump",
        "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue",
        "$env:windir\System32\spool\PRINTERS", "$env:LOCALAPPDATA\D3DSCache",
        "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\AMD\DxCache"
    ) | Select-Object -Unique
    foreach ($r in $rutas) { Purge-DirectoryFast $r }

    Write-Host "[3/4] Reactivando servicios y vaciando Papelera + DNS..." -ForegroundColor Yellow
    foreach ($srv in $detenidos) { Start-Service -Name $srv -ErrorAction SilentlyContinue }
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    Clear-DnsClientCache -ErrorAction SilentlyContinue

    $discoFin = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue
    $libreFin = if ($discoFin) { $discoFin.FreeSpace } else { 0 }
    $delta = [math]::Max(0, $libreFin - $libreIni)
    Write-Host "  [OK] Espacio recuperado: $([math]::Round($delta / 1MB, 2)) MB." -ForegroundColor Green
}

function Invoke-HibernationControl {
    $hiberFile = "$env:SystemDrive\hiberfil.sys"
    if (Test-Path -LiteralPath $hiberFile -ErrorAction SilentlyContinue) {
        $gb = [math]::Round((Get-Item -LiteralPath $hiberFile -Force).Length / 1GB, 2)
        Write-Host "`n  Archivo hiberfil.sys actual: $gb GB" -ForegroundColor Yellow
    } else {
        Write-Host "`n  La hibernacion parece desactivada actualmente." -ForegroundColor Gray
    }
    Write-Host "  [1] Desactivar Hibernacion por completo (libera maximo espacio)" -ForegroundColor Green
    Write-Host "  [2] Compactar Hibernacion al 40% (powercfg /h /type reduced)" -ForegroundColor Cyan
    Write-Host "  [3] Reactivar Hibernacion completa" -ForegroundColor White
    $opH = Read-Host "Elige opcion (1-3)"
    switch ($opH) {
        "1" { & powercfg.exe /hibernate off; Write-Host "  [OK] Hibernacion desactivada." -ForegroundColor Green }
        "2" { & powercfg.exe /hibernate on; & powercfg.exe /hibernate /type reduced; Write-Host "  [OK] Hibernacion reducida." -ForegroundColor Green }
        "3" { & powercfg.exe /hibernate on; & powercfg.exe /hibernate /type full; Write-Host "  [OK] Hibernacion restaurada." -ForegroundColor Green }
    }
}

function Invoke-BloatwarePurge {
    Write-Host "`n[*] Purgando aplicaciones bloatware preinstaladas..." -ForegroundColor Yellow
    $bloatPatterns = @(
        "*CandyCrush*", "*BubbleWitch*", "*Solitaire*", "*Disney*", "*SpotifyAB*",
        "*TikTok*", "*Instagram*", "*Facebook*", "*Clipchamp*", "*BingNews*",
        "*BingWeather*", "*XboxGamingOverlay*", "*XboxApp*", "*YourPhone*", "*ZuneMusic*", "*ZuneVideo*"
    )
    foreach ($pat in $bloatPatterns) {
        Get-AppxPackage -AllUsers -Name $pat -ErrorAction SilentlyContinue | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
        Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like $pat } | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
    }
    Write-Host "  [OK] Purga de bloatware UWP completada." -ForegroundColor Green
}

function Invoke-OneDriveExorcism {
    Write-Host "`n[*] Desinstalando OneDrive y rescatando carpetas locales de forma segura..." -ForegroundColor Yellow
    Stop-Process -Name "OneDrive" -Force -ErrorAction SilentlyContinue
    $odPath = Join-Path $env:USERPROFILE "OneDrive"
    if (Test-Path -LiteralPath $odPath) {
        $map = @{
            "Desktop"   = @("Desktop", "Escritorio")
            "Documents" = @("Documents", "Documentos")
            "Pictures"  = @("Pictures", "Imagenes", "Imágenes")
        }
        foreach ($k in $map.Keys) {
            $dest = [Environment]::GetFolderPath($k)
            foreach ($srcName in $map[$k]) {
                $src = Join-Path $odPath $srcName
                if (Test-Path -LiteralPath $src) {
                    Get-ChildItem -LiteralPath $src -Force -ErrorAction SilentlyContinue | ForEach-Object {
                        $target = Join-Path $dest $_.Name
                        if (-not (Test-Path -LiteralPath $target)) {
                            Move-Item -LiteralPath $_.FullName -Destination $dest -Force -ErrorAction SilentlyContinue
                        } elseif ($_.PSIsContainer) {
                            try {
                                foreach ($sub in (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction Stop)) {
                                    Copy-Item -LiteralPath $sub.FullName -Destination $target -Recurse -Force -ErrorAction Stop
                                }
                                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
                            } catch {
                                Write-Host "  [!] Se conserva $($_.Name) en OneDrive por error de copia: $($_.Exception.Message)" -ForegroundColor Red
                            }
                        }
                    }
                }
            }
        }
    }
    foreach ($odSetup in @("$env:SystemRoot\SysWOW64\OneDriveSetup.exe", "$env:SystemRoot\System32\OneDriveSetup.exe")) {
        if (Test-Path -LiteralPath $odSetup) {
            Start-Process -FilePath $odSetup -ArgumentList "/uninstall" -Wait -NoNewWindow -ErrorAction SilentlyContinue
            break
        }
    }
    Write-Host "  [OK] OneDrive desvinculado." -ForegroundColor Green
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
    $op = Read-Host "Elige una opcion"
    switch ($op) {
        "1" { Invoke-TempCleanup; Read-Host "`nPresiona Enter..." }
        "2" { Invoke-HibernationControl; Read-Host "`nPresiona Enter..." }
        "3" { Invoke-BloatwarePurge; Read-Host "`nPresiona Enter..." }
        "4" { Invoke-OneDriveExorcism; Read-Host "`nPresiona Enter..." }
        "5" { Invoke-TempCleanup; Invoke-HibernationControl; Invoke-BloatwarePurge; Read-Host "`nPresiona Enter..." }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
