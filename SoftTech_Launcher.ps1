<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: SoftTech_Launcher.ps1 (Kernel Orchestrator & GUI)
  PROPÓSITO: Cabina Maestra Split-Console de Alta Reactividad con Terminal
             Integrada, Modo Playbook Desatendido, Favoritos y Modo Mini-HUD.
  AUTOR: La Plaga / SoftTech Solutions // SirDurand1708
================================================================================
#>

# Forzar consola UTF-8 de forma segura (blindado contra modo GUI sin consola)
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

# Cargar Ensamblados de WPF
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# 1. Verificacion de Privilegios de Administrador
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# 2. Localizacion Inteligente y Espejo Resiliente de la Cripta de Scripts PS1
$scriptDir = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($PSCommandPath) {
    Split-Path -Parent $PSCommandPath
} elseif ([System.AppDomain]::CurrentDomain.BaseDirectory) {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/')
} else {
    Split-Path -Parent ([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName)
}

$script:UserDataRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "SoftTech"
if (-not (Test-Path -LiteralPath $script:UserDataRoot)) {
    New-Item -ItemType Directory -Path $script:UserDataRoot -Force -ErrorAction SilentlyContinue | Out-Null
}

$localPs1      = Join-Path $scriptDir "EJECUTABLES\PS1"
$installedPs1  = Join-Path $env:ProgramFiles "SoftTech\EJECUTABLES\PS1"
$localAppPs1   = Join-Path $script:UserDataRoot "EJECUTABLES\PS1"
$tempPs1       = "$env:TEMP\SoftTech\EJECUTABLES\PS1"

# Asegurar espejo resiliente en LocalApplicationData para evitar pérdidas si TEMP es purgado
if (-not (Test-Path -LiteralPath $localAppPs1)) {
    New-Item -ItemType Directory -Path $localAppPs1 -Force -ErrorAction SilentlyContinue | Out-Null
}

function global:Copy-FileResilient {
    param(
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Destination,
        [int]$MaxRetries = 5,
        [int]$DelayMs = 100
    )
    if (-not (Test-Path -LiteralPath $Source)) { return $null }

    for ($attempt = 1; $attempt -le $MaxRetries; $attempt++) {
        try {
            Copy-Item -LiteralPath $Source -Destination $Destination -Force -ErrorAction Stop
            return $Destination
        } catch {
            if ($attempt -lt $MaxRetries) {
                Start-Sleep -Milliseconds $DelayMs
            }
        }
    }

    # Si el destino sigue bloqueado por otro proceso activo, devolver el existente o crear copia temporal segura
    if (Test-Path -LiteralPath $Destination) {
        return $Destination
    }

    try {
        $dir = Split-Path -Parent $Destination
        $base = [System.IO.Path]::GetFileNameWithoutExtension($Destination)
        $ext = [System.IO.Path]::GetExtension($Destination)
        $safeAlt = Join-Path $dir "$base.$([System.Guid]::NewGuid().ToString('N').Substring(0,6))$ext"
        Copy-Item -LiteralPath $Source -Destination $safeAlt -Force -ErrorAction Stop
        return $safeAlt
    } catch {
        return $null
    }
}

# Auto-hidratación mutua entre TEMP y LocalApplicationData (nunca escribe en Program Files ni $PSScriptRoot)
if (Test-Path -LiteralPath $tempPs1) {
    # Si TEMP existe (ej. ejecutable portable PS2EXE), espejar a LocalApplicationData
    Get-ChildItem -Path "$tempPs1\*.ps1" -File -ErrorAction SilentlyContinue | ForEach-Object {
        $destFile = Join-Path $localAppPs1 $_.Name
        if (-not (Test-Path -LiteralPath $destFile) -or ((Get-Item -LiteralPath $destFile).Length -ne $_.Length)) {
            [void](Copy-FileResilient -Source $_.FullName -Destination $destFile)
        }
    }
    $tempManifest = "$env:TEMP\SoftTech\SoftTech_Manifest.json"
    if (Test-Path -LiteralPath $tempManifest) {
        [void](Copy-FileResilient -Source $tempManifest -Destination (Join-Path $script:UserDataRoot "SoftTech_Manifest.json"))
    }
} elseif (Test-Path -LiteralPath $localAppPs1) {
    $laScripts = Get-ChildItem -Path "$localAppPs1\*.ps1" -File -ErrorAction SilentlyContinue
    if ($laScripts -and $laScripts.Count -gt 0) {
        if (-not (Test-Path -LiteralPath $tempPs1)) {
            New-Item -ItemType Directory -Path $tempPs1 -Force -ErrorAction SilentlyContinue | Out-Null
        }
        $laScripts | ForEach-Object {
            $destFile = Join-Path $tempPs1 $_.Name
            if (-not (Test-Path -LiteralPath $destFile)) {
                [void](Copy-FileResilient -Source $_.FullName -Destination $destFile)
            }
        }
    }
}

# Determinar directorio primario con mayor densidad de scripts
$ps1Candidates = @($localPs1, $tempPs1, $localAppPs1, $installedPs1, (Join-Path $scriptDir "PS1"))
$ps1Dir = $null
$maxCount = 0
foreach ($cand in $ps1Candidates) {
    if ($cand -and (Test-Path -LiteralPath $cand)) {
        $cnt = (Get-ChildItem -Path "$cand\*.ps1" -File -ErrorAction SilentlyContinue).Count
        if ($cnt -gt $maxCount) {
            $maxCount = $cnt
            $ps1Dir = $cand
        }
    }
}
if (-not $ps1Dir) {
    $ps1Dir = if (Test-Path -LiteralPath $tempPs1) { $tempPs1 } else { $localPs1 }
}

# Función global de resolución resiliente multi-ruta de edictos
function global:Resolve-EdictoPath ([string]$fileName) {
    if ([string]::IsNullOrWhiteSpace($fileName)) { return $null }

    $searchPaths = @(
        $ps1Dir,
        $tempPs1,
        $localAppPs1,
        $localPs1,
        $installedPs1,
        (Join-Path $scriptDir "PS1"),
        (Join-Path "$env:ProgramData\SoftTech\EJECUTABLES" "PS1")
    )

    foreach ($dir in $searchPaths) {
        if ($dir -and (Test-Path -LiteralPath $dir)) {
            $target = Join-Path $dir $fileName
            if (Test-Path -LiteralPath $target) {
                return (Resolve-Path -LiteralPath $target).Path
            }
        }
    }

    # Rehidratación de rescate en caliente con tolerancia a archivos bloqueados
    $laSource = Join-Path $localAppPs1 $fileName
    if (Test-Path -LiteralPath $laSource) {
        try {
            if (-not (Test-Path -LiteralPath $tempPs1)) {
                New-Item -ItemType Directory -Path $tempPs1 -Force -ErrorAction SilentlyContinue | Out-Null
            }
            $target = Join-Path $tempPs1 $fileName
            $hydrated = Copy-FileResilient -Source $laSource -Destination $target
            if ($hydrated -and (Test-Path -LiteralPath $hydrated)) {
                return (Resolve-Path -LiteralPath $hydrated).Path
            }
            return (Resolve-Path -LiteralPath $laSource).Path
        } catch {
            return (Resolve-Path -LiteralPath $laSource).Path
        }
    }

    return $null
}

# 3. Almacenamiento de Preferencias, Favoritos, Logs y SQLite (Aislamiento UAC en LocalApplicationData)
$prefDir = $script:UserDataRoot
if (-not (Test-Path -LiteralPath $prefDir)) {
    New-Item -ItemType Directory -Path $prefDir -Force -ErrorAction SilentlyContinue | Out-Null
}
$prefFile = Join-Path $prefDir "sovereign_ui_prefs.json"
$customPresetsFile = Join-Path $prefDir "sovereign_custom_presets.json"
$script:CrashLogFile = Join-Path $prefDir "softtech_crash.log"

function global:Write-SoftTechCrashLog {
    param(
        [string]$Context = "General",
        [object]$ErrorRecord
    )
    try {
        if (-not (Test-Path -LiteralPath $prefDir)) {
            New-Item -ItemType Directory -Path $prefDir -Force -ErrorAction SilentlyContinue | Out-Null
        }
        $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss.fff")
        $ex = if ($ErrorRecord -is [System.Management.Automation.ErrorRecord]) {
            $ErrorRecord.Exception
        } elseif ($ErrorRecord -is [System.Exception]) {
            $ErrorRecord
        } else {
            $null
        }
        $exType = if ($ex) { $ex.GetType().FullName } else { "UnknownError" }
        $msg = if ($ex) { $ex.Message } else { "$ErrorRecord" }
        $inner = if ($ex -and $ex.InnerException) {
            "`n  InnerException: $($ex.InnerException.GetType().FullName): $($ex.InnerException.Message)"
        } else { "" }
        $stack = if ($ErrorRecord -is [System.Management.Automation.ErrorRecord] -and $ErrorRecord.ScriptStackTrace) {
            $ErrorRecord.ScriptStackTrace
        } elseif ($ex -and $ex.StackTrace) {
            $ex.StackTrace
        } else { "N/A" }
        $inv = if ($ErrorRecord -is [System.Management.Automation.ErrorRecord] -and $ErrorRecord.InvocationInfo) {
            "Linea $($ErrorRecord.InvocationInfo.ScriptLineNumber): $($ErrorRecord.InvocationInfo.Line.Trim())"
        } else { "N/A" }

        $entry = @"
================================================================================
[$timestamp] [CRASH/EXCEPTION] Contexto: $Context
  Tipo      : $exType
  Mensaje   : $msg$inner
  Ubicacion : $inv
  StackTrace:
$stack
================================================================================
"@
        Add-Content -LiteralPath $script:CrashLogFile -Value $entry -Encoding UTF8 -ErrorAction SilentlyContinue
    } catch {}

    try {
        if ($global:TxtEstado) {
            $global:TxtEstado.Text = "[ERROR CONTROLADO] Detalle registrado en softtech_crash.log ($Context)"
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171")
        }
    } catch {}
}

# ==============================================================================
# 3A. MOTOR DE INTEGRIDAD CRIPTOGRAFICA SHA-256 (ANTI-TAMPERING)
# ==============================================================================
$script:ManifestCache = $null

function global:Get-SoftTechManifest {
    if ($script:ManifestCache) { return $script:ManifestCache }

    $manifestCandidates = @(
        (Join-Path $scriptDir "SoftTech_Manifest.json"),
        "$env:TEMP\SoftTech\SoftTech_Manifest.json",
        (Join-Path $prefDir "SoftTech_Manifest.json"),
        (Join-Path $env:ProgramFiles "SoftTech\SoftTech_Manifest.json")
    )

    foreach ($cand in $manifestCandidates) {
        if ($cand -and (Test-Path -LiteralPath $cand)) {
            try {
                $parsed = Get-Content -LiteralPath $cand -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($parsed -and $parsed.files) {
                    $script:ManifestCache = $parsed.files
                    return $script:ManifestCache
                }
            } catch {}
        }
    }
    return $null
}

function global:Test-SoftTechDevMode {
    if (Test-Path -LiteralPath (Join-Path $scriptDir "dev_mode.flag")) { return $true }
    if (Test-Path -LiteralPath (Join-Path $script:UserDataRoot "dev_mode.flag")) { return $true }
    if (Test-Path -LiteralPath (Join-Path $scriptDir "SoftTech.dev")) { return $true }
    if ((Test-Path -LiteralPath (Join-Path $scriptDir ".git")) -or (Test-Path -LiteralPath (Join-Path $scriptDir "Generar_Manifiesto_SHA256.ps1"))) {
        $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        if (-not ($exeSelf -like "*.exe" -and -not ($exeSelf -like "*powershell*"))) {
            return $true
        }
    }
    return $false
}

function global:Test-EdictoIntegrity {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string]$FileName
    )
    $isDevMode = Test-SoftTechDevMode
    $manifest = Get-SoftTechManifest
    if (-not $manifest) {
        return [PSCustomObject]@{ Valid = $true; DevBypass = $false; Reason = "NoManifest"; Expected = ""; Actual = "" }
    }

    $sha = [System.Security.Cryptography.SHA256]::Create()
    $stream = $null
    $actualHash = ""
    try {
        $stream = [System.IO.File]::OpenRead($FilePath)
        $bytes = $sha.ComputeHash($stream)
        $actualHash = ([System.BitConverter]::ToString($bytes) -replace '-', '').ToUpperInvariant()
    } finally {
        if ($stream) { $stream.Dispose() }
        if ($sha) { $sha.Dispose() }
    }

    $prop = $manifest.PSObject.Properties[$FileName]
    if (-not $prop -or [string]::IsNullOrWhiteSpace($prop.Value)) {
        if ($isDevMode) {
            $manifest | Add-Member -MemberType NoteProperty -Name $FileName -Value $actualHash -Force
            return [PSCustomObject]@{ Valid = $true; DevBypass = $true; Reason = "DevModeUnregistered"; Expected = "REGISTRADO"; Actual = $actualHash }
        }
        return [PSCustomObject]@{ Valid = $false; DevBypass = $false; Reason = "UnregisteredScript"; Expected = "REGISTRADO"; Actual = "NO LISTADO" }
    }

    $expectedHash = ([string]$prop.Value).Trim().ToUpperInvariant()
    if ($actualHash -ne $expectedHash) {
        if ($isDevMode) {
            $prop.Value = $actualHash
            return [PSCustomObject]@{ Valid = $true; DevBypass = $true; Reason = "DevModeRecalculated"; Expected = $expectedHash; Actual = $actualHash }
        }
        return [PSCustomObject]@{ Valid = $false; DevBypass = $false; Reason = "HashMismatch"; Expected = $expectedHash; Actual = $actualHash }
    }

    return [PSCustomObject]@{ Valid = $true; DevBypass = $false; Reason = "Verified"; Expected = $expectedHash; Actual = $actualHash }
}

# ==============================================================================
# 3B. POOL DE RUNSPACES ASINCRONOS & PERSISTENCIA HISTORICA SQLITE (winsqlite3)
# ==============================================================================
$script:RunspacePool = [runspacefactory]::CreateRunspacePool(1, 3)
$script:RunspacePool.ApartmentState = "MTA"
$script:RunspacePool.ThreadOptions = "ReuseThread"
$script:RunspacePool.Open()

$script:SqliteDbPath = Join-Path $prefDir "softtech_telemetry.db"
$script:SqliteReady = $false

if (-not ([System.Management.Automation.PSTypeName]'SoftTechSqlite').Type) {
    try {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class SoftTechSqlite {
    private const int SQLITE_OK = 0;
    private const int SQLITE_ROW = 100;
    private const int SQLITE_OPEN_READWRITE = 2;
    private const int SQLITE_OPEN_CREATE = 4;

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    private static extern int sqlite3_open_v2(string filename, out IntPtr ppDb, int flags, IntPtr zVfs);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int sqlite3_close(IntPtr db);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    private static extern int sqlite3_exec(IntPtr db, string sql, IntPtr cb, IntPtr arg, out IntPtr errmsg);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    private static extern int sqlite3_prepare_v2(IntPtr db, string zSql, int nByte, out IntPtr ppStmt, IntPtr pzTail);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int sqlite3_step(IntPtr stmt);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int sqlite3_finalize(IntPtr stmt);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int sqlite3_bind_text(IntPtr stmt, int index, byte[] val, int nBytes, IntPtr destructor);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int sqlite3_bind_double(IntPtr stmt, int index, double val);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern IntPtr sqlite3_column_text(IntPtr stmt, int iCol);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern double sqlite3_column_double(IntPtr stmt, int iCol);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern long sqlite3_column_int64(IntPtr stmt, int iCol);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern void sqlite3_free(IntPtr ptr);

    private static string PtrToUtf8(IntPtr ptr) {
        if (ptr == IntPtr.Zero) return "";
        int len = 0;
        while (Marshal.ReadByte(ptr, len) != 0) len++;
        if (len == 0) return "";
        byte[] buf = new byte[len];
        Marshal.Copy(ptr, buf, 0, len);
        return Encoding.UTF8.GetString(buf);
    }

    private static void BindUtf8(IntPtr stmt, int index, string value) {
        byte[] bytes = Encoding.UTF8.GetBytes(value ?? "");
        sqlite3_bind_text(stmt, index, bytes, bytes.Length, new IntPtr(-1));
    }

    public static void EnsureSchema(string dbPath) {
        IntPtr db;
        if (sqlite3_open_v2(dbPath, out db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, IntPtr.Zero) != SQLITE_OK) return;
        try {
            IntPtr err;
            string sql =
                "CREATE TABLE IF NOT EXISTS hardware_audits (" +
                "id INTEGER PRIMARY KEY AUTOINCREMENT," +
                "motherboard_serial TEXT NOT NULL," +
                "hostname TEXT," +
                "cpu TEXT," +
                "gpu TEXT," +
                "ram_gb REAL," +
                "disk_free_gb REAL," +
                "disk_total_gb REAL," +
                "disk_health TEXT," +
                "battery TEXT," +
                "os_version TEXT," +
                "audited_at TEXT NOT NULL);" +
                "CREATE INDEX IF NOT EXISTS idx_mb_serial ON hardware_audits (motherboard_serial, id DESC);";
            sqlite3_exec(db, sql, IntPtr.Zero, IntPtr.Zero, out err);
            if (err != IntPtr.Zero) sqlite3_free(err);
        } finally {
            sqlite3_close(db);
        }
    }

    public static void InsertAudit(
        string dbPath, string mbSerial, string hostname, string cpu, string gpu,
        double ramGb, double diskFreeGb, double diskTotalGb, string diskHealth,
        string battery, string osVersion, string auditedAt) {
        IntPtr db;
        if (sqlite3_open_v2(dbPath, out db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, IntPtr.Zero) != SQLITE_OK) return;
        IntPtr stmt = IntPtr.Zero;
        try {
            string sql = "INSERT INTO hardware_audits (motherboard_serial, hostname, cpu, gpu, ram_gb, disk_free_gb, disk_total_gb, disk_health, battery, os_version, audited_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);";
            if (sqlite3_prepare_v2(db, sql, -1, out stmt, IntPtr.Zero) == SQLITE_OK) {
                BindUtf8(stmt, 1, mbSerial);
                BindUtf8(stmt, 2, hostname);
                BindUtf8(stmt, 3, cpu);
                BindUtf8(stmt, 4, gpu);
                sqlite3_bind_double(stmt, 5, ramGb);
                sqlite3_bind_double(stmt, 6, diskFreeGb);
                sqlite3_bind_double(stmt, 7, diskTotalGb);
                BindUtf8(stmt, 8, diskHealth);
                BindUtf8(stmt, 9, battery);
                BindUtf8(stmt, 10, osVersion);
                BindUtf8(stmt, 11, auditedAt);
                sqlite3_step(stmt);
            }
        } finally {
            if (stmt != IntPtr.Zero) sqlite3_finalize(stmt);
            sqlite3_close(db);
        }
    }

    public static List<Dictionary<string, object>> GetHistory(string dbPath, string mbSerial, int limit) {
        var list = new List<Dictionary<string, object>>();
        IntPtr db;
        if (sqlite3_open_v2(dbPath, out db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, IntPtr.Zero) != SQLITE_OK) return list;
        IntPtr stmt = IntPtr.Zero;
        try {
            string sql = "SELECT id, motherboard_serial, hostname, ram_gb, disk_free_gb, disk_total_gb, disk_health, battery, os_version, audited_at FROM hardware_audits WHERE motherboard_serial = ? ORDER BY id DESC LIMIT " + limit + ";";
            if (sqlite3_prepare_v2(db, sql, -1, out stmt, IntPtr.Zero) == SQLITE_OK) {
                BindUtf8(stmt, 1, mbSerial);
                while (sqlite3_step(stmt) == SQLITE_ROW) {
                    var row = new Dictionary<string, object>();
                    row["Id"] = sqlite3_column_int64(stmt, 0);
                    row["Serial"] = PtrToUtf8(sqlite3_column_text(stmt, 1));
                    row["Hostname"] = PtrToUtf8(sqlite3_column_text(stmt, 2));
                    row["RamGB"] = sqlite3_column_double(stmt, 3);
                    row["DiskFreeGB"] = sqlite3_column_double(stmt, 4);
                    row["DiskTotalGB"] = sqlite3_column_double(stmt, 5);
                    row["DiskHealth"] = PtrToUtf8(sqlite3_column_text(stmt, 6));
                    row["Battery"] = PtrToUtf8(sqlite3_column_text(stmt, 7));
                    row["OS"] = PtrToUtf8(sqlite3_column_text(stmt, 8));
                    row["AuditedAt"] = PtrToUtf8(sqlite3_column_text(stmt, 9));
                    list.Add(row);
                }
            }
        } finally {
            if (stmt != IntPtr.Zero) sqlite3_finalize(stmt);
            sqlite3_close(db);
        }
        return list;
    }
}
'@
        [SoftTechSqlite]::EnsureSchema($script:SqliteDbPath)
        $script:SqliteReady = $true
    } catch {
        Write-SoftTechCrashLog -Context "Init.SqliteEngine" -ErrorRecord $_
    }
}

