# ==============================================================================
# SUITE DE DESINFECCION PROFUNDA, EXORCISMO USB Y DESBLOQUEO - LA PLAGA
# (Fusiona: PurgaVirusProfunda + ExorcismoUSB + DesbloqueadorArchivos)
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "DESINFECCION, USB Y DESBLOQUEO DE ARCHIVOS - SOFTTECH"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "DESINFECCION, USB Y DESBLOQUEO DE ARCHIVOS - SOFTTECH" }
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

# Helper C# Restart Manager (rstrtmgr.dll) para detectar PIDs reales bloqueando archivos
if (-not ([System.Management.Automation.PSTypeName]'SoftTechRestartManager').Type) {
    try {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class SoftTechRestartManager {
    private const int RmRebootReasonNone = 0;
    private const int CCH_RM_MAX_APP_NAME = 255;
    private const int CCH_RM_MAX_SVC_NAME = 63;

    [StructLayout(LayoutKind.Sequential)]
    public struct RM_UNIQUE_PROCESS {
        public int dwProcessId;
        public System.Runtime.InteropServices.ComTypes.FILETIME ProcessStartTime;
    }

    public enum RM_APP_TYPE {
        RmUnknownApp = 0,
        RmMainWindow = 1,
        RmOtherWindow = 2,
        RmService = 3,
        RmExplorer = 4,
        RmConsole = 5,
        RmCritical = 1000
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct RM_PROCESS_INFO {
        public RM_UNIQUE_PROCESS Process;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = CCH_RM_MAX_APP_NAME + 1)]
        public string strAppName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = CCH_RM_MAX_SVC_NAME + 1)]
        public string strServiceShortName;
        public RM_APP_TYPE ApplicationType;
        public uint AppStatus;
        public uint TSSessionId;
        [MarshalAs(UnmanagedType.Bool)]
        public bool bRestartable;
    }

    [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int RmStartSession(out uint pSessionHandle, int dwSessionFlags, string strSessionKey);

    [DllImport("rstrtmgr.dll")]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int RmEndSession(uint pSessionHandle);

    [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int RmRegisterResources(uint pSessionHandle, uint nFiles, string[] rgsFilenames, uint nApplications, IntPtr rgApplications, uint nServices, string[] rgsServiceNames);

    [DllImport("rstrtmgr.dll")]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int RmGetList(uint dwSessionHandle, out uint pnProcInfoNeeded, ref uint pnProcInfo, [In, Out] RM_PROCESS_INFO[] rgAffectedApps, ref uint lpdwRebootReasons);

    public static int[] GetLockingPids(string[] filePaths) {
        if (filePaths == null || filePaths.Length == 0) return new int[0];
        uint sessionHandle;
        string sessionKey = Guid.NewGuid().ToString("N");
        int res = RmStartSession(out sessionHandle, 0, sessionKey);
        if (res != 0) return new int[0];
        try {
            res = RmRegisterResources(sessionHandle, (uint)filePaths.Length, filePaths, 0, IntPtr.Zero, 0, null);
            if (res != 0) return new int[0];
            uint pnProcInfoNeeded = 0;
            uint pnProcInfo = 0;
            uint rebootReasons = RmRebootReasonNone;
            res = RmGetList(sessionHandle, out pnProcInfoNeeded, ref pnProcInfo, null, ref rebootReasons);
            if (res == 234 && pnProcInfoNeeded > 0) {
                RM_PROCESS_INFO[] infos = new RM_PROCESS_INFO[pnProcInfoNeeded];
                pnProcInfo = pnProcInfoNeeded;
                res = RmGetList(sessionHandle, out pnProcInfoNeeded, ref pnProcInfo, infos, ref rebootReasons);
                if (res == 0) {
                    var pids = new HashSet<int>();
                    for (int i = 0; i < pnProcInfo; i++) {
                        if (infos[i].Process.dwProcessId > 0) pids.Add(infos[i].Process.dwProcessId);
                    }
                    int[] arr = new int[pids.Count];
                    pids.CopyTo(arr);
                    return arr;
                }
            }
            return new int[0];
        } finally {
            RmEndSession(sessionHandle);
        }
    }
}
'@ -ErrorAction Stop
    } catch {
        Write-Verbose "No se pudo compilar SoftTechRestartManager: $($_.Exception.Message)"
    }
}

