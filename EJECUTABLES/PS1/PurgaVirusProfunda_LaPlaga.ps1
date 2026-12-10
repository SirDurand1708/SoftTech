# ==============================================================================
# SUITE DE DESINFECCION PROFUNDA, EXORCISMO USB Y DESBLOQUEO - LA PLAGA
# (Fusiona: PurgaVirusProfunda + ExorcismoUSB + DesbloqueadorArchivos)
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "DESINFECCION, USB Y DESBLOQUEO DE ARCHIVOS - SOFTTECH"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

function Invoke-MalwarePersistPurge {
    Write-Host "`n[*] Analizando persistencias sospechosas en Registro (Run/RunOnce) y Tareas..." -ForegroundColor Yellow
    $runKeys = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
    )
    foreach ($rk in $runKeys) {
        if (Test-Path $rk) {
            $props = Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue
            foreach ($p in $props.PSObject.Properties) {
                if ($p.Name -notmatch '^PS' -and $p.Value -match '(?i)(\\Temp\\|\\AppData\\Local\\Temp\\|wscript|cscript|\.vbs|\.js|powershell.*-enc)') {
                    Write-Host "  [SOSPECHOSO] $rk -> $($p.Name) = $($p.Value)" -ForegroundColor Red
                }
            }
        }
    }
    Write-Host "[*] Ejecutando escaneo rapido de Windows Defender (si esta activo)..." -ForegroundColor Cyan
    try { Start-MpScan -ScanType QuickScan -ErrorAction SilentlyContinue } catch {}
    Write-Host "  [OK] Inspeccion de malware y persistencias finalizada." -ForegroundColor Green
}

function Invoke-UsbExorcism {
    $drives = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 2 })
    if ($drives.Count -eq 0) {
        $drives = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveLetter -ne "C:" -and $_.Capacity -gt 0 })
    }
    if ($drives.Count -eq 0) {
        Write-Host "`n  [-] No se detectaron memorias USB o unidades secundarias." -ForegroundColor Red
        return
    }
    Write-Host "`nUnidades detectadas:" -ForegroundColor Yellow
    for ($i = 0; $i -lt $drives.Count; $i++) {
        $d = $drives[$i]
        Write-Host "  [$($i + 1)] $($d.DriveLetter) ($($d.Label)) - $([math]::Round($d.Capacity / 1GB, 1)) GB" -ForegroundColor Cyan
    }
    $sel = Read-Host "Numero de unidad a desinfectar (0 para cancelar)"
    if ($sel -notmatch '^\d+$' -or [int]$sel -lt 1 -or [int]$sel -gt $drives.Count) { return }
    $targetDrive = $drives[[int]$sel - 1].DriveLetter + "\"
    Write-Host "[*] Revelando archivos ocultos y eliminando accesos directos (.lnk) maliciosos en $targetDrive..." -ForegroundColor Yellow
    & attrib.exe -h -r -s /s /d "$targetDrive*" 2>$null
    Get-ChildItem -LiteralPath $targetDrive -Filter "*.lnk" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    Write-Host "  [OK] Unidad $targetDrive desinfectada." -ForegroundColor Green
}

function Invoke-FileUnlocker {
    $targetPath = Read-Host "`nIngresa la ruta completa del archivo o carpeta bloqueada"
    if ([string]::IsNullOrWhiteSpace($targetPath) -or -not (Test-Path -LiteralPath $targetPath)) {
        Write-Host "  [-] Ruta invalida o inexistente." -ForegroundColor Red
        return
    }
    $targetName = [System.IO.Path]::GetFileName($targetPath)
    $locks = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.MainWindowTitle -like "*$targetName*" -or ($_.Modules | Where-Object { $_.FileName -eq $targetPath })
    })
    if ($locks.Count -gt 0) {
        foreach ($lp in $locks) {
            Write-Host "  [BLOQUEO] Proceso $($lp.ProcessName) (PID $($lp.Id))" -ForegroundColor Yellow
            $kill = Read-Host "  ¿Finalizar este proceso? (S/N)"
            if ($kill -match '^[sS]') { Stop-Process -Id $lp.Id -Force -ErrorAction SilentlyContinue }
        }
    }
    $del = Read-Host "¿Intentar eliminar ahora '$targetPath'? (S/N)"
    if ($del -match '^[sS]') {
        Remove-Item -LiteralPath $targetPath -Recurse -Force -ErrorAction SilentlyContinue
        if (-not (Test-Path -LiteralPath $targetPath)) {
            Write-Host "  [OK] Elemento eliminado." -ForegroundColor Green
        } else {
            Write-Host "  [AVISO] Sigue bloqueado por el kernel." -ForegroundColor Yellow
        }
    }
}

do {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "      SUITE DE DESINFECCION, USB Y DESBLOQUEO - SOFTTECH SOVEREIGN            " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Purga de Virus, Persistencias sospechosas y Defender QuickScan" -ForegroundColor Red
    Write-Host "  [2] Exorcismo de Memorias USB (Atributos + Virus .lnk)" -ForegroundColor Yellow
    Write-Host "  [3] Desbloqueador de Archivos y Carpetas en Uso" -ForegroundColor Cyan
    Write-Host "  [0] Salir" -ForegroundColor DarkGray
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    $op = Read-Host "Elige una opcion"
    switch ($op) {
        "1" { Invoke-MalwarePersistPurge; Read-Host "`nPresiona Enter..." }
        "2" { Invoke-UsbExorcism; Read-Host "`nPresiona Enter..." }
        "3" { Invoke-FileUnlocker; Read-Host "`nPresiona Enter..." }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