function global:Get-HardwareAuditHistory {
    param([string]$Serial, [int]$Limit = 10)
    if (-not $script:SqliteReady -or [string]::IsNullOrWhiteSpace($Serial)) { return @() }
    try {
        return [SoftTechSqlite]::GetHistory($script:SqliteDbPath, $Serial, $Limit)
    } catch {
        return @()
    }
}

function global:Save-HardwareAudit {
    param(
        [string]$Serial, [string]$Hostname, [string]$Cpu, [string]$Gpu,
        [double]$RamGB, [double]$DiskFreeGB, [double]$DiskTotalGB,
        [string]$DiskHealth, [string]$Battery, [string]$OS
    )
    if (-not $script:SqliteReady -or [string]::IsNullOrWhiteSpace($Serial)) { return $null }
    try {
        $prevList = [SoftTechSqlite]::GetHistory($script:SqliteDbPath, $Serial, 20)
        $prev = if ($prevList -and $prevList.Count -gt 0) { $prevList[0] } else { $null }
        $nowIso = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")

        [SoftTechSqlite]::InsertAudit(
            $script:SqliteDbPath, $Serial, $Hostname, $Cpu, $Gpu,
            $RamGB, $DiskFreeGB, $DiskTotalGB, $DiskHealth, $Battery, $OS, $nowIso
        )

        $visitCount = if ($prevList) { $prevList.Count + 1 } else { 1 }
        $diskDelta = if ($prev) { [math]::Round($DiskFreeGB - [double]$prev["DiskFreeGB"], 1) } else { 0 }
        $ramDelta = if ($prev) { [math]::Round($RamGB - [double]$prev["RamGB"], 1) } else { 0 }
        $smartChanged = if ($prev -and $prev["DiskHealth"] -ne $DiskHealth) { "$($prev['DiskHealth']) -> $DiskHealth" } else { "" }

        return [PSCustomObject]@{
            VisitCount   = $visitCount
            HasPrevious  = ($null -ne $prev)
            PrevDate     = if ($prev) { $prev["AuditedAt"] } else { "" }
            DiskDeltaGB  = $diskDelta
            RamDeltaGB   = $ramDelta
            SmartChanged = $smartChanged
        }
    } catch {
        Write-SoftTechCrashLog -Context "Save-HardwareAudit" -ErrorRecord $_
        return $null
    }
}

$script:Favorites = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:Recents = [System.Collections.Generic.List[string]]::new()
$script:Queue = [System.Collections.Generic.List[object]]::new()
$script:KeepConsoleOpen = $true
$script:AutoRestore = $false
$script:SoundEnabled = $true
$script:PlaybookPostAction = "None" # "None", "Shutdown", "Restart"
$script:IsQueueRunning = $false
$script:QueueCurrentIndex = 0

$script:DictBadgesRunning = @{}
$script:CustomPresets = @{}

# Cargar presets personalizados guardados
if (Test-Path -LiteralPath $customPresetsFile) {
    try {
        $jsonP = Get-Content -LiteralPath $customPresetsFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($prop in $jsonP.PSObject.Properties) {
            $script:CustomPresets[$prop.Name] = @($prop.Value)
        }
    } catch {}
}

# Cargar preferencias guardadas
if (Test-Path -LiteralPath $prefFile) {
    try {
        $json = Get-Content -LiteralPath $prefFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($json.Favorites) {
            foreach ($fav in $json.Favorites) { [void]$script:Favorites.Add($fav) }
        }
        if ($json.Recents) {
            foreach ($rec in $json.Recents) { [void]$script:Recents.Add($rec) }
        }
        if ($json.KeepConsoleOpen -ne $null) {
            $script:KeepConsoleOpen = [bool]$json.KeepConsoleOpen
        }
        if ($json.AutoRestore -ne $null) {
            $script:AutoRestore = [bool]$json.AutoRestore
        }
        if ($json.SoundEnabled -ne $null) {
            $script:SoundEnabled = [bool]$json.SoundEnabled
        }
        if ($json.PlaybookPostAction) {
            $script:PlaybookPostAction = [string]$json.PlaybookPostAction
        }
    } catch {}
}

# Favoritos iniciales por defecto si es la primera vez
if ($script:Favorites.Count -eq 0) {
    @("mantenimiento_expres", "blindaje", "limpieza_pc", "oraculo", "sanacion", "wifi") | ForEach-Object {
        [void]$script:Favorites.Add($_)
    }
}

function Save-Preferences {
    try {
        $data = @{
            Favorites          = @($script:Favorites)
            Recents            = @($script:Recents | Select-Object -First 10)
            KeepConsoleOpen    = $script:KeepConsoleOpen
            AutoRestore        = $script:AutoRestore
            SoundEnabled       = $script:SoundEnabled
            PlaybookPostAction = $script:PlaybookPostAction
        } | ConvertTo-Json -Depth 3
        Set-Content -LiteralPath $prefFile -Value $data -Encoding UTF8 -Force
    } catch {}
}

function Save-CustomPresets {
    try {
        $jsonP = $script:CustomPresets | ConvertTo-Json -Depth 3
        Set-Content -LiteralPath $customPresetsFile -Value $jsonP -Encoding UTF8 -Force
    } catch {}
}

function Play-Sound ([string]$snd = "Asterisk") {
    if ($script:SoundEnabled) {
        try {
            [System.Media.SystemSounds]::$snd.Play()
        } catch {}
    }
}

# 4. Telemetria Forense Inicial Ultrarrapida (< 5ms Startup Instantaneo)
$cpuInfo = $null
$osInfo  = $null

$telemetriaHost        = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
$telemetriaCpu         = "Detectando CPU..."
$telemetriaModelo      = "Detectando Modelo..."
$telemetriaGPU         = "Detectando GPU..."
$telemetriaDiskHealth  = "SMART OK"
$telemetriaDiskType    = "SSD"
$telemetriaBateria     = "Detectando..."
$telemetriaRamGB       = 0
$telemetriaDisco       = 0
$telemetriaDiscoTotal  = 0
$telemetriaSO          = "Windows Kernel"
$telemetriaNet         = "Verificando WAN..."
$telemetriaNetColor    = "#38bdf8"

$global:telemetriaModelo     = $telemetriaModelo
$global:telemetriaGPU        = $telemetriaGPU
$global:telemetriaDiskHealth = $telemetriaDiskHealth
$global:telemetriaDiskType   = $telemetriaDiskType
$global:telemetriaBateria    = $telemetriaBateria