function Invoke-MalwarePersistPurge {
    $suspectRegex = '(?i)(\\Temp\\|\\AppData\\Local\\Temp\\|\\AppData\\Roaming\\|\\ProgramData\\|\\Users\\Public\\|wscript|cscript|mshta|rundll32|regsvr32|certutil|cmd(\.exe)?\s+/c|powershell.*-enc|\.(vbs|js|jse|wsf|hta|bat|ps1)\b)'
    $interactive = ($env:SOFTTECH_UNATTENDED -ne "1" -and -not [Console]::IsInputRedirected)
    $suspectCount = 0

    Write-Host "`n[*] Analizando persistencias sospechosas (Run/RunOnce, Startup, Tareas)..." -ForegroundColor Yellow
    $runKeys = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce"
    )
    foreach ($rk in $runKeys) {
        if (-not (Test-Path -LiteralPath $rk)) { continue }
        $props = Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue
        if (-not $props) { continue }
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -match '^(PSPath|PSParentPath|PSChildName|PSDrive|PSProvider)$') { continue }
            $valStr = [string]$p.Value
            if ($valStr -match $suspectRegex) {
                $suspectCount++
                Write-Host "  [SOSPECHOSO REG] $rk -> $($p.Name) = $valStr" -ForegroundColor Red
                if ($interactive) {
                    $delReg = Read-Host "    ¿Eliminar esta entrada del Registro? (S/N)"
                    if ($delReg -match '^[sSyY]') {
                        try {
                            Remove-ItemProperty -LiteralPath $rk -Name $p.Name -ErrorAction Stop
                            Write-Host "    [OK] Entrada '$($p.Name)' eliminada." -ForegroundColor Green
                        } catch {
                            Write-Host "    [ERROR] No se pudo eliminar '$($p.Name)': $($_.Exception.Message)" -ForegroundColor Red
                        }
                    }
                }
            }
        }
    }

    $startupDirs = @(
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"),
        (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs\StartUp")
    )
    foreach ($sd in $startupDirs) {
        if (-not (Test-Path -LiteralPath $sd)) { continue }
        foreach ($sf in @(Get-ChildItem -LiteralPath $sd -File -Force -ErrorAction SilentlyContinue)) {
            if ($sf.Name -match '\.(vbs|js|jse|wsf|hta|bat|cmd|ps1)$' -or $sf.Name -match '(?i)autorun') {
                $suspectCount++
                Write-Host "  [SOSPECHOSO STARTUP] $($sf.FullName)" -ForegroundColor Red
                if ($interactive) {
                    $delSt = Read-Host "    ¿Eliminar este archivo de Startup? (S/N)"
                    if ($delSt -match '^[sSyY]') {
                        try {
                            Remove-Item -LiteralPath $sf.FullName -Force -ErrorAction Stop
                            Write-Host "    [OK] Archivo eliminado." -ForegroundColor Green
                        } catch {
                            Write-Host "    [ERROR] No se pudo eliminar: $($_.Exception.Message)" -ForegroundColor Red
                        }
                    }
                }
            }
        }
    }

    try {
        $tasks = @(Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.TaskPath -notlike '\Microsoft\*' })
        foreach ($t in $tasks) {
            foreach ($act in @($t.Actions)) {
                $cmdStr = "$($act.Execute) $($act.Arguments)"
                if ($cmdStr -match $suspectRegex) {
                    $suspectCount++
                    Write-Host "  [SOSPECHOSO TASK] $($t.TaskPath)$($t.TaskName) -> $cmdStr" -ForegroundColor Red
                }
            }
        }
    } catch {
        Write-Host "  [AVISO] No se pudieron enumerar Tareas Programadas: $($_.Exception.Message)" -ForegroundColor DarkYellow
    }

    Write-Host "`n[*] Ejecutando escaneo rapido de Windows Defender..." -ForegroundColor Cyan
    $defenderOk = $false
    try {
        Start-MpScan -ScanType QuickScan -ErrorAction Stop
        $defenderOk = $true
        Write-Host "  [OK] QuickScan de Windows Defender completado." -ForegroundColor Green
    } catch {
        Write-Host "  [AVISO] Windows Defender no disponible o bloqueado: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    try {
        $threats = @(Get-MpThreatDetection -ErrorAction Stop | Select-Object -First 10)
        if ($threats.Count -gt 0) {
            Write-Host "  [ALERTA] Amenazas recientes detectadas por Defender ($($threats.Count)):" -ForegroundColor Red
            foreach ($th in $threats) {
                Write-Host "    - $($th.Resources -join ', ') (ID $($th.ThreatID))" -ForegroundColor Yellow
            }
        }
    } catch {
        Write-Verbose "Get-MpThreatDetection no disponible: $($_.Exception.Message)"
    }

    Write-Host "  [RESUMEN] Persistencias sospechosas encontradas: $suspectCount | Defender OK: $defenderOk" -ForegroundColor Cyan
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "desinfectante" -ExitCode 0 -Status "OK" -Data @{ suspects = $suspectCount; defenderOk = $defenderOk }
    }
}