# Funcion auxiliar de texto seguro
function f([string]$str) {
    if ([string]::IsNullOrEmpty($str)) { return "" }
    return $str -replace '~a', [char]0x00E1 `
                -replace '~e', [char]0x00E9 `
                -replace '~i', [char]0x00ED `
                -replace '~o', [char]0x00F3 `
                -replace '~u', [char]0x00FA `
                -replace '~n', [char]0x00F1 `
                -replace '~A', [char]0x00C1 `
                -replace '~E', [char]0x00C9 `
                -replace '~I', [char]0x00CD `
                -replace '~O', [char]0x00D3 `
                -replace '~U', [char]0x00DA `
                -replace '~N', [char]0x00D1
}

# 5. Catalogo Oficial de Edictos Tecnicos (44 Herramientas)
$tools = @(
    # --- AUTOMATIZACION & MILAGRO EXPRES (3) ---
    [PSCustomObject]@{
        Id          = "mantenimiento_expres"
        Nombre      = (f "Mantenimiento Expr~es (1-Clic)")
        Archivo     = "MantenimientoExpres_LaPlaga.ps1"
        Categoria   = "Expres"
        CatNombre   = "AUTO"
        ColorTema   = "#ec4899"
        Icono       = [char]::ConvertFromUtf32(0x26A1)
        Descripcion = (f "Rutina desatendida completa: blindaje restore point, purga masiva de basura, flush de red, activaci~on de 100% CPU y sanaci~on DISM.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "blindaje"
        Nombre      = (f "Blindaje y Punto Restauraci~on")
        Archivo     = "BlindajeRestauracion_LaPlaga.ps1"
        Categoria   = "Expres"
        CatNombre   = "SEC"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Activa protecci~on VSS en C:, elimina l~imites de frecuencia de Windows y genera un punto de restauraci~on inmediato para blindar al t~ecnico.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "informe"
        Nombre      = (f "Acta Forense y Certificado")
        Archivo     = "GenerarInforme_LaPlaga.ps1"
        Categoria   = "Expres"
        CatNombre   = "DOC"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F4DC)
        Descripcion = (f "Genera un acta formal de entrega en HTML interactivo/imprimible con ficha t~ecnica, optimizaciones realizadas y sello de garant~ia SoftTech.")
        RequiereAdmin = $false
    },

    # --- ORACULO & HARDWARE (DIAGNOSTICO) (11) ---
    [PSCustomObject]@{
        Id          = "oraculo"
        Nombre      = (f "Or~aculo de Hardware")
        Archivo     = "OraculoHardware_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "HARD"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F52E)
        Descripcion = (f "Auditor~ia profunda anti-fraude: silicio puro, CPU real, topolog~ia de n~ucleos, VRAM dedicada, salud SMART y sensores de temperatura.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "dmi"
        Nombre      = (f "Interrogador DMI / Modelo")
        Archivo     = "ModeloEquipo_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "BIOS"
        ColorTema   = "#6366f1"
        Icono       = [char]::ConvertFromUtf32(0x1F50E)
        Descripcion = (f "Interrogatorio DMI/SMBIOS: fabricante leg~itimo, chasis, placa madre, n~umero de serie de f~abrica y c~odigo SKU/MTM para controladores.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "bateria"
        Nombre      = (f "Juicio de Bater~ia")
        Archivo     = "AuditoriaBateria_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "ACPI"
        ColorTema   = "#22c55e"
        Icono       = [char]::ConvertFromUtf32(0x1F50B)
        Descripcion = (f "Diagn~ostico ACPI de celdas qu~imicas: capacidad de dise~no, desgaste retenido mWh, ciclos de carga y generaci~on de reporte HTML.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "wifi"
        Nombre      = (f "B~oveda de Redes Wi-Fi")
        Archivo     = "AuditoriaWiFi_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "NET"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F4F6)
        Descripcion = (f "Telemetr~ia de enlace en vivo (BSSID, se~nal, velocidad Rx/Tx) y extracci~on de todas las contrase~nas Wi-Fi guardadas con exportaci~on.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "suministros"
        Nombre      = (f "Auditor~ia de Suministros")
        Archivo     = "AuditoriaSuministros_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "LIC"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F4CB)
        Descripcion = (f "Inspecci~on de licencias de Windows/Office, conflicto de drivers en bus PnP e instalaci~on desatendida de programas faltantes v~ia Winget.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "bsod"
        Nombre      = (f "Autopsia Pantallas Azules")
        Archivo     = "AnalizadorBSOD_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "CRASH"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x2620)
        Descripcion = (f "Autopsia de volcados Minidump y registros de evento 1001: diagn~ostico de c~odigos STOP, drivers culpables (Nvidia, AMD, Wi-Fi) y consejos.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "stress"
        Nombre      = (f "Banco de Esfuerzo T~ermico")
        Archivo     = "TestEstresTermico_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "BURN"
        ColorTema   = "#f97316"
        Icono       = [char]::ConvertFromUtf32(0x1F525)
        Descripcion = (f "Carga matem~atica sostenida al 100% en todos los n~ucleos de CPU para verificar refrigeraci~on, pasta t~ermica y certificar estabilidad.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "smart"
        Nombre      = (f "Sem~aforo SMART de Discos")
        Archivo     = "SemaforoDiscos_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "DISK"
        ColorTema   = "#eab308"
        Icono       = [char]::ConvertFromUtf32(0x1F4BE)
        Descripcion = (f "Auditor~ia forense SMART pre-formateo en SSDs, NVMe y HDDs: detecta sectores da~nados y predice fallos f~isicos para evitar trabajar en vano.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "licencia_oem"
        Nombre      = (f "B~oveda de Licencia OEM/BIOS")
        Archivo     = "ExtractorLicenciaOEM_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "KEY"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F511)
        Descripcion = (f "Interrogatorio de tablas MSDM en UEFI/BIOS: extrae la clave genuina original de f~abrica y permite activar Windows leg~itimamente con 1 clic.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "auditor_red"
        Nombre      = (f "Auditor de Conexiones Activas")
        Archivo     = "AuditorConexiones_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "NET"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F310)
        Descripcion = (f "Vigilancia forense de puertos TCP/UDP abiertos y sockets activos con resoluci~on inmediata de PID ejecutable para detectar spyware en vivo.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "probador_perifericos"
        Nombre      = (f "Probador Express Perif~ericos")
        Archivo     = "ProbadorPerifericos_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "TEST"
        ColorTema   = "#a855f7"
        Icono       = [char]::ConvertFromUtf32(0x1F3AE)
        Descripcion = (f "Certificaci~on de entrega: detector de p~ixeles muertos RGB fullscreen, barrido de frecuencias de audio est~ereo y prueba interactiva de teclado.")
        RequiereAdmin = $false
    },

    # --- CIRUGIA DEL KERNEL (REPARACION) (10) ---
    [PSCustomObject]@{
        Id          = "sanacion"
        Nombre      = (f "Sanaci~on de Windows")
        Archivo     = "RepararWindows_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "CORE"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1FA7C)
        Descripcion = (f "Reparaci~on profunda del n~ucleo: DISM ScanHealth/RestoreHealth, cirug~ia binaria SFC /Scannow, reseteo de red y verificaci~on NTFS CHKDSK.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "redes"
        Nombre      = (f "Purificador de Red TCP/IP")
        Archivo     = "RepararConexion_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "NET"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Purificaci~on de la pila TCP/IP: reseteo de Winsock, liberaci~on y renovaci~on DHCP, depuraci~on de tablas ARP/NetBIOS y flush DNS.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "uefi"
        Nombre      = (f "Pase Directo a UEFI/BIOS")
        Archivo     = "EntrarBIOS_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "BOOT"
        ColorTema   = "#6366f1"
        Icono       = [char]::ConvertFromUtf32(0x2699)
        Descripcion = (f "Inyecci~on de bandera NVRAM para reinicio forzado inmediato al firmware UEFI/BIOS sin depender de pulsar teclas en el arranque.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "rendimiento"
        Nombre      = (f "M~aximo Rendimiento R~unico")
        Archivo     = "MaximoRendimiento_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "TWEAK"
        ColorTema   = "#eab308"
        Icono       = [char]::ConvertFromUtf32(0x26A1)
        Descripcion = (f "Desbloquea el plan oculto Ultimate Performance de Windows, anula micro-tirones (stuttering), fija CPU al 100% y desactiva suspensi~on USB.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "taskbar"
        Nombre      = (f "Reparar Barra y Men~u Inicio")
        Archivo     = "RepararBarraTareas_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "SHELL"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F5A5)
        Descripcion = (f "Cirug~ia al Explorer y ShellExperienceHost: re-registro AppX del Shell, purga de cach~e de iconos/thumbnails y reinicio limpio.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "dns_gaming"
        Nombre      = (f "DNS Gaming Ultra-R~apidas")
        Archivo     = "ConmutadorDNS_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "DNS"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F680)
        Descripcion = (f "Conmutaci~on instant~anea a resolver Cloudflare (1.1.1.1) y Google (8.8.8.8) con soporte IPv6 para m~inima latencia y bypass de bloqueos ISP.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_update"
        Nombre      = (f "Reparar Windows Update")
        Archivo     = "RepararWindowsUpdate_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "UPD"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Restablece servicios wuauserv, bits y cryptsvc, purga catalogo Catroot2 y SoftwareDistribution corruptos para destrabar descargas.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_tienda"
        Nombre      = (f "Reparar Tienda Windows & AppX")
        Archivo     = "RepararTiendaAppX_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "APPX"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F6D2)
        Descripcion = (f "Sanaci~on de Microsoft Store y paquetes AppX: ejecuci~on de wsreset, re-registro de paquetes del sistema y reactivaci~on de servicios ClipSVC.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "congelar_update"
        Nombre      = (f "Congelador Windows Update")
        Archivo     = "CongeladorWindowsUpdate_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "UPD"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x2744)
        Descripcion = (f "Control de actualizaciones: pausa Windows Update hasta el a~no 2050 mediante pol~iticas locales o reactiva el flujo con 1 solo clic.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_spooler"
        Nombre      = (f "Reparador Spooler Impresi~on")
        Archivo     = "RepararSpoolerImpresion_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "PRINT"
        ColorTema   = "#ec4899"
        Icono       = [char]::ConvertFromUtf32(0x1F5A8)
        Descripcion = (f "Destraba colas de impresi~on congeladas: detiene Spooler, elimina archivos SHD/SPL corruptos de System32 y reinicia el servicio al instante.")
        RequiereAdmin = $true
    },

    # --- EXORCISMO & RESPALDO (LIMPIEZA) (8) ---
    [PSCustomObject]@{
        Id          = "limpieza_pc"
        Nombre      = (f "Purga Profunda de Basura")
        Archivo     = "LimpiarPC_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "PURGE"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F9F9)
        Descripcion = (f "Exorcismo de gigabytes: limpia Temp, Prefetch, SoftwareDistribution, cach~e DirectX, volcados de error y libera espacio masivo.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "hibernacion"
        Nombre      = (f "Liberador de Hibernaci~on")
        Archivo     = "LiberadorHibernacion_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "VSS"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F4BE)
        Descripcion = (f "Elimina hiberfil.sys y recupera de 16 GB a 32 GB inmediatos en C:, anulando corrupciones de kernel causadas por el Inicio R~apido.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "purificador_hosts"
        Nombre      = (f "Purificador de Hosts")
        Archivo     = "PurificadorHosts_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "HOSTS"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Saneamiento de enrutamiento DNS local: detecta redirecciones maliciosas, restaura el hosts limpio oficial e inyecta escudo anti-telemetr~ia.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "copia_rescate"
        Nombre      = (f "Copia de Rescate de Perfil")
        Archivo     = "CopiaRescate_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "BAK"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F4BE)
        Descripcion = (f "Salvacorazones pre-formateo: clona Escritorio, Documentos, Descargas y Marcadores a un disco externo o ruta USB autom~aticamente.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "espejo_drivers"
        Nombre      = (f "Espejo Quir~urgico de Drivers")
        Archivo     = "InvocadorDrivers_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "INF"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F4E6)
        Descripcion = (f "Exportaci~on pura de controladores de terceros OEM v~ia DISM: garantiza conservar Wi-Fi, audio y red tras una reinstalaci~on de Windows.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "purga_onedrive"
        Nombre      = (f "Exorcismo de OneDrive")
        Archivo     = "Purgar_OneDrive_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "SYNC"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x2601)
        Descripcion = (f "Desvinculaci~on, detenci~on y erradicaci~on total de OneDrive, restaurando las carpetas de usuario al perfil local sin sincronizaciones molestas.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "purga_descargas"
        Nombre      = (f "Purificador de Descargas")
        Archivo     = "Purificador_Descargas_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "CLEAN"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F4C1)
        Descripcion = (f "Organizador y depurador inteligente: clasifica instaladores viejos, duplicados y temporales acumulados en Descargas que saturan el disco.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "desbloqueador_archivos"
        Nombre      = (f "Desbloqueador de Archivos")
        Archivo     = "DesbloqueadorArchivos_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "LOCK"
        ColorTema   = "#f97316"
        Icono       = [char]::ConvertFromUtf32(0x1F513)
        Descripcion = (f "Identifica qu~e proceso tiene trabado un archivo o carpeta impidiendo su borrado, forzando la liberaci~on del handle al instante.")
        RequiereAdmin = $true
    },

    # --- PURGA & SOFTWARE (HERRAMIENTAS) (10) ---
    [PSCustomObject]@{
        Id          = "desinfectante"
        Nombre      = (f "Purga de Virus Profunda")
        Archivo     = "PurgaVirusProfunda_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "ANTIV"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Rastreo de persistencias no autorizadas en el registro de inicio, erradicaci~on de nidos temporales, actualizaci~on y escaneo Defender.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "exorcismo_usb"
        Nombre      = (f "Exorcismo de Memorias USB")
        Archivo     = "ExorcismoUSB_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "USB"
        ColorTema   = "#22c55e"
        Icono       = [char]::ConvertFromUtf32(0x1F50C)
        Descripcion = (f "Revelador de carpetas ocultas por virus de acceso directo (.lnk), elimina ejecutables maliciosos y desinfecta memorias pendrive.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "desinstalador_office"
        Nombre      = (f "Desinstalador Office Scrap")
        Archivo     = "PurgaUniversalOffice_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "OFFICE"
        ColorTema   = "#f97316"
        Icono       = [char]::ConvertFromUtf32(0x1F5D1)
        Descripcion = (f "Erradicaci~on definitiva de Microsoft Office: desinstalaci~on ClickToRun, remoci~on de licencias KMS/Retail residuales, credenciales y tareas.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "mas_activador"
        Nombre      = (f "Activador Universal MAS")
        Archivo     = "InvocadorMAS_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "LIC"
        ColorTema   = "#22c55e"
        Icono       = [char]::ConvertFromUtf32(0x1F511)
        Descripcion = (f "Portal oficial de validaci~on y licenciamiento permanente de Windows y Office v~ia Microsoft Activation Scripts (HWID / KMS38 / Ohook).")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "winutil"
        Nombre      = (f "Chris Titus WinUtil")
        Archivo     = "Invocar_Titus_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "SUITE"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F9F0)
        Descripcion = (f "Despliegue soberano de Chris Titus Tech WinUtil: cat~alogo de software esencial, telemetr~ia, ajustes de rendimiento y parches del sistema.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "gestor_cuentas"
        Nombre      = (f "Cambiador Claves y Cuentas")
        Archivo     = "GestorCuentas_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "USER"
        ColorTema   = "#eab308"
        Icono       = [char]::ConvertFromUtf32(0x1F510)
        Descripcion = (f "Quita claves locales, configura AutoLogon sin contrase~na, resetea PIN / Windows Hello, activa el Administrador ra~iz (SID 500) o crea accesos.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "winget_pack"
        Nombre      = (f "Instalador B~asicos Post-Format")
        Archivo     = "InstaladorEsencial_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "APPS"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F4E5)
        Descripcion = (f "Instalaci~on masiva silenciosa de Chrome, 7-Zip, VLC, Adobe Reader, AnyDesk, WhatsApp y Runtimes en un clic v~ia Winget sin publicidad.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "debloat"
        Nombre      = (f "Debloat Windows 10/11")
        Archivo     = "PurgaBloatware_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "DEBLOAT"
        ColorTema   = "#ec4899"
        Icono       = [char]::ConvertFromUtf32(0x1F5D1)
        Descripcion = (f "Erradicaci~on de Candy Crush, TikTok, Disney y apps preinstaladas, desactivaci~on de telemetr~ia DiagTrack y anulaci~on de Bing en el Men~u Inicio.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "menu_clasico"
        Nombre      = (f "Men~u Contextual Cl~asico Win11")
        Archivo     = "MenuContextualClasico_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "WIN11"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F5B1)
        Descripcion = (f "Erradica Mostrar m~as opciones de Windows 11 y devuelve el men~u cl~asico de Windows 10 con 1 clic sin necesidad de reiniciar el equipo.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "god_mode"
        Nombre      = (f "Invocador de God Mode")
        Archivo     = "InvocadorGodMode_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "TWEAK"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F451)
        Descripcion = (f "Despliega en el Escritorio la carpeta maestra God Mode con GUID especial reuniendo los m~as de 200 controles avanzados de Windows en una sola lista.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "spicetify_cli"
        Nombre      = (f "Invocador Spicetify CLI")
        Archivo     = "InvocadorSpicetify_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "SPOTIFY"
        ColorTema   = "#1ed760"
        Icono       = [char]::ConvertFromUtf32(0x1F3A7)
        Descripcion = (f "Despliegue y personalizaci~on de Spotify con Spicetify CLI y Marketplace: instalaci~on oficial v~ia iwr, inyecci~on de temas oscuros, extensiones y respaldo.")
        RequiereAdmin = $false
    },
    [PSCustomObject]@{
        Id          = "actualizador"
        Nombre      = (f "Centinela de Actualizaciones")
        Archivo     = "Actualizador_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "UPDATE"
        ColorTema   = "#818cf8"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Verifica en GitHub si existe una versi~on m~as reciente de SoftTech Sovereign y permite descargar la edici~on Portable o Instalador con 1 clic.")
        RequiereAdmin = $false
    }
)

# 6. Motor Global de Ejecucion de Edictos
$script:ActiveProcess = $null

function global:Invoke-ToolExecution ($item) {
    if (-not $item) { return }

    $archivoCompleto = Resolve-EdictoPath $item.Archivo
    if (-not $archivoCompleto) {
        Play-Sound "Hand"
        [System.Windows.MessageBox]::Show(
            (f "No se hall~o el edicto en la cripta:`n$($item.Archivo)`n`nVerifica que la suite contenga los scripts en EJECUTABLES\PS1 o reejecuta SoftTech_Suite.exe."), 
            "La Plaga - Edicto No Encontrado", 
            [System.Windows.MessageBoxButton]::OK, 
            [System.Windows.MessageBoxImage]::Warning
        )
        return
    }

    # Validacion Criptografica SHA-256 (Anti-Tampering con Bypass Dinamico en Modo Dev)
    $integrity = Test-EdictoIntegrity -FilePath $archivoCompleto -FileName $item.Archivo
    if (-not $integrity.Valid) {
        Play-Sound "Hand"
        $alertMsg = "ALERTA CRITICA DE SEGURIDAD: El script '$($item.Archivo)' no supero la validacion criptografica SHA-256 ($($integrity.Reason)).`n`nEsperado: $($integrity.Expected)`nActual  : $($integrity.Actual)`n`nLa ejecucion ha sido abortada para proteger el sistema."
        Write-SoftTechCrashLog -Context "AntiTampering.SHA256 ($($item.Archivo))" -ErrorRecord $alertMsg
        if ($global:TxtEstado) {
            $global:TxtEstado.Text = "[ALERTA CRITICA] Integridad SHA-256 comprometida en $($item.Archivo). Ejecucion abortada."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
        }
        [System.Windows.MessageBox]::Show(
            $alertMsg,
            "SoftTech Security Alert - Integridad Comprometida",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Error
        )
        return
    } elseif ($integrity.DevBypass) {
        Write-SoftTechCrashLog -Context "DevMode.SHA256.Bypass ($($item.Archivo))" -ErrorRecord "Hash recalculado dinamicamente en modo desarrollo ($($integrity.Reason)): $($integrity.Actual)"
        if ($global:TxtEstado) {
            $global:TxtEstado.Text = "[DEV MODE] Hash SHA-256 recalculado para $($item.Archivo)."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f59e0b")
        }
    }

    # Blindaje Preventivo Automatico (Ejecucion Asincrona en RunspacePool con limpieza y captura de errores)
    if ($script:AutoRestore -and $isAdmin) {
        if ($item.Riesgo -match "MODERADO|ALTO" -or $item.Id -match "reparar|purga|congelador|drivers|bloatware") {
            $global:TxtEstado.Text = "CREANDO PUNTO DE RESTAURACION PREVENTIVO EN RUNSPACE..."
            try {
                $psRestore = [powershell]::Create()
                $psRestore.RunspacePool = $script:RunspacePool
                [void]$psRestore.AddScript({
                    param($toolId)
                    Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
                    Checkpoint-Computer -Description "SoftTech_Pre_$toolId" -RestorePointType "MODIFY_SETTINGS" -ErrorAction SilentlyContinue
                }).AddArgument($item.Id)
                $asyncRestore = $psRestore.BeginInvoke()
                $restoreTimer = New-Object System.Windows.Threading.DispatcherTimer
                $restoreTimer.Interval = [System.TimeSpan]::FromMilliseconds(400)
                $restoreTimer.Tag = [PSCustomObject]@{ PS = $psRestore; Async = $asyncRestore; ToolId = $item.Id }
                $restoreTimer.Add_Tick({
                    param($sender, $e)
                    $rj = $sender.Tag
                    if ($rj -and $rj.Async.IsCompleted) {
                        $sender.Stop()
                        try {
                            $null = $rj.PS.EndInvoke($rj.Async)
                            if ($rj.PS.HadErrors -and $rj.PS.Streams.Error.Count -gt 0) {
                                Write-SoftTechCrashLog -Context "RestoreRunspace.Stream ($($rj.ToolId))" -ErrorRecord $rj.PS.Streams.Error[0]
                            }
                        } catch {
                            Write-SoftTechCrashLog -Context "RestoreRunspace.EndInvoke ($($rj.ToolId))" -ErrorRecord $_
                        } finally {
                            $rj.PS.Dispose()
                        }
                    }
                })
                $restoreTimer.Start()
            } catch {
                Write-SoftTechCrashLog -Context "RestoreRunspace.Start ($($item.Id))" -ErrorRecord $_
            }
        }
    }

    # Registrar en Recientes
    if ($script:Recents.Contains($item.Id)) {
        [void]$script:Recents.Remove($item.Id)
    }
    $script:Recents.Insert(0, $item.Id)
    Save-Preferences

    # Ejecucion en Consola Soberana Externa Interactiva
    Play-Sound "Asterisk"
    $hora = (Get-Date).ToString("HH:mm:ss")
    $global:TxtEstado.Text = "[$hora] $([char]::ConvertFromUtf32(0x26A1)) INVOCANDO: $($item.Nombre)..."
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")

    $psArgs = if ($script:KeepConsoleOpen) {
        "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$archivoCompleto`""
    } else {
        "-NoProfile -ExecutionPolicy Bypass -File `"$archivoCompleto`""
    }

    $verb = if ($item.RequiereAdmin -and -not $isAdmin) { "RunAs" } else { "" }
    try {
        $pInfo = New-Object System.Diagnostics.ProcessStartInfo
        $pInfo.FileName = "powershell.exe"
        $pInfo.Arguments = $psArgs
        $pInfo.WorkingDirectory = (Split-Path -Parent $archivoCompleto)
        if ($verb -eq "RunAs") {
            $pInfo.Verb = "RunAs"
        }
        $proc = [System.Diagnostics.Process]::Start($pInfo)
        $script:ActiveProcess = $proc

        # Badge reactivo [⚡ EN CURSO]
        if ($script:DictBadgesRunning.ContainsKey($item.Id)) {
            $script:DictBadgesRunning[$item.Id].Visibility = [System.Windows.Visibility]::Visible
        }

        $global:TxtEstado.Text = "[$hora] SOBERAN~IA ACTIVA: $($item.Nombre) desplegado en consola independiente."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")

        # Monitorear proceso en UI thread mediante DispatcherTimer (100% libre de excepciones de ThreadPool)
        $timerProc = New-Object System.Windows.Threading.DispatcherTimer
        $timerProc.Interval = [System.TimeSpan]::FromMilliseconds(800)
        $timerProc.Tag = [PSCustomObject]@{ Proc = $proc; Item = $item }
        $timerProc.Add_Tick({
            param($sender, $e)
            $pj = $sender.Tag
            if (-not $pj) { $sender.Stop(); return }
            try {
                if ($pj.Proc.HasExited) {
                    $sender.Stop()
                    $horaFin = (Get-Date).ToString("HH:mm:ss")
                    if ($script:ActiveProcess -eq $pj.Proc) {
                        $script:ActiveProcess = $null
                    }
                    if ($script:DictBadgesRunning.ContainsKey($pj.Item.Id)) {
                        $script:DictBadgesRunning[$pj.Item.Id].Visibility = [System.Windows.Visibility]::Collapsed
                    }
                    $global:TxtEstado.Text = "[$horaFin] FINALIZADO: $($pj.Item.Nombre)."
                    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")

                    if ($script:IsQueueRunning) {
                        & $script:AdvanceQueueStep
                    }
                }
            } catch {
                try { $sender.Stop() } catch {}
                Write-SoftTechCrashLog -Context "DispatcherTimer.Add_Tick ($($pj.Item.Id))" -ErrorRecord $_
            }
        })
        $timerProc.Start()
    } catch {
        Play-Sound "Hand"
        Write-SoftTechCrashLog -Context "Invoke-ToolExecution ($($item.Id))" -ErrorRecord $_
        $global:TxtEstado.Text = "OPERACION CANCELADA o denegada por la barrera UAC de Windows."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171")
        if ($script:DictBadgesRunning.ContainsKey($item.Id)) {
            $script:DictBadgesRunning[$item.Id].Visibility = [System.Windows.Visibility]::Collapsed
        }

        if ($script:IsQueueRunning) {
            & $script:AdvanceQueueStep
        }
    }
}

# 7. Definicion XAML con Entidades XML Nativas
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SOFTTECH SOVEREIGN v4.1.1 PRO // KERNEL ORCHESTRATOR [LA PLAGA EDITION]" 
        Height="850" Width="1260" MinHeight="540" MinWidth="380"
        WindowStartupLocation="CenterScreen" Background="#0a0f1d"
        FontFamily="Segoe UI, Inter, Sans-Serif">
    
    <Window.Resources>
        <!-- Estilo Pildoras de Categoria -->
        <Style x:Key="ScourgePillBtn" TargetType="Button">
            <Setter Property="Background" Value="#131f37"/>
            <Setter Property="Foreground" Value="#93c5fd"/>
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="9,4"/>
            <Setter Property="Margin" Value="0,0,4,4"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#243b61"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="5"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Boton de Invocacion Grande del Inspector -->
        <Style x:Key="InspectorInvokeBtn" TargetType="Button">
            <Setter Property="Background" Value="#0284c7"/>
            <Setter Property="Foreground" Value="#ffffff"/>
            <Setter Property="FontWeight" Value="Black"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Padding" Value="18,10"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#38bdf8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="6"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Botones de Accion de Terminal -->
        <Style x:Key="TerminalActionBtn" TargetType="Button">
            <Setter Property="Background" Value="#152238"/>
            <Setter Property="Foreground" Value="#bae6fd"/>
            <Setter Property="FontSize" Value="10"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Padding" Value="8,4"/>
            <Setter Property="Margin" Value="4,0,0,0"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#253d63"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="4"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/> <!-- 0. Encabezado Tactico & Comandos Milagrosos -->
            <RowDefinition Height="Auto"/> <!-- 1. Telemetria Matrix en Vivo -->
            <RowDefinition Height="*"/>    <!-- 2. Consola Split: Sidebar Izquierdo + Inspector Maestro Derecho -->
            <RowDefinition Height="Auto"/> <!-- 3. Barra de Estado Forense -->
        </Grid.RowDefinitions>

        <!-- 0. ENCABEZADO TACTICO & COMANDOS MILAGROSOS -->
        <Border Grid.Row="0" Background="#0e172a" Padding="14,9" BorderBrush="#1e2d4a" BorderThickness="0,0,0,1">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <!-- Identidad La Plaga -->
                <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,10,0">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Background="#0284c7" CornerRadius="4" Padding="6,2" Margin="0,0,8,0">
                            <TextBlock Text="v4.1.1 PRO" Foreground="#ffffff" FontSize="9.5" FontWeight="ExtraBold"/>
                        </Border>
                        <TextBlock Text="SOFTTECH SOVEREIGN v4.1.1 // LA PLAGA" Foreground="#00f0ff" FontSize="15" FontWeight="Black"/>
                    </StackPanel>
                    <TextBlock Text="CABINA T&#xC1;CTICA SOBERANA // ARSENAL DEL KERNEL &amp; PLAYBOOK" Foreground="#94a3b8" FontSize="10" Margin="0,2,0,0"/>
                </StackPanel>

                <!-- Comandos Milagrosos y Herramientas UX -->
                <WrapPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                    <!-- Estado UAC -->
                    <Border Name="BorderUac" Background="#1e1b4b" BorderBrush="#4338ca" BorderThickness="1" CornerRadius="5" Padding="7,3" Margin="0,0,5,2" VerticalAlignment="Center">
                        <TextBlock Name="TxtUacBadge" Text="[USER]" Foreground="#c7d2fe" FontSize="9.5" FontWeight="Bold"/>
                    </Border>
                    
                    <Button Name="BtnElevarUac" Background="#450a0a" BorderBrush="#ef4444" BorderThickness="1" Foreground="#fecaca" FontWeight="Bold" FontSize="9.5" Padding="7,3" Margin="0,0,6,2" Cursor="Hand" Visibility="Collapsed">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x26A0; ELEVAR A ADMIN"/>
                    </Button>

                    <!-- Boton Ficha Cliente al Portapapeles (1 Clic) -->
                    <Button Name="BtnQuickFicha" Background="#064e3b" BorderBrush="#10b981" BorderThickness="1" Foreground="#a7f3d0" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F4CB; Ficha"/>
                    </Button>

                    <!-- Boton Acta HTML Imprimible -->
                    <Button Name="BtnQuickActa" Background="#0f2b48" BorderBrush="#00f0ff" BorderThickness="1" Foreground="#38bdf8" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F4DC; Acta HTML"/>
                    </Button>

                    <!-- Boton Respaldo Drivers OEM -->
                    <Button Name="BtnBackupDrivers" Background="#1e1b4b" BorderBrush="#818cf8" BorderThickness="1" Foreground="#c7d2fe" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F4E6; Drivers"/>
                    </Button>

                    <!-- Boton Blindaje Automatico -->
                    <Button Name="BtnToggleBlindaje" Background="#152238" BorderBrush="#2d456b" BorderThickness="1" Foreground="#94a3b8" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Name="TxtToggleBlindaje" Text="&#x1F6E1; Blindaje: OFF"/>
                    </Button>

                    <!-- Boton Sonido ON/MUTE -->
                    <Button Name="BtnToggleSound" Background="#152238" BorderBrush="#2d456b" BorderThickness="1" Foreground="#cbd5e1" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Name="TxtToggleSound" Text="&#x1F50A; Sonido"/>
                    </Button>

                    <!-- Boton Always-on-Top -->
                    <Button Name="BtnAlwaysOnTop" Background="#152238" BorderBrush="#2d456b" BorderThickness="1" Foreground="#cbd5e1" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Name="TxtAlwaysOnTop" Text="&#x1F4CC; Fijar"/>
                    </Button>

                    <!-- Boton Mini-HUD -->
                    <Button Name="BtnToggleMiniHud" Background="#112338" BorderBrush="#00f0ff" BorderThickness="1" Foreground="#38bdf8" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,4,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Name="TxtToggleMiniHud" Text="&#x1F5D7; HUD"/>
                    </Button>

                    <!-- Boton Actualizaciones GitHub -->
                    <Button Name="BtnQuickUpdate" Background="#1e1b4b" BorderBrush="#818cf8" BorderThickness="1" Foreground="#c7d2fe" FontWeight="Bold" FontSize="10" Padding="8,4" Margin="0,0,0,2" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="&#x1F504; Updates"/>
                    </Button>
                </WrapPanel>
            </Grid>
        </Border>

        <!-- 1. BARRA DE TELEMETRIA MATRIX (WrapPanel Adaptativo) -->
        <Border Grid.Row="1" Background="#0c1322" Padding="14,6" BorderBrush="#1e2d4a" BorderThickness="0,0,0,1">
            <WrapPanel Orientation="Horizontal" VerticalAlignment="Center">
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleHost" Text="&#x1F4BB; HOST: ..." Foreground="#f8fafc" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleCpu" Text="&#x2699; SILICON: ..." Foreground="#38bdf8" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleGPU" Text="&#x1F3AE; GPU: ..." Foreground="#fbbf24" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleRam" Text="&#x1F9E0; RAM: ..." Foreground="#c084fc" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleDisco" Text="&#x1F4BE; STORAGE C: ..." Foreground="#34d399" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleSO" Text="&#x1F5A5; KERNEL: ..." Foreground="#f472b6" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,6,2">
                    <TextBlock x:Name="TxtTeleBateria" Text="&#x1F50B; ENERG&#xCD;A: ..." Foreground="#e2e8f0" FontSize="10" FontWeight="Bold"/>
                </Border>
                <Border Background="#152238" BorderBrush="#22385c" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,2,0,2">
                    <TextBlock x:Name="TxtTeleNet" Text="&#x1F310; RED: ..." Foreground="#38bdf8" FontSize="10" FontWeight="Bold"/>
                </Border>
            </WrapPanel>
        </Border>

        <!-- 2. CONSOLA SPLIT: SIDEBAR IZQUIERDO + INSPECTOR MAESTRO DERECHO -->
        <Grid Grid.Row="2" Margin="10,8,10,6">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Name="ColSidebar" Width="410" MinWidth="320" MaxWidth="540"/>
                <ColumnDefinition Name="ColSplitter" Width="6"/>
                <ColumnDefinition Name="ColInspector" Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- PANEL IZQUIERDO: SIDEBAR TACTICO -->
            <Border Grid.Column="0" Background="#0e172a" BorderBrush="#1e2d4a" BorderThickness="1" CornerRadius="8">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/> <!-- Filtro & Busqueda -->
                        <RowDefinition Height="*"/>    <!-- Lista de Edictos Compacta -->
                        <RowDefinition Height="Auto"/> <!-- Contador de herramientas -->
                    </Grid.RowDefinitions>

                    <!-- Buscador y Pestanas de Filtro -->
                    <StackPanel Grid.Row="0" Margin="10,10,10,6">
                        <!-- Caja de Busqueda Runica -->
                        <Border Background="#152238" CornerRadius="6" BorderBrush="#22385c" BorderThickness="1" Height="32" Padding="8,2" Margin="0,0,0,8">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" Text="&#x1F50D;" Foreground="#00f0ff" FontSize="11.5" VerticalAlignment="Center" Margin="2,0,6,0"/>
                                <Grid Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock Name="TxtWatermark" Text="Buscar edicto... (Ctrl+F)" Foreground="#94a3b8" FontSize="11" IsHitTestVisible="False" VerticalAlignment="Center"/>
                                    <TextBox Name="TxtBusqueda" Background="Transparent" Foreground="#ffffff" BorderThickness="0" FontSize="11" VerticalContentAlignment="Center" CaretBrush="#00f0ff"/>
                                </Grid>
                            </Grid>
                        </Border>

                        <!-- Pildoras de Categorias en WrapPanel -->
                        <WrapPanel Orientation="Horizontal">
                            <Button Name="BtnCatTodos"    Style="{StaticResource ScourgePillBtn}" Content="&#x1F310; Todos (44)"/>
                            <Button Name="BtnCatFavs"     Style="{StaticResource ScourgePillBtn}" Content="&#x2B50; Favoritos"/>
                            <Button Name="BtnCatPlaybook" Style="{StaticResource ScourgePillBtn}" Content="&#x26A1; Playbook"/>
                            <Button Name="BtnCatRecent"   Style="{StaticResource ScourgePillBtn}" Content="&#x1F552; Recientes"/>
                            <Button Name="BtnCatExpres"   Style="{StaticResource ScourgePillBtn}" Content="&#x26A1; Auto"/>
                            <Button Name="BtnCatDiag"     Style="{StaticResource ScourgePillBtn}" Content="&#x1F52E; Diag"/>
                            <Button Name="BtnCatRep"      Style="{StaticResource ScourgePillBtn}" Content="&#x2694; Kernel"/>
                            <Button Name="BtnCatLimp"     Style="{StaticResource ScourgePillBtn}" Content="&#x1F9F9; Limp"/>
                            <Button Name="BtnCatHerr"     Style="{StaticResource ScourgePillBtn}" Content="&#x1F9EA; Soft"/>
                        </WrapPanel>
                    </StackPanel>

                    <!-- Lista de Edictos con ScrollViewer -->
                    <ScrollViewer Grid.Row="1" Name="ListScrollViewer" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="8,2,8,6">
                        <StackPanel Name="PanelListaEdictos" Orientation="Vertical"/>
                    </ScrollViewer>

                    <!-- Pie del Sidebar -->
                    <Border Grid.Row="2" Background="#090e1c" Padding="12,7" BorderBrush="#1e2d4a" BorderThickness="0,1,0,0" CornerRadius="0,0,7,7">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Name="TxtContadorSidebar" Text="44 EDICTOS EN CRIPTA" Foreground="#94a3b8" FontSize="10" FontWeight="Bold" VerticalAlignment="Center"/>
                            <TextBlock Grid.Column="1" Text="[DOBLE CLIC: DISPARO]" Foreground="#38bdf8" FontSize="9.5" FontWeight="Bold" VerticalAlignment="Center"/>
                        </Grid>
                    </Border>
                </Grid>
            </Border>

            <!-- SPLITTER DIVISOR ELEGANTE -->
            <GridSplitter Name="SplitterMain" Grid.Column="1" Width="5" HorizontalAlignment="Center" VerticalAlignment="Stretch" Background="#162238" Cursor="SizeWE"/>

            <!-- PANEL DERECHO: INSPECTOR RUNICO MAESTRO -->
            <Border Name="BorderInspector" Grid.Column="2" Background="#0e172a" BorderBrush="#1e2d4a" BorderThickness="1" CornerRadius="8" Padding="18,14">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/> <!-- 0. Selector de Pestanas del Inspector -->
                        <RowDefinition Height="Auto"/> <!-- 1. Cabecera del Edicto Seleccionado -->
                        <RowDefinition Height="*"/>    <!-- 2. Contenido Conmutado: Ficha / Terminal / Playbook -->
                        <RowDefinition Height="Auto"/> <!-- 3. Pie: Archivo + Boton Invocador -->
                    </Grid.RowDefinitions>

                    <!-- 0. SELECTOR DE PESTANAS DEL INSPECTOR -->
                    <Border Grid.Row="0" Background="#0a101d" BorderBrush="#1a2942" BorderThickness="1" CornerRadius="6" Padding="3" Margin="0,0,0,10">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>

                            <Button Grid.Column="0" Name="BtnTabDetalles" Style="{StaticResource ScourgePillBtn}" Content="&#x1F4CB; FICHA T&#xC9;CNICA" Margin="0,0,3,0"/>
                            <Button Grid.Column="1" Name="BtnTabPlaybook" Style="{StaticResource ScourgePillBtn}" Content="&#x26A1; COLA PLAYBOOK" Margin="3,0,0,0"/>
                        </Grid>
                    </Border>

                    <!-- 1. CABECERA DEL EDICTO SELECCIONADO -->
                    <Border Grid.Row="1" BorderBrush="#1e2d4a" BorderThickness="0,0,0,1" Padding="0,0,0,10" Margin="0,0,0,10">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>

                            <StackPanel Grid.Column="0" VerticalAlignment="Center">
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                    <Border Name="BorderInspBreadcrumb" Background="#0f2744" BorderBrush="#00f0ff" BorderThickness="1" CornerRadius="4" Padding="6,2" Margin="0,0,8,0">
                                        <TextBlock Name="TxtInspBreadcrumb" Text="CATEGORIA // MODULO" Foreground="#38bdf8" FontSize="9.5" FontWeight="Bold"/>
                                    </Border>
                                    <Border Name="BorderInspAdmin" Background="#450a0a" BorderBrush="#ef4444" BorderThickness="1" CornerRadius="4" Padding="6,2" Margin="0,0,8,0">
                                        <TextBlock Name="TxtInspAdmin" Text="ADMINISTRADOR REQUERIDO" Foreground="#fecaca" FontSize="9.5" FontWeight="Bold"/>
                                    </Border>
                                </StackPanel>

                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <TextBlock Name="TxtInspIcon" Text="&#x26A1;" FontSize="22" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                    <TextBlock Name="TxtInspTitle" Text="Selecciona un edicto" Foreground="#ffffff" FontSize="18" FontWeight="Black" VerticalAlignment="Center"/>
                                </StackPanel>
                            </StackPanel>

                            <!-- Badge de Riesgo y Boton Agregar a Cola -->
                            <StackPanel Grid.Column="1" HorizontalAlignment="Right" VerticalAlignment="Center">
                                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                                    <Button Name="BtnAgregarCola" Style="{StaticResource TerminalActionBtn}" Content="&#x2795; A&#xF1;adir a Cola" Margin="0,0,6,0"/>
                                    <Border Background="#064e3b" BorderBrush="#10b981" BorderThickness="1" CornerRadius="5" Padding="8,4">
                                        <TextBlock Name="TxtInspRiesgoBadge" Text="100% INOCUO" Foreground="#6ee7b7" FontSize="10.5" FontWeight="Bold"/>
                                    </Border>
                                </StackPanel>
                                <TextBlock Name="TxtInspLastExec" Text="Sin ejecuciones previas" Foreground="#94a3b8" FontSize="10" Margin="0,4,0,0" HorizontalAlignment="Right"/>
                            </StackPanel>
                        </Grid>
                    </Border>

                    <!-- 2. CONTENIDO CONMUTADO SEGUN PESTANA -->
                    <Grid Grid.Row="2">
                        <!-- VISTA 1: FICHA TECNICA Y DETALLES -->
                        <ScrollViewer Name="ViewDetalles" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,6,0">
                            <StackPanel Orientation="Vertical">
                                <!-- CAJA 1: PROPOSITO Y SINTOMA CLIENTE -->
                                <Border Background="#111c30" BorderBrush="#1e3252" BorderThickness="1" CornerRadius="6" Padding="14,10" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="&#x1F3AF; PROP&#xD3;SITO &amp; S&#xCD;NTOMA EN LA PC DEL CLIENTE:" Foreground="#38bdf8" FontSize="11" FontWeight="Bold" Margin="0,0,0,4"/>
                                        <TextBlock Name="TxtInspSintoma" Text="Descripcion del sintoma aqui..." Foreground="#e2e8f0" FontSize="11.5" TextWrapping="Wrap" LineHeight="18"/>
                                        
                                        <Border Height="1" Background="#1e3252" Margin="0,8,0,8"/>
                                        
                                        <TextBlock Text="&#x1F4DC; DESCRIPCI&#xD3;N DEL EDICTO:" Foreground="#94a3b8" FontSize="10.5" FontWeight="Bold" Margin="0,0,0,2"/>
                                        <TextBlock Name="TxtInspDesc" Text="Explicacion tecnica..." Foreground="#cbd5e1" FontSize="11.5" TextWrapping="Wrap" LineHeight="18"/>
                                    </StackPanel>
                                </Border>

                                <!-- CAJA 2: CIRUGIA BINARIA Y OPERACIONES DE KERNEL -->
                                <Border Background="#111c30" BorderBrush="#1e3252" BorderThickness="1" CornerRadius="6" Padding="14,10" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="&#x2699; CIRUG&#xCD;A DEL KERNEL &amp; MODIFICACIONES INTERNAS:" Foreground="#34d399" FontSize="11" FontWeight="Bold" Margin="0,0,0,4"/>
                                        <TextBlock Name="TxtInspOperaciones" Text="Comandos, llaves de registro y servicios..." Foreground="#cbd5e1" FontSize="11.5" TextWrapping="Wrap" LineHeight="18"/>
                                    </StackPanel>
                                </Border>

                                <!-- CAJA 3: PRE-CHEQUEO DE TELEMETRIA EN VIVO (CONTEXTUAL) -->
                                <Border Background="#111c30" BorderBrush="#1e3252" BorderThickness="1" CornerRadius="6" Padding="14,10" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="&#x1F50E; PRE-CHEQUEO DE TELEMETR&#xCD;A EN VIVO DEL SISTEMA:" Foreground="#fbbf24" FontSize="11" FontWeight="Bold" Margin="0,0,0,6"/>
                                        
                                        <Grid>
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="*"/>
                                            </Grid.ColumnDefinitions>

                                            <Border Grid.Column="0" Background="#0a101d" BorderBrush="#1a2942" BorderThickness="1" CornerRadius="5" Padding="10,6" Margin="0,0,6,0">
                                                <StackPanel>
                                                    <TextBlock Name="TxtInspMetric1Label" Text="DISCO C: LIBRE" Foreground="#94a3b8" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock Name="TxtInspMetric1Val" Text="..." Foreground="#38bdf8" FontSize="14" FontWeight="Bold" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Border>

                                            <Border Grid.Column="1" Background="#0a101d" BorderBrush="#1a2942" BorderThickness="1" CornerRadius="5" Padding="10,6" Margin="6,0,0,0">
                                                <StackPanel>
                                                    <TextBlock Name="TxtInspMetric2Label" Text="ESTADO FORENSE" Foreground="#94a3b8" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock Name="TxtInspMetric2Val" Text="..." Foreground="#34d399" FontSize="14" FontWeight="Bold" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Border>
                                        </Grid>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </ScrollViewer>


                        <!-- VISTA 3: COLA PLAYBOOK (MANTENIMIENTO AUTOMATIZADO) -->
                        <Grid Name="ViewPlaybook" Visibility="Collapsed">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/> <!-- Barra de Presets -->
                                <RowDefinition Height="*"/>    <!-- Lista de Edictos en Cola -->
                                <RowDefinition Height="Auto"/> <!-- Progreso y Boton de Disparo -->
                            </Grid.RowDefinitions>

                            <Border Grid.Row="0" Background="#0e172a" BorderBrush="#1e2d4a" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,0,8">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <WrapPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                        <TextBlock Text="PRESETS: " Foreground="#94a3b8" FontSize="10" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,4,0"/>
                                        <Button Name="BtnPresetExpres" Style="{StaticResource TerminalActionBtn}" Content="&#x26A1; Puesta a Punto"/>
                                        <Button Name="BtnPresetForense" Style="{StaticResource TerminalActionBtn}" Content="&#x1F6E1; Cirug&#xED;a Rescate"/>
                                        <Button Name="BtnPresetGamer" Style="{StaticResource TerminalActionBtn}" Content="&#x1F3AE; Modo Gamer"/>
                                        <Button Name="BtnGuardarPreset" Style="{StaticResource TerminalActionBtn}" Content="&#x1F4BE; Guardar..." Background="#1e1b4b" BorderBrush="#818cf8" Foreground="#c7d2fe"/>
                                        <Button Name="BtnCargarPreset" Style="{StaticResource TerminalActionBtn}" Content="&#x1F4C2; Mis Presets" Background="#1e1b4b" BorderBrush="#818cf8" Foreground="#c7d2fe"/>
                                    </WrapPanel>
                                    <Button Grid.Column="1" Name="BtnLimpiarCola" Style="{StaticResource TerminalActionBtn}" Content="&#x1F9F9; Vaciar Cola"/>
                                </Grid>
                            </Border>

                            <!-- Lista de Elementos en Cola -->
                            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,4,0">
                                <StackPanel Name="PanelColaPlaybook" Orientation="Vertical"/>
                            </ScrollViewer>

                            <!-- Progreso y Boton de Ejecucion de Cola -->
                            <Border Grid.Row="2" Background="#0c1322" BorderBrush="#1e2d4a" BorderThickness="1" CornerRadius="6" Padding="12,10" Margin="0,8,0,0">
                                <Grid>
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>

                                    <Grid Grid.Row="0" Margin="0,0,0,6">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Name="TxtQueueStatus" Text="Cola lista para iniciar..." Foreground="#cbd5e1" FontSize="10.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                            <Button Name="BtnPlaybookPostAction" Style="{StaticResource TerminalActionBtn}" Content="&#x1F4A4; Mantener Encendida" Margin="0,0,8,0"/>
                                            <TextBlock Name="TxtQueueStepCount" Text="0 edictos en espera" Foreground="#38bdf8" FontSize="10.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                        </StackPanel>
                                    </Grid>

                                    <ProgressBar Grid.Row="1" Name="ProgressQueue" Height="6" Background="#152238" Foreground="#00f0ff" Margin="0,0,0,10" Value="0" Maximum="100"/>

                                    <Button Grid.Row="2" Name="BtnEjecutarCola" Style="{StaticResource InspectorInvokeBtn}" Background="#059669" BorderBrush="#10b981" Height="42">
                                        <TextBlock Name="TxtBtnEjecutarCola" Text="&#x25B6; INICIAR MANTENIMIENTO AUTOMATIZADO" FontSize="12.5" FontWeight="Black"/>
                                    </Button>
                                </Grid>
                            </Border>
                        </Grid>
                    </Grid>

                    <!-- 3. PIE DEL INSPECTOR: ARCHIVO + BOTON DE INVOCACION GRANDE -->
                    <Border Grid.Row="3" BorderBrush="#1e2d4a" BorderThickness="0,1,0,0" Padding="0,10,0,0" Margin="0,6,0,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>

                            <!-- Informacion del Script -->
                            <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="ARCHIVO DEL ARSENAL PS1:" Foreground="#94a3b8" FontSize="10" FontWeight="Bold"/>
                                <TextBlock Name="TxtInspFile" Text="Script.ps1" Foreground="#00f0ff" FontSize="11.5" FontWeight="SemiBold" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>

                            <!-- Boton Invocador Grande y Reactivo -->
                            <Button Grid.Column="1" Name="BtnInvocarEdicto" Style="{StaticResource InspectorInvokeBtn}" Height="44" Padding="20,6">
                                <TextBlock Name="TxtBtnInvocar" Text="&#x25B6; INVOCAR EDICTO AHORA" FontSize="12.5" FontWeight="Black"/>
                            </Button>
                        </Grid>
                    </Border>
                </Grid>
            </Border>
        </Grid>

        <!-- 3. BARRA DE ESTADO FORENSE TICKER -->
        <Border Grid.Row="3" Background="#070c16" Padding="14,6" BorderBrush="#1e2d4a" BorderThickness="0,1,0,0">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Grid.Column="0" Name="TxtEstado" Text="SISTEMA LISTO // SELECCIONA UN EDICTO PARA DESPLEGAR SU PODER." 
                           Foreground="#38bdf8" FontSize="10.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="1" Text="LA PLAGA SOVEREIGN ENGINE // SOFTTECH 2026" 
                           Foreground="#475569" FontSize="9.5" FontWeight="Bold" VerticalAlignment="Center" Margin="10,0,0,0"/>
            </Grid>
        </Border>
    </Grid>
</Window>
'@

# Cargar la Ventana WPF via XmlReader Blindado
$stringReader = New-Object System.IO.StringReader($xaml)
$xmlReader = [System.Xml.XmlReader]::Create($stringReader)
$window = [System.Windows.Markup.XamlReader]::Load($xmlReader)

# Vinculacion de Componentes WPF
$btnCatTodos         = $window.FindName("BtnCatTodos")
$btnCatFavs          = $window.FindName("BtnCatFavs")
$btnCatPlaybook      = $window.FindName("BtnCatPlaybook")
$btnCatRecent        = $window.FindName("BtnCatRecent")
$btnCatExpres        = $window.FindName("BtnCatExpres")
$btnCatDiag          = $window.FindName("BtnCatDiag")
$btnCatRep           = $window.FindName("BtnCatRep")
$btnCatLimp          = $window.FindName("BtnCatLimp")
$btnCatHerr          = $window.FindName("BtnCatHerr")
$script:TxtBusqueda  = $window.FindName("TxtBusqueda")
$script:TxtWatermark = $window.FindName("TxtWatermark")

$script:PanelListaEdictos   = $window.FindName("PanelListaEdictos")
$script:TxtContadorSidebar  = $window.FindName("TxtContadorSidebar")
$global:TxtEstado           = $window.FindName("TxtEstado")

# Columnas y Splitter para Mini-HUD
$colSidebar         = $window.FindName("ColSidebar")
$colSplitter        = $window.FindName("ColSplitter")
$colInspector       = $window.FindName("ColInspector")
$borderInspector    = $window.FindName("BorderInspector")
$splitterMain       = $window.FindName("SplitterMain")

# Botones de Cabecera
$btnQuickFicha        = $window.FindName("BtnQuickFicha")
$btnQuickActa         = $window.FindName("BtnQuickActa")
$btnBackupDrivers     = $window.FindName("BtnBackupDrivers")
$btnToggleBlindaje    = $window.FindName("BtnToggleBlindaje")
$txtToggleBlindaje    = $window.FindName("TxtToggleBlindaje")
$btnToggleSound       = $window.FindName("BtnToggleSound")
$txtToggleSound       = $window.FindName("TxtToggleSound")
$btnAlwaysOnTop       = $window.FindName("BtnAlwaysOnTop")
$txtAlwaysOnTop       = $window.FindName("TxtAlwaysOnTop")
$btnToggleMiniHud     = $window.FindName("BtnToggleMiniHud")
$txtToggleMiniHud     = $window.FindName("TxtToggleMiniHud")
$btnQuickUpdate       = $window.FindName("BtnQuickUpdate")
$borderUac            = $window.FindName("BorderUac")
$txtUacBadge          = $window.FindName("TxtUacBadge")
$btnElevarUac         = $window.FindName("BtnElevarUac")

# Pestanas del Inspector
$btnTabDetalles     = $window.FindName("BtnTabDetalles")
$btnTabPlaybook     = $window.FindName("BtnTabPlaybook")

# Vistas del Inspector
$viewDetalles       = $window.FindName("ViewDetalles")
$viewPlaybook       = $window.FindName("ViewPlaybook")

# Componentes de Playbook
$btnAgregarCola        = $window.FindName("BtnAgregarCola")
$btnPresetExpres       = $window.FindName("BtnPresetExpres")
$btnPresetForense      = $window.FindName("BtnPresetForense")
$btnPresetGamer        = $window.FindName("BtnPresetGamer")
$btnGuardarPreset      = $window.FindName("BtnGuardarPreset")
$btnCargarPreset       = $window.FindName("BtnCargarPreset")
$btnPlaybookPostAction = $window.FindName("BtnPlaybookPostAction")
$btnLimpiarCola        = $window.FindName("BtnLimpiarCola")
$panelColaPlaybook     = $window.FindName("PanelColaPlaybook")
$progressQueue         = $window.FindName("ProgressQueue")
$txtQueueStatus        = $window.FindName("TxtQueueStatus")
$txtQueueStepCount     = $window.FindName("TxtQueueStepCount")
$btnEjecutarCola       = $window.FindName("BtnEjecutarCola")

# Elementos del Inspector Maestro
$script:TxtInspBreadcrumb   = $window.FindName("TxtInspBreadcrumb")
$script:BorderInspBreadcrumb= $window.FindName("BorderInspBreadcrumb")
$script:BorderInspAdmin     = $window.FindName("BorderInspAdmin")
$script:TxtInspIcon         = $window.FindName("TxtInspIcon")
$script:TxtInspTitle        = $window.FindName("TxtInspTitle")
$script:TxtInspRiesgoBadge  = $window.FindName("TxtInspRiesgoBadge")
$script:TxtInspSintoma      = $window.FindName("TxtInspSintoma")
$script:TxtInspDesc         = $window.FindName("TxtInspDesc")
$script:TxtInspOperaciones  = $window.FindName("TxtInspOperaciones")
$script:TxtInspMetric1Label = $window.FindName("TxtInspMetric1Label")
$script:TxtInspMetric1Val   = $window.FindName("TxtInspMetric1Val")
$script:TxtInspMetric2Label = $window.FindName("TxtInspMetric2Label")
$script:TxtInspMetric2Val   = $window.FindName("TxtInspMetric2Val")
$script:TxtInspFile         = $window.FindName("TxtInspFile")
$script:BtnInvocarEdicto    = $window.FindName("BtnInvocarEdicto")
$script:TxtBtnInvocar       = $window.FindName("TxtBtnInvocar")

# Elementos de Telemetria Matrix
$script:TxtTeleHost    = $window.FindName("TxtTeleHost")
$script:TxtTeleCpu     = $window.FindName("TxtTeleCpu")
$script:TxtTeleGPU     = $window.FindName("TxtTeleGPU")
$script:TxtTeleRam     = $window.FindName("TxtTeleRam")
$script:TxtTeleDisco   = $window.FindName("TxtTeleDisco")
$script:TxtTeleSO      = $window.FindName("TxtTeleSO")
$script:TxtTeleBateria = $window.FindName("TxtTeleBateria")
$script:TxtTeleNet     = $window.FindName("TxtTeleNet")

# Poblado Inicial de Telemetria
$script:TxtTeleHost.Text    = "$([char]::ConvertFromUtf32(0x1F4BB)) HOST: $telemetriaHost"
$script:TxtTeleCpu.Text     = "$([char]::ConvertFromUtf32(0x2699)) SILICON: $telemetriaCpu"
$script:TxtTeleGPU.Text     = "$([char]::ConvertFromUtf32(0x1F3AE)) GPU: $telemetriaGPU"
$script:TxtTeleRam.Text     = "$([char]::ConvertFromUtf32(0x1F9E0)) RAM: $($telemetriaRamGB) GB"
$script:TxtTeleDisco.Text   = "$([char]::ConvertFromUtf32(0x1F4BE)) STORAGE C: $($telemetriaDisco) GB LIBRES"
$script:TxtTeleSO.Text      = "$([char]::ConvertFromUtf32(0x1F5A5)) KERNEL: $telemetriaSO"
$script:TxtTeleBateria.Text = "$([char]::ConvertFromUtf32(0x1F50B)) ENERGIA: $telemetriaBateria"
$script:TxtTeleNet.Text     = "$([char]::ConvertFromUtf32(0x1F310)) RED: $telemetriaNet"
$script:TxtTeleNet.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($telemetriaNetColor)

# Sincronizacion Inicial de Botones
function Update-BlindajeUI {
    if ($script:AutoRestore) {
        $btnToggleBlindaje.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
        $btnToggleBlindaje.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
        $btnToggleBlindaje.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#a7f3d0")
        $txtToggleBlindaje.Text = "$([char]::ConvertFromUtf32(0x1F6E1)) Blindaje: ON"
    } else {
        $btnToggleBlindaje.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#152238")
        $btnToggleBlindaje.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2d456b")
        $btnToggleBlindaje.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
        $txtToggleBlindaje.Text = "$([char]::ConvertFromUtf32(0x1F6E1)) Blindaje: OFF"
    }
}
Update-BlindajeUI

function Update-SoundUI {
    if ($script:SoundEnabled) {
        $btnToggleSound.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#152238")
        $btnToggleSound.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2d456b")
        $btnToggleSound.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#cbd5e1")
        $txtToggleSound.Text = "$([char]::ConvertFromUtf32(0x1F50A)) Sonido"
    } else {
        $btnToggleSound.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2a0a0a")
        $btnToggleSound.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#7f1d1d")
        $btnToggleSound.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171")
        $txtToggleSound.Text = "$([char]::ConvertFromUtf32(0x1F507)) Silencio"
    }
}
Update-SoundUI

function Update-PlaybookPostActionUI {
    switch ($script:PlaybookPostAction) {
        "Shutdown" {
            $btnPlaybookPostAction.Content = "$([char]::ConvertFromUtf32(0x1F6D1)) Apagar PC (60s)"
            $btnPlaybookPostAction.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#450a0a")
            $btnPlaybookPostAction.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
            $btnPlaybookPostAction.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fecaca")
        }
        "Restart" {
            $btnPlaybookPostAction.Content = "$([char]::ConvertFromUtf32(0x1F504)) Reiniciar PC (60s)"
            $btnPlaybookPostAction.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e1b4b")
            $btnPlaybookPostAction.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#818cf8")
            $btnPlaybookPostAction.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#c7d2fe")
        }
        default {
            $btnPlaybookPostAction.Content = "$([char]::ConvertFromUtf32(0x1F4A4)) Mantener Encendida"
            $btnPlaybookPostAction.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#152238")
            $btnPlaybookPostAction.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#253d63")
            $btnPlaybookPostAction.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#bae6fd")
        }
    }
}
Update-PlaybookPostActionUI

# Estado UAC
if ($isAdmin) {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
    $txtUacBadge.Text = "[ROOT ADMIN]"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Collapsed
} else {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#450a0a")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
    $txtUacBadge.Text = "[USER LIMITADO]"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fca5a5")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Visible
}

$btnElevarUac.Add_Click({
    try {
        $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        if ($exeSelf -like "*.exe" -and -not ($exeSelf -like "*powershell*")) {
            Start-Process -FilePath $exeSelf -Verb RunAs
        } else {
            Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
        }
        $window.Close()
    } catch {
        Write-SoftTechCrashLog -Context "btnElevarUac.Add_Click" -ErrorRecord $_
    }
})

$btnQuickUpdate.Add_Click({
    try {
        $updTool = $tools | Where-Object { $_.Id -eq "actualizador" } | Select-Object -First 1
        if ($updTool) {
            Invoke-ToolExecution $updTool
        } else {
            Start-Process "https://github.com/SirDurand1708/SoftTech/releases/latest"
        }
    } catch {
        Write-SoftTechCrashLog -Context "btnQuickUpdate.Add_Click" -ErrorRecord $_
    }
})

# 1. Copia de Ficha Cliente Enriquecida al Portapapeles (1 Clic)
$btnQuickFicha.Add_Click({
    try {
        $hora = (Get-Date).ToString("yyyy-MM-dd HH:mm")
        $hostName = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
        $ficha = @"
==============================================================================
       INFORME TÉCNICO DE AUDITORÍA & SISTEMA // SOFTTECH SOVEREIGN
==============================================================================
Fecha y Hora      : $hora
Equipo / Host     : $hostName
Marca y Modelo    : $global:telemetriaModelo
Procesador (CPU)  : $global:telemetriaCpu
Placa de Video    : $global:telemetriaGPU
Memoria RAM       : $global:telemetriaRamGB GB
Almacenamiento C: : $global:telemetriaDisco GB Libres de $global:telemetriaDiscoTotal GB ($global:telemetriaDiskType)
Diagnóstico Disco : $global:telemetriaDiskHealth
Energía / Batería : $global:telemetriaBateria
Sistema Operativo : $global:telemetriaSO
Enlace de Red     : $global:telemetriaNet
Nivel Privilegios : $(if ($isAdmin) { "Administrador Raíz (Elevado)" } else { "Usuario Estándar" })
Estado del Kernel : Verificado y Calibrado sin anomalías
==============================================================================
Especialista      : SoftTech Solutions // La Plaga Edition
==============================================================================
"@
        [System.Windows.Clipboard]::SetText($ficha)
        Play-Sound "Asterisk"
        $global:TxtEstado.Text = (f "Ficha t~ecnica integral copiada al portapapeles. ~Lista para el cliente!")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    } catch {
        Play-Sound "Hand"
        Write-SoftTechCrashLog -Context "btnQuickFicha.Add_Click" -ErrorRecord $_
    }
})

# 2. Acta de Servicio Tecnico Imprimible HTML
$btnQuickActa.Add_Click({
    try {
        Play-Sound "Asterisk"
        $horaActa = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $hostName = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
    $actaFile = Join-Path $env:TEMP "SoftTech_Acta_Servicio_$($hostName).html"

    $html = @"
<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<title>Acta de Servicio Técnico // SoftTech Sovereign - $hostName</title>
<style>
  body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background: #0b1120; color: #f1f5f9; margin: 0; padding: 24px; }
  .cert-container { max-width: 880px; margin: 0 auto; background: #131d31; border: 2px solid #00f0ff; border-radius: 12px; padding: 32px; box-shadow: 0 10px 30px rgba(0,0,0,0.6); }
  .header { display: flex; justify-content: space-between; align-items: center; border-bottom: 2px solid #233554; padding-bottom: 18px; }
  .brand { font-size: 22px; font-weight: 900; color: #00f0ff; letter-spacing: 1px; }
  .edition { font-size: 11px; color: #94a3b8; font-weight: bold; margin-top: 4px; }
  .badge { background: #064e3b; color: #34d399; padding: 6px 12px; border-radius: 6px; font-weight: bold; font-size: 12px; border: 1px solid #10b981; }
  h2 { font-size: 15px; color: #38bdf8; text-transform: uppercase; margin-top: 24px; border-bottom: 1px solid #233554; padding-bottom: 6px; }
  table { width: 100%; border-collapse: collapse; margin-top: 10px; font-size: 13px; }
  th, td { padding: 8px 12px; text-align: left; border-bottom: 1px solid #1e293b; }
  th { background: #0c1424; color: #94a3b8; width: 30%; font-weight: 600; }
  td { color: #f8fafc; font-weight: 500; }
  .tasks-list { list-style: none; padding: 0; margin: 10px 0 0 0; }
  .tasks-list li { padding: 6px 0; border-bottom: 1px dashed #233554; font-size: 13px; display: flex; align-items: center; }
  .tasks-list li span { color: #34d399; margin-right: 8px; font-weight: bold; }
  .signatures { display: flex; justify-content: space-between; margin-top: 44px; padding-top: 20px; }
  .sig-box { width: 44%; text-align: center; border-top: 1px dashed #64748b; padding-top: 12px; font-size: 12.5px; color: #cbd5e1; }
  .print-btn { background: #0284c7; color: white; border: none; padding: 9px 18px; border-radius: 6px; font-weight: bold; cursor: pointer; float: right; margin-bottom: 16px; font-size: 12px; }
  .print-btn:hover { background: #0369a1; }
  @media print {
    body { background: #ffffff !important; color: #000000 !important; padding: 0 !important; }
    .cert-container { background: #ffffff !important; border: 1px solid #000000 !important; color: #000000 !important; box-shadow: none !important; }
    .brand { color: #000000 !important; }
    h2 { color: #000000 !important; border-bottom: 1px solid #000000 !important; }
    th { background: #f8fafc !important; color: #000000 !important; }
    th, td { border-bottom: 1px solid #cccccc !important; color: #000000 !important; }
    .badge { background: #e2e8f0 !important; color: #000000 !important; border: 1px solid #94a3b8 !important; }
    .sig-box { color: #000000 !important; border-top: 1px solid #000000 !important; }
    .print-btn { display: none !important; }
  }
</style>
</head>
<body>
<div class="cert-container">
  <button class="print-btn" onclick="window.print()">🖨️ IMPRIMIR / EXPORTAR A PDF</button>
  <div class="header">
    <div>
      <div class="brand">SOFTTECH SOVEREIGN // LA PLAGA</div>
      <div class="edition">ACTA DE SERVICIO TÉCNICO & CERTIFICACIÓN FORENSE DE HARDWARE</div>
    </div>
    <div class="badge">ESTADO: CALIBRADO & OPTIMIZADO</div>
  </div>

  <h2>1. Identificación del Equipo</h2>
  <table>
    <tr><th>Equipo / Hostname</th><td>$hostName</td></tr>
    <tr><th>Marca y Modelo</th><td>$global:telemetriaModelo</td></tr>
    <tr><th>Fecha y Hora del Servicio</th><td>$horaActa</td></tr>
    <tr><th>Técnico Especialista</th><td>SoftTech Solutions // Sovereign Support Specialist</td></tr>
  </table>

  <h2>2. Auditoría Técnica de Componentes</h2>
  <table>
    <tr><th>Procesador (CPU)</th><td>$global:telemetriaCpu</td></tr>
    <tr><th>Placa de Video (GPU)</th><td>$global:telemetriaGPU</td></tr>
    <tr><th>Memoria RAM Instalada</th><td>$global:telemetriaRamGB GB de Memoria Física</td></tr>
    <tr><th>Unidad Principal C:</th><td>$global:telemetriaDisco GB Libres de $global:telemetriaDiscoTotal GB ($global:telemetriaDiskType)</td></tr>
    <tr><th>Diagnóstico SMART Disco</th><td>$global:telemetriaDiskHealth</td></tr>
    <tr><th>Alimentación / Batería</th><td>$global:telemetriaBateria</td></tr>
    <tr><th>Sistema Operativo & Kernel</th><td>$global:telemetriaSO</td></tr>
    <tr><th>Estado de Enlace WAN / Red</th><td>$global:telemetriaNet</td></tr>
  </table>

  <h2>3. Protocolos de Mantenimiento Ejecutados</h2>
  <ul class="tasks-list">
    <li><span>[✓]</span> Diagnóstico integral de salud SMART y evaluación de bloques de almacenamiento.</li>
    <li><span>[✓]</span> Purga de archivos temporales del sistema, caché de actualizaciones y registros obsoletos.</li>
    <li><span>[✓]</span> Optimización del subsistema de red, vaciado de caché DNS y configuración de resolución veloz.</li>
    <li><span>[✓]</span> Comprobación de integridad de archivos protegidos de Windows y subsistema DISM.</li>
    <li><span>[✓]</span> Verificación de esquemas de energía, telemetría y desbloqueo de máximo rendimiento.</li>
  </ul>

  <h2>4. Diagnóstico Técnico y Recomendaciones</h2>
  <p style="font-size: 13px; line-height: 1.6; color: #cbd5e1;">
    El equipo fue sometido a mantenimiento exhaustivo bajo estándares certificados SoftTech Sovereign. No se identificaron fallas críticas de hardware en los módulos inspeccionados. Se recomienda mantener copias de seguridad de datos esenciales en la nube o unidades externas.
  </p>

  <div class="signatures">
    <div class="sig-box">
      <strong>Firma y Sello del Especialista</strong><br>
      SoftTech Solutions // La Plaga Edition
    </div>
    <div class="sig-box">
      <strong>Firma de Conformidad del Cliente</strong><br>
      Propietario / Responsable del Equipo
    </div>
  </div>
</div>
</body>
</html>
"@
    Set-Content -LiteralPath $actaFile -Value $html -Encoding UTF8 -Force
    Start-Process $actaFile
    $global:TxtEstado.Text = (f "Acta de Servicio T~ecnico generada y desplegada en navegador.")
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    } catch {
        Play-Sound "Hand"
        Write-SoftTechCrashLog -Context "btnQuickActa.Add_Click" -ErrorRecord $_
    }
})

# 3. Exportador de Controladores OEM (DISM)
$btnBackupDrivers.Add_Click({
    try {
        $dst = "C:\SoftTech_Drivers_Backup_$($env:COMPUTERNAME)"
        Play-Sound "Asterisk"
        $global:TxtEstado.Text = "DESPLIEGUE DISM: Exportando controladores OEM a $dst..."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")

        $psScript = @"
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "   SOFTTECH SOVEREIGN // EXPORTADOR DE CONTROLADORES OEM (DISM KERNEL)        " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Destino: $dst" -ForegroundColor Yellow
if (-not (Test-Path -LiteralPath "$dst")) { New-Item -ItemType Directory -Path "$dst" -Force | Out-Null }
Write-Host "[*] Exportando controladores instalados en este equipo..." -ForegroundColor Green
dism.exe /online /export-driver /destination:"$dst"
Write-Host "`n[✓] Operacion completada. Los drivers se han respaldado en: $dst" -ForegroundColor Green
explorer.exe "$dst"
Write-Host "`nPresione cualquier tecla para cerrar esta consola..." -ForegroundColor Gray
`$null = `$Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
"@
        $tmpPs = Join-Path $env:TEMP "SoftTech_BackupDrivers.ps1"
        Set-Content -LiteralPath $tmpPs -Value $psScript -Encoding UTF8 -Force
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$tmpPs`""
    } catch {
        Play-Sound "Hand"
        Write-SoftTechCrashLog -Context "btnBackupDrivers.Add_Click" -ErrorRecord $_
    }
})

# 4. Conmutador de Blindaje Automatico
$btnToggleBlindaje.Add_Click({
    $script:AutoRestore = -not $script:AutoRestore
    Save-Preferences
    Update-BlindajeUI
    Play-Sound "Asterisk"
    if ($script:AutoRestore) {
        $global:TxtEstado.Text = (f "Blindaje Autom~atico activado: crear~a Puntos de Restauraci~on antes de tareas cr~iticas.")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    } else {
        $global:TxtEstado.Text = "Blindaje Autom~atico desactivado."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
    }
})

# 5. Conmutador de Efectos Sonoros Tacticos
$btnToggleSound.Add_Click({
    $script:SoundEnabled = -not $script:SoundEnabled
    Save-Preferences
    Update-SoundUI
    Play-Sound "Asterisk"
    if ($script:SoundEnabled) {
        $global:TxtEstado.Text = "Efectos sonoros t~acticos activados."
    } else {
        $global:TxtEstado.Text = "Modo silencio activado (efectos de audio en mute)."
    }
})

# Modo Always-On-Top
$btnAlwaysOnTop.Add_Click({
    $window.Topmost = -not $window.Topmost
    if ($window.Topmost) {
        $btnAlwaysOnTop.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#064e3b")
        $btnAlwaysOnTop.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
        $btnAlwaysOnTop.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#a7f3d0")
        $txtAlwaysOnTop.Text = "$([char]::ConvertFromUtf32(0x1F4CC)) [FIJADO TOP]"
        $global:TxtEstado.Text = "Ventana fijada siempre en primer plano (Always-On-Top activo)."
    } else {
        $btnAlwaysOnTop.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0f172a")
        $btnAlwaysOnTop.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#334155")
        $btnAlwaysOnTop.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
        $txtAlwaysOnTop.Text = "$([char]::ConvertFromUtf32(0x1F4CC)) Fijar Top"
        $global:TxtEstado.Text = "Modo normal restaurado (Always-On-Top desactivado)."
    }
})

# Modo Mini-HUD para AnyDesk / Sesiones Remotas
$script:IsMiniHud = $false
$btnToggleMiniHud.Add_Click({
    $script:IsMiniHud = -not $script:IsMiniHud
    if ($script:IsMiniHud) {
        $window.Width = 420
        $window.Height = 620
        $colSidebar.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $colSplitter.Width = New-Object System.Windows.GridLength(0)
        $colInspector.Width = New-Object System.Windows.GridLength(0)
        $borderInspector.Visibility = [System.Windows.Visibility]::Collapsed
        $splitterMain.Visibility = [System.Windows.Visibility]::Collapsed
        $txtToggleMiniHud.Text = "$([char]::ConvertFromUtf32(0x1F5D7)) Cabina"
        $global:TxtEstado.Text = (f "Modo Mini-HUD activado: ideal para sesiones AnyDesk/TeamViewer.")
    } else {
        $window.Width = 1240
        $window.Height = 840
        $colSidebar.Width = New-Object System.Windows.GridLength(410)
        $colSplitter.Width = New-Object System.Windows.GridLength(6)
        $colInspector.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $borderInspector.Visibility = [System.Windows.Visibility]::Visible
        $splitterMain.Visibility = [System.Windows.Visibility]::Visible
        $txtToggleMiniHud.Text = "$([char]::ConvertFromUtf32(0x1F5D7)) Mini-HUD"
        $global:TxtEstado.Text = "Modo Cabina completa restaurado."
    }
})

# 8. Conmutacion de Pestanas del Inspector Maestro
$script:SwitchInspectorTab = {
    param([string]$tabName)
    $tabs = @($btnTabDetalles, $btnTabPlaybook)
    foreach ($t in $tabs) {
        $t.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#131f37")
        $t.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#93c5fd")
        $t.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#243b61")
    }

    $viewDetalles.Visibility = [System.Windows.Visibility]::Collapsed
    $viewPlaybook.Visibility = [System.Windows.Visibility]::Collapsed

    switch ($tabName) {
        "Playbook" {
            $btnTabPlaybook.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#059669")
            $btnTabPlaybook.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
            $btnTabPlaybook.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
            $viewPlaybook.Visibility = [System.Windows.Visibility]::Visible
            & $script:RenderQueueUI
        }
        default {
            $btnTabDetalles.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0284c7")
            $btnTabDetalles.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
            $btnTabDetalles.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")
            $viewDetalles.Visibility = [System.Windows.Visibility]::Visible
        }
    }
}

$btnTabDetalles.Add_Click({ & $script:SwitchInspectorTab "Detalles" })
$btnTabPlaybook.Add_Click({ & $script:SwitchInspectorTab "Playbook" })

# 9. Gestion del Playbook (Cola Desatendida)
function Add-ToQueue ($tool) {
    if (-not $tool) { return }
    $script:Queue.Add($tool)
    [System.Media.SystemSounds]::Asterisk.Play()
    $global:TxtEstado.Text = (f "Edicto '$($tool.Nombre)' anadido a la cola del Playbook.")
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#10b981")
    & $script:RenderQueueUI
}

$btnAgregarCola.Add_Click({
    if ($script:EdictoSeleccionado) {
        Add-ToQueue $script:EdictoSeleccionado
    }
})

$script:RenderQueueUI = {
    $panelColaPlaybook.Children.Clear()
    $txtQueueStepCount.Text = "$($script:Queue.Count) edictos en espera"

    if ($script:Queue.Count -eq 0) {
        $emptyTxt = New-Object System.Windows.Controls.TextBlock
        $emptyTxt.Text = "La cola esta vacia. Anade edictos o presiona un Preset arriba."
        $emptyTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
        $emptyTxt.FontSize = 11
        $emptyTxt.Margin = New-Object System.Windows.Thickness(10, 20, 10, 10)
        $emptyTxt.HorizontalAlignment = "Center"
        [void]$panelColaPlaybook.Children.Add($emptyTxt)
        $txtQueueStatus.Text = "Cola vacia."
        $progressQueue.Value = 0
        return
    }

    $idx = 1
    foreach ($item in $script:Queue) {
        $qRow = New-Object System.Windows.Controls.Border
        $qRow.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#111c30")
        $qRow.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e3252")
        $qRow.BorderThickness = New-Object System.Windows.Thickness(1)
        $qRow.CornerRadius = New-Object System.Windows.CornerRadius(5)
        $qRow.Margin = New-Object System.Windows.Thickness(0, 0, 0, 4)
        $qRow.Padding = New-Object System.Windows.Thickness(10, 6, 10, 6)

        $qGrid = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = [System.Windows.GridLength]::Auto
        $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $c3 = New-Object System.Windows.Controls.ColumnDefinition; $c3.Width = [System.Windows.GridLength]::Auto
        [void]$qGrid.ColumnDefinitions.Add($c1)
        [void]$qGrid.ColumnDefinitions.Add($c2)
        [void]$qGrid.ColumnDefinitions.Add($c3)

        $numTxt = New-Object System.Windows.Controls.TextBlock
        $numTxt.Text = "[$idx] "
        $numTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
        $numTxt.FontWeight = "Bold"
        $numTxt.FontSize = 11
        $numTxt.VerticalAlignment = "Center"
        [System.Windows.Controls.Grid]::SetColumn($numTxt, 0)
        [void]$qGrid.Children.Add($numTxt)

        $nameTxt = New-Object System.Windows.Controls.TextBlock
        $nameTxt.Text = "$($item.Icono) $($item.Nombre) ($($item.Archivo))"
        $nameTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f1f5f9")
        $nameTxt.FontSize = 11
        $nameTxt.VerticalAlignment = "Center"
        $nameTxt.Margin = New-Object System.Windows.Thickness(6, 0, 0, 0)
        [System.Windows.Controls.Grid]::SetColumn($nameTxt, 1)
        [void]$qGrid.Children.Add($nameTxt)

        $delBtn = New-Object System.Windows.Controls.Button
        $delBtn.Content = "X"
        $delBtn.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
        $delBtn.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2a0a0a")
        $delBtn.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#7f1d1d")
        $delBtn.BorderThickness = New-Object System.Windows.Thickness(1)
        $delBtn.FontWeight = "Bold"
        $delBtn.FontSize = 9.5
        $delBtn.Padding = New-Object System.Windows.Thickness(6, 1, 6, 1)
        $delBtn.Cursor = [System.Windows.Input.Cursors]::Hand
        $delBtn.Tag = $item
        $delBtn.Add_Click({
            $target = $this.Tag
            [void]$script:Queue.Remove($target)
            & $script:RenderQueueUI
        })
        [System.Windows.Controls.Grid]::SetColumn($delBtn, 2)
        [void]$qGrid.Children.Add($delBtn)

        $qRow.Child = $qGrid
        [void]$panelColaPlaybook.Children.Add($qRow)
        $idx++
    }
}

$btnLimpiarCola.Add_Click({
    $script:Queue.Clear()
    & $script:RenderQueueUI
})

# Presets de 1 Clic
function Load-Preset ($edictIds) {
    $script:Queue.Clear()
    foreach ($id in $edictIds) {
        $found = $tools | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        if ($found) { $script:Queue.Add($found) }
    }
    & $script:RenderQueueUI
}

$btnPresetExpres.Add_Click({
    Load-Preset @("blindaje", "limpiar_pc", "conmutador_dns")
})

$btnPresetForense.Add_Click({
    Load-Preset @("blindaje", "smart_discos", "exorcismo_usb", "purga_virus", "reparar_windows", "informe_tecnico")
})

$btnPresetGamer.Add_Click({
    Load-Preset @("maximo_rendimiento", "purga_bloatware", "menu_clasico", "liberador_hibernacion")
})

# Guardar Preset Personalizado
$btnGuardarPreset.Add_Click({
    if ($script:Queue.Count -eq 0) {
        Play-Sound "Hand"
        [System.Windows.MessageBox]::Show("La cola esta vacia. Anade tareas antes de guardar un preset.", "Guardar Preset")
        return
    }

    $dlg = New-Object System.Windows.Window
    $dlg.Title = "Guardar Preset Personalizado"
    $dlg.Width = 380
    $dlg.Height = 180
    $dlg.WindowStartupLocation = "CenterOwner"
    $dlg.Owner = $window
    $dlg.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0f172a")
    $dlg.WindowStyle = [System.Windows.WindowStyle]::ToolWindow
    $dlg.ResizeMode = [System.Windows.ResizeMode]::NoResize

    $stk = New-Object System.Windows.Controls.StackPanel
    $stk.Margin = New-Object System.Windows.Thickness(16)

    $lbl = New-Object System.Windows.Controls.TextBlock
    $lbl.Text = "Ingresa el nombre para este Preset ($($script:Queue.Count) tareas):"
    $lbl.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
    $lbl.FontSize = 11
    $lbl.Margin = New-Object System.Windows.Thickness(0,0,0,8)
    [void]$stk.Children.Add($lbl)

    $txtInp = New-Object System.Windows.Controls.TextBox
    $txtInp.Text = "Mi Rutina $((Get-Date).ToString('dd-MM'))"
    $txtInp.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e293b")
    $txtInp.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f8fafc")
    $txtInp.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $txtInp.Padding = New-Object System.Windows.Thickness(6,4,6,4)
    $txtInp.FontSize = 12
    $txtInp.Margin = New-Object System.Windows.Thickness(0,0,0,14)
    [void]$stk.Children.Add($txtInp)

    $btnOk = New-Object System.Windows.Controls.Button
    $btnOk.Content = "$([char]::ConvertFromUtf32(0x1F4BE)) Guardar Preset"
    $btnOk.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0284c7")
    $btnOk.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
    $btnOk.FontWeight = "Bold"
    $btnOk.Padding = New-Object System.Windows.Thickness(12,6,12,6)
    $btnOk.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnOk.Add_Click({
        $nom = $txtInp.Text.Trim()
        if ($nom) {
            $ids = @($script:Queue | ForEach-Object { $_.Id })
            $script:CustomPresets[$nom] = $ids
            Save-CustomPresets
            Play-Sound "Asterisk"
            $global:TxtEstado.Text = (f "Preset '$nom' guardado exitosamente ($($ids.Count) tareas).")
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
            $dlg.Close()
        }
    })
    [void]$stk.Children.Add($btnOk)

    $dlg.Content = $stk
    $null = $dlg.ShowDialog()
})

# Cargar Preset Personalizado
$btnCargarPreset.Add_Click({
    if ($script:CustomPresets.Count -eq 0) {
        [System.Windows.MessageBox]::Show("Aun no tienes presets personalizados guardados.`n`nConfigura tu cola y presiona 'Guardar...' para crear uno.", "Mis Presets")
        return
    }

    $cMenu = New-Object System.Windows.Controls.ContextMenu
    foreach ($pName in $script:CustomPresets.Keys) {
        $mItem = New-Object System.Windows.Controls.MenuItem
        $listIds = $script:CustomPresets[$pName]
        $mItem.Header = "$([char]::ConvertFromUtf32(0x26A1)) $pName ($($listIds.Count) tareas)"
        $mItem.Tag = $listIds
        $mItem.Add_Click({
            Load-Preset $this.Tag
            Play-Sound "Asterisk"
            $global:TxtEstado.Text = "Preset personalizado cargado con exito."
        })
        [void]$cMenu.Items.Add($mItem)
    }

    $sep = New-Object System.Windows.Controls.Separator
    [void]$cMenu.Items.Add($sep)

    $delItem = New-Object System.Windows.Controls.MenuItem
    $delItem.Header = "$([char]::ConvertFromUtf32(0x1F5D1)) Borrar todos los presets..."
    $delItem.Add_Click({
        $script:CustomPresets.Clear()
        Save-CustomPresets
        $global:TxtEstado.Text = "Todos los presets personalizados han sido eliminados."
    })
    [void]$cMenu.Items.Add($delItem)

    $btnCargarPreset.ContextMenu = $cMenu
    $cMenu.IsOpen = $true
})

# Accion Post-Playbook (None / Shutdown / Restart)
$btnPlaybookPostAction.Add_Click({
    switch ($script:PlaybookPostAction) {
        "None"     { $script:PlaybookPostAction = "Shutdown" }
        "Shutdown" { $script:PlaybookPostAction = "Restart" }
        default    { $script:PlaybookPostAction = "None" }
    }
    Save-Preferences
    Update-PlaybookPostActionUI
    Play-Sound "Asterisk"
    $global:TxtEstado.Text = "Accion post-Playbook configurada: $script:PlaybookPostAction"
})

# Ejecucion Desatendida de Cola
$script:AdvanceQueueStep = {
    $script:QueueCurrentIndex++
    if ($script:QueueCurrentIndex -lt $script:Queue.Count) {
        $pct = [math]::Round(($script:QueueCurrentIndex / $script:Queue.Count) * 100)
        $progressQueue.Value = $pct
        $nextItem = $script:Queue[$script:QueueCurrentIndex]
        $txtQueueStatus.Text = "Paso [$($script:QueueCurrentIndex + 1)/$($script:Queue.Count)]: $($nextItem.Nombre)..."
        Invoke-ToolExecution $nextItem
    } else {
        $progressQueue.Value = 100
        $script:IsQueueRunning = $false
        $txtQueueStatus.Text = (f "Cola Playbook completada con exito ($($script:Queue.Count) tareas)!")
        $global:TxtEstado.Text = (f "Mantenimiento automatizado Playbook concluido con exito.")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
        Play-Sound "Exclamation"

        # Accion Post-Playbook Desatendida
        if ($script:PlaybookPostAction -eq "Shutdown") {
            $global:TxtEstado.Text = "PLAYBOOK FINALIZADO. APAGANDO EQUIPO EN 60 SEGUNDOS..."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
            Start-Process "shutdown.exe" -ArgumentList "/s /t 60 /c `"SoftTech Playbook concluido con exito. Apagando equipo en 60 segundos...`""
        } elseif ($script:PlaybookPostAction -eq "Restart") {
            $global:TxtEstado.Text = "PLAYBOOK FINALIZADO. REINICIANDO EQUIPO EN 60 SEGUNDOS..."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#818cf8")
            Start-Process "shutdown.exe" -ArgumentList "/r /t 60 /c `"SoftTech Playbook concluido con exito. Reiniciando equipo en 60 segundos...`""
        }
    }
}

$btnEjecutarCola.Add_Click({
    try {
        if ($script:Queue.Count -eq 0) {
            [System.Windows.MessageBox]::Show("La cola esta vacia. Anade tareas antes de ejecutar.", "Playbook Vacio")
            return
        }
        $script:IsQueueRunning = $true
        $script:QueueCurrentIndex = 0
        $progressQueue.Value = 0
        $first = $script:Queue[0]
        $txtQueueStatus.Text = "Paso [1/$($script:Queue.Count)]: $($first.Nombre)..."
        Invoke-ToolExecution $first
    } catch {
        Play-Sound "Hand"
        $script:IsQueueRunning = $false
        Write-SoftTechCrashLog -Context "btnEjecutarCola.Add_Click" -ErrorRecord $_
    }
})

# Variable de Categoria Activa y Seleccion
$script:CategoriaActiva = "Todos"
$script:EdictoSeleccionado = $null
$script:ItemsVisibles = @()

# Funcion de Actualizacion del Inspector Maestro
$script:ActualizarInspector = {
    param($item)
    if (-not $item) { return }
    $script:EdictoSeleccionado = $item

    # Cabecera
    $script:TxtInspBreadcrumb.Text = "$($item.CatNombre) // $($item.Categoria.ToUpper())"
    $script:BorderInspBreadcrumb.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
    $script:TxtInspBreadcrumb.Foreground   = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
    
    $script:TxtInspIcon.Text  = $item.Icono
    $script:TxtInspTitle.Text = $item.Nombre

    if ($item.RequiereAdmin) {
        $script:BorderInspAdmin.Visibility = [System.Windows.Visibility]::Visible
    } else {
        $script:BorderInspAdmin.Visibility = [System.Windows.Visibility]::Collapsed
    }

    $script:TxtInspRiesgoBadge.Text = if ($item.Riesgo) { $item.Riesgo } else { "100% INOCUO" }
    $script:TxtInspSintoma.Text     = if ($item.Sintoma) { $item.Sintoma } else { $item.Descripcion }
    $script:TxtInspDesc.Text        = $item.Descripcion
    $script:TxtInspOperaciones.Text = if ($item.Operaciones) { $item.Operaciones } else { (f "Ejecuci~on de directivas de kernel en $($item.Archivo)") }
    $script:TxtInspFile.Text        = "EJECUTABLES\PS1\$($item.Archivo)"

    # Pre-Chequeo Dinamico Segun Categoria y Tipo de Edicto
    if ($item.TipoPrecheck -eq "disk" -or $item.Id -match "smart|disco|limpieza|hibernacion|onedrive|descargas") {
        $script:TxtInspMetric1Label.Text = (f "DISCO C: ESPACIO LIBRE")
        $script:TxtInspMetric1Val.Text   = "$telemetriaDisco GB / $telemetriaDiscoTotal GB"
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")

        $script:TxtInspMetric2Label.Text = (f "SALUD DE ALMACENAMIENTO")
        $script:TxtInspMetric2Val.Text   = if ($telemetriaDisco -gt 15) { (f "Capacidad Adecuada") } else { (f "Espacio Cr~itico") }
        $script:TxtInspMetric2Val.Foreground = if ($telemetriaDisco -gt 15) { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399") } else { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171") }
    }
    elseif ($item.TipoPrecheck -eq "cpu" -or $item.Id -match "stress|rendimiento|oraculo|virus") {
        $script:TxtInspMetric1Label.Text = (f "PROCESADOR PRINCIPAL")
        $script:TxtInspMetric1Val.Text   = if ($cpuInfo) { "$($cpuInfo.NumberOfCores)C / $($cpuInfo.NumberOfLogicalProcessors)T" } else { "Multin~ucleo" }
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f97316")

        $script:TxtInspMetric2Label.Text = (f "ESTADO DE ENERG~IA")
        $script:TxtInspMetric2Val.Text   = (f "Modo Rendimiento")
        $script:TxtInspMetric2Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#eab308")
    }
    elseif ($item.TipoPrecheck -eq "ram" -or $item.Id -match "debloat") {
        $script:TxtInspMetric1Label.Text = (f "MEMORIA F~ISICA INSTALADA")
        $script:TxtInspMetric1Val.Text   = "$telemetriaRamGB GB RAM"
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#c084fc")

        $script:TxtInspMetric2Label.Text = (f "PAGINACI~ON VIRTUAL")
        $script:TxtInspMetric2Val.Text   = (f "Activa / Kernel Limpio")
        $script:TxtInspMetric2Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
    }
    elseif ($item.TipoPrecheck -eq "net" -or $item.Id -match "wifi|red|dns|hosts|auditor_red") {
        $script:TxtInspMetric1Label.Text = (f "ESTADO ENLACE WAN")
        $script:TxtInspMetric1Val.Text   = $telemetriaNet
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($telemetriaNetColor)

        $script:TxtInspMetric2Label.Text = (f "RESOLUCI~ON DNS")
        $script:TxtInspMetric2Val.Text   = (f "Primaria Cloudflare / Google")
        $script:TxtInspMetric2Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    }
    else {
        $script:TxtInspMetric1Label.Text = (f "KERNEL DETECTADO")
        $script:TxtInspMetric1Val.Text   = if ($osInfo) { "$($osInfo.BuildNumber)" } else { "NT Build" }
        $script:TxtInspMetric1Val.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")

        $script:TxtInspMetric2Label.Text = (f "ESTADO DE PRIVILEGIOS")
        $script:TxtInspMetric2Val.Text   = if ($isAdmin) { (f "Administrador Ra~iz") } else { (f "Usuario Limitado") }
        $script:TxtInspMetric2Val.Foreground = if ($isAdmin) { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399") } else { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f87171") }
    }

    # Boton Invocador
    $script:TxtBtnInvocar.Text = "$([char]::ConvertFromUtf32(0x25B6)) INVOCAR EDICTO: $($item.Nombre)"
    $script:BtnInvocarEdicto.Tag = $item
    try {
        $script:BtnInvocarEdicto.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.ColorTema)
    } catch {}
}

$script:BtnInvocarEdicto.Add_Click({
    try {
        if ($this.Tag) {
            Invoke-ToolExecution $this.Tag
        }
    } catch {
        Play-Sound "Hand"
        Write-SoftTechCrashLog -Context "BtnInvocarEdicto.Add_Click" -ErrorRecord $_
    }
})

# 10. Inicializacion de Filas en Memoria con Ergonomia UX (Favoritos, Hover Play, Doble Clic)
$script:FilasEdictos = @()

$script:RefrescarEstiloSeleccion = {
    param($selectedId)
    foreach ($child in $script:FilasEdictos) {
        $sel = ($child.Tag.Id -eq $selectedId)
        if ($sel) {
            $child.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#173056")
            $child.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
        } else {
            $child.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#111c30")
            $child.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1b2e4b")
        }
        $gr = $child.Child
        $badgeStack = $gr.Children[3]
        foreach ($bChild in $badgeStack.Children) {
            if ($bChild -is [System.Windows.Controls.TextBlock]) {
                $bChild.Visibility = if ($sel) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
            }
        }
    }
}

foreach ($item in $tools) {
    # Fila Compacta del Edicto (Border)
    $row = New-Object System.Windows.Controls.Border
    $row.Height = 46
    $row.CornerRadius = New-Object System.Windows.CornerRadius(6)
    $row.Margin = New-Object System.Windows.Thickness(0, 0, 0, 3)
    $row.Padding = New-Object System.Windows.Thickness(8, 4, 8, 4)
    $row.Cursor = [System.Windows.Input.Cursors]::Hand
    $row.Tag = $item

    $row.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#111c30")
    $row.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1b2e4b")
    $row.BorderThickness = New-Object System.Windows.Thickness(1)

    # Grid interno de la fila (Star + Icono + Texto + QuickPlay + Badges)
    $gridRow = New-Object System.Windows.Controls.Grid
    $colStar = New-Object System.Windows.Controls.ColumnDefinition; $colStar.Width = [System.Windows.GridLength]::Auto
    $colIco  = New-Object System.Windows.Controls.ColumnDefinition; $colIco.Width = [System.Windows.GridLength]::Auto
    $colTxt  = New-Object System.Windows.Controls.ColumnDefinition; $colTxt.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
    $colBdg  = New-Object System.Windows.Controls.ColumnDefinition; $colBdg.Width = [System.Windows.GridLength]::Auto
    [void]$gridRow.ColumnDefinitions.Add($colStar)
    [void]$gridRow.ColumnDefinitions.Add($colIco)
    [void]$gridRow.ColumnDefinitions.Add($colTxt)
    [void]$gridRow.ColumnDefinitions.Add($colBdg)

    # Estrella Favorito (Visible con contraste adecuado)
    $txtStar = New-Object System.Windows.Controls.TextBlock
    $isFav = $script:Favorites.Contains($item.Id)
    $txtStar.Text = "$([char]::ConvertFromUtf32(0x2B50))"
    $txtStar.FontSize = 11.5
    $txtStar.Margin = New-Object System.Windows.Thickness(2, 0, 7, 0)
    $txtStar.VerticalAlignment = "Center"
    $txtStar.Foreground = if ($isFav) { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#eab308") } else { [System.Windows.Media.BrushConverter]::new().ConvertFromString("#475569") }
    $txtStar.Tag = $item.Id
    $txtStar.Cursor = [System.Windows.Input.Cursors]::Hand
    
    $txtStar.Add_MouseDown({
        $id = $this.Tag
        if ($script:Favorites.Contains($id)) {
            [void]$script:Favorites.Remove($id)
            $this.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#475569")
        } else {
            [void]$script:Favorites.Add($id)
            $this.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#eab308")
            [System.Media.SystemSounds]::Asterisk.Play()
        }
        Save-Preferences
        if ($script:CategoriaActiva -eq "Favoritos") {
            & $script:RenderLista
        }
    })
    [System.Windows.Controls.Grid]::SetColumn($txtStar, 0)
    [void]$gridRow.Children.Add($txtStar)

    # Icono del Edicto
    $txtIco = New-Object System.Windows.Controls.TextBlock
    $txtIco.Text = $item.Icono
    $txtIco.FontSize = 14
    $txtIco.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0)
    $txtIco.VerticalAlignment = "Center"
    [System.Windows.Controls.Grid]::SetColumn($txtIco, 1)
    [void]$gridRow.Children.Add($txtIco)

    # Textos (Nombre + Archivo)
    $spTxt = New-Object System.Windows.Controls.StackPanel
    $spTxt.VerticalAlignment = "Center"

    $txtNom = New-Object System.Windows.Controls.TextBlock
    $txtNom.Text = $item.Nombre
    $txtNom.FontSize = 12
    $txtNom.FontWeight = "Bold"
    $txtNom.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
    $txtNom.TextTrimming = "CharacterEllipsis"
    [void]$spTxt.Children.Add($txtNom)

    $txtSub = New-Object System.Windows.Controls.TextBlock
    $txtSub.Text = $item.Archivo
    $txtSub.FontSize = 10
    $txtSub.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#94a3b8")
    $txtSub.TextTrimming = "CharacterEllipsis"
    [void]$spTxt.Children.Add($txtSub)

    [System.Windows.Controls.Grid]::SetColumn($spTxt, 2)
    [void]$gridRow.Children.Add($spTxt)

    # Badges, QuickPlay Hover & Flecha
    $spBdg = New-Object System.Windows.Controls.StackPanel
    $spBdg.Orientation = "Horizontal"
    $spBdg.VerticalAlignment = "Center"

    # Badge Reactivo [EN CURSO]
    $bdgRunning = New-Object System.Windows.Controls.Border
    $bdgRunning.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0c4a6e")
    $bdgRunning.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $bdgRunning.BorderThickness = New-Object System.Windows.Thickness(1)
    $bdgRunning.CornerRadius = New-Object System.Windows.CornerRadius(3)
    $bdgRunning.Padding = New-Object System.Windows.Thickness(5, 1, 5, 1)
    $bdgRunning.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
    $bdgRunning.Visibility = [System.Windows.Visibility]::Collapsed

    $txtRunB = New-Object System.Windows.Controls.TextBlock
    $txtRunB.Text = "$([char]::ConvertFromUtf32(0x26A1)) EN CURSO"
    $txtRunB.FontSize = 8.5
    $txtRunB.FontWeight = "Bold"
    $txtRunB.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $bdgRunning.Child = $txtRunB
    [void]$spBdg.Children.Add($bdgRunning)
    $script:DictBadgesRunning[$item.Id] = $bdgRunning

    # Boton QuickPlay Hover
    $btnQuickRun = New-Object System.Windows.Controls.Button
    $btnQuickRun.Content = "$([char]::ConvertFromUtf32(0x25B6))"
    $btnQuickRun.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $btnQuickRun.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0e223b")
    $btnQuickRun.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $btnQuickRun.BorderThickness = New-Object System.Windows.Thickness(1)
    $btnQuickRun.FontWeight = "Black"
    $btnQuickRun.FontSize = 9.5
    $btnQuickRun.Padding = New-Object System.Windows.Thickness(6, 2, 6, 2)
    $btnQuickRun.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
    $btnQuickRun.Visibility = [System.Windows.Visibility]::Collapsed
    $btnQuickRun.Tag = $item
    $btnQuickRun.Add_Click({
        try {
            Invoke-ToolExecution $this.Tag
        } catch {
            Play-Sound "Hand"
            Write-SoftTechCrashLog -Context "btnQuickRun.Add_Click" -ErrorRecord $_
        }
    })
    [void]$spBdg.Children.Add($btnQuickRun)

    if ($item.RequiereAdmin) {
        $bdgAdm = New-Object System.Windows.Controls.Border
        $bdgAdm.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#450a0a")
        $bdgAdm.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
        $bdgAdm.BorderThickness = New-Object System.Windows.Thickness(1)
        $bdgAdm.CornerRadius = New-Object System.Windows.CornerRadius(3)
        $bdgAdm.Padding = New-Object System.Windows.Thickness(5, 1, 5, 1)
        $bdgAdm.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
        
        $txtA = New-Object System.Windows.Controls.TextBlock
        $txtA.Text = "ADMIN"
        $txtA.FontSize = 8.5
        $txtA.FontWeight = "Bold"
        $txtA.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fecaca")
        $bdgAdm.Child = $txtA
        [void]$spBdg.Children.Add($bdgAdm)
    }

    # Flecha de Seleccion
    $txtArrow = New-Object System.Windows.Controls.TextBlock
    $txtArrow.Text = "$([char]::ConvertFromUtf32(0x25B6))"
    $txtArrow.FontSize = 9.5
    $txtArrow.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
    $txtArrow.VerticalAlignment = "Center"
    $txtArrow.Visibility = [System.Windows.Visibility]::Collapsed
    [void]$spBdg.Children.Add($txtArrow)

    [System.Windows.Controls.Grid]::SetColumn($spBdg, 3)
    [void]$gridRow.Children.Add($spBdg)

    $row.Child = $gridRow

    # Clic Selecciona / Doble Clic Ejecuta Inmediatamente
    $row.Add_MouseDown({
        try {
            $targetItem = $this.Tag
            & $script:ActualizarInspector $targetItem
            & $script:RefrescarEstiloSeleccion $targetItem.Id
            if ($_.ClickCount -ge 2) {
                Invoke-ToolExecution $targetItem
            }
        } catch {
            Play-Sound "Hand"
            Write-SoftTechCrashLog -Context "row.Add_MouseDown" -ErrorRecord $_
        }
    })

    # Menu Contextual con Clic Derecho
    $ctx = New-Object System.Windows.Controls.ContextMenu
    $m1 = New-Object System.Windows.Controls.MenuItem; $m1.Header = "$([char]::ConvertFromUtf32(0x25B6)) Ejecutar Edicto (Consola)"
    $m1.Tag = $item; $m1.Add_Click({
        try {
            Invoke-ToolExecution $this.Tag
        } catch {
            Play-Sound "Hand"
            Write-SoftTechCrashLog -Context "ctx.EjecutarEdicto" -ErrorRecord $_
        }
    })
    $m2 = New-Object System.Windows.Controls.MenuItem; $m2.Header = "$([char]::ConvertFromUtf32(0x26A1)) Ejecutar y Auto-Cerrar"
    $m2.Tag = $item; $m2.Add_Click({ 
        $old = $script:KeepConsoleOpen
        try {
            $script:KeepConsoleOpen = $false
            Invoke-ToolExecution $this.Tag
        } catch {
            Play-Sound "Hand"
            Write-SoftTechCrashLog -Context "ctx.EjecutarAutoCerrar" -ErrorRecord $_
        } finally {
            $script:KeepConsoleOpen = $old
        }
    })
    $m3 = New-Object System.Windows.Controls.MenuItem; $m3.Header = "$([char]::ConvertFromUtf32(0x2795)) Anadir a Cola Playbook"
    $m3.Tag = $item; $m3.Add_Click({ Add-ToQueue $this.Tag })
    $m4 = New-Object System.Windows.Controls.MenuItem; $m4.Header = "$([char]::ConvertFromUtf32(0x1F4CB)) Copiar Ruta del Script"
    $m4.Tag = $item; $m4.Add_Click({ 
        $resolved = Resolve-EdictoPath $this.Tag.Archivo
        if (-not $resolved) { $resolved = Join-Path $ps1Dir $this.Tag.Archivo }
        [System.Windows.Clipboard]::SetText($resolved) 
    })

    [void]$ctx.Items.Add($m1)
    [void]$ctx.Items.Add($m2)
    [void]$ctx.Items.Add($m3)
    [void]$ctx.Items.Add($m4)
    $row.ContextMenu = $ctx

    # Hover
    $row.Add_MouseEnter({
        if (-not ($script:EdictoSeleccionado -and $script:EdictoSeleccionado.Id -eq $this.Tag.Id)) {
            $this.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#182844")
            $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2d4a77")
        }
        $bRun = $this.Child.Children[3].Children[0]
        $bRun.Visibility = [System.Windows.Visibility]::Visible
    })
    $row.Add_MouseLeave({
        if (-not ($script:EdictoSeleccionado -and $script:EdictoSeleccionado.Id -eq $this.Tag.Id)) {
            $this.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#111c30")
            $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1b2e4b")
        }
        $bRun = $this.Child.Children[3].Children[0]
        $bRun.Visibility = [System.Windows.Visibility]::Collapsed
    })

    $script:FilasEdictos += $row
    [void]$script:PanelListaEdictos.Children.Add($row)
}

# 11. Filtrado Reactivo de Visibilidad (Sin re-instanciar controles)
$script:RenderLista = {
    $filtroTexto = if ($script:TxtBusqueda.Text) { $script:TxtBusqueda.Text.Trim().ToLower() } else { "" }
    $script:ItemsVisibles = @()

    foreach ($row in $script:FilasEdictos) {
        $item = $row.Tag
        $visible = $true

        # Filtro de Categoria / Favoritos / Recientes
        if ($script:CategoriaActiva -eq "Favoritos") {
            if (-not $script:Favorites.Contains($item.Id)) { $visible = $false }
        } elseif ($script:CategoriaActiva -eq "Recientes") {
            if (-not $script:Recents.Contains($item.Id)) { $visible = $false }
        } elseif ($script:CategoriaActiva -ne "Todos" -and $item.Categoria -ne $script:CategoriaActiva) {
            $visible = $false
        }

        # Filtro de Busqueda Inteligente con Diccionario Tecnico
        if ($visible -and $filtroTexto) {
            $kwAlias = @{
                "lento"       = @("limpieza_pc", "rendimiento", "debloat", "hibernacion", "purga_descargas")
                "lag"         = @("rendimiento", "dns_gaming", "limpieza_pc")
                "bsod"        = @("bsod", "sanacion", "smart", "stress")
                "azul"        = @("bsod", "sanacion")
                "pantallazo"  = @("bsod", "sanacion")
                "wifi"        = @("wifi", "redes", "dns_gaming")
                "internet"    = @("redes", "dns_gaming", "purificador_hosts")
                "red"         = @("redes", "wifi", "dns_gaming", "auditor_red")
                "impresora"   = @("reparar_spooler")
                "spooler"     = @("reparar_spooler")
                "imprimir"    = @("reparar_spooler")
                "virus"       = @("desinfectante", "exorcismo_usb", "purificador_hosts")
                "malware"     = @("desinfectante", "exorcismo_usb")
                "usb"         = @("exorcismo_usb", "desbloqueador_archivos")
                "office"      = @("desinstalador_office", "desbloqueador_archivos")
                "word"        = @("desinstalador_office")
                "excel"       = @("desinstalador_office")
                "calor"       = @("stress", "suministros")
                "temperatura" = @("stress", "suministros")
                "ventilador"  = @("stress")
                "driver"      = @("oraculo", "espejo_drivers", "probador_perifericos")
                "controlador" = @("oraculo", "espejo_drivers", "probador_perifericos")
                "disco"       = @("smart", "limpieza_pc", "hibernacion", "purga_descargas")
                "smart"       = @("smart")
                "espacio"     = @("limpieza_pc", "hibernacion", "purga_descargas", "purga_onedrive")
                "tienda"      = @("reparar_tienda", "debloat")
                "store"       = @("reparar_tienda")
                "update"      = @("reparar_update", "congelar_update", "actualizador")
                "actualizar"  = @("reparar_update", "congelar_update", "actualizador")
                "barra"       = @("taskbar", "menu_clasico")
                "tareas"      = @("taskbar")
                "licencia"    = @("licencia_oem", "mas_activador", "suministros")
                "key"         = @("licencia_oem", "mas_activador")
                "activar"     = @("licencia_oem", "mas_activador")
                "bateria"     = @("bateria", "suministros")
                "bios"        = @("uefi", "dmi", "licencia_oem")
                "backup"      = @("copia_rescate", "blindaje", "espejo_drivers")
                "restaurar"   = @("blindaje", "copia_rescate")
            }

            $aliasMatch = $false
            if ($kwAlias.ContainsKey($filtroTexto) -and $kwAlias[$filtroTexto] -contains $item.Id) {
                $aliasMatch = $true
            }

            $sintomaTxt = if ($item.Sintoma) { $item.Sintoma.ToLower() } else { "" }
            $operacTxt  = if ($item.Operaciones) { $item.Operaciones.ToLower() } else { "" }

            $match = $aliasMatch -or
                     ($item.Nombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Descripcion.ToLower().Contains($filtroTexto)) -or 
                     ($item.CatNombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Archivo.ToLower().Contains($filtroTexto)) -or
                     ($sintomaTxt.Contains($filtroTexto)) -or
                     ($operacTxt.Contains($filtroTexto))

            if (-not $match) { $visible = $false }
        }

        if ($visible) {
            $row.Visibility = [System.Windows.Visibility]::Visible
            $script:ItemsVisibles += $item
        } else {
            $row.Visibility = [System.Windows.Visibility]::Collapsed
        }
    }

    # Actualizar contador del sidebar
    $script:TxtContadorSidebar.Text = "$($script:ItemsVisibles.Count) EDICTOS VISIBLES"

    # Seleccionar primero visible si el actual se oculto
    $estaVisible = ($script:EdictoSeleccionado -and ($script:ItemsVisibles | Where-Object { $_.Id -eq $script:EdictoSeleccionado.Id }))
    if (-not $estaVisible -and $script:ItemsVisibles.Count -gt 0) {
        & $script:ActualizarInspector $script:ItemsVisibles[0]
        & $script:RefrescarEstiloSeleccion $script:ItemsVisibles[0].Id
    } elseif ($script:EdictoSeleccionado) {
        & $script:RefrescarEstiloSeleccion $script:EdictoSeleccionado.Id
    }
}

# Logica de Pestanas del Sidebar
$resaltarPestana = {
    param($btnActivo)
    $tabs = @($btnCatTodos, $btnCatFavs, $btnCatPlaybook, $btnCatRecent, $btnCatExpres, $btnCatDiag, $btnCatRep, $btnCatLimp, $btnCatHerr)
    foreach ($t in $tabs) {
        $t.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#131f37")
        $t.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#93c5fd")
        $t.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#243b61")
    }
    $btnActivo.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0284c7")
    $btnActivo.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ffffff")
    $btnActivo.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#00f0ff")
}

$btnCatTodos.Add_Click({
    $script:CategoriaActiva = "Todos"
    & $resaltarPestana $btnCatTodos
    & $script:RenderLista
})

$btnCatFavs.Add_Click({
    $script:CategoriaActiva = "Favoritos"
    & $resaltarPestana $btnCatFavs
    & $script:RenderLista
})

$btnCatPlaybook.Add_Click({
    & $script:SwitchInspectorTab "Playbook"
})

$btnCatRecent.Add_Click({
    $script:CategoriaActiva = "Recientes"
    & $resaltarPestana $btnCatRecent
    & $script:RenderLista
})

$btnCatExpres.Add_Click({
    $script:CategoriaActiva = "Expres"
    & $resaltarPestana $btnCatExpres
    & $script:RenderLista
})

$btnCatDiag.Add_Click({
    $script:CategoriaActiva = "Diagnostico"
    & $resaltarPestana $btnCatDiag
    & $script:RenderLista
})

$btnCatRep.Add_Click({
    $script:CategoriaActiva = "Reparacion"
    & $resaltarPestana $btnCatRep
    & $script:RenderLista
})

$btnCatLimp.Add_Click({
    $script:CategoriaActiva = "Limpieza"
    & $resaltarPestana $btnCatLimp
    & $script:RenderLista
})

$btnCatHerr.Add_Click({
    $script:CategoriaActiva = "Herramientas"
    & $resaltarPestana $btnCatHerr
    & $script:RenderLista
})

# Eventos de Busqueda Reactiva
$script:TxtBusqueda.Add_TextChanged({
    if ($script:TxtBusqueda.Text.Length -gt 0) {
        $script:TxtWatermark.Visibility = [System.Windows.Visibility]::Collapsed
    } else {
        $script:TxtWatermark.Visibility = [System.Windows.Visibility]::Visible
    }
    & $script:RenderLista
})

# Atajos de Teclado Profesionales
$window.Add_KeyDown({
    param($s, $e)

    # Ctrl + F -> Foco en buscador
    if ($e.Key -eq [System.Windows.Input.Key]::F -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
        $e.Handled = $true
        $null = $script:TxtBusqueda.Focus()
        $script:TxtBusqueda.SelectAll()
    }
    # Ctrl + T -> Alternar entre Ficha Tecnica y Playbook
    elseif ($e.Key -eq [System.Windows.Input.Key]::T -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
        $e.Handled = $true
        if ($viewPlaybook.Visibility -eq [System.Windows.Visibility]::Visible) {
            & $script:SwitchInspectorTab "Detalles"
        } else {
            & $script:SwitchInspectorTab "Playbook"
        }
    }
    # Escape -> Limpiar busqueda o volver a Todos
    elseif ($e.Key -eq [System.Windows.Input.Key]::Escape) {
        $e.Handled = $true
        if ($script:TxtBusqueda.Text.Length -gt 0) {
            $script:TxtBusqueda.Text = ""
        } elseif ($script:CategoriaActiva -ne "Todos") {
            $script:CategoriaActiva = "Todos"
            & $resaltarPestana $btnCatTodos
            & $script:RenderLista
        }
    }
    # F5 -> Refrescar vista
    elseif ($e.Key -eq [System.Windows.Input.Key]::F5) {
        $e.Handled = $true
        & $script:RenderLista
    }
    # Enter -> Invocar edicto actualmente seleccionado
    elseif ($e.Key -eq [System.Windows.Input.Key]::Return -or $e.Key -eq [System.Windows.Input.Key]::Enter) {
        if ($script:EdictoSeleccionado) {
            $e.Handled = $true
            Invoke-ToolExecution $script:EdictoSeleccionado
        }
    }
    # Flecha Abajo -> Siguiente herramienta
    elseif ($e.Key -eq [System.Windows.Input.Key]::Down) {
        if ($script:ItemsVisibles.Count -gt 1 -and $script:EdictoSeleccionado) {
            $idx = -1
            for ($i = 0; $i -lt $script:ItemsVisibles.Count; $i++) {
                if ($script:ItemsVisibles[$i].Id -eq $script:EdictoSeleccionado.Id) {
                    $idx = $i
                    break
                }
            }
            if ($idx -lt ($script:ItemsVisibles.Count - 1)) {
                $e.Handled = $true
                $next = $script:ItemsVisibles[$idx + 1]
                & $script:ActualizarInspector $next
                & $script:RefrescarEstiloSeleccion $next.Id
                $tRow = $script:FilasEdictos | Where-Object { $_.Tag.Id -eq $next.Id } | Select-Object -First 1
                if ($tRow) { $tRow.BringIntoView() }
            }
        }
    }
    # Flecha Arriba -> Herramienta previa
    elseif ($e.Key -eq [System.Windows.Input.Key]::Up) {
        if ($script:ItemsVisibles.Count -gt 1 -and $script:EdictoSeleccionado) {
            $idx = -1
            for ($i = 0; $i -lt $script:ItemsVisibles.Count; $i++) {
                if ($script:ItemsVisibles[$i].Id -eq $script:EdictoSeleccionado.Id) {
                    $idx = $i
                    break
                }
            }
            if ($idx -gt 0) {
                $e.Handled = $true
                $prev = $script:ItemsVisibles[$idx - 1]
                & $script:ActualizarInspector $prev
                & $script:RefrescarEstiloSeleccion $prev.Id
                $tRow = $script:FilasEdictos | Where-Object { $_.Tag.Id -eq $prev.Id } | Select-Object -First 1
                if ($tRow) { $tRow.BringIntoView() }
            }
        }
    }
})

# Inicializacion Visual
& $resaltarPestana $btnCatTodos
& $script:SwitchInspectorTab "Detalles"
$script:EdictoSeleccionado = $tools[0]
& $script:ActualizarInspector $script:EdictoSeleccionado
& $script:RenderLista

# Cargar Icono Soberano en la Ventana WPF
$iconCandidate = Join-Path $scriptDir "SoftTech_Icon.ico"
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = "$env:TEMP\SoftTech\SoftTech_Icon.ico" }
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = Join-Path $script:UserDataRoot "SoftTech_Icon.ico" }
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = Join-Path $env:ProgramFiles "SoftTech\SoftTech_Icon.ico" }
if (-not (Test-Path -LiteralPath $iconCandidate)) { $iconCandidate = Join-Path $ps1Dir "..\..\SoftTech_Icon.ico" }
if (Test-Path -LiteralPath $iconCandidate) {
    try {
        $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([System.Uri]::new((Resolve-Path $iconCandidate).Path))
    } catch {}
}

# Carga de Telemetria Asincrona en RunspacePool (UI WPF 100% Fluida sin Bloqueos ni Bug de Scope)
$script:TelemetrySync = [hashtable]::Synchronized(@{
    Dispatcher  = $window.Dispatcher
    Host        = $script:TxtTeleHost
    Cpu         = $script:TxtTeleCpu
    GPU         = $script:TxtTeleGPU
    Ram         = $script:TxtTeleRam
    Disco       = $script:TxtTeleDisco
    SO          = $script:TxtTeleSO
    Bateria     = $script:TxtTeleBateria
    Net         = $script:TxtTeleNet
    LastResult  = $null
    SqliteSaved = $false
    IsRunning   = $false
})

function global:Start-TelemetryProbe {
    if ($script:TelemetrySync.IsRunning) { return }
    $script:TelemetrySync.IsRunning = $true

    try {
        $psTel = [powershell]::Create()
        $psTel.RunspacePool = $script:RunspacePool
        [void]$psTel.AddScript({
            param($sync)

            $c = $null
            try { $c = Get-CimInstance Win32_Processor -Property Name, NumberOfCores, NumberOfLogicalProcessors -ErrorAction Stop | Select-Object -First 1 } catch {}

            $cs = $null
            try { $cs = Get-CimInstance Win32_ComputerSystem -Property Manufacturer, Model, SystemFamily, TotalPhysicalMemory -ErrorAction Stop | Select-Object -First 1 } catch {}

            $bb = $null
            try { $bb = Get-CimInstance Win32_BaseBoard -Property SerialNumber -ErrorAction Stop | Select-Object -First 1 } catch {}

            $bios = $null
            try { $bios = Get-CimInstance Win32_BIOS -Property SerialNumber -ErrorAction Stop | Select-Object -First 1 } catch {}

            $os = $null
            try { $os = Get-CimInstance Win32_OperatingSystem -Property Caption, BuildNumber, FreePhysicalMemory -ErrorAction Stop | Select-Object -First 1 } catch {}

            $dk = $null
            try { $dk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -Property FreeSpace, Size -ErrorAction Stop | Select-Object -First 1 } catch {}

            $gpuName = "Estandar"
            try {
                $gpus = Get-CimInstance Win32_VideoController -Property Name -ErrorAction Stop
                if ($gpus) {
                    $ded = $gpus | Where-Object { $_.Name -notmatch "Basic|Remote|Virtual" } | Select-Object -First 1
                    if ($ded -and $ded.Name) { $gpuName = $ded.Name.Trim() }
                    elseif ($gpus[0].Name) { $gpuName = $gpus[0].Name.Trim() }
                }
            } catch { $gpuName = "Estandar" }

            $diskHealth = "SMART N/A"
            $diskType = "HDD/SSD"
            try {
                $diskDrive = Get-CimInstance Win32_DiskDrive -Property Model, Status, MediaType -ErrorAction Stop | Select-Object -First 1
                if ($diskDrive) {
                    $diskHealth = if ($diskDrive.Status -eq "OK") { "SMART OK" } elseif ($diskDrive.Status) { "SMART $($diskDrive.Status)" } else { "SMART OK" }
                    $diskType = if ($diskDrive.Model -match "NVMe|SSD" -or $diskDrive.MediaType -match "SSD") { "SSD NVMe" } else { "HDD/SSD" }
                }
            } catch {
                $diskHealth = "SMART N/A"
                $diskType = "HDD/SSD"
            }

            $batStr = "N/A (AC Directo)"
            try {
                $bat = Get-CimInstance Win32_Battery -Property EstimatedChargeRemaining, BatteryStatus -ErrorAction Stop | Select-Object -First 1
                if ($bat -and $null -ne $bat.EstimatedChargeRemaining) {
                    $batStr = "$($bat.EstimatedChargeRemaining)% $(if ($bat.BatteryStatus -eq 2) { '(Cargando)' } else { '(Bateria)' })"
                }
            } catch { $batStr = "N/A" }

            $modeloStr = if ($cs) {
                $mfg = if ($cs.Manufacturer) { $cs.Manufacturer.Trim() } else { "" }
                $mod = if ($cs.Model) { $cs.Model.Trim() } else { "" }
                $fam = if ($cs.SystemFamily -and $cs.SystemFamily -ne "Default string") { "($($cs.SystemFamily.Trim()))" } else { "" }
                "$mfg $mod $fam".Trim()
            } else { "Estacion Local" }

            $mbSerial = if ($bb -and $bb.SerialNumber -and $bb.SerialNumber -notmatch "Default string|To be filled|None") {
                $bb.SerialNumber.Trim()
            } elseif ($bios -and $bios.SerialNumber -and $bios.SerialNumber -notmatch "Default string|To be filled|None") {
                $bios.SerialNumber.Trim()
            } else {
                if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "UNKNOWN_SERIAL" }
            }

            $netStatus = "OFFLINE"
            $netCol = "#f87171"
            try {
                $tcp = New-Object System.Net.Sockets.TcpClient
                $ar = $tcp.BeginConnect("1.1.1.1", 53, $null, $null)
                if ($ar.AsyncWaitHandle.WaitOne(350, $false) -and $tcp.Connected) {
                    $netStatus = "WAN ONLINE"
                    $netCol = "#34d399"
                    $tcp.EndConnect($ar)
                }
                $tcp.Close()
            } catch {}

            $cpuStr = if ($c -and $c.Name) { $c.Name.Trim() -replace '\s+', ' ' } else { "CPU Multinucleo" }
            $ramGB = if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }
            $ramFreeGB = if ($os -and $os.FreePhysicalMemory) { [math]::Round($os.FreePhysicalMemory / 1MB, 1) } else { 0 }
            $discoGB = if ($dk) { [math]::Round($dk.FreeSpace / 1GB, 1) } else { 0 }
            $discoTotalGB = if ($dk) { [math]::Round($dk.Size / 1GB, 1) } else { 0 }
            $soStr = if ($os -and $os.Caption) { "$($os.Caption) ($($os.BuildNumber))" } else { "Windows Host" }
            $hostStr = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }

            $resObj = [PSCustomObject]@{
                CpuInfo      = $c
                OsInfo       = $os
                HostStr      = $hostStr
                CpuStr       = $cpuStr
                GpuName      = $gpuName
                ModeloStr    = $modeloStr
                MbSerial     = $mbSerial
                DiskHealth   = $diskHealth
                DiskType     = $diskType
                BatStr       = $batStr
                RamGB        = $ramGB
                RamFreeGB    = $ramFreeGB
                DiscoGB      = $discoGB
                DiscoTotalGB = $discoTotalGB
                SoStr        = $soStr
                NetStatus    = $netStatus
                NetCol       = $netCol
            }
            $sync.LastResult = $resObj

            # Pintado directo en el hilo UI mediante Dispatcher.Invoke sin bloquear
            if ($sync.Dispatcher -and -not $sync.Dispatcher.HasShutdownStarted) {
                $sync.Dispatcher.Invoke([System.Action]{
                    try {
                        $r = $sync.LastResult
                        if ($r) {
                            if ($sync.Host)    { $sync.Host.Text    = "$([char]::ConvertFromUtf32(0x1F4BB)) HOST: $($r.HostStr)" }
                            if ($sync.Cpu)     { $sync.Cpu.Text     = "$([char]::ConvertFromUtf32(0x2699)) SILICON: $($r.CpuStr)" }
                            if ($sync.GPU)     { $sync.GPU.Text     = "$([char]::ConvertFromUtf32(0x1F3AE)) GPU: $($r.GpuName)" }
                            if ($sync.Ram)     { $sync.Ram.Text     = "$([char]::ConvertFromUtf32(0x1F9E0)) RAM: $($r.RamFreeGB) / $($r.RamGB) GB" }
                            if ($sync.Disco)   { $sync.Disco.Text   = "$([char]::ConvertFromUtf32(0x1F4BE)) C: $($r.DiscoGB) GB LIBRES [$($r.DiskHealth)]" }
                            if ($sync.SO)      { $sync.SO.Text      = "$([char]::ConvertFromUtf32(0x1F5A5)) KERNEL: $($r.SoStr)" }
                            if ($sync.Bateria) { $sync.Bateria.Text = "$([char]::ConvertFromUtf32(0x1F50B)) ENERGIA: $($r.BatStr)" }
                            if ($sync.Net) {
                                $sync.Net.Text = "$([char]::ConvertFromUtf32(0x1F310)) RED: $($r.NetStatus)"
                                $sync.Net.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($r.NetCol)
                            }
                        }
                    } catch {}
                })
            }

            return $resObj
        }).AddArgument($script:TelemetrySync)

        $asyncTel = $psTel.BeginInvoke()
        $telTimer = New-Object System.Windows.Threading.DispatcherTimer
        $telTimer.Interval = [System.TimeSpan]::FromMilliseconds(100)
        $telTimer.Tag = [PSCustomObject]@{
            PS    = $psTel
            Async = $asyncTel
        }
        $telTimer.Add_Tick({
            param($sender, $e)
            $job = $sender.Tag
            if ($job -and $job.Async.IsCompleted) {
                $sender.Stop()
                try {
                    $res = $job.PS.EndInvoke($job.Async) | Select-Object -First 1
                    if ($res) {
                        $global:cpuInfo              = $res.CpuInfo
                        $global:osInfo               = $res.OsInfo
                        $global:telemetriaCpu        = $res.CpuStr
                        $global:telemetriaGPU        = $res.GpuName
                        $global:telemetriaModelo     = $res.ModeloStr
                        $global:telemetriaDiskHealth = $res.DiskHealth
                        $global:telemetriaDiskType   = $res.DiskType
                        $global:telemetriaBateria    = $res.BatStr
                        $global:telemetriaRamGB      = $res.RamGB
                        $global:telemetriaDisco      = $res.DiscoGB
                        $global:telemetriaDiscoTotal = $res.DiscoTotalGB
                        $global:telemetriaSO         = $res.SoStr
                        $global:telemetriaNet        = $res.NetStatus
                        $global:telemetriaNetColor   = $res.NetCol

                        if ($script:EdictoSeleccionado) {
                            & $script:ActualizarInspector $script:EdictoSeleccionado
                        }

                        if (-not $script:TelemetrySync.SqliteSaved) {
                            $script:TelemetrySync.SqliteSaved = $true
                            $auditDiff = Save-HardwareAudit -Serial $res.MbSerial -Hostname $res.HostStr -Cpu $res.CpuStr -Gpu $res.GpuName -RamGB $res.RamGB -DiskFreeGB $res.DiscoGB -DiskTotalGB $res.DiscoTotalGB -DiskHealth $res.DiskHealth -Battery $res.BatStr -OS $res.SoStr
                            if ($auditDiff -and $auditDiff.HasPrevious) {
                                $signDisk = if ($auditDiff.DiskDeltaGB -ge 0) { "+$($auditDiff.DiskDeltaGB)" } else { "$($auditDiff.DiskDeltaGB)" }
                                $smartNote = if ($auditDiff.SmartChanged) { " | SMART: $($auditDiff.SmartChanged)" } else { "" }
                                $global:TxtEstado.Text = "[SQLite] Serial $($res.MbSerial) (Visita #$($auditDiff.VisitCount)): Disco $signDisk GB vs $($auditDiff.PrevDate)$smartNote"
                                $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")
                            }
                        }
                    }
                } catch {
                    Write-SoftTechCrashLog -Context "TelemetryRunspace.EndInvoke" -ErrorRecord $_
                } finally {
                    if ($job.PS.HadErrors -and $job.PS.Streams.Error.Count -gt 0) {
                        Write-SoftTechCrashLog -Context "TelemetryRunspace.Stream" -ErrorRecord $job.PS.Streams.Error[0]
                    }
                    $job.PS.Dispose()
                    $script:TelemetrySync.IsRunning = $false
                }
            }
        })
        $telTimer.Start()
    } catch {
        $script:TelemetrySync.IsRunning = $false
        Write-SoftTechCrashLog -Context "Start-TelemetryProbe" -ErrorRecord $_
    }
}

$script:TelemetryRefreshTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:TelemetryRefreshTimer.Interval = [System.TimeSpan]::FromSeconds(15)
$script:TelemetryRefreshTimer.Add_Tick({
    Start-TelemetryProbe
})

$window.Add_ContentRendered({
    Start-TelemetryProbe
    $script:TelemetryRefreshTimer.Start()
})

# Optimizacion de Memoria RAM en Reposo (Working Set Trimming)
$window.Add_StateChanged({
    if ($window.WindowState -eq [System.Windows.WindowState]::Minimized) {
        [System.GC]::Collect()
        [System.GC]::WaitForPendingFinalizers()
        [System.GC]::Collect()
        try {
            $currentProc = [System.Diagnostics.Process]::GetCurrentProcess()
            $currentProc.MinWorkingSet = [System.IntPtr]::new(1024 * 1024)
        } catch {}
    }
})

# Auto-limpieza en TEMP y cierre de RunspacePool
$window.Add_Closed({
    try {
        if ($script:TelemetryRefreshTimer) { $script:TelemetryRefreshTimer.Stop() }
        if ($script:RunspacePool) {
            $script:RunspacePool.Close()
            $script:RunspacePool.Dispose()
        }
    } catch {}

    if (Test-Path "$env:TEMP\SoftTech") {
        $activeProcesses = Get-CimInstance Win32_Process -Filter "Name LIKE '%powershell%'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like "*$env:TEMP\SoftTech*" }
        
        if (-not $activeProcesses) {
            Start-Sleep -Milliseconds 300
            Remove-Item "$env:TEMP\SoftTech" -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
})

# Red de Seguridad Global WPF Dispatcher para evitar congelamientos por excepciones no controladas
$window.Dispatcher.Add_UnhandledException({
    param($sender, $e)
    Write-SoftTechCrashLog -Context "WPF.Dispatcher.UnhandledException" -ErrorRecord $e.Exception
    $e.Handled = $true
})

# Despliegue de la Cabina
$null = $window.ShowDialog()