function Invoke-UsbExorcism {
    $sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
    $drives = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 2 })
    $isFixedFallback = $false
    if ($drives.Count -eq 0) {
        $drives = @(Get-CimInstance Win32_Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 3 -and $_.DriveLetter -ne $sysDrive -and $_.Capacity -gt 0 })
        $isFixedFallback = $true
    }
    if ($drives.Count -eq 0) {
        Write-Host "`n  [-] No se detectaron memorias USB ni unidades secundarias." -ForegroundColor Red
        return
    }
    Write-Host "`nUnidades detectadas:" -ForegroundColor Yellow
    for ($i = 0; $i -lt $drives.Count; $i++) {
        $d = $drives[$i]
        $tipo = if ($d.DriveType -eq 2) { "[USB EXTRAIBLE]" } else { "[DISCO INTERNO FIJO]" }
        Write-Host "  [$($i + 1)] $($d.DriveLetter) $tipo ($($d.Label)) - $([math]::Round($d.Capacity / 1GB, 1)) GB" -ForegroundColor Cyan
    }
    $sel = (Read-Host "Numero de unidad a desinfectar (0 para cancelar)").Trim()
    if ($sel -notmatch '^\d+$' -or [int]$sel -lt 1 -or [int]$sel -gt $drives.Count) { return }
    $chosen = $drives[[int]$sel - 1]
    if ($chosen.DriveType -ne 2 -or $isFixedFallback) {
        $confFixed = Read-Host "  [PRECAUCION] '$($chosen.DriveLetter)' es un DISCO INTERNO FIJO. ¿Seguro que deseas continuar? (S/N)"
        if ($confFixed -notmatch '^[sSyY]') { return }
    }
    $targetDrive = "$($chosen.DriveLetter)\"
    $isFixedDisk = ($chosen.DriveType -ne 2 -or $isFixedFallback)
    $excludedSys = @(
        "System Volume Information", '$RECYCLE.BIN', "Windows", "Recovery",
        "Boot", "ProgramData", "Program Files", "Program Files (x86)", "Users", "PerfLogs"
    )

    Write-Host "[*] Revelando archivos de usuario ocultos en $targetDrive (excluyendo carpetas de sistema y junctions)..." -ForegroundColor Yellow
    foreach ($entry in @(Get-ChildItem -LiteralPath $targetDrive -Force -ErrorAction SilentlyContinue)) {
        if ($entry.Name -in $excludedSys) { continue }
        $eAttrs = [int]$entry.Attributes
        if (($eAttrs -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
        & attrib.exe /L -h -r -s "$($entry.FullName)" 2>$null
        if ($entry.PSIsContainer -and -not $isFixedDisk) {
            & attrib.exe /L -h -r -s /s /d "$($entry.FullName)\*" 2>$null
        }
    }

    # Inspeccionar cada .lnk en la raiz con WScript.Shell antes de borrar
    $maliciousLnkRegex = '(?i)(cmd\.exe|powershell|wscript|cscript|mshta|rundll32|\.(vbs|js|jse|wsf|bat|hta)\b)'
    $wsh = $null
    $removedLnks = 0
    try {
        $wsh = New-Object -ComObject WScript.Shell
        foreach ($lnk in @(Get-ChildItem -LiteralPath $targetDrive -Filter "*.lnk" -File -Force -ErrorAction SilentlyContinue)) {
            try {
                $sc = $wsh.CreateShortcut($lnk.FullName)
                $combined = "$($sc.TargetPath) $($sc.Arguments)"
                if ($combined -match $maliciousLnkRegex) {
                    $shouldRemove = $true
                    if ($isFixedDisk) {
                        $confLnk = Read-Host "  [DISCO FIJO] ¿Eliminar acceso sospechoso '$($lnk.Name)' -> $combined? (S/N)"
                        $shouldRemove = ($confLnk -match '^[sSyY]')
                    }
                    if ($shouldRemove) {
                        Remove-Item -LiteralPath $lnk.FullName -Force -ErrorAction Stop
                        $removedLnks++
                        Write-Host "  [ELIMINADO .LNK MALICIOSO] $($lnk.Name) -> $combined" -ForegroundColor Red
                    }
                } else {
                    Write-Host "  [CONSERVADO .LNK LEGITIMO] $($lnk.Name) -> $($sc.TargetPath)" -ForegroundColor DarkGray
                }
            } catch {
                Write-Host "  [AVISO] No se pudo inspeccionar '$($lnk.Name)': $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
    } finally {
        if ($wsh) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($wsh) } catch { Write-Verbose $_.Exception.Message }
        }
    }

    # Detectar autorun.inf y scripts ocultos/maliciosos en raiz
    foreach ($badFile in @(Get-ChildItem -LiteralPath $targetDrive -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq "autorun.inf" -or $_.Extension -match '^\.(vbs|js|jse|wsf|hta)$' })) {
        Write-Host "  [SOSPECHOSO RAIZ] $($badFile.Name)" -ForegroundColor Red
        $delBad = Read-Host "    ¿Eliminar '$($badFile.Name)'? (S/N)"
        if ($delBad -match '^[sSyY]') {
            try {
                Remove-Item -LiteralPath $badFile.FullName -Force -ErrorAction Stop
                Write-Host "    [OK] Eliminado." -ForegroundColor Green
            } catch {
                Write-Host "    [ERROR] No se pudo eliminar: $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }
    Write-Host "  [OK] Exorcismo USB finalizado en $targetDrive (.lnk maliciosos eliminados: $removedLnks)." -ForegroundColor Green
}

function Invoke-FileUnlocker {
    $rawPath = Read-Host "`nIngresa la ruta completa del archivo o carpeta bloqueada"
    if ([string]::IsNullOrWhiteSpace($rawPath)) {
        Write-Host "  [-] Ruta vacia." -ForegroundColor Red
        return
    }
    $targetPath = $rawPath.Trim(' ', '"').TrimEnd('\')
    if ([string]::IsNullOrWhiteSpace($targetPath) -or $targetPath -match '^[A-Za-z]:$' -or -not (Test-Path -LiteralPath $targetPath)) {
        Write-Host "  [-] Ruta invalida, raiz de unidad no permitida o inexistente: '$targetPath'" -ForegroundColor Red
        return
    }

    $isDir = Test-Path -LiteralPath $targetPath -PathType Container
    $filesToCheck = if ($isDir) {
        @(Get-ChildItem -LiteralPath $targetPath -Recurse -File -Force -ErrorAction SilentlyContinue | Select-Object -First 200 -ExpandProperty FullName)
    } else {
        @($targetPath)
    }

    $lockingPids = @()
    if (([System.Management.Automation.PSTypeName]'SoftTechRestartManager').Type -and $filesToCheck.Count -gt 0) {
        $lockingPids = @([SoftTechRestartManager]::GetLockingPids([string[]]$filesToCheck))
    }

    if ($lockingPids.Count -gt 0) {
        Write-Host "  [*] Procesos bloqueando '$targetPath' (via Restart Manager):" -ForegroundColor Yellow
        foreach ($lpid in $lockingPids) {
            if ($lpid -eq $PID) { continue }
            $lp = Get-Process -Id $lpid -ErrorAction SilentlyContinue
            if (-not $lp) { continue }
            Write-Host "    [BLOQUEO] $($lp.ProcessName) (PID $($lp.Id))" -ForegroundColor Yellow
            $kill = Read-Host "    ¿Finalizar este proceso? (S/N)"
            if ($kill -match '^[sSyY]') {
                try {
                    Stop-Process -Id $lp.Id -Force -ErrorAction Stop
                    Wait-Process -Id $lp.Id -Timeout 5 -ErrorAction SilentlyContinue
                    Write-Host "    [OK] Proceso PID $($lp.Id) finalizado." -ForegroundColor Green
                } catch {
                    Write-Host "    [ERROR] No se pudo terminar PID $($lp.Id): $($_.Exception.Message)" -ForegroundColor Red
                }
            }
        }
    } else {
        Write-Host "  [i] No se detectaron bloqueos activos via Restart Manager (o el bloqueo es exclusivo de kernel)." -ForegroundColor Gray
    }

    $delPrompt = if ($isDir) {
        "¿ELIMINAR RECURSIVAMENTE la carpeta '$targetPath' y todo su contenido? (S/N)"
    } else {
        "¿Intentar eliminar ahora '$targetPath'? (S/N)"
    }
    $del = Read-Host $delPrompt
    if ($del -match '^[sSyY]') {
        try {
            Remove-Item -LiteralPath $targetPath -Recurse:$isDir -Force -ErrorAction Stop
            if (-not (Test-Path -LiteralPath $targetPath)) {
                Write-Host "  [OK] Elemento eliminado." -ForegroundColor Green
            }
        } catch {
            Write-Host "  [AVISO] No se pudo eliminar (sigue bloqueado o sin permisos): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
}

# Modo Playbook desatendido o stdin redirigido
if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
    Invoke-MalwarePersistPurge
    exit 0
}

do {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "      SUITE DE DESINFECCION, USB Y DESBLOQUEO - SOFTTECH SOVEREIGN            " -ForegroundColor Cyan
    Write-Host "==============================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Purga de Virus, Persistencias (Run/RunOnce/Startup/Tareas) y Defender" -ForegroundColor Red
    Write-Host "  [2] Exorcismo de Memorias USB (Atributos seguros + Virus .lnk)" -ForegroundColor Yellow
    Write-Host "  [3] Desbloqueador de Archivos y Carpetas (Restart Manager)" -ForegroundColor Cyan
    Write-Host "  [0] Salir" -ForegroundColor DarkGray
    Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
    $opRaw = Read-Host "Elige una opcion"
    $op = if ($null -ne $opRaw) { $opRaw.Trim() } else { "0" }
    switch ($op) {
        "1" { Invoke-MalwarePersistPurge; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "2" { Invoke-UsbExorcism; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "3" { Invoke-FileUnlocker; if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) { Wait-SoftTechExit } else { [void](Read-Host "`nPresiona Enter...") } }
        "0" { break }
        default { if ([string]::IsNullOrEmpty($op)) { break } else { Write-Host "  [-] Opcion invalida." -ForegroundColor Red; Start-Sleep -Seconds 1 } }
    }
} while ($op -ne "0" -and -not [string]::IsNullOrEmpty($op))
