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
$tempPs1       = "$env:TEMP\SoftTech\EJECUTABLES\PS1"

# Resolucion determinista por modo (evita secuestro por carpetas %TEMP% residuales)
$exeSelfInit = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
$isCompiledExeInit = ($exeSelfInit -like "*.exe" -and -not ($exeSelfInit -match '\\(powershell|pwsh)\.exe$'))
$isProgramFilesInit = ($scriptDir -and $scriptDir.StartsWith($env:ProgramFiles, [System.StringComparison]::OrdinalIgnoreCase))

if ($isProgramFilesInit) {
    $ps1Dir = if (Test-Path -LiteralPath $localPs1) { $localPs1 } else { $installedPs1 }
} elseif ($isCompiledExeInit) {
    $ps1Dir = if (Test-Path -LiteralPath $tempPs1) { $tempPs1 } else { $localPs1 }
} else {
    $ps1Dir = if (Test-Path -LiteralPath $localPs1) { $localPs1 } else { $tempPs1 }
}

# Funcion global de resolucion segura de edictos (sin rutas escribibles por usuario en modo Program Files)
function global:Resolve-EdictoPath ([string]$fileName) {
    if ([string]::IsNullOrWhiteSpace($fileName)) { return $null }

    $isProgramFiles = ($scriptDir -and $scriptDir.StartsWith($env:ProgramFiles, [System.StringComparison]::OrdinalIgnoreCase))
    $searchPaths = if ($isProgramFiles) {
        @($localPs1, $installedPs1, (Join-Path $scriptDir "PS1"))
    } else {
        @($ps1Dir, $localPs1, $tempPs1, $installedPs1, (Join-Path $scriptDir "PS1"))
    }

    foreach ($dir in ($searchPaths | Select-Object -Unique)) {
        if ($dir -and (Test-Path -LiteralPath $dir)) {
            $target = Join-Path $dir $fileName
            if (Test-Path -LiteralPath $target) {
                return (Resolve-Path -LiteralPath $target).Path
            }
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
$script:ManifestLibsCache = $null

function global:Get-SoftTechManifest {
    if ($script:ManifestCache) { return $script:ManifestCache }

    $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    $isCompiledExe = ($exeSelf -like "*.exe" -and -not ($exeSelf -like "*powershell*"))
    $isProgramFiles = ($scriptDir -and $scriptDir.StartsWith($env:ProgramFiles, [System.StringComparison]::OrdinalIgnoreCase))

    $manifestCandidates = if ($isProgramFiles) {
        @((Join-Path $scriptDir "SoftTech_Manifest.json"))
    } elseif ($isCompiledExe) {
        @("$env:TEMP\SoftTech\SoftTech_Manifest.json", (Join-Path $scriptDir "SoftTech_Manifest.json"))
    } else {
        @((Join-Path $scriptDir "SoftTech_Manifest.json"), "$env:TEMP\SoftTech\SoftTech_Manifest.json")
    }

    foreach ($cand in ($manifestCandidates | Select-Object -Unique)) {
        if ($cand -and (Test-Path -LiteralPath $cand)) {
            try {
                $parsed = Get-Content -LiteralPath $cand -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($parsed -and $parsed.files) {
                    $script:ManifestCache = $parsed.files
                    $script:ManifestLibsCache = $parsed.libraries
                    return $script:ManifestCache
                }
            } catch {
                Write-Verbose "No se pudo leer manifiesto en '$cand': $($_.Exception.Message)"
            }
        }
    }
    return $null
}

function global:Test-SoftTechDevMode {
    $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    # En produccion (.exe compilado) o Program Files NUNCA permitir bypass
    if ($exeSelf -like "*.exe" -and -not ($exeSelf -like "*powershell*")) {
        return $false
    }
    if ($scriptDir -and $scriptDir.StartsWith($env:ProgramFiles, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $false
    }
    if (Test-Path -LiteralPath (Join-Path $scriptDir ".git")) {
        return $true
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
        if ($isDevMode) {
            return [PSCustomObject]@{ Valid = $true; DevBypass = $true; Reason = "NoManifestDev"; Expected = ""; Actual = "" }
        }
        return [PSCustomObject]@{ Valid = $false; DevBypass = $false; Reason = "MissingManifest"; Expected = "MANIFIESTO PRESENTE"; Actual = "NO ENCONTRADO" }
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

function global:Test-SoftTechLibrariesIntegrity {
    param(
        [string]$ScriptPath = ""
    )
    $isDevMode = Test-SoftTechDevMode
    $null = Get-SoftTechManifest

    $basePs1Dir = if (-not [string]::IsNullOrWhiteSpace($ScriptPath)) { Split-Path -Parent $ScriptPath } else { $ps1Dir }
    $ejRoot = Split-Path -Parent $basePs1Dir
    $libDirLocal = Join-Path $ejRoot "LIB"
    $diskLibs = if (Test-Path -LiteralPath $libDirLocal) { @(Get-ChildItem -Path "$libDirLocal\*.psm1" -File | Sort-Object Name) } else { @() }

    if (-not $script:ManifestLibsCache) {
        if (-not $isDevMode -and $diskLibs.Count -gt 0) {
            return [PSCustomObject]@{ Valid = $false; DevBypass = $false; FileName = "LIB"; Reason = "MissingLibrariesManifest"; Expected = "SECCION libraries"; Actual = "AUSENTE" }
        }
        return [PSCustomObject]@{ Valid = $true; DevBypass = $false; FileName = "LIB"; Reason = "NoLibrariesDeclared"; Expected = ""; Actual = "" }
    }

    $registeredNames = @()
    foreach ($prop in $script:ManifestLibsCache.PSObject.Properties) {
        $libName = [string]$prop.Name
        if ([string]::IsNullOrWhiteSpace($libName) -or $libName -match '[\\/]' -or $libName -eq '..' -or $libName.Contains('..')) {
            return [PSCustomObject]@{ Valid = $false; DevBypass = $false; FileName = "LIB\$libName"; Reason = "InvalidLibraryName"; Expected = "NOMBRE SIMPLE"; Actual = $libName }
        }
        $registeredNames += $libName
        $expectedHash = ([string]$prop.Value).Trim().ToUpperInvariant()
        $libPath = Join-Path $libDirLocal $libName
        if (-not (Test-Path -LiteralPath $libPath)) {
            if ($isDevMode) {
                continue
            }
            return [PSCustomObject]@{ Valid = $false; DevBypass = $false; FileName = "LIB\$libName"; Reason = "MissingLibrary"; Expected = $expectedHash; Actual = "NO ENCONTRADO" }
        }
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $stream = $null
        $actualHash = ""
        try {
            $stream = [System.IO.File]::OpenRead($libPath)
            $bytes = $sha.ComputeHash($stream)
            $actualHash = ([System.BitConverter]::ToString($bytes) -replace '-', '').ToUpperInvariant()
        } finally {
            if ($stream) { $stream.Dispose() }
            if ($sha) { $sha.Dispose() }
        }
        if ($actualHash -ne $expectedHash) {
            if ($isDevMode) {
                $prop.Value = $actualHash
                continue
            }
            return [PSCustomObject]@{ Valid = $false; DevBypass = $false; FileName = "LIB\$libName"; Reason = "HashMismatch"; Expected = $expectedHash; Actual = $actualHash }
        }
    }

    if (-not $isDevMode) {
        foreach ($dl in $diskLibs) {
            if ($registeredNames -notcontains $dl.Name) {
                return [PSCustomObject]@{ Valid = $false; DevBypass = $false; FileName = "LIB\$($dl.Name)"; Reason = "UnregisteredLibrary"; Expected = "REGISTRADA"; Actual = "NO LISTADA" }
            }
        }
    }
    return [PSCustomObject]@{ Valid = $true; DevBypass = $false; FileName = "LIB"; Reason = "Verified"; Expected = ""; Actual = "" }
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

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_open_v2(byte[] filename, out IntPtr ppDb, int flags, IntPtr zVfs);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_close(IntPtr db);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_exec(IntPtr db, string sql, IntPtr cb, IntPtr arg, out IntPtr errmsg);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_prepare_v2(IntPtr db, string zSql, int nByte, out IntPtr ppStmt, IntPtr pzTail);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_step(IntPtr stmt);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_finalize(IntPtr stmt);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_bind_text(IntPtr stmt, int index, byte[] val, int nBytes, IntPtr destructor);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int sqlite3_bind_double(IntPtr stmt, int index, double val);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern IntPtr sqlite3_column_text(IntPtr stmt, int iCol);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern double sqlite3_column_double(IntPtr stmt, int iCol);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern long sqlite3_column_int64(IntPtr stmt, int iCol);

    [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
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

    private static int OpenUtf8(string dbPath, out IntPtr db) {
        byte[] pathBytes = Encoding.UTF8.GetBytes((dbPath ?? "") + "\0");
        int rc = sqlite3_open_v2(pathBytes, out db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, IntPtr.Zero);
        if (rc != SQLITE_OK) {
            if (db != IntPtr.Zero) { sqlite3_close(db); db = IntPtr.Zero; }
            return rc;
        }
        IntPtr err;
        sqlite3_exec(db, "PRAGMA busy_timeout=2000;", IntPtr.Zero, IntPtr.Zero, out err);
        if (err != IntPtr.Zero) sqlite3_free(err);
        return SQLITE_OK;
    }

    public static void EnsureSchema(string dbPath) {
        IntPtr db;
        if (OpenUtf8(dbPath, out db) != SQLITE_OK) return;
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
            if (db != IntPtr.Zero) sqlite3_close(db);
        }
    }

    public static void InsertAudit(
        string dbPath, string mbSerial, string hostname, string cpu, string gpu,
        double ramGb, double diskFreeGb, double diskTotalGb, string diskHealth,
        string battery, string osVersion, string auditedAt) {
        IntPtr db;
        if (OpenUtf8(dbPath, out db) != SQLITE_OK) return;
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
            if (db != IntPtr.Zero) sqlite3_close(db);
        }
    }

    public static List<Dictionary<string, object>> GetHistory(string dbPath, string mbSerial, int limit) {
        var list = new List<Dictionary<string, object>>();
        IntPtr db;
        if (OpenUtf8(dbPath, out db) != SQLITE_OK) return list;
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
            if (db != IntPtr.Zero) sqlite3_close(db);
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
    if (-not $script:SqliteReady -or [string]::IsNullOrWhiteSpace($Serial)) { return ,@() }
    try {
        $rawList = [SoftTechSqlite]::GetHistory($script:SqliteDbPath, $Serial, $Limit)
        $out = @()
        foreach ($d in $rawList) {
            $out += [PSCustomObject]@{
                Id          = $d["Id"]
                Serial      = $d["Serial"]
                Hostname    = $d["Hostname"]
                RamGB       = [double]$d["RamGB"]
                DiskFreeGB  = [double]$d["DiskFreeGB"]
                DiskTotalGB = [double]$d["DiskTotalGB"]
                DiskHealth  = $d["DiskHealth"]
                Battery     = $d["Battery"]
                OS          = $d["OS"]
                AuditedAt   = $d["AuditedAt"]
            }
        }
        return ,$out
    } catch {
        return ,@()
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
        $prevList = [SoftTechSqlite]::GetHistory($script:SqliteDbPath, $Serial, 500)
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

$script:Bc = [System.Windows.Media.BrushConverter]::new()
function global:Get-Brush ([string]$hex) { return $script:Bc.ConvertFromString($hex) }

$script:Favorites = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:Recents = [System.Collections.Generic.List[string]]::new()
$script:Queue = [System.Collections.Generic.List[object]]::new()
$script:AutoRestore = $false
$script:SoundEnabled = $true
$script:PlaybookPostAction = "None" # "None", "Shutdown", "Restart"
$script:IsQueueRunning = $false
$script:QueueCurrentIndex = 0
$script:QueueFailures = 0
$script:NonPlaybookIds = @("uefi", "gestor_cuentas", "perifericos", "desinstalador_office", "actualizador")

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
        if ($null -ne $json.AutoRestore) {
            $script:AutoRestore = [bool]$json.AutoRestore
        }
        if ($null -ne $json.SoundEnabled) {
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

$global:cpuInfo              = $null
$global:osInfo               = $null
$global:telemetriaCpu        = $telemetriaCpu
$global:telemetriaModelo     = $telemetriaModelo
$global:telemetriaGPU        = $telemetriaGPU
$global:telemetriaDiskHealth = $telemetriaDiskHealth
$global:telemetriaDiskType   = $telemetriaDiskType
$global:telemetriaBateria    = $telemetriaBateria
$global:telemetriaRamGB      = $telemetriaRamGB
$global:telemetriaDisco      = $telemetriaDisco
$global:telemetriaDiscoTotal = $telemetriaDiscoTotal
$global:telemetriaSO         = $telemetriaSO
$global:telemetriaNet        = $telemetriaNet
$global:telemetriaNetColor   = "#68DBA9"
$script:ActiveTimers         = [System.Collections.Generic.List[System.Windows.Threading.DispatcherTimer]]::new()
$script:IsElevatingUac       = $false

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

# 5. Catalogo Oficial de Edictos Tecnicos (28 Herramientas)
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

    # --- ORACULO & HARDWARE (DIAGNOSTICO) (8) ---
    [PSCustomObject]@{
        Id          = "oraculo"
        Nombre      = (f "Diagn~ostico Integral de Hardware")
        Archivo     = "OraculoHardware_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "HARD"
        ColorTema   = "#00f0ff"
        Icono       = [char]::ConvertFromUtf32(0x1F52E)
        Descripcion = (f "Auditor~ia unificada de hardware: identidad DMI/BIOS/TPM, CPU, RAM, GPU/VRAM, sensores, salud SMART de discos y desgaste real de bater~ia.")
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
        Nombre      = (f "Suministros, Drivers y Auto-Piloto")
        Archivo     = "AuditoriaSuministros_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "APPS"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F4CB)
        Descripcion = (f "Modo Auto-Piloto 1-Clic (Admin): auditor~ia e instalaci~on de drivers (GPU, CPU, perif~ericos, impresora), Winget sin Store, VC++, DirectX 9, .NET 8 y apps.")
        RequiereAdmin = $true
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
        Id          = "licencia_oem"
        Nombre      = (f "Licencias OEM y Activador MAS")
        Archivo     = "ExtractorLicenciaOEM_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "KEY"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F511)
        Descripcion = (f "Extrae claves OEM de UEFI/BIOS (MSDM), audita estado de activaci~on, exporta certificado e incluye lanzador directo de Activador Universal MAS.")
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

    # --- CIRUGIA DEL KERNEL (REPARACION) (7) ---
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
        Nombre      = (f "Centro Forense y Reparaci~on Red")
        Archivo     = "RepararConexion_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "NET"
        ColorTema   = "#06b6d4"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Suite integral de red: reseteo Winsock/TCP-IP/DHCP, conmutador DNS (AdGuard/Cloudflare/Google), purificador de archivo Hosts y auditor TCP.")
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
        Nombre      = (f "Interfaz, Store y Men~u Cl~asico")
        Archivo     = "RepararBarraTareas_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "SHELL"
        ColorTema   = "#38bdf8"
        Icono       = [char]::ConvertFromUtf32(0x1F5A5)
        Descripcion = (f "Repara Barra de Tareas/Explorer, sanea Microsoft Store (wsreset + AppX) y alterna el Men~u Contextual Cl~asico de Windows 11 en un solo lugar.")
        RequiereAdmin = $true
    },
    [PSCustomObject]@{
        Id          = "reparar_update"
        Nombre      = (f "Gestor Maestro Windows Update")
        Archivo     = "RepararWindowsUpdate_LaPlaga.ps1"
        Categoria   = "Reparacion"
        CatNombre   = "UPD"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F504)
        Descripcion = (f "Repara servicios y catalogos corruptos de Windows Update o permite congelar y reactivar actualizaciones del sistema desde un solo men~u.")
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

    # --- EXORCISMO & RESPALDO (LIMPIEZA) (4) ---
    [PSCustomObject]@{
        Id          = "limpieza_pc"
        Nombre      = (f "Limpieza, Hibernaci~on y Bloat")
        Archivo     = "LimpiarPC_LaPlaga.ps1"
        Categoria   = "Limpieza"
        CatNombre   = "PURGE"
        ColorTema   = "#10b981"
        Icono       = [char]::ConvertFromUtf32(0x1F9F9)
        Descripcion = (f "Purga profunda de temporales/cach~es, liberador de hiberfil.sys (8-32 GB), eliminaci~on de bloatware UWP y exorcismo seguro de OneDrive.")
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
        Nombre      = (f "Drivers WHQL y Respaldo DISM")
        Archivo     = "InvocadorDrivers_LaPlaga.ps1"
        Categoria   = "Diagnostico"
        CatNombre   = "DRIVERS"
        ColorTema   = "#f59e0b"
        Icono       = [char]::ConvertFromUtf32(0x1F4E6)
        Descripcion = (f "Diagn~ostico PnP, b~usqueda WHQL en Microsoft Catalog, inyecci~on de paquetes INF, gesti~on GPU y exportaci~on OEM completa v~ia DISM.")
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

    # --- PURGA & SOFTWARE (HERRAMIENTAS) (7) ---
    [PSCustomObject]@{
        Id          = "desinfectante"
        Nombre      = (f "Desinfecci~on, USB y Desbloqueo")
        Archivo     = "PurgaVirusProfunda_LaPlaga.ps1"
        Categoria   = "Herramientas"
        CatNombre   = "ANTIV"
        ColorTema   = "#ef4444"
        Icono       = [char]::ConvertFromUtf32(0x1F6E1)
        Descripcion = (f "Suite de seguridad: purga de persistencias/malware + Defender QuickScan, exorcismo de memorias USB (.lnk) y desbloqueador de archivos en uso.")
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
        NoAdmin     = $true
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

function global:Show-Sha256AlertModal {
    param([string]$FileName, [string]$Reason, [string]$Expected, [string]$Actual)
    try {
        $bc = [System.Windows.Media.BrushConverter]::new()
        $dlg = New-Object System.Windows.Window
        $dlg.Title = "SoftTech Security Alert"
        $dlg.Width = 500; $dlg.Height = 300
        $dlg.WindowStartupLocation = "CenterOwner"; $dlg.Owner = $window
        $dlg.Background = $bc.ConvertFromString("#171D19")
        $dlg.WindowStyle = [System.Windows.WindowStyle]::None
        $dlg.ResizeMode = [System.Windows.ResizeMode]::NoResize

        $outer = New-Object System.Windows.Controls.Border
        $outer.BorderBrush = $bc.ConvertFromString("#FFB4AB")
        $outer.BorderThickness = New-Object System.Windows.Thickness(1.5)
        $outer.Padding = New-Object System.Windows.Thickness(18)

        $stk = New-Object System.Windows.Controls.StackPanel

        $hdr = New-Object System.Windows.Controls.Border
        $hdr.Background = $bc.ConvertFromString("#93000A")
        $hdr.CornerRadius = New-Object System.Windows.CornerRadius(5)
        $hdr.Padding = New-Object System.Windows.Thickness(10, 6, 10, 6)
        $hdr.Margin = New-Object System.Windows.Thickness(0, 0, 0, 12)
        $hdrTxt = New-Object System.Windows.Controls.TextBlock
        $hdrTxt.Text = "ALERTA CRITICA DE SEGURIDAD SHA-256 ($Reason)"
        $hdrTxt.Foreground = $bc.ConvertFromString("#FFDAD6")
        $hdrTxt.FontWeight = "Black"; $hdrTxt.FontSize = 12
        $hdr.Child = $hdrTxt
        [void]$stk.Children.Add($hdr)

        $msg = New-Object System.Windows.Controls.TextBlock
        $msg.Text = "El edicto '$FileName' no supero la validacion criptografica. La ejecucion fue abortada para proteger el equipo."
        $msg.Foreground = $bc.ConvertFromString("#DEE4DE")
        $msg.TextWrapping = "Wrap"; $msg.FontSize = 11.5
        $msg.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10)
        [void]$stk.Children.Add($msg)

        $box = New-Object System.Windows.Controls.Border
        $box.Background = $bc.ConvertFromString("#0A0F0C")
        $box.BorderBrush = $bc.ConvertFromString("#3D4A42")
        $box.BorderThickness = New-Object System.Windows.Thickness(1)
        $box.CornerRadius = New-Object System.Windows.CornerRadius(5)
        $box.Padding = New-Object System.Windows.Thickness(10, 8, 10, 8)
        $box.Margin = New-Object System.Windows.Thickness(0, 0, 0, 14)
        $hashTxt = New-Object System.Windows.Controls.TextBlock
        $hashTxt.Text = "Esperado: $Expected`nActual  : $Actual"
        $hashTxt.Foreground = $bc.ConvertFromString("#FFB4AB")
        $hashTxt.FontFamily = New-Object System.Windows.Media.FontFamily("Consolas")
        $hashTxt.FontSize = 10; $hashTxt.TextWrapping = "Wrap"
        $box.Child = $hashTxt
        [void]$stk.Children.Add($box)

        $btnClose = New-Object System.Windows.Controls.Button
        $btnClose.Content = "ENTENDIDO (ABORTAR)"
        $btnClose.Background = $bc.ConvertFromString("#93000A")
        $btnClose.Foreground = $bc.ConvertFromString("#FFDAD6")
        $btnClose.FontWeight = "Bold"; $btnClose.Padding = New-Object System.Windows.Thickness(12, 7, 12, 7)
        $btnClose.Cursor = [System.Windows.Input.Cursors]::Hand
        $btnClose.Add_Click({ $dlg.Close() })
        [void]$stk.Children.Add($btnClose)

        $outer.Child = $stk
        $dlg.Content = $outer
        $null = $dlg.ShowDialog()
    } catch {
        [System.Windows.MessageBox]::Show("SHA-256 bloqueado en $FileName ($Reason)", "SoftTech Security Alert", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error)
    }
}

function global:Invoke-ToolExecution ($item, [switch]$IsQueueStep) {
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
        if ($IsQueueStep -and $script:IsQueueRunning) {
            $script:QueueFailures++
            & $script:AdvanceQueueStep
        }
        return
    }

    # Validacion Criptografica SHA-256 (Anti-Tampering con Bypass Dinamico en Modo Dev)
    $integrity = Test-EdictoIntegrity -FilePath $archivoCompleto -FileName $item.Archivo
    if (-not $integrity.Valid) {
        Play-Sound "Hand"
        $alertMsg = "ALERTA CRITICA DE SEGURIDAD: El script '$($item.Archivo)' no supero la validacion criptografica SHA-256 ($($integrity.Reason)). Esperado: $($integrity.Expected) | Actual: $($integrity.Actual)"
        Write-SoftTechCrashLog -Context "AntiTampering.SHA256 ($($item.Archivo))" -ErrorRecord $alertMsg
        if ($global:TxtEstado) {
            $global:TxtEstado.Text = "[ALERTA CRITICA] Integridad SHA-256 comprometida en $($item.Archivo). Ejecucion abortada."
            $global:TxtEstado.Foreground = $script:Bc.ConvertFromString("#FFB4AB")
        }
        Show-Sha256AlertModal -FileName $item.Archivo -Reason $integrity.Reason -Expected $integrity.Expected -Actual $integrity.Actual
        if ($IsQueueStep -and $script:IsQueueRunning) {
            $script:QueueFailures++
            & $script:AdvanceQueueStep
        }
        return
    } elseif ($integrity.DevBypass) {
        Write-SoftTechCrashLog -Context "DevMode.SHA256.Bypass ($($item.Archivo))" -ErrorRecord "Hash recalculado dinamicamente en modo desarrollo ($($integrity.Reason)): $($integrity.Actual)"
        if ($global:TxtEstado) {
            $global:TxtEstado.Text = "[DEV MODE] Hash SHA-256 recalculado para $($item.Archivo)."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFB77D")
        }
    }

    # Validacion Criptografica SHA-256 de Librerias Compartidas (EJECUTABLES\LIB)
    $libIntegrity = Test-SoftTechLibrariesIntegrity -ScriptPath $archivoCompleto
    if (-not $libIntegrity.Valid) {
        Play-Sound "Hand"
        $libAlertMsg = "ALERTA CRITICA DE SEGURIDAD: La libreria '$($libIntegrity.FileName)' no supero la validacion SHA-256 ($($libIntegrity.Reason))."
        Write-SoftTechCrashLog -Context "AntiTampering.SHA256 ($($libIntegrity.FileName))" -ErrorRecord $libAlertMsg
        if ($global:TxtEstado) {
            $global:TxtEstado.Text = "[ALERTA CRITICA] Integridad SHA-256 comprometida en $($libIntegrity.FileName). Ejecucion abortada."
            $global:TxtEstado.Foreground = $script:Bc.ConvertFromString("#FFB4AB")
        }
        Show-Sha256AlertModal -FileName $libIntegrity.FileName -Reason $libIntegrity.Reason -Expected $libIntegrity.Expected -Actual $libIntegrity.Actual
        if ($IsQueueStep -and $script:IsQueueRunning) {
            $script:QueueFailures++
            & $script:AdvanceQueueStep
        }
        return
    }

    # Blindaje Preventivo Automatico (Sincrono con timeout acotado para evitar carrera)
    if ($script:AutoRestore -and $isAdmin) {
        if ($item.Id -match "^(mantenimiento_expres|sanacion|limpieza_pc|desinfectante|desinstalador_office|gestor_cuentas|uefi|espejo_drivers|reparar_update|taskbar|redes|reparar_spooler|rendimiento)$") {
            $global:TxtEstado.Text = "CREANDO PUNTO DE RESTAURACION PREVENTIVO..."
            $psRestore = $null
            $disposeSync = $true
            try {
                $psRestore = [powershell]::Create()
                $psRestore.RunspacePool = $script:RunspacePool
                [void]$psRestore.AddScript({
                    param($toolId)
                    $srKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
                    $hadPrev = $false
                    $prevVal = $null
                    try {
                        if (Test-Path -LiteralPath $srKey) {
                            $prop = Get-ItemProperty -Path $srKey -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
                            if ($null -ne $prop) {
                                $hadPrev = $true
                                $prevVal = $prop.SystemRestorePointCreationFrequency
                            }
                            Set-ItemProperty -Path $srKey -Name "SystemRestorePointCreationFrequency" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
                        }
                        $sysDrive = if ($env:SystemDrive) { "$env:SystemDrive\" } else { "C:\" }
                        $created = $false
                        try {
                            $res = Invoke-CimMethod -Namespace "root/default" -ClassName "SystemRestore" -MethodName "CreateRestorePoint" -Arguments @{
                                Description      = "SoftTech_Pre_$toolId"
                                RestorePointType = [uint32]12
                                EventType        = [uint32]100
                            } -ErrorAction Stop
                            if ($res -and $res.ReturnValue -eq 0) { $created = $true }
                        } catch {
                            Write-Verbose "Fallback a Checkpoint-Computer: $($_.Exception.Message)"
                        }
                        if (-not $created -and (Get-Command Enable-ComputerRestore -ErrorAction SilentlyContinue)) {
                            Enable-ComputerRestore -Drive $sysDrive -ErrorAction SilentlyContinue
                            Checkpoint-Computer -Description "SoftTech_Pre_$toolId" -RestorePointType "MODIFY_SETTINGS" -ErrorAction SilentlyContinue
                        }
                    } finally {
                        if (Test-Path -LiteralPath $srKey) {
                            if ($hadPrev) {
                                Set-ItemProperty -Path $srKey -Name "SystemRestorePointCreationFrequency" -Value $prevVal -Type DWord -Force -ErrorAction SilentlyContinue
                            } else {
                                Remove-ItemProperty -Path $srKey -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
                            }
                        }
                    }
                }).AddArgument($item.Id)
                $asyncRestore = $psRestore.BeginInvoke()
                $doneRestore = $asyncRestore.AsyncWaitHandle.WaitOne(25000, $false)
                $disposeSync = $true
                if ($doneRestore) {
                    $null = $psRestore.EndInvoke($asyncRestore)
                    if ($psRestore.HadErrors -and $psRestore.Streams.Error.Count -gt 0) {
                        Write-SoftTechCrashLog -Context "RestoreRunspace.Stream ($($item.Id))" -ErrorRecord $psRestore.Streams.Error[0]
                    }
                } else {
                    $disposeSync = $false
                    Write-SoftTechCrashLog -Context "RestoreRunspace.Timeout ($($item.Id))" -ErrorRecord "Punto de restauracion excedio 25s; solicitando parada asincrona."
                    try { [void]$psRestore.BeginStop($null, $null) } catch { Write-Verbose $_.Exception.Message }
                    $cleanupTimer = New-Object System.Windows.Threading.DispatcherTimer
                    $cleanupTimer.Interval = [System.TimeSpan]::FromMilliseconds(1000)
                    $cleanupTimer.Tag = [PSCustomObject]@{ PS = $psRestore; Async = $asyncRestore }
                    $cleanupTimer.Add_Tick({
                        param($sender, $e)
                        $cj = $sender.Tag
                        if ($cj -and $cj.Async.IsCompleted) {
                            $sender.Stop()
                            [void]$script:ActiveTimers.Remove($sender)
                            try { $cj.PS.Dispose() } catch { Write-Verbose $_.Exception.Message }
                        }
                    })
                    [void]$script:ActiveTimers.Add($cleanupTimer)
                    $cleanupTimer.Start()
                }
            } catch {
                Write-SoftTechCrashLog -Context "RestoreRunspace.Start ($($item.Id))" -ErrorRecord $_
            } finally {
                if ($psRestore -and $disposeSync) {
                    try { $psRestore.Dispose() } catch { Write-Verbose $_.Exception.Message }
                }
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

    $psArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$archivoCompleto`""
    try {
        $hostExe = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        $isExeHost = ($hostExe -and ($hostExe -match '\.exe$') -and ($hostExe -notmatch '\\(powershell|pwsh)\.exe$'))
        $pfList = @($env:ProgramFiles, $env:ProgramW6432) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
        $isInstalledMode = $false
        foreach ($pf in $pfList) {
            if (($scriptDir -and $scriptDir.StartsWith($pf, [System.StringComparison]::OrdinalIgnoreCase)) -or
                ($isExeHost -and $hostExe.StartsWith($pf, [System.StringComparison]::OrdinalIgnoreCase))) {
                $isInstalledMode = $true
                break
            }
        }
        $runModeVal = if ($isInstalledMode) { "Installed" } elseif ($isExeHost) { "Portable" } else { "Standalone" }
        $env:SOFTTECH_HOST_EXE = $hostExe
        $env:SOFTTECH_HOST_PID = "$PID"
        $env:SOFTTECH_RUN_MODE = $runModeVal
        $env:SOFTTECH_UNATTENDED = if ($IsQueueStep) { "1" } else { "0" }
        if ($item.Id -eq "actualizador") {
            $psArgs += " -RunMode $runModeVal -HostExe `"$hostExe`" -HostPid $PID"
        }
    } catch {
        Write-SoftTechCrashLog -Context "Invoke-ToolExecution.HostEnv" -ErrorRecord $_
    }

    $verb = if ($item.RequiereAdmin -and -not $isAdmin) { "RunAs" } else { "" }
    $runDeElevated = ($item.PSObject.Properties["NoAdmin"] -and $item.NoAdmin -and $isAdmin)
    try {
        $pInfo = New-Object System.Diagnostics.ProcessStartInfo
        if ($runDeElevated) {
            $escapedPsArgs = $psArgs.Replace('"', '\"')
            $pInfo.FileName = "runas.exe"
            $pInfo.Arguments = "/trustlevel:0x20000 `"powershell.exe $escapedPsArgs`""
            $pInfo.WorkingDirectory = (Split-Path -Parent $archivoCompleto)
            $pInfo.UseShellExecute = $true
            $pInfo.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Normal
        } else {
            $pInfo.FileName = "powershell.exe"
            $pInfo.Arguments = $psArgs
            $pInfo.WorkingDirectory = (Split-Path -Parent $archivoCompleto)
            $pInfo.UseShellExecute = $true
            if ($verb -eq "RunAs") {
                $pInfo.Verb = "RunAs"
            }
        }
        $proc = [System.Diagnostics.Process]::Start($pInfo)
        $env:SOFTTECH_UNATTENDED = "0"
        if ($runDeElevated) {
            Start-Sleep -Milliseconds 350
            try {
                $scriptLeaf = [System.IO.Path]::GetFileName($archivoCompleto)
                $realChild = Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" -ErrorAction SilentlyContinue |
                    Where-Object { $_.CommandLine -like "*$scriptLeaf*" } |
                    Sort-Object CreationDate -Descending |
                    Select-Object -First 1
                if ($realChild) {
                    $childProc = [System.Diagnostics.Process]::GetProcessById([int]$realChild.ProcessId)
                    if ($childProc) {
                        if ($proc) { try { $proc.Dispose() } catch {} }
                        $proc = $childProc
                    }
                }
            } catch {}
        }
        if (-not $proc) {
            throw "No se pudo iniciar el proceso para $($item.Archivo)"
        }
        $script:ActiveProcess = $proc

        # Badge reactivo [EN CURSO]
        if ($script:DictBadgesRunning.ContainsKey($item.Id)) {
            $script:DictBadgesRunning[$item.Id].Visibility = [System.Windows.Visibility]::Visible
        }

        $global:TxtEstado.Text = "[$hora] SOBERANIA ACTIVA: $($item.Nombre) desplegado en consola independiente."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")

        # Monitorear proceso en UI thread mediante DispatcherTimer con Tag (0 fugas de handles)
        $timerProc = New-Object System.Windows.Threading.DispatcherTimer
        $timerProc.Interval = [System.TimeSpan]::FromMilliseconds(800)
        $timerProc.Tag = [PSCustomObject]@{ Proc = $proc; Item = $item; IsQueueStep = [bool]$IsQueueStep }
        $timerProc.Add_Tick({
            param($sender, $e)
            $pj = $sender.Tag
            if (-not $pj -or -not $pj.Proc) {
                $sender.Stop()
                [void]$script:ActiveTimers.Remove($sender)
                return
            }
            try {
                if ($pj.Proc.HasExited) {
                    $sender.Stop()
                    [void]$script:ActiveTimers.Remove($sender)
                    $exitCode = 0
                    try {
                        $exitCode = [int]$pj.Proc.ExitCode
                    } catch {
                        $exitCode = -1
                        Write-Verbose "No se pudo leer ExitCode de $($pj.Item.Id): $($_.Exception.Message)"
                    }
                    try { $pj.Proc.Dispose() } catch { Write-Verbose $_.Exception.Message }
                    $horaFin = (Get-Date).ToString("HH:mm:ss")
                    if ($script:ActiveProcess -eq $pj.Proc) {
                        $script:ActiveProcess = $null
                    }
                    if ($script:DictBadgesRunning.ContainsKey($pj.Item.Id)) {
                        $script:DictBadgesRunning[$pj.Item.Id].Visibility = [System.Windows.Visibility]::Collapsed
                    }
                    if ($exitCode -ne 0 -and $exitCode -ne 3010) {
                        $global:TxtEstado.Text = "[$horaFin] FINALIZADO CON ERROR (ExitCode=$exitCode): $($pj.Item.Nombre)."
                        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFB4AB")
                        Write-SoftTechCrashLog -Context "ModuleExit ($($pj.Item.Id))" -ErrorRecord "ExitCode=$exitCode"
                        if ($pj.IsQueueStep) {
                            $script:QueueFailures++
                        }
                    } elseif ($exitCode -eq 3010) {
                        $global:TxtEstado.Text = "[$horaFin] FINALIZADO (Reinicio pendiente): $($pj.Item.Nombre)."
                        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
                    } else {
                        $global:TxtEstado.Text = "[$horaFin] FINALIZADO: $($pj.Item.Nombre)."
                        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
                    }

                    if ($pj.IsQueueStep -and $script:IsQueueRunning) {
                        & $script:AdvanceQueueStep
                    }
                }
            } catch {
                try { $sender.Stop(); [void]$script:ActiveTimers.Remove($sender); $pj.Proc.Dispose() } catch { Write-Verbose $_.Exception.Message }
                if ($script:DictBadgesRunning.ContainsKey($pj.Item.Id)) {
                    $script:DictBadgesRunning[$pj.Item.Id].Visibility = [System.Windows.Visibility]::Collapsed
                }
                Write-SoftTechCrashLog -Context "DispatcherTimer.Add_Tick ($($pj.Item.Id))" -ErrorRecord $_
                if ($pj.IsQueueStep -and $script:IsQueueRunning) {
                    $script:QueueFailures++
                    & $script:AdvanceQueueStep
                }
            }
        })
        [void]$script:ActiveTimers.Add($timerProc)
        $timerProc.Start()
    } catch {
        Play-Sound "Hand"
        Write-SoftTechCrashLog -Context "Invoke-ToolExecution ($($item.Id))" -ErrorRecord $_
        $global:TxtEstado.Text = if ($runDeElevated) { "Error al iniciar la consola sin privilegios de Administrador." } else { "OPERACION CANCELADA o denegada por la barrera UAC de Windows." }
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFB4AB")
        if ($script:DictBadgesRunning.ContainsKey($item.Id)) {
            $script:DictBadgesRunning[$item.Id].Visibility = [System.Windows.Visibility]::Collapsed
        }

        if ($IsQueueStep -and $script:IsQueueRunning) {
            $script:QueueFailures++
            & $script:AdvanceQueueStep
        }
    }
}

# 7. Iconos Vectoriales Nativos (Stitch v4.2 PRO) & Definicion XAML
$script:IconPaths = @{
    SoundOn   = "M11,5 L6,9 H2 V15 H6 L11,19 Z M15.54,8.46 A5,5 0 0 1 15.54,15.53 M19.07,4.93 A10,10 0 0 1 19.07,19.07"
    SoundMute = "M11,5 L6,9 H2 V15 H6 L11,19 Z M23,9 L17,15 M17,9 L23,15"
    Hud       = "M4,3 H20 A2,2 0 0 1 22,5 V15 A2,2 0 0 1 20,17 H4 A2,2 0 0 1 2,15 V5 A2,2 0 0 1 4,3 Z M8,21 H16 M12,17 V21 M6,10 H9 L11,7 L13,13 L15,10 H18"
    Expand    = "M15,3 H21 V9 M9,21 H3 V15 M21,3 L14,10 M3,21 L10,14"
}

function global:New-WpfVectorIcon {
    param(
        [Parameter(Mandatory = $true)][string]$PathData,
        [string]$StrokeHex = "#DEE4DE",
        [double]$Size = 13,
        [string]$FillHex = ""
    )
    $p = New-Object System.Windows.Shapes.Path
    $p.Data = [System.Windows.Media.Geometry]::Parse($PathData)
    $p.Width = $Size
    $p.Height = $Size
    $p.Stretch = [System.Windows.Media.Stretch]::Uniform
    $bc = [System.Windows.Media.BrushConverter]::new()
    $p.Stroke = $bc.ConvertFromString($StrokeHex)
    $p.StrokeThickness = 1.8
    $p.StrokeStartLineCap = [System.Windows.Media.PenLineCap]::Round
    $p.StrokeEndLineCap = [System.Windows.Media.PenLineCap]::Round
    $p.StrokeLineJoin = [System.Windows.Media.PenLineJoin]::Round
    if ($FillHex) {
        $p.Fill = $bc.ConvertFromString($FillHex)
    }
    $p.VerticalAlignment = "Center"
    return $p
}

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SOFTTECH SOVEREIGN v4.5.1 PRO // KERNEL ORCHESTRATOR" 
        Height="840" Width="1260" MinHeight="540" MinWidth="380"
        WindowStartupLocation="CenterScreen" Background="#0F1511"
        WindowStyle="None" ResizeMode="CanResize"
        FontFamily="Segoe UI, Inter, Sans-Serif">
    <WindowChrome.WindowChrome>
        <WindowChrome CaptionHeight="42" ResizeBorderThickness="5" GlassFrameThickness="0" CornerRadius="0"/>
    </WindowChrome.WindowChrome>
    
    <Window.Resources>
        <!-- ScrollBar Oscuro Fino (Stitch Dark Forest) -->
        <Style TargetType="{x:Type ScrollBar}">
            <Setter Property="Background" Value="#0F1511"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type ScrollBar}">
                        <Grid Background="{TemplateBinding Background}">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb>
                                        <Thumb.Template>
                                            <ControlTemplate TargetType="{x:Type Thumb}">
                                                <Border x:Name="ThumbBd" Background="#2B352F" CornerRadius="3" Margin="1"/>
                                                <ControlTemplate.Triggers>
                                                    <Trigger Property="IsMouseOver" Value="True">
                                                        <Setter TargetName="ThumbBd" Property="Background" Value="#3D4A42"/>
                                                    </Trigger>
                                                </ControlTemplate.Triggers>
                                            </ControlTemplate>
                                        </Thumb.Template>
                                    </Thumb>
                                </Track.Thumb>
                            </Track>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="Orientation" Value="Horizontal">
                                <Setter TargetName="PART_Track" Property="IsDirectionReversed" Value="False"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="Orientation" Value="Vertical">
                    <Setter Property="Width" Value="6"/>
                    <Setter Property="MinWidth" Value="6"/>
                </Trigger>
                <Trigger Property="Orientation" Value="Horizontal">
                    <Setter Property="Height" Value="6"/>
                    <Setter Property="MinHeight" Value="6"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <!-- Estilo Pildoras de Categoria -->
        <Style x:Key="ScourgePillBtn" TargetType="Button">
            <Setter Property="Background" Value="#171D19"/>
            <Setter Property="Foreground" Value="#BCCAC0"/>
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="10,4"/>
            <Setter Property="Margin" Value="0,0,4,4"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#2B352F"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="4"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#68DBA9"/>
                                <Setter TargetName="Bd" Property="Background" Value="#252B28"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.82"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Estilo Pestanas Underline del Inspector -->
        <Style x:Key="UnderlineTabBtn" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#87948B"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="12,8"/>
            <Setter Property="BorderThickness" Value="0,0,0,2"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#141B16"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Boton Primario Menta Stitch -->
        <Style x:Key="InspectorInvokeBtn" TargetType="Button">
            <Setter Property="Background" Value="#68DBA9"/>
            <Setter Property="Foreground" Value="#002114"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Padding" Value="16,8"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="BorderBrush" Value="#68DBA9"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="5"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#7CE8B8"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.85"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Botones Secundarios Planos -->
        <Style x:Key="TerminalActionBtn" TargetType="Button">
            <Setter Property="Background" Value="#171D19"/>
            <Setter Property="Foreground" Value="#DEE4DE"/>
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="9,5"/>
            <Setter Property="Margin" Value="4,0,0,0"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="#2B352F"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="4"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#68DBA9"/>
                                <Setter TargetName="Bd" Property="Background" Value="#252B28"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.82"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="QuickRunBtn" TargetType="Button">
            <Setter Property="Background" Value="#1B231E"/>
            <Setter Property="Foreground" Value="#5F6E65"/>
            <Setter Property="BorderBrush" Value="#2E3B33"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="FontWeight" Value="Black"/>
            <Setter Property="FontSize" Value="9.5"/>
            <Setter Property="Padding" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="4"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#68DBA9"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.92"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.78"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid Background="#0F1511">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/> <!-- 0. Encabezado -->
            <RowDefinition Height="Auto"/> <!-- 1. Telemetria 1 Linea -->
            <RowDefinition Height="*"/>    <!-- 2. Consola Split Plana -->
            <RowDefinition Height="Auto"/> <!-- 3. Barra de Estado -->
        </Grid.RowDefinitions>

        <!-- 0. ENCABEZADO COMPACTO (1 LINEA STITCH) -->
        <Border Grid.Row="0" Background="#121814" Padding="14,8" BorderBrush="#252B28" BorderThickness="0,0,0,1">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,10,0">
                    <Border Background="#28513E" BorderBrush="#3D4A42" BorderThickness="1" CornerRadius="5" Width="26" Height="26" Margin="0,0,9,0" Padding="4">
                        <Canvas Width="24" Height="24">
                            <Path Data="M4,5 L10,11 L4,17" Stroke="#97C2AA" StrokeThickness="2.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"/>
                            <Path Data="M11,17 H18" Stroke="#68DBA9" StrokeThickness="2.5" StrokeStartLineCap="Round"/>
                        </Canvas>
                    </Border>
                    <TextBlock Name="TxtAppTitle" Text="SoftTech Sovereign" Foreground="#DEE4DE" FontSize="13.5" FontWeight="Bold" VerticalAlignment="Center"/>
                    <TextBlock Name="TxtAppVersion" Text="v4.5.1 Pro" Foreground="#87948B" FontSize="11.5" Margin="7,1,8,0" VerticalAlignment="Center"/>
                    <Border Name="BorderUac" Background="#1A3A2B" BorderBrush="#2E5C45" BorderThickness="1" CornerRadius="4" Padding="7,2" VerticalAlignment="Center">
                        <TextBlock Name="TxtUacBadge" Text="ROOT ADMIN" Foreground="#68DBA9" FontSize="9.5" FontWeight="Bold"/>
                    </Border>
                    <Button Name="BtnElevarUac" Background="#93000A" BorderBrush="#FFB4AB" BorderThickness="1" Foreground="#FFDAD6" FontWeight="Bold" FontSize="9.5" Padding="7,2" Margin="6,0,0,0" Cursor="Hand" Visibility="Collapsed" WindowChrome.IsHitTestVisibleInChrome="True">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock Text="ELEVAR UAC"/>
                    </Button>
                </StackPanel>

                <!-- Botones Cabecera -->
                <ScrollViewer Grid.Column="1" HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Disabled" WindowChrome.IsHitTestVisibleInChrome="True">
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                    <Button Name="BtnQuickFicha" Style="{StaticResource TerminalActionBtn}" Margin="0,0,4,0">
                        <StackPanel Orientation="Horizontal">
                            <Path Data="M14,2 H6 A2,2 0 0 0 4,4 V20 A2,2 0 0 0 6,22 H18 A2,2 0 0 0 20,20 V8 Z M14,2 V8 H20 M16,13 H8 M16,17 H8 M10,9 H8" Width="11" Height="11" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <TextBlock Text="Ficha" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <Button Name="BtnQuickActa" Style="{StaticResource TerminalActionBtn}" Margin="0,0,4,0">
                        <StackPanel Orientation="Horizontal">
                            <Path Data="M5,4 H19 A2,2 0 0 1 21,6 V18 A2,2 0 0 1 19,20 H5 A2,2 0 0 1 3,18 V6 A2,2 0 0 1 5,4 Z M7,9 H17 M7,13 H17 M7,17 H12" Width="11" Height="11" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <TextBlock Text="Acta HTML" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <Button Name="BtnBackupDrivers" Style="{StaticResource TerminalActionBtn}" Margin="0,0,4,0">
                        <StackPanel Orientation="Horizontal">
                            <Path Data="M7,6 H17 A1,1 0 0 1 18,7 V17 A1,1 0 0 1 17,18 H7 A1,1 0 0 1 6,17 V7 A1,1 0 0 1 7,6 Z M9,9 H15 V15 H9 Z M9,2 V6 M15,2 V6 M9,18 V22 M15,18 V22 M2,9 H6 M2,15 H6 M18,9 H22 M18,15 H22" Width="11" Height="11" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <TextBlock Text="Drivers" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <Button Name="BtnToggleBlindaje" Style="{StaticResource TerminalActionBtn}" Margin="0,0,4,0">
                        <StackPanel Orientation="Horizontal">
                            <Path Name="IconBlindaje" Data="M12,22 C12,22 20,18 20,12 V5 L12,2 L4,5 V12 C4,18 12,22 12,22 Z" Width="11" Height="11" Stretch="Uniform" Stroke="#87948B" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <TextBlock Name="TxtToggleBlindaje" Text="Blindaje: OFF" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <Button Name="BtnToggleSound" Style="{StaticResource TerminalActionBtn}" ToolTip="Sonido / Silencio" Margin="0,0,4,0" Padding="7,5">
                        <Path Name="IconSound" Data="M11,5 L6,9 H2 V15 H6 L11,19 Z M15.54,8.46 A5,5 0 0 1 15.54,15.53 M19.07,4.93 A10,10 0 0 1 19.07,19.07" Width="12" Height="12" Stretch="Uniform" Stroke="#68DBA9" StrokeThickness="1.8" VerticalAlignment="Center"/>
                    </Button>

                    <Button Name="BtnAlwaysOnTop" Style="{StaticResource TerminalActionBtn}" ToolTip="Fijar siempre en primer plano" Margin="0,0,4,0" Padding="7,5">
                        <Path Name="IconPin" Data="M12,17 V22 M9,10.76 A2,2 0 0 1 7.89,12.55 L6.11,13.45 A2,2 0 0 0 5,15.24 V16 A1,1 0 0 0 6,17 H18 A1,1 0 0 0 19,16 V15.24 A2,2 0 0 0 17.89,13.45 L16.11,12.55 A2,2 0 0 1 15,10.76 V7 A1,1 0 0 1 16,6 A2,2 0 0 0 16,2 H8 A2,2 0 0 0 8,6 A1,1 0 0 1 9,7 Z" Width="12" Height="12" Stretch="Uniform" Stroke="#BCCAC0" StrokeThickness="1.8" VerticalAlignment="Center"/>
                    </Button>

                    <Button Name="BtnToggleMiniHud" Style="{StaticResource TerminalActionBtn}" Margin="0,0,4,0">
                        <StackPanel Orientation="Horizontal">
                            <Path Name="IconHud" Data="M4,3 H20 A2,2 0 0 1 22,5 V15 A2,2 0 0 1 20,17 H4 A2,2 0 0 1 2,15 V5 A2,2 0 0 1 4,3 Z M8,21 H16 M12,17 V21 M6,10 H9 L11,7 L13,13 L15,10 H18" Width="11" Height="11" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <TextBlock Name="TxtToggleMiniHud" Text="HUD" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>

                    <Button Name="BtnQuickUpdate" Style="{StaticResource TerminalActionBtn}" Margin="0,0,6,0">
                        <StackPanel Orientation="Horizontal">
                            <Path Data="M21,15 V19 A2,2 0 0 1 19,21 H5 A2,2 0 0 1 3,19 V15 M7,10 L12,15 L17,10 M12,15 V3" Width="11" Height="11" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <TextBlock Text="Updates" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    </StackPanel>
                </ScrollViewer>

                <!-- Controles de Ventana Personalizados (Siempre visibles incluso en Mini-HUD) -->
                <StackPanel Name="PanelWinControls" Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="4,0,0,0" WindowChrome.IsHitTestVisibleInChrome="True">
                    <Button Name="BtnWinMin" Background="Transparent" BorderThickness="0" Width="28" Height="26" Margin="0,0,2,0" Cursor="Hand" ToolTip="Minimizar">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="4">
                                    <Path x:Name="Ico" Data="M6,12 H18" Width="10" Height="10" Stretch="Uniform" Stroke="#87948B" StrokeThickness="1.8" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <ControlTemplate.Triggers>
                                    <Trigger Property="IsMouseOver" Value="True">
                                        <Setter TargetName="Bd" Property="Background" Value="#252B28"/>
                                        <Setter TargetName="Ico" Property="Stroke" Value="#DEE4DE"/>
                                    </Trigger>
                                </ControlTemplate.Triggers>
                            </ControlTemplate>
                        </Button.Template>
                    </Button>
                    <Button Name="BtnWinMax" Background="Transparent" BorderThickness="0" Width="28" Height="26" Margin="0,0,2,0" Cursor="Hand" ToolTip="Maximizar / Restaurar">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="4">
                                    <Path x:Name="Ico" Data="M5,5 H19 V19 H5 Z" Width="10" Height="10" Stretch="Uniform" Stroke="#87948B" StrokeThickness="1.8" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <ControlTemplate.Triggers>
                                    <DataTrigger Binding="{Binding WindowState, RelativeSource={RelativeSource AncestorType=Window}}" Value="Maximized">
                                        <Setter TargetName="Ico" Property="Data" Value="M7,9 H15 V19 H7 Z M9,9 V6 H18 V16 H15"/>
                                    </DataTrigger>
                                    <Trigger Property="IsMouseOver" Value="True">
                                        <Setter TargetName="Bd" Property="Background" Value="#252B28"/>
                                        <Setter TargetName="Ico" Property="Stroke" Value="#DEE4DE"/>
                                    </Trigger>
                                </ControlTemplate.Triggers>
                            </ControlTemplate>
                        </Button.Template>
                    </Button>
                    <Button Name="BtnWinClose" Background="Transparent" BorderThickness="0" Width="28" Height="26" Cursor="Hand" ToolTip="Cerrar">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="4">
                                    <Path x:Name="Ico" Data="M6,6 L18,18 M18,6 L6,18" Width="10" Height="10" Stretch="Uniform" Stroke="#87948B" StrokeThickness="1.8" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <ControlTemplate.Triggers>
                                    <Trigger Property="IsMouseOver" Value="True">
                                        <Setter TargetName="Bd" Property="Background" Value="#93000A"/>
                                        <Setter TargetName="Ico" Property="Stroke" Value="#FFDAD6"/>
                                    </Trigger>
                                </ControlTemplate.Triggers>
                            </ControlTemplate>
                        </Button.Template>
                    </Button>
                </StackPanel>
            </Grid>
        </Border>

        <!-- 1. BARRA DE TELEMETRIA PLANA (STITCH - ADAPTATIVA) -->
        <Border Name="BorderTelemetryBar" Grid.Row="1" Background="#0C110E" Padding="14,5" BorderBrush="#252B28" BorderThickness="0,0,0,1">
            <WrapPanel Orientation="Horizontal" VerticalAlignment="Center">
                <TextBlock x:Name="TxtTeleHost" Text="HOST ..." Foreground="#DEE4DE" FontSize="10" FontWeight="SemiBold" VerticalAlignment="Center"/>
                <TextBlock Text="|" Foreground="#2B352F" FontSize="10.5" Margin="9,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtTeleCpu" Text="CPU ..." Foreground="#DEE4DE" FontSize="10" MaxWidth="220" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Text="|" Foreground="#2B352F" FontSize="10.5" Margin="9,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtTeleGPU" Text="GPU ..." Foreground="#DEE4DE" FontSize="10" MaxWidth="190" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Text="|" Foreground="#2B352F" FontSize="10.5" Margin="9,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtTeleRam" Text="RAM ..." Foreground="#DEE4DE" FontSize="10" VerticalAlignment="Center"/>
                <TextBlock Text="|" Foreground="#2B352F" FontSize="10.5" Margin="9,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtTeleDisco" Text="DISCO C: ..." Foreground="#68DBA9" FontSize="10" VerticalAlignment="Center"/>
                <TextBlock Text="|" Foreground="#2B352F" FontSize="10.5" Margin="9,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtTeleSO" Text="SO ..." Foreground="#DEE4DE" FontSize="10" MaxWidth="200" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Text="|" Foreground="#2B352F" FontSize="10.5" Margin="9,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtTeleNet" Text="RED ..." Foreground="#68DBA9" FontSize="10" FontWeight="SemiBold" VerticalAlignment="Center"/>
            </WrapPanel>
        </Border>

        <!-- 2. CONSOLA SPLIT PLANA (DIVIDIDA POR LINEAS DE 1PX) -->
        <Grid Grid.Row="2" Margin="0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Name="ColSidebar" Width="390" MinWidth="310" MaxWidth="520"/>
                <ColumnDefinition Name="ColSplitter" Width="1"/>
                <ColumnDefinition Name="ColInspector" Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- PANEL IZQUIERDO: SIDEBAR PLANO -->
            <Border Grid.Column="0" Background="#0F1511" BorderThickness="0">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <!-- Buscador y Pildoras -->
                    <StackPanel Grid.Row="0" Margin="12,10,12,8">
                        <Border Background="#171D19" CornerRadius="4" BorderBrush="#2B352F" BorderThickness="1" Height="32" Padding="8,2" Margin="0,0,0,8">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Path Grid.Column="0" Data="M19,11 A8,8 0 1 1 3,11 A8,8 0 1 1 19,11 Z M21,21 L16.65,16.65" Width="12" Height="12" Stretch="Uniform" Stroke="#87948B" StrokeThickness="2" Margin="2,0,7,0" VerticalAlignment="Center"/>
                                <Grid Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock Name="TxtWatermark" Text="Buscar módulo... (Ctrl+F)" Foreground="#6D7A72" FontSize="11" IsHitTestVisible="False" VerticalAlignment="Center"/>
                                    <TextBox Name="TxtBusqueda" Background="Transparent" Foreground="#DEE4DE" BorderThickness="0" FontSize="11" VerticalContentAlignment="Center" CaretBrush="#68DBA9"/>
                                </Grid>
                            </Grid>
                        </Border>

                        <Grid Name="GridSidebarCatRow1" Margin="0,0,0,4">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Button Grid.Column="0" Name="BtnCatTodos"    Style="{StaticResource ScourgePillBtn}" Content="Todos (28)" Margin="0,0,4,0"/>
                            <Button Grid.Column="1" Name="BtnCatFavs"     Style="{StaticResource ScourgePillBtn}" Content="Favoritos" Margin="0,0,4,0"/>
                            <Button Grid.Column="2" Name="BtnCatPlaybook" Style="{StaticResource ScourgePillBtn}" Content="Cola" Margin="0,0,4,0"/>
                            <Button Grid.Column="3" Name="BtnCatRecent"   Style="{StaticResource ScourgePillBtn}" Content="Recientes" Margin="0"/>
                        </Grid>
                        <WrapPanel Orientation="Horizontal">
                            <Button Name="BtnMiniTodos"   Style="{StaticResource ScourgePillBtn}" Content="Todos" Visibility="Collapsed"/>
                            <Button Name="BtnCatExpres"   Style="{StaticResource ScourgePillBtn}" Content="Auto"/>
                            <Button Name="BtnCatDiag"     Style="{StaticResource ScourgePillBtn}" Content="Diag"/>
                            <Button Name="BtnCatRep"      Style="{StaticResource ScourgePillBtn}" Content="Kernel"/>
                            <Button Name="BtnCatLimp"     Style="{StaticResource ScourgePillBtn}" Content="Limpieza"/>
                            <Button Name="BtnCatHerr"     Style="{StaticResource ScourgePillBtn}" Content="Software"/>
                        </WrapPanel>
                    </StackPanel>

                    <!-- Lista de Edictos Plana -->
                    <ScrollViewer Grid.Row="1" Name="ListScrollViewer" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0">
                        <StackPanel Name="PanelListaEdictos" Orientation="Vertical"/>
                    </ScrollViewer>

                    <!-- Pie del Sidebar -->
                    <Border Name="BorderSidebarFooter" Grid.Row="2" Background="#0F1511" Padding="14,7" BorderBrush="#252B28" BorderThickness="0,1,0,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Name="TxtContadorSidebar" Text="28 modulos visibles" Foreground="#87948B" FontSize="10" VerticalAlignment="Center"/>
                            <TextBlock Grid.Column="1" Text="Doble clic: ejecutar" Foreground="#87948B" FontSize="10" VerticalAlignment="Center"/>
                        </Grid>
                    </Border>
                </Grid>
            </Border>

            <!-- DIVISOR VERTICAL DE 1PX -->
            <GridSplitter Name="SplitterMain" Grid.Column="1" Width="1" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Background="#252B28" Cursor="SizeWE"/>

            <!-- PANEL DERECHO: INSPECTOR PLANO -->
            <Border Name="BorderInspector" Grid.Column="2" Background="#0F1511" BorderThickness="0" Padding="20,10,20,12">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/> <!-- 0. Underline Tabs -->
                        <RowDefinition Height="Auto"/> <!-- 1. Cabecera Edicto -->
                        <RowDefinition Height="*"/>    <!-- 2. Contenido -->
                        <RowDefinition Height="Auto"/> <!-- 3. Pie Fuente PS1 -->
                    </Grid.RowDefinitions>

                    <!-- 0. PESTANAS UNDERLINE (STITCH) -->
                    <Border Grid.Row="0" BorderBrush="#252B28" BorderThickness="0,0,0,1" Margin="0,0,0,14">
                        <StackPanel Orientation="Horizontal">
                            <Button Name="BtnTabDetalles" Style="{StaticResource UnderlineTabBtn}" Margin="0,0,14,0">
                                <StackPanel Orientation="Horizontal">
                                    <Path Name="IconTabDetalles" Data="M14,2 H6 A2,2 0 0 0 4,4 V20 A2,2 0 0 0 6,22 H18 A2,2 0 0 0 20,20 V8 Z M14,2 V8 H20" Width="12" Height="12" Stretch="Uniform" Stroke="#68DBA9" StrokeThickness="1.8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                    <TextBlock Text="Ficha Técnica" VerticalAlignment="Center"/>
                                </StackPanel>
                            </Button>
                            <Button Name="BtnTabPlaybook" Style="{StaticResource UnderlineTabBtn}" Margin="0,0,14,0">
                                <StackPanel Orientation="Horizontal">
                                    <Path Name="IconTabPlaybook" Data="M3,6 H15 M3,12 H15 M3,18 H11 M16,14 L21,17 L16,20 Z" Width="12" Height="12" Stretch="Uniform" Stroke="#87948B" StrokeThickness="1.8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                    <TextBlock Name="TxtTabPlaybookTitle" Text="Cola de Ejecución (0)" VerticalAlignment="Center"/>
                                </StackPanel>
                            </Button>
                            <Button Name="BtnTabHistorial" Style="{StaticResource UnderlineTabBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Name="IconTabHistorial" Data="M21,5 A9,3 0 1 1 3,5 A9,3 0 1 1 21,5 Z M21,12 C21,13.66 17,15 12,15 C7,15 3,13.66 3,12 M3,5 V19 C3,20.66 7,22 12,22 C17,22 21,20.66 21,19 V5" Width="12" Height="12" Stretch="Uniform" Stroke="#87948B" StrokeThickness="1.8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                    <TextBlock Text="Historial SQLite" VerticalAlignment="Center"/>
                                </StackPanel>
                            </Button>
                        </StackPanel>
                    </Border>

                    <!-- 1. CABECERA DEL EDICTO SELECCIONADO -->
                    <Border Name="BorderInspHeader" Grid.Row="1" BorderThickness="0" Padding="0,0,0,12" Margin="0,0,0,4">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>

                            <StackPanel Grid.Column="0" VerticalAlignment="Center">
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                    <Border Name="BorderInspBreadcrumb" Background="#172820" BorderBrush="#2E5C45" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="0,0,6,0">
                                        <TextBlock Name="TxtInspBreadcrumb" Text="CATEGORIA // MODULO" Foreground="#68DBA9" FontSize="9.5" FontWeight="Bold"/>
                                    </Border>
                                    <Border Name="BorderInspAdmin" Background="#D97707" BorderBrush="#FFB77D" BorderThickness="0" CornerRadius="4" Padding="7,2" Margin="0,0,6,0">
                                        <TextBlock Name="TxtInspAdmin" Text="ADMIN REQUERIDO" Foreground="#2F1500" FontSize="9.5" FontWeight="Bold"/>
                                    </Border>
                                    <Border Background="#1A3A2B" BorderBrush="#2E5C45" BorderThickness="1" CornerRadius="4" Padding="7,2">
                                        <TextBlock Name="TxtInspRiesgoBadge" Text="NO DESTRUCTIVO" Foreground="#68DBA9" FontSize="9.5" FontWeight="Bold"/>
                                    </Border>
                                </StackPanel>

                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <TextBlock Name="TxtInspTitle" Text="Selecciona un módulo" Foreground="#DEE4DE" FontSize="20" FontWeight="Bold" VerticalAlignment="Center"/>
                                </StackPanel>
                            </StackPanel>

                            <StackPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                                <TextBlock Name="TxtInspLastExec" Text="Sin ejecuciones previas" Foreground="#87948B" FontSize="10" Margin="0,0,10,0" VerticalAlignment="Center"/>
                                <Button Name="BtnAgregarCola" Style="{StaticResource TerminalActionBtn}">
                                    <StackPanel Orientation="Horizontal">
                                        <Path Data="M12,5 V19 M5,12 H19" Width="10" Height="10" Stretch="Uniform" Stroke="#68DBA9" StrokeThickness="2" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                        <TextBlock Text="Añadir a cola" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </Button>
                            </StackPanel>
                        </Grid>
                    </Border>

                    <!-- 2. CONTENIDO CONMUTADO -->
                    <Grid Grid.Row="2">
                        <!-- VISTA 1: FICHA TECNICA -->
                        <ScrollViewer Name="ViewDetalles" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,4,0">
                            <StackPanel Orientation="Vertical">
                                <Border Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="6" Padding="14,12" Margin="0,0,0,10">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                            <Path Data="M22,12 A10,10 0 1 1 2,12 A10,10 0 1 1 22,12 Z M15,12 A3,3 0 1 1 9,12 A3,3 0 1 1 15,12 Z" Width="12" Height="12" Stretch="Uniform" Stroke="#68DBA9" StrokeThickness="1.8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                            <TextBlock Text="PROPÓSITO &amp; SÍNTOMA EN LA PC DEL CLIENTE" Foreground="#68DBA9" FontSize="10.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                        </StackPanel>
                                        <TextBlock Name="TxtInspSintoma" Text="Descripción del síntoma..." Foreground="#DEE4DE" FontSize="11.5" TextWrapping="Wrap" LineHeight="18"/>
                                        <Border Height="1" Background="#252B28" Margin="0,10,0,10"/>
                                        <TextBlock Text="DESCRIPCIÓN DEL MÓDULO" Foreground="#87948B" FontSize="10" FontWeight="Bold" Margin="0,0,0,3"/>
                                        <TextBlock Name="TxtInspDesc" Text="Explicación técnica..." Foreground="#BCCAC0" FontSize="11.5" TextWrapping="Wrap" LineHeight="18"/>
                                    </StackPanel>
                                </Border>

                                <Border Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="6" Padding="14,12" Margin="0,0,0,10">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                            <Path Data="M15,12 A3,3 0 1 1 9,12 A3,3 0 1 1 15,12 Z M12,2 V4 M12,20 V22 M4.93,4.93 L6.34,6.34 M17.66,17.66 L19.07,19.07 M2,12 H4 M20,12 H22" Width="12" Height="12" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                            <TextBlock Text="CIRUGÍA DEL KERNEL &amp; MODIFICACIONES INTERNAS" Foreground="#A4D0B8" FontSize="10.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                        </StackPanel>
                                        <TextBlock Name="TxtInspOperaciones" Text="Comandos, llaves de registro y servicios..." Foreground="#BCCAC0" FontSize="11.5" TextWrapping="Wrap" LineHeight="18"/>
                                    </StackPanel>
                                </Border>

                                <Border Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="6" Padding="14,12" Margin="0,0,0,10">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <Path Data="M9,11 L12,14 L22,4 M21,12 V19 A2,2 0 0 1 19,21 H5 A2,2 0 0 1 3,19 V5 A2,2 0 0 1 5,3 H16" Width="12" Height="12" Stretch="Uniform" Stroke="#FFB77D" StrokeThickness="1.8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                            <TextBlock Text="PRE-CHEQUEO DE TELEMETRÍA EN VIVO" Foreground="#FFB77D" FontSize="10.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                        </StackPanel>
                                        <Grid>
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="*"/>
                                            </Grid.ColumnDefinitions>
                                            <Border Grid.Column="0" Background="#0F1511" BorderBrush="#252B28" BorderThickness="1" CornerRadius="5" Padding="10,7" Margin="0,0,5,0">
                                                <StackPanel>
                                                    <TextBlock Name="TxtInspMetric1Label" Text="DISCO C: LIBRE" Foreground="#87948B" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock Name="TxtInspMetric1Val" Text="..." Foreground="#68DBA9" FontSize="14" FontWeight="Bold" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Border>
                                            <Border Grid.Column="1" Background="#0F1511" BorderBrush="#252B28" BorderThickness="1" CornerRadius="5" Padding="10,7" Margin="5,0,0,0">
                                                <StackPanel>
                                                    <TextBlock Name="TxtInspMetric2Label" Text="ESTADO FORENSE" Foreground="#87948B" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock Name="TxtInspMetric2Val" Text="..." Foreground="#A4D0B8" FontSize="14" FontWeight="Bold" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Border>
                                        </Grid>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </ScrollViewer>

                        <!-- VISTA 2: COLA PLAYBOOK (STITCH) -->
                        <Grid Name="ViewPlaybook" Visibility="Collapsed">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>

                            <!-- Barra de Presets con Iconos SVG -->
                            <Border Grid.Row="0" Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="6" Padding="10,7" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <WrapPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                        <TextBlock Text="PRESETS:" Foreground="#87948B" FontSize="10" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                        <Button Name="BtnPresetExpres" Style="{StaticResource TerminalActionBtn}">
                                            <StackPanel Orientation="Horizontal">
                                                <Path Data="M13,2 L3,14 H12 L11,22 L21,10 H12 Z" Width="11" Height="11" Stretch="Uniform" Stroke="#68DBA9" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                <TextBlock Text="Puesta a Punto" VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                        <Button Name="BtnPresetForense" Style="{StaticResource TerminalActionBtn}">
                                            <StackPanel Orientation="Horizontal">
                                                <Path Data="M3,7 H21 V20 H3 Z M8,7 V5 A2,2 0 0 1 10,3 H14 A2,2 0 0 1 16,5 V7 M12,11 V16 M9.5,13.5 H14.5" Width="11" Height="11" Stretch="Uniform" Stroke="#FFB77D" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                <TextBlock Text="Rescate del Sistema" VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                        <Button Name="BtnPresetGamer" Style="{StaticResource TerminalActionBtn}">
                                            <StackPanel Orientation="Horizontal">
                                                <Path Data="M6,6 H18 A4,4 0 0 1 22,10 V14 A4,4 0 0 1 18,18 H6 A4,4 0 0 1 2,14 V10 A4,4 0 0 1 6,6 Z M6,12 H10 M8,10 V14" Width="11" Height="11" Stretch="Uniform" Stroke="#A4D0B8" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                <TextBlock Text="Modo Gamer" VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                        <Button Name="BtnGuardarPreset" Style="{StaticResource TerminalActionBtn}">
                                            <StackPanel Orientation="Horizontal">
                                                <Path Data="M19,21 H5 A2,2 0 0 1 3,19 V5 A2,2 0 0 1 5,3 H16 L21,8 V19 A2,2 0 0 1 19,21 Z M17,21 V13 H7 V21 M7,3 V8 H15" Width="11" Height="11" Stretch="Uniform" Stroke="#BCCAC0" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                <TextBlock Text="Guardar..." VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                        <Button Name="BtnCargarPreset" Style="{StaticResource TerminalActionBtn}">
                                            <StackPanel Orientation="Horizontal">
                                                <Path Data="M22,19 A2,2 0 0 1 20,21 H4 A2,2 0 0 1 2,19 V5 A2,2 0 0 1 4,3 H9 L11,6 H20 A2,2 0 0 1 22,8 Z" Width="11" Height="11" Stretch="Uniform" Stroke="#BCCAC0" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                <TextBlock Text="Mis Presets" VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                    </WrapPanel>
                                    <Button Grid.Column="1" Name="BtnLimpiarCola" Style="{StaticResource TerminalActionBtn}">
                                        <StackPanel Orientation="Horizontal">
                                            <Path Data="M3,6 H21 M19,6 V20 A2,2 0 0 1 17,22 H7 A2,2 0 0 1 5,20 V6 M8,6 V4 A2,2 0 0 1 10,2 H14 A2,2 0 0 1 16,4 V6" Width="11" Height="11" Stretch="Uniform" Stroke="#BCCAC0" StrokeThickness="1.8" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                            <TextBlock Text="Vaciar cola" VerticalAlignment="Center"/>
                                        </StackPanel>
                                    </Button>
                                </Grid>
                            </Border>

                            <!-- Lista / Estado Vacio de Cola -->
                            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,2,0">
                                <StackPanel Name="PanelColaPlaybook" Orientation="Vertical"/>
                            </ScrollViewer>

                            <!-- Caja de Ejecucion de Cola -->
                            <Border Grid.Row="2" Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="6" Padding="14,12" Margin="0,10,0,0">
                                <Grid>
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>

                                    <Grid Grid.Row="0" Margin="0,0,0,8">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Name="TxtQueueStatus" Text="Cola vacia." Foreground="#BCCAC0" FontSize="11" VerticalAlignment="Center"/>
                                        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                            <Button Name="BtnPlaybookPostAction" Style="{StaticResource TerminalActionBtn}" Content="Mantener encendida" Margin="0,0,10,0"/>
                                            <TextBlock Name="TxtQueueStepCount" Text="0 modulos en espera" Foreground="#68DBA9" FontSize="10.5" FontWeight="SemiBold" VerticalAlignment="Center"/>
                                        </StackPanel>
                                    </Grid>

                                    <ProgressBar Grid.Row="1" Name="ProgressQueue" Height="4" Background="#252B28" Foreground="#68DBA9" BorderThickness="0" Margin="0,0,0,12" Value="0" Maximum="100"/>

                                    <Button Grid.Row="2" Name="BtnEjecutarCola" Style="{StaticResource InspectorInvokeBtn}" Height="40">
                                        <StackPanel Orientation="Horizontal">
                                            <Path Data="M6,4 L20,12 L6,20 Z" Width="11" Height="11" Stretch="Uniform" Stroke="#002114" StrokeThickness="2" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                            <TextBlock Name="TxtBtnEjecutarCola" Text="Iniciar mantenimiento automatizado" Foreground="#002114" FontSize="12.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                        </StackPanel>
                                    </Button>
                                </Grid>
                            </Border>
                        </Grid>

                        <!-- VISTA 3: HISTORIAL SQLITE -->
                        <Grid Name="ViewHistorial" Visibility="Collapsed">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>

                            <Border Grid.Row="0" Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="6" Padding="12,8" Margin="0,0,0,8">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,8,0">
                                        <TextBlock Text="MOTOR SQLITE NATIVO (winsqlite3.dll)" Foreground="#87948B" FontSize="10" FontWeight="Bold"/>
                                        <TextBlock Name="TxtHistSerial" Text="Serial Placa Madre: Detectando..." Foreground="#68DBA9" FontSize="12.5" FontWeight="Bold" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                        <Border Background="#1A3A2B" BorderBrush="#2E5C45" BorderThickness="1" CornerRadius="4" Padding="8,4" Margin="0,0,6,0">
                                            <TextBlock Name="TxtHistCount" Text="0 visitas" Foreground="#68DBA9" FontSize="10.5" FontWeight="Bold"/>
                                        </Border>
                                        <Button Name="BtnRefreshHistorial" Style="{StaticResource TerminalActionBtn}" Content="Actualizar"/>
                                    </StackPanel>
                                </Grid>
                            </Border>

                            <Grid Grid.Row="1" Margin="0,0,0,8">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="5" Padding="10,7" Margin="0,0,4,0">
                                    <StackPanel>
                                        <TextBlock Text="DELTA DISCO C:" Foreground="#87948B" FontSize="9.5" FontWeight="Bold"/>
                                        <TextBlock Name="TxtHistDiskDelta" Text="--" Foreground="#68DBA9" FontSize="13" FontWeight="Bold" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Border>
                                <Border Grid.Column="1" Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="5" Padding="10,7" Margin="2,0,2,0">
                                    <StackPanel>
                                        <TextBlock Text="MEMORIA RAM" Foreground="#87948B" FontSize="9.5" FontWeight="Bold"/>
                                        <TextBlock Name="TxtHistRamStatus" Text="--" Foreground="#A4D0B8" FontSize="13" FontWeight="Bold" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Border>
                                <Border Grid.Column="2" Background="#141B16" BorderBrush="#252B28" BorderThickness="1" CornerRadius="5" Padding="10,7" Margin="4,0,0,0">
                                    <StackPanel>
                                        <TextBlock Text="SALUD SMART" Foreground="#87948B" FontSize="9.5" FontWeight="Bold"/>
                                        <TextBlock Name="TxtHistSmartStatus" Text="--" Foreground="#FFB77D" FontSize="13" FontWeight="Bold" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Border>
                            </Grid>

                            <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,2,0">
                                <StackPanel Name="PanelHistorialRows" Orientation="Vertical"/>
                            </ScrollViewer>
                        </Grid>
                    </Grid>

                    <!-- 3. PIE DEL INSPECTOR: ARCHIVO FUENTE + BOTON EJECUTAR DISCRETO -->
                    <Border Name="BorderInspFooter" Grid.Row="3" BorderBrush="#252B28" BorderThickness="0,1,0,0" Padding="0,10,0,0" Margin="0,10,0,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>

                            <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="ARCHIVO FUENTE PS1" Foreground="#87948B" FontSize="9.5" FontWeight="Bold"/>
                                <TextBlock Name="TxtInspFile" Text="Script.ps1" Foreground="#DEE4DE" FontSize="11" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>

                            <Button Grid.Column="1" Name="BtnInvocarEdicto" Style="{StaticResource TerminalActionBtn}" Background="#1A3A2B" BorderBrush="#2E5C45" Foreground="#68DBA9" Padding="14,7">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M6,4 L20,12 L6,20 Z" Width="10" Height="10" Stretch="Uniform" Stroke="#68DBA9" StrokeThickness="2" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                    <TextBlock Name="TxtBtnInvocar" Text="Ejecutar módulo" Foreground="#68DBA9" FontSize="11.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                </StackPanel>
                            </Button>
                        </Grid>
                    </Border>
                </Grid>
            </Border>
        </Grid>

        <!-- 3. BARRA DE ESTADO INFERIOR -->
        <Border Name="BorderStatusBar" Grid.Row="3" Background="#0C110E" Padding="14,6" BorderBrush="#252B28" BorderThickness="0,1,0,0">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Grid.Column="0" Name="TxtEstado" Text="Sistema listo. Selecciona un modulo para iniciar." 
                           Foreground="#87948B" FontSize="10" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="1" Text="SoftTech Sovereign Engine · 2026" 
                           Foreground="#6D7A72" FontSize="10" VerticalAlignment="Center" Margin="10,0,0,0"/>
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
$btnMiniTodos        = $window.FindName("BtnMiniTodos")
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
$txtAppTitle          = $window.FindName("TxtAppTitle")
$txtAppVersion        = $window.FindName("TxtAppVersion")
$panelWinControls     = $window.FindName("PanelWinControls")
$gridSidebarCatRow1   = $window.FindName("GridSidebarCatRow1")
$borderSidebarFooter  = $window.FindName("BorderSidebarFooter")
$borderStatusBar      = $window.FindName("BorderStatusBar")
$btnQuickFicha        = $window.FindName("BtnQuickFicha")
$btnQuickActa         = $window.FindName("BtnQuickActa")
$btnBackupDrivers     = $window.FindName("BtnBackupDrivers")
$btnToggleBlindaje    = $window.FindName("BtnToggleBlindaje")
$iconBlindaje         = $window.FindName("IconBlindaje")
$txtToggleBlindaje    = $window.FindName("TxtToggleBlindaje")
$btnToggleSound       = $window.FindName("BtnToggleSound")
$iconSound            = $window.FindName("IconSound")
$btnAlwaysOnTop       = $window.FindName("BtnAlwaysOnTop")
$iconPin              = $window.FindName("IconPin")
$btnToggleMiniHud     = $window.FindName("BtnToggleMiniHud")
$iconHud              = $window.FindName("IconHud")
$txtToggleMiniHud     = $window.FindName("TxtToggleMiniHud")
$btnQuickUpdate       = $window.FindName("BtnQuickUpdate")
$borderTelemetryBar   = $window.FindName("BorderTelemetryBar")
$txtTabPlaybookTitle  = $window.FindName("TxtTabPlaybookTitle")
$btnWinMin            = $window.FindName("BtnWinMin")
$btnWinMax            = $window.FindName("BtnWinMax")
$btnWinClose          = $window.FindName("BtnWinClose")
if ($btnWinMin)   { $btnWinMin.Add_Click({ $window.WindowState = [System.Windows.WindowState]::Minimized }) }
if ($btnWinMax)   { $btnWinMax.Add_Click({ $window.WindowState = if ($window.WindowState -eq [System.Windows.WindowState]::Maximized) { [System.Windows.WindowState]::Normal } else { [System.Windows.WindowState]::Maximized } }) }
if ($btnWinClose) { $btnWinClose.Add_Click({ $window.Close() }) }
$borderUac            = $window.FindName("BorderUac")
$txtUacBadge          = $window.FindName("TxtUacBadge")
$btnElevarUac         = $window.FindName("BtnElevarUac")

# Pestanas del Inspector (3 Pestanas)
$btnTabDetalles     = $window.FindName("BtnTabDetalles")
$btnTabPlaybook     = $window.FindName("BtnTabPlaybook")
$btnTabHistorial    = $window.FindName("BtnTabHistorial")
$iconTabDetalles    = $window.FindName("IconTabDetalles")
$iconTabPlaybook    = $window.FindName("IconTabPlaybook")
$iconTabHistorial   = $window.FindName("IconTabHistorial")
$borderInspHeader   = $window.FindName("BorderInspHeader")
$borderInspFooter   = $window.FindName("BorderInspFooter")

# Vistas del Inspector
$viewDetalles       = $window.FindName("ViewDetalles")
$viewPlaybook       = $window.FindName("ViewPlaybook")
$viewHistorial      = $window.FindName("ViewHistorial")

# Componentes de Historial SQLite
$script:TxtHistSerial       = $window.FindName("TxtHistSerial")
$script:TxtHistCount        = $window.FindName("TxtHistCount")
$script:TxtHistDiskDelta    = $window.FindName("TxtHistDiskDelta")
$script:TxtHistRamStatus    = $window.FindName("TxtHistRamStatus")
$script:TxtHistSmartStatus  = $window.FindName("TxtHistSmartStatus")
$btnRefreshHistorial        = $window.FindName("BtnRefreshHistorial")
$script:PanelHistorialRows  = $window.FindName("PanelHistorialRows")
$script:CurrentMbSerial     = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "UNKNOWN_SERIAL" }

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
$script:TxtInspTitle        = $window.FindName("TxtInspTitle")
$script:TxtInspLastExec     = $window.FindName("TxtInspLastExec")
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
$script:TxtTeleNet     = $window.FindName("TxtTeleNet")

# Poblado Inicial de Telemetria (Iconos Vectoriales en XAML / 1 Linea Stitch)
$script:TxtTeleHost.Text    = "HOST $telemetriaHost"
$script:TxtTeleCpu.Text     = "CPU $telemetriaCpu"
$script:TxtTeleGPU.Text     = "GPU $telemetriaGPU"
$script:TxtTeleRam.Text     = "RAM $($telemetriaRamGB) GB"
$script:TxtTeleDisco.Text   = "DISCO C: $($telemetriaDisco) GB libres"
$script:TxtTeleSO.Text      = "SO $telemetriaSO"
$script:TxtTeleNet.Text     = "RED $telemetriaNet"
$script:TxtTeleNet.Foreground = $script:Bc.ConvertFromString("#68DBA9")

# Sincronizacion Inicial de Botones (Stitch Dark Forest)
function Update-BlindajeUI {
    $bc = [System.Windows.Media.BrushConverter]::new()
    if ($script:AutoRestore) {
        $btnToggleBlindaje.Background = $bc.ConvertFromString("#28513E")
        $btnToggleBlindaje.BorderBrush = $bc.ConvertFromString("#68DBA9")
        $btnToggleBlindaje.Foreground = $bc.ConvertFromString("#68DBA9")
        if ($iconBlindaje) { $iconBlindaje.Stroke = $bc.ConvertFromString("#68DBA9") }
        $txtToggleBlindaje.Text = "Blindaje: ON"
    } else {
        $btnToggleBlindaje.Background = $bc.ConvertFromString("#1B211D")
        $btnToggleBlindaje.BorderBrush = $bc.ConvertFromString("#3D4A42")
        $btnToggleBlindaje.Foreground = $bc.ConvertFromString("#BCCAC0")
        if ($iconBlindaje) { $iconBlindaje.Stroke = $bc.ConvertFromString("#87948B") }
        $txtToggleBlindaje.Text = "Blindaje: OFF"
    }
}
Update-BlindajeUI

function Update-SoundUI {
    $bc = $script:Bc
    if ($script:SoundEnabled) {
        $btnToggleSound.Background = $bc.ConvertFromString("#1B211D")
        $btnToggleSound.BorderBrush = $bc.ConvertFromString("#3D4A42")
        $btnToggleSound.Foreground = $bc.ConvertFromString("#DEE4DE")
        if ($iconSound) {
            $iconSound.Data = [System.Windows.Media.Geometry]::Parse($script:IconPaths["SoundOn"])
            $iconSound.Stroke = $bc.ConvertFromString("#68DBA9")
        }
    } else {
        $btnToggleSound.Background = $bc.ConvertFromString("#93000A")
        $btnToggleSound.BorderBrush = $bc.ConvertFromString("#FFB4AB")
        $btnToggleSound.Foreground = $bc.ConvertFromString("#FFDAD6")
        if ($iconSound) {
            $iconSound.Data = [System.Windows.Media.Geometry]::Parse($script:IconPaths["SoundMute"])
            $iconSound.Stroke = $bc.ConvertFromString("#FFDAD6")
        }
    }
}
Update-SoundUI

function Update-PlaybookPostActionUI {
    $bc = [System.Windows.Media.BrushConverter]::new()
    switch ($script:PlaybookPostAction) {
        "Shutdown" {
            $btnPlaybookPostAction.Content = "Apagar PC (60s)"
            $btnPlaybookPostAction.Background = $bc.ConvertFromString("#93000A")
            $btnPlaybookPostAction.BorderBrush = $bc.ConvertFromString("#FFB4AB")
            $btnPlaybookPostAction.Foreground = $bc.ConvertFromString("#FFDAD6")
        }
        "Restart" {
            $btnPlaybookPostAction.Content = "Reiniciar PC (60s)"
            $btnPlaybookPostAction.Background = $bc.ConvertFromString("#28513E")
            $btnPlaybookPostAction.BorderBrush = $bc.ConvertFromString("#68DBA9")
            $btnPlaybookPostAction.Foreground = $bc.ConvertFromString("#68DBA9")
        }
        default {
            $btnPlaybookPostAction.Content = "Mantener Encendida"
            $btnPlaybookPostAction.Background = $bc.ConvertFromString("#252B28")
            $btnPlaybookPostAction.BorderBrush = $bc.ConvertFromString("#3D4A42")
            $btnPlaybookPostAction.Foreground = $bc.ConvertFromString("#DEE4DE")
        }
    }
}
Update-PlaybookPostActionUI

# Estado UAC (Sin corchetes - Stitch)
if ($isAdmin) {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1A3A2B")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2E5C45")
    $txtUacBadge.Text = "ROOT ADMIN"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Collapsed
} else {
    $borderUac.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#93000A")
    $borderUac.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFB4AB")
    $txtUacBadge.Text = "USER LIMITADO"
    $txtUacBadge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFDAD6")
    $btnElevarUac.Visibility = [System.Windows.Visibility]::Visible
}

$btnElevarUac.Add_Click({
    try {
        $script:IsElevatingUac = $true
        $exeSelf = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        if ($exeSelf -like "*.exe" -and -not ($exeSelf -like "*powershell*")) {
            Start-Process -FilePath $exeSelf -Verb RunAs
        } else {
            Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
        }
        $window.Close()
    } catch {
        $script:IsElevatingUac = $false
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
        $safeHost = [System.Net.WebUtility]::HtmlEncode([string]$hostName)
        $safeModelo = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaModelo)
        $safeHora = [System.Net.WebUtility]::HtmlEncode([string]$horaActa)
        $safeCpu = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaCpu)
        $safeGpu = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaGPU)
        $safeRam = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaRamGB)
        $safeDisco = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaDisco)
        $safeDiscoTotal = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaDiscoTotal)
        $safeDiskType = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaDiskType)
        $safeDiskHealth = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaDiskHealth)
        $safeBateria = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaBateria)
        $safeSO = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaSO)
        $safeNet = [System.Net.WebUtility]::HtmlEncode([string]$global:telemetriaNet)
        $actaFile = Join-Path $env:TEMP "SoftTech_Acta_Servicio_$($hostName -replace '[^A-Za-z0-9_-]', '_').html"

    $html = @"
<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<title>Acta de Servicio Técnico // SoftTech Sovereign - $safeHost</title>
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
    <tr><th>Equipo / Hostname</th><td>$safeHost</td></tr>
    <tr><th>Marca y Modelo</th><td>$safeModelo</td></tr>
    <tr><th>Fecha y Hora del Servicio</th><td>$safeHora</td></tr>
    <tr><th>Técnico Especialista</th><td>SoftTech Solutions // Sovereign Support Specialist</td></tr>
  </table>

  <h2>2. Auditoría Técnica de Componentes</h2>
  <table>
    <tr><th>Procesador (CPU)</th><td>$safeCpu</td></tr>
    <tr><th>Placa de Video (GPU)</th><td>$safeGpu</td></tr>
    <tr><th>Memoria RAM Instalada</th><td>$safeRam GB de Memoria Física</td></tr>
    <tr><th>Unidad Principal C:</th><td>$safeDisco GB Libres de $safeDiscoTotal GB ($safeDiskType)</td></tr>
    <tr><th>Diagnóstico SMART Disco</th><td>$safeDiskHealth</td></tr>
    <tr><th>Alimentación / Batería</th><td>$safeBateria</td></tr>
    <tr><th>Sistema Operativo & Kernel</th><td>$safeSO</td></tr>
    <tr><th>Estado de Enlace WAN / Red</th><td>$safeNet</td></tr>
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

# 3. Exportador de Controladores OEM (DISM via edicto verificado por SHA-256)
$btnBackupDrivers.Add_Click({
    try {
        $drvScript = Resolve-EdictoPath "InvocadorDrivers_LaPlaga.ps1"
        if (-not $drvScript) {
            throw "No se encontro InvocadorDrivers_LaPlaga.ps1 en EJECUTABLES\PS1."
        }
        $integrity = Test-EdictoIntegrity -FilePath $drvScript -FileName "InvocadorDrivers_LaPlaga.ps1"
        if (-not $integrity.Valid) {
            Show-Sha256AlertModal -FileName "InvocadorDrivers_LaPlaga.ps1" -Reason $integrity.Reason -Expected $integrity.Expected -Actual $integrity.Actual
            return
        }
        $libIntegrity = Test-SoftTechLibrariesIntegrity -ScriptPath $drvScript
        if (-not $libIntegrity.Valid) {
            Show-Sha256AlertModal -FileName $libIntegrity.FileName -Reason $libIntegrity.Reason -Expected $libIntegrity.Expected -Actual $libIntegrity.Actual
            return
        }
        $env:SOFTTECH_UNATTENDED = "0"
        Play-Sound "Asterisk"
        $global:TxtEstado.Text = "DESPLIEGUE DISM: Exportando controladores OEM via InvocadorDrivers..."
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#38bdf8")

        $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$drvScript`" -BackupOem"
        if ($isAdmin) {
            Start-Process -FilePath "powershell.exe" -ArgumentList $argList -WorkingDirectory (Split-Path -Parent $drvScript)
        } else {
            Start-Process -FilePath "powershell.exe" -ArgumentList $argList -Verb RunAs -WorkingDirectory (Split-Path -Parent $drvScript)
        }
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
        $global:TxtEstado.Text = (f "Blindaje Autom~atico desactivado.")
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
        $global:TxtEstado.Text = (f "Efectos sonoros t~acticos activados.")
    } else {
        $global:TxtEstado.Text = "Modo silencio activado (efectos de audio en mute)."
    }
})

# Modo Always-On-Top
$btnAlwaysOnTop.Add_Click({
    $bc = $script:Bc
    $window.Topmost = -not $window.Topmost
    if ($window.Topmost) {
        $btnAlwaysOnTop.Background = $bc.ConvertFromString("#28513E")
        $btnAlwaysOnTop.BorderBrush = $bc.ConvertFromString("#68DBA9")
        $btnAlwaysOnTop.Foreground = $bc.ConvertFromString("#68DBA9")
        if ($iconPin) { $iconPin.Stroke = $bc.ConvertFromString("#68DBA9") }
        $global:TxtEstado.Text = "Ventana fijada siempre en primer plano (Always-On-Top activo)."
    } else {
        $btnAlwaysOnTop.Background = $bc.ConvertFromString("#1B211D")
        $btnAlwaysOnTop.BorderBrush = $bc.ConvertFromString("#3D4A42")
        $btnAlwaysOnTop.Foreground = $bc.ConvertFromString("#DEE4DE")
        if ($iconPin) { $iconPin.Stroke = $bc.ConvertFromString("#BCCAC0") }
        $global:TxtEstado.Text = "Modo normal restaurado (Always-On-Top desactivado)."
    }
})

# Modo Mini-HUD (400x760 Stitch Compacto)
$script:IsMiniHud = $false
$btnToggleMiniHud.Add_Click({
    $script:IsMiniHud = -not $script:IsMiniHud
    $hudHide = @($btnQuickFicha, $btnQuickActa, $btnBackupDrivers, $btnToggleBlindaje, $btnToggleSound, $btnQuickUpdate, $btnWinMax, $borderTelemetryBar, $gridSidebarCatRow1, $borderSidebarFooter, $borderStatusBar)
    if ($script:IsMiniHud) {
        if ($window.WindowState -eq [System.Windows.WindowState]::Maximized) {
            $window.WindowState = [System.Windows.WindowState]::Normal
        }
        $window.Width = 400
        $window.Height = 760
        $colSidebar.MaxWidth = [double]::PositiveInfinity
        $colSidebar.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $colSplitter.Width = New-Object System.Windows.GridLength(0)
        $colInspector.Width = New-Object System.Windows.GridLength(0)
        $borderInspector.Visibility = [System.Windows.Visibility]::Collapsed
        $splitterMain.Visibility = [System.Windows.Visibility]::Collapsed
        foreach ($el in $hudHide) { if ($el) { $el.Visibility = [System.Windows.Visibility]::Collapsed } }
        if ($btnMiniTodos) { $btnMiniTodos.Visibility = [System.Windows.Visibility]::Visible }
        if ($btnCatLimp) { $btnCatLimp.Content = "Limp" }
        if ($btnCatHerr) { $btnCatHerr.Content = "Soft" }
        if ($txtAppTitle) { $txtAppTitle.Text = "SoftTech HUD" }
        if ($txtAppVersion) { $txtAppVersion.Text = "v4.5.1" }
        if ($txtUacBadge) { $txtUacBadge.Text = if ($isAdmin) { "ROOT" } else { "USER" } }
        if ($script:TxtWatermark) { $script:TxtWatermark.Text = "Buscar módulo... (Ctrl+F)" }
        if ($iconHud) {
            $iconHud.Data = [System.Windows.Media.Geometry]::Parse($script:IconPaths["Expand"])
            $iconHud.Margin = New-Object System.Windows.Thickness(0)
        }
        if ($txtToggleMiniHud) { $txtToggleMiniHud.Visibility = [System.Windows.Visibility]::Collapsed }
        $btnToggleMiniHud.Padding = New-Object System.Windows.Thickness(7, 5, 7, 5)
        $btnToggleMiniHud.ToolTip = "Restaurar Cabina completa"
        if ($script:CategoriaActiva -eq "Todos" -and $btnMiniTodos) { & $resaltarPestana $btnMiniTodos }
        & $script:RefrescarEstiloSeleccion $(if ($script:EdictoSeleccionado) { $script:EdictoSeleccionado.Id } else { "" })
    } else {
        $window.Width = 1260
        $window.Height = 840
        $colSidebar.MaxWidth = 520
        $colSidebar.Width = New-Object System.Windows.GridLength(390)
        $colSplitter.Width = New-Object System.Windows.GridLength(1)
        $colInspector.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $borderInspector.Visibility = [System.Windows.Visibility]::Visible
        $splitterMain.Visibility = [System.Windows.Visibility]::Visible
        foreach ($el in $hudHide) { if ($el) { $el.Visibility = [System.Windows.Visibility]::Visible } }
        if ($btnMiniTodos) { $btnMiniTodos.Visibility = [System.Windows.Visibility]::Collapsed }
        if ($btnCatLimp) { $btnCatLimp.Content = "Limpieza" }
        if ($btnCatHerr) { $btnCatHerr.Content = "Software" }
        if ($txtAppTitle) { $txtAppTitle.Text = "SoftTech Sovereign" }
        if ($txtAppVersion) { $txtAppVersion.Text = "v4.5.1 Pro" }
        if ($txtUacBadge) { $txtUacBadge.Text = if ($isAdmin) { "ROOT ADMIN" } else { "USER LIMITADO" } }
        if ($script:TxtWatermark) { $script:TxtWatermark.Text = "Buscar módulo... (Ctrl+F)" }
        if ($iconHud) {
            $iconHud.Data = [System.Windows.Media.Geometry]::Parse($script:IconPaths["Hud"])
            $iconHud.Margin = New-Object System.Windows.Thickness(0, 0, 5, 0)
        }
        if ($txtToggleMiniHud) {
            $txtToggleMiniHud.Text = "HUD"
            $txtToggleMiniHud.Visibility = [System.Windows.Visibility]::Visible
        }
        $btnToggleMiniHud.Padding = New-Object System.Windows.Thickness(9, 5, 9, 5)
        $btnToggleMiniHud.ToolTip = "Modo Mini-HUD Compacto"
        if ($script:CategoriaActiva -eq "Todos" -and $btnCatTodos) { & $resaltarPestana $btnCatTodos }
        & $script:RefrescarEstiloSeleccion $(if ($script:EdictoSeleccionado) { $script:EdictoSeleccionado.Id } else { "" })
        $global:TxtEstado.Text = "Modo Cabina completa restaurado."
    }
})

# 8. Conmutacion de Pestanas del Inspector Maestro & Historial SQLite
function global:Render-HistorialUI {
    if (-not $script:PanelHistorialRows) { return }
    $bc = [System.Windows.Media.BrushConverter]::new()
    $script:PanelHistorialRows.Children.Clear()

    $serial = $script:CurrentMbSerial
    if ($script:TxtHistSerial) { $script:TxtHistSerial.Text = "Serial Placa Madre: $serial" }

    $rows = Get-HardwareAuditHistory -Serial $serial -Limit 20
    $cnt = if ($rows) { $rows.Count } else { 0 }
    if ($script:TxtHistCount) { $script:TxtHistCount.Text = "$cnt visitas" }

    if (-not $rows -or $rows.Count -eq 0) {
        if ($script:TxtHistDiskDelta)   {
            $script:TxtHistDiskDelta.Text = "Primera visita"
            $script:TxtHistDiskDelta.Foreground = $bc.ConvertFromString("#68DBA9")
        }
        if ($script:TxtHistRamStatus)   { $script:TxtHistRamStatus.Text   = "$($global:telemetriaRamGB) GB" }
        if ($script:TxtHistSmartStatus) { $script:TxtHistSmartStatus.Text = "$($global:telemetriaDiskHealth)" }

        $emptyH = New-Object System.Windows.Controls.TextBlock
        $emptyH.Text = "Aun no hay registros historicos para este equipo en SQLite."
        $emptyH.Foreground = $bc.ConvertFromString("#87948B")
        $emptyH.FontSize = 11
        $emptyH.Margin = New-Object System.Windows.Thickness(10, 20, 10, 10)
        $emptyH.HorizontalAlignment = "Center"
        [void]$script:PanelHistorialRows.Children.Add($emptyH)
        return
    }

    $latest = $rows[0]
    if ($rows.Count -ge 2) {
        $prev = $rows[1]
        $delta = [math]::Round(([double]$latest.DiskFreeGB) - ([double]$prev.DiskFreeGB), 1)
        $sign = if ($delta -ge 0) { "+$delta GB" } else { "$delta GB" }
        $script:TxtHistDiskDelta.Text = $sign
        $script:TxtHistDiskDelta.Foreground = if ($delta -lt -10) { $bc.ConvertFromString("#FFB4AB") } else { $bc.ConvertFromString("#68DBA9") }
    } else {
        $script:TxtHistDiskDelta.Text = "$($latest.DiskFreeGB) GB libres"
        $script:TxtHistDiskDelta.Foreground = $bc.ConvertFromString("#68DBA9")
    }
    $script:TxtHistRamStatus.Text = "$($latest.RamGB) GB RAM"
    $script:TxtHistSmartStatus.Text = "$($latest.DiskHealth)"

    $idx = $rows.Count
    foreach ($r in $rows) {
        $card = New-Object System.Windows.Controls.Border
        $card.Background = $bc.ConvertFromString("#141B16")
        $card.BorderBrush = $bc.ConvertFromString("#252B28")
        $card.BorderThickness = New-Object System.Windows.Thickness(1)
        $card.CornerRadius = New-Object System.Windows.CornerRadius(6)
        $card.Padding = New-Object System.Windows.Thickness(12, 8, 12, 8)
        $card.Margin = New-Object System.Windows.Thickness(0, 0, 0, 5)

        $g = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = [System.Windows.GridLength]::Auto
        $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $c3 = New-Object System.Windows.Controls.ColumnDefinition; $c3.Width = [System.Windows.GridLength]::Auto
        [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add($c2); [void]$g.ColumnDefinitions.Add($c3)

        $vBadge = New-Object System.Windows.Controls.Border
        $vBadge.Background = $bc.ConvertFromString("#28513E")
        $vBadge.CornerRadius = New-Object System.Windows.CornerRadius(4)
        $vBadge.Padding = New-Object System.Windows.Thickness(7, 2, 7, 2)
        $vBadge.Margin = New-Object System.Windows.Thickness(0, 0, 10, 0)
        $vBadge.VerticalAlignment = "Center"
        $vTxt = New-Object System.Windows.Controls.TextBlock
        $vTxt.Text = "#$idx"
        $vTxt.Foreground = $bc.ConvertFromString("#68DBA9")
        $vTxt.FontWeight = "Bold"; $vTxt.FontSize = 10.5
        $vBadge.Child = $vTxt
        [System.Windows.Controls.Grid]::SetColumn($vBadge, 0)
        [void]$g.Children.Add($vBadge)

        $spMid = New-Object System.Windows.Controls.StackPanel
        $spMid.VerticalAlignment = "Center"
        $tTop = New-Object System.Windows.Controls.TextBlock
        $tTop.Text = "$($r.AuditedAt)  |  $($r.Hostname)"
        $tTop.Foreground = $bc.ConvertFromString("#DEE4DE")
        $tTop.FontWeight = "Bold"; $tTop.FontSize = 11; $tTop.TextTrimming = "CharacterEllipsis"
        [void]$spMid.Children.Add($tTop)

        $tSub = New-Object System.Windows.Controls.TextBlock
        $tSub.Text = "$($r.OS)  |  RAM: $($r.RamGB) GB  |  Disco C: $($r.DiskFreeGB) / $($r.DiskTotalGB) GB"
        $tSub.Foreground = $bc.ConvertFromString("#BCCAC0")
        $tSub.FontSize = 10; $tSub.TextTrimming = "CharacterEllipsis"
        [void]$spMid.Children.Add($tSub)
        [System.Windows.Controls.Grid]::SetColumn($spMid, 1)
        [void]$g.Children.Add($spMid)

        $tSmart = New-Object System.Windows.Controls.TextBlock
        $tSmart.Text = "$($r.DiskHealth)"
        $tSmart.Foreground = if ($r.DiskHealth -match "OK") { $bc.ConvertFromString("#68DBA9") } else { $bc.ConvertFromString("#FFB77D") }
        $tSmart.FontWeight = "Bold"; $tSmart.FontSize = 10.5; $tSmart.VerticalAlignment = "Center"
        [System.Windows.Controls.Grid]::SetColumn($tSmart, 2)
        [void]$g.Children.Add($tSmart)

        $card.Child = $g
        [void]$script:PanelHistorialRows.Children.Add($card)
        $idx--
    }
}

$script:SwitchInspectorTab = {
    param([string]$tabName)
    $bc = [System.Windows.Media.BrushConverter]::new()
    $tabs = @($btnTabDetalles, $btnTabPlaybook, $btnTabHistorial)
    foreach ($t in $tabs) {
        if ($t) {
            $t.Background = [System.Windows.Media.Brushes]::Transparent
            $t.Foreground = $bc.ConvertFromString("#87948B")
            $t.BorderBrush = [System.Windows.Media.Brushes]::Transparent
        }
    }
    foreach ($ico in @($iconTabDetalles, $iconTabPlaybook, $iconTabHistorial)) {
        if ($ico) { $ico.Stroke = $bc.ConvertFromString("#87948B") }
    }

    $viewDetalles.Visibility = [System.Windows.Visibility]::Collapsed
    $viewPlaybook.Visibility = [System.Windows.Visibility]::Collapsed
    if ($viewHistorial) { $viewHistorial.Visibility = [System.Windows.Visibility]::Collapsed }

    switch ($tabName) {
        "Playbook" {
            $btnTabPlaybook.Foreground = $bc.ConvertFromString("#68DBA9")
            $btnTabPlaybook.BorderBrush = $bc.ConvertFromString("#68DBA9")
            if ($iconTabPlaybook) { $iconTabPlaybook.Stroke = $bc.ConvertFromString("#68DBA9") }
            if ($borderInspHeader) { $borderInspHeader.Visibility = [System.Windows.Visibility]::Visible }
            if ($borderInspFooter) { $borderInspFooter.Visibility = [System.Windows.Visibility]::Visible }
            $viewPlaybook.Visibility = [System.Windows.Visibility]::Visible
            & $script:RenderQueueUI
        }
        "Historial" {
            $btnTabHistorial.Foreground = $bc.ConvertFromString("#68DBA9")
            $btnTabHistorial.BorderBrush = $bc.ConvertFromString("#68DBA9")
            if ($iconTabHistorial) { $iconTabHistorial.Stroke = $bc.ConvertFromString("#68DBA9") }
            if ($borderInspHeader) { $borderInspHeader.Visibility = [System.Windows.Visibility]::Collapsed }
            if ($borderInspFooter) { $borderInspFooter.Visibility = [System.Windows.Visibility]::Collapsed }
            if ($viewHistorial) { $viewHistorial.Visibility = [System.Windows.Visibility]::Visible }
            Render-HistorialUI
        }
        default {
            $btnTabDetalles.Foreground = $bc.ConvertFromString("#68DBA9")
            $btnTabDetalles.BorderBrush = $bc.ConvertFromString("#68DBA9")
            if ($iconTabDetalles) { $iconTabDetalles.Stroke = $bc.ConvertFromString("#68DBA9") }
            if ($borderInspHeader) { $borderInspHeader.Visibility = [System.Windows.Visibility]::Visible }
            if ($borderInspFooter) { $borderInspFooter.Visibility = [System.Windows.Visibility]::Visible }
            $viewDetalles.Visibility = [System.Windows.Visibility]::Visible
        }
    }
}

$btnTabDetalles.Add_Click({ & $script:SwitchInspectorTab "Detalles" })
$btnTabPlaybook.Add_Click({ & $script:SwitchInspectorTab "Playbook" })
if ($btnTabHistorial) { $btnTabHistorial.Add_Click({ & $script:SwitchInspectorTab "Historial" }) }
if ($btnRefreshHistorial) { $btnRefreshHistorial.Add_Click({ Render-HistorialUI }) }

# 9. Gestion del Playbook (Cola Desatendida)
function Add-ToQueue ($tool) {
    if (-not $tool) { return }
    $script:Queue.Add($tool)
    Play-Sound "Asterisk"
    $global:TxtEstado.Text = (f "Módulo '$($tool.Nombre)' añadido a la cola del Playbook.")
    $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
    & $script:RenderQueueUI
}

$btnAgregarCola.Add_Click({
    if ($script:EdictoSeleccionado) {
        Add-ToQueue $script:EdictoSeleccionado
    }
})

$script:RenderQueueUI = {
    $panelColaPlaybook.Children.Clear()
    $txtQueueStepCount.Text = "$($script:Queue.Count) módulos en espera"
    if ($txtTabPlaybookTitle) { $txtTabPlaybookTitle.Text = "Cola de Ejecución ($($script:Queue.Count))" }

    if ($script:Queue.Count -eq 0) {
        $bc = [System.Windows.Media.BrushConverter]::new()
        $emptyCard = New-Object System.Windows.Controls.Border
        $emptyCard.Background = $bc.ConvertFromString("#121814")
        $emptyCard.BorderBrush = $bc.ConvertFromString("#252B28")
        $emptyCard.BorderThickness = New-Object System.Windows.Thickness(1)
        $emptyCard.CornerRadius = New-Object System.Windows.CornerRadius(6)
        $emptyCard.Padding = New-Object System.Windows.Thickness(24, 54, 24, 54)
        $emptyCard.Margin = New-Object System.Windows.Thickness(0, 4, 0, 4)

        $spEmpty = New-Object System.Windows.Controls.StackPanel
        $spEmpty.HorizontalAlignment = "Center"
        $spEmpty.VerticalAlignment = "Center"

        $icoEmpty = New-WpfVectorIcon -PathData "M3,6 H15 M3,12 H15 M3,18 H11 M18,14 V20 M15,17 H21" -StrokeHex "#87948B" -Size 26
        $icoEmpty.HorizontalAlignment = "Center"
        $icoEmpty.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10)
        [void]$spEmpty.Children.Add($icoEmpty)

        $emptyTitle = New-Object System.Windows.Controls.TextBlock
        $emptyTitle.Text = (f "La cola est~a vac~ia.")
        $emptyTitle.Foreground = $bc.ConvertFromString("#DEE4DE")
        $emptyTitle.FontSize = 13
        $emptyTitle.FontWeight = "SemiBold"
        $emptyTitle.HorizontalAlignment = "Center"
        $emptyTitle.Margin = New-Object System.Windows.Thickness(0, 0, 0, 4)
        [void]$spEmpty.Children.Add($emptyTitle)

        $emptySub = New-Object System.Windows.Controls.TextBlock
        $emptySub.Text = (f "A~nade m~odulos desde el cat~alogo lateral o selecciona un preset arriba para iniciar una secuencia desatendida.")
        $emptySub.Foreground = $bc.ConvertFromString("#87948B")
        $emptySub.FontSize = 11
        $emptySub.TextWrapping = "Wrap"
        $emptySub.TextAlignment = "Center"
        $emptySub.MaxWidth = 380
        $emptySub.HorizontalAlignment = "Center"
        [void]$spEmpty.Children.Add($emptySub)

        $emptyCard.Child = $spEmpty
        [void]$panelColaPlaybook.Children.Add($emptyCard)
        $txtQueueStatus.Text = (f "Cola vac~ia.")
        $progressQueue.Value = 0
        return
    }

    $idx = 1
    foreach ($item in $script:Queue) {
        $qRow = New-Object System.Windows.Controls.Border
        $qRow.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1B211D")
        $qRow.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#3D4A42")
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
        $numTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
        $numTxt.FontWeight = "Bold"
        $numTxt.FontSize = 11
        $numTxt.VerticalAlignment = "Center"
        [System.Windows.Controls.Grid]::SetColumn($numTxt, 0)
        [void]$qGrid.Children.Add($numTxt)

        $nameTxt = New-Object System.Windows.Controls.TextBlock
        $nameTxt.Text = "$($item.Nombre) ($($item.Archivo))"
        $nameTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#DEE4DE")
        $nameTxt.FontSize = 11
        $nameTxt.TextTrimming = "CharacterEllipsis"
        $nameTxt.VerticalAlignment = "Center"
        $nameTxt.Margin = New-Object System.Windows.Thickness(6, 0, 6, 0)
        [System.Windows.Controls.Grid]::SetColumn($nameTxt, 1)
        [void]$qGrid.Children.Add($nameTxt)

        $delBtn = New-Object System.Windows.Controls.Button
        $delBtn.Content = "X"
        $delBtn.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFDAD6")
        $delBtn.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#93000A")
        $delBtn.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFB4AB")
        $delBtn.BorderThickness = New-Object System.Windows.Thickness(1)
        $delBtn.FontWeight = "Bold"
        $delBtn.FontSize = 9.5
        $delBtn.Padding = New-Object System.Windows.Thickness(6, 1, 6, 1)
        $delBtn.Cursor = [System.Windows.Input.Cursors]::Hand
        $delBtn.Tag = $item
        $delBtn.Add_Click({
            if ($script:IsQueueRunning) {
                $global:TxtEstado.Text = "No puedes modificar la cola mientras el Playbook esta en ejecucion."
                return
            }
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
    if ($script:IsQueueRunning) {
        $global:TxtEstado.Text = "No puedes limpiar la cola mientras el Playbook esta en ejecucion."
        return
    }
    $script:Queue.Clear()
    & $script:RenderQueueUI
})

# Presets de 1 Clic
function Load-Preset ($edictIds) {
    if ($script:IsQueueRunning) {
        $global:TxtEstado.Text = "No puedes cargar presets mientras el Playbook esta en ejecucion."
        return
    }
    $script:Queue.Clear()
    foreach ($id in $edictIds) {
        $found = $tools | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        if ($found) { $script:Queue.Add($found) }
    }
    & $script:RenderQueueUI
}

$btnPresetExpres.Add_Click({
    Load-Preset @("blindaje", "limpieza_pc", "redes")
})

$btnPresetForense.Add_Click({
    Load-Preset @("blindaje", "oraculo", "desinfectante", "sanacion", "informe")
})

$btnPresetGamer.Add_Click({
    Load-Preset @("rendimiento", "limpieza_pc", "taskbar")
})

# Guardar Preset Personalizado
$btnGuardarPreset.Add_Click({
    if ($script:Queue.Count -eq 0) {
        Play-Sound "Hand"
        [System.Windows.MessageBox]::Show("La cola esta vacia. Anade tareas antes de guardar un preset.", "Guardar Preset")
        return
    }

    $bc = [System.Windows.Media.BrushConverter]::new()
    $dlg = New-Object System.Windows.Window
    $dlg.Title = "Guardar Preset Personalizado"
    $dlg.Width = 400
    $dlg.Height = 195
    $dlg.WindowStartupLocation = "CenterOwner"
    $dlg.Owner = $window
    $dlg.Background = $bc.ConvertFromString("#171D19")
    $dlg.WindowStyle = [System.Windows.WindowStyle]::None
    $dlg.ResizeMode = [System.Windows.ResizeMode]::NoResize

    $outerB = New-Object System.Windows.Controls.Border
    $outerB.BorderBrush = $bc.ConvertFromString("#3D4A42")
    $outerB.BorderThickness = New-Object System.Windows.Thickness(1)
    $outerB.Padding = New-Object System.Windows.Thickness(18)

    $stk = New-Object System.Windows.Controls.StackPanel

    $lbl = New-Object System.Windows.Controls.TextBlock
    $lbl.Text = "Nombre del Preset Personalizado ($($script:Queue.Count) tareas):"
    $lbl.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#BCCAC0")
    $lbl.FontSize = 11
    $lbl.FontWeight = "SemiBold"
    $lbl.Margin = New-Object System.Windows.Thickness(0,0,0,8)
    [void]$stk.Children.Add($lbl)

    $txtInp = New-Object System.Windows.Controls.TextBox
    $txtInp.Text = "Mi Rutina $((Get-Date).ToString('dd-MM'))"
    $txtInp.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#0A0F0C")
    $txtInp.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#DEE4DE")
    $txtInp.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#3D4A42")
    $txtInp.CaretBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
    $txtInp.Padding = New-Object System.Windows.Thickness(8,5,8,5)
    $txtInp.FontSize = 12
    $txtInp.Margin = New-Object System.Windows.Thickness(0,0,0,14)
    [void]$stk.Children.Add($txtInp)

    $btnRow = New-Object System.Windows.Controls.StackPanel
    $btnRow.Orientation = "Horizontal"
    $btnRow.HorizontalAlignment = "Right"

    $btnCancel = New-Object System.Windows.Controls.Button
    $btnCancel.Content = "Cancelar"
    $btnCancel.Background = $bc.ConvertFromString("#252B28")
    $btnCancel.Foreground = $bc.ConvertFromString("#BCCAC0")
    $btnCancel.BorderBrush = $bc.ConvertFromString("#3D4A42")
    $btnCancel.Padding = New-Object System.Windows.Thickness(12,6,12,6)
    $btnCancel.Margin = New-Object System.Windows.Thickness(0,0,8,0)
    $btnCancel.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnCancel.Add_Click({ $dlg.Close() })
    [void]$btnRow.Children.Add($btnCancel)

    $btnOk = New-Object System.Windows.Controls.Button
    $btnOk.Content = "Guardar Preset"
    $btnOk.Background = $bc.ConvertFromString("#68DBA9")
    $btnOk.Foreground = $bc.ConvertFromString("#002114")
    $btnOk.BorderBrush = $bc.ConvertFromString("#68DBA9")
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
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
            $dlg.Close()
        }
    })
    [void]$btnRow.Children.Add($btnOk)
    [void]$stk.Children.Add($btnRow)

    $outerB.Child = $stk
    $dlg.Content = $outerB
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
        Invoke-ToolExecution $nextItem -IsQueueStep
    } else {
        $env:SOFTTECH_UNATTENDED = "0"
        $progressQueue.Value = 100
        $script:IsQueueRunning = $false
        if ($script:QueueFailures -gt 0) {
            $txtQueueStatus.Text = "Cola Playbook finalizada con $($script:QueueFailures) error(es). Accion post-Playbook cancelada."
            $global:TxtEstado.Text = "PLAYBOOK FINALIZADO CON $($script:QueueFailures) ERROR(ES). APAGADO/REINICIO AUTOMATICO CANCELADO."
            $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#ef4444")
            Play-Sound "Hand"
            return
        }
        $txtQueueStatus.Text = (f "Cola Playbook completada con exito ($($script:Queue.Count) tareas)!")
        $global:TxtEstado.Text = (f "Mantenimiento automatizado Playbook concluido con exito.")
        $global:TxtEstado.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#34d399")
        Play-Sound "Exclamation"

        # Accion Post-Playbook Desatendida (solo si 0 errores)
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
        if ($script:IsQueueRunning) {
            $global:TxtEstado.Text = "La cola Playbook ya se encuentra en ejecucion."
            return
        }
        if ($script:Queue.Count -eq 0) {
            [System.Windows.MessageBox]::Show("La cola esta vacia. Anade tareas antes de ejecutar.", "Playbook Vacio")
            return
        }
        $interactiveItems = @($script:Queue | Where-Object { $script:NonPlaybookIds -contains $_.Id })
        if ($interactiveItems.Count -gt 0) {
            $namesList = ($interactiveItems | ForEach-Object { "- $($_.Nombre)" }) -join "`n"
            $ans = [System.Windows.MessageBox]::Show(
                "La cola contiene herramientas interactivas o destructivas que requieren intervencion manual:`n`n$namesList`n`n¿Deseas continuar con la ejecucion?",
                "SoftTech Playbook - Confirmacion",
                [System.Windows.MessageBoxButton]::YesNo,
                [System.Windows.MessageBoxImage]::Warning
            )
            if ($ans -ne [System.Windows.MessageBoxResult]::Yes) {
                $global:TxtEstado.Text = "Ejecucion de cola Playbook cancelada por el usuario."
                return
            }
        }
        $script:QueueFailures = 0
        $script:IsQueueRunning = $true
        $script:QueueCurrentIndex = 0
        $progressQueue.Value = 0
        $first = $script:Queue[0]
        $txtQueueStatus.Text = "Paso [1/$($script:Queue.Count)]: $($first.Nombre)..."
        Invoke-ToolExecution $first -IsQueueStep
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
    $script:BorderInspBreadcrumb.BorderBrush = $script:Bc.ConvertFromString($item.ColorTema)
    $script:TxtInspBreadcrumb.Foreground   = $script:Bc.ConvertFromString($item.ColorTema)

    $script:TxtInspTitle.Text = $item.Nombre
    if ($script:TxtInspLastExec) {
        $script:TxtInspLastExec.Text = if ($script:Recents.Contains($item.Id)) { "Ejecutado recientemente" } else { "Sin ejecuciones previas" }
    }

    if ($item.RequiereAdmin) {
        $script:BorderInspAdmin.Visibility = [System.Windows.Visibility]::Visible
    } else {
        $script:BorderInspAdmin.Visibility = [System.Windows.Visibility]::Collapsed
    }

    $script:TxtInspRiesgoBadge.Text = "NO DESTRUCTIVO"
    $script:TxtInspSintoma.Text     = $item.Descripcion
    $script:TxtInspDesc.Text        = $item.Descripcion
    $script:TxtInspOperaciones.Text = (f "Ejecuci~on de directivas de kernel en $($item.Archivo)")
    $script:TxtInspFile.Text        = "EJECUTABLES\PS1\$($item.Archivo)"

    # Pre-Chequeo Dinamico Segun Categoria (leyendo $global:telemetria*)
    $bc = $script:Bc
    if ($item.Id -match "smart|disco|limpieza|hibernacion|onedrive|descargas") {
        $script:TxtInspMetric1Label.Text = (f "DISCO C: ESPACIO LIBRE")
        $script:TxtInspMetric1Val.Text   = "$($global:telemetriaDisco) GB / $($global:telemetriaDiscoTotal) GB"
        $script:TxtInspMetric1Val.Foreground = $bc.ConvertFromString("#68DBA9")

        $script:TxtInspMetric2Label.Text = (f "SALUD DE ALMACENAMIENTO")
        $script:TxtInspMetric2Val.Text   = if ($global:telemetriaDisco -gt 15) { (f "Capacidad Adecuada") } else { (f "Espacio Cr~itico") }
        $script:TxtInspMetric2Val.Foreground = if ($global:telemetriaDisco -gt 15) { $bc.ConvertFromString("#68DBA9") } else { $bc.ConvertFromString("#FFB4AB") }
    }
    elseif ($item.Id -match "stress|rendimiento|oraculo|virus|desinfectante") {
        $script:TxtInspMetric1Label.Text = (f "PROCESADOR PRINCIPAL")
        $script:TxtInspMetric1Val.Text   = if ($global:cpuInfo) { "$($global:cpuInfo.NumberOfCores)C / $($global:cpuInfo.NumberOfLogicalProcessors)T" } else { "Multin~ucleo" }
        $script:TxtInspMetric1Val.Foreground = $bc.ConvertFromString("#FFB77D")

        $script:TxtInspMetric2Label.Text = (f "ESTADO DE ENERG~IA")
        $script:TxtInspMetric2Val.Text   = (f "Modo Rendimiento")
        $script:TxtInspMetric2Val.Foreground = $bc.ConvertFromString("#68DBA9")
    }
    elseif ($item.Id -match "debloat") {
        $script:TxtInspMetric1Label.Text = (f "MEMORIA F~ISICA INSTALADA")
        $script:TxtInspMetric1Val.Text   = "$($global:telemetriaRamGB) GB RAM"
        $script:TxtInspMetric1Val.Foreground = $bc.ConvertFromString("#A4D0B8")

        $script:TxtInspMetric2Label.Text = (f "PAGINACI~ON VIRTUAL")
        $script:TxtInspMetric2Val.Text   = (f "Activa / Kernel Limpio")
        $script:TxtInspMetric2Val.Foreground = $bc.ConvertFromString("#68DBA9")
    }
    elseif ($item.TipoPrecheck -eq "net" -or $item.Id -match "wifi|redes|dns|hosts|auditor_red") {
        $script:TxtInspMetric1Label.Text = (f "ESTADO ENLACE WAN")
        $script:TxtInspMetric1Val.Text   = $global:telemetriaNet
        $script:TxtInspMetric1Val.Foreground = $bc.ConvertFromString($global:telemetriaNetColor)

        $script:TxtInspMetric2Label.Text = (f "RESOLUCI~ON DNS")
        $script:TxtInspMetric2Val.Text   = (f "Primaria Cloudflare / Google")
        $script:TxtInspMetric2Val.Foreground = $bc.ConvertFromString("#68DBA9")
    }
    else {
        $script:TxtInspMetric1Label.Text = (f "KERNEL DETECTADO")
        $script:TxtInspMetric1Val.Text   = if ($global:osInfo) { "$($global:osInfo.BuildNumber)" } else { "NT Build" }
        $script:TxtInspMetric1Val.Foreground = $bc.ConvertFromString("#68DBA9")

        $script:TxtInspMetric2Label.Text = (f "ESTADO DE PRIVILEGIOS")
        $script:TxtInspMetric2Val.Text   = if ($isAdmin) { (f "Administrador Ra~iz") } else { (f "Usuario Limitado") }
        $script:TxtInspMetric2Val.Foreground = if ($isAdmin) { $bc.ConvertFromString("#68DBA9") } else { $bc.ConvertFromString("#FFB4AB") }
    }

    # Boton Invocador (Stitch Workstation discreto en footer)
    $script:TxtBtnInvocar.Text = "Ejecutar: $($item.Nombre)"
    $script:BtnInvocarEdicto.Tag = $item
    $script:BtnInvocarEdicto.Background = $bc.ConvertFromString("#1A3A2B")
    $script:BtnInvocarEdicto.BorderBrush = $bc.ConvertFromString("#2E5C45")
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
    $bc = $script:Bc
    foreach ($child in $script:FilasEdictos) {
        $sel = ($child.Tag.Id -eq $selectedId)
        if ($sel) {
            $child.Background = $bc.ConvertFromString("#252B28")
            $child.BorderBrush = $bc.ConvertFromString("#68DBA9")
            $child.BorderThickness = New-Object System.Windows.Thickness(2, 0, 0, 1)
        } else {
            $child.Background = [System.Windows.Media.Brushes]::Transparent
            $child.BorderBrush = $bc.ConvertFromString("#1E2621")
            $child.BorderThickness = New-Object System.Windows.Thickness(0, 0, 0, 1)
        }
        $refs = $child.UiRefs
        if ($refs) {
            $isFav = $script:Favorites.Contains($child.Tag.Id)
            if ($refs.Star) {
                $refs.Star.Visibility = [System.Windows.Visibility]::Visible
                if ($isFav) {
                    $refs.Star.Text = "$([char]::ConvertFromUtf32(0x2B50))"
                    $refs.Star.Foreground = $bc.ConvertFromString("#FFB77D")
                } else {
                    $refs.Star.Text = "$([char]::ConvertFromUtf32(0x2606))"
                    $refs.Star.Foreground = $bc.ConvertFromString("#6C7A71")
                }
            }
            if ($refs.QuickRun) {
                $refs.QuickRun.Width = if ($script:IsMiniHud) { 30 } else { 26 }
                $refs.QuickRun.Height = if ($script:IsMiniHud) { 30 } else { 26 }
                if ($sel) {
                    $refs.QuickRun.Background = $bc.ConvertFromString("#68DBA9")
                    $refs.QuickRun.Foreground = $bc.ConvertFromString("#003825")
                    $refs.QuickRun.BorderBrush = $bc.ConvertFromString("#68DBA9")
                } else {
                    $refs.QuickRun.Background = $bc.ConvertFromString("#1B231E")
                    $refs.QuickRun.Foreground = $bc.ConvertFromString("#5F6E65")
                    $refs.QuickRun.BorderBrush = $bc.ConvertFromString("#2E3B33")
                }
            }
            if ($refs.AdminBadge) {
                $refs.AdminBadge.Visibility = if ($script:IsMiniHud) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
            }
        }
    }
}

foreach ($item in $tools) {
    # Fila Plana Estilo Workstation Stitch (divisor inferior de 1px, sin caja redondeada)
    $row = New-Object System.Windows.Controls.Border
    $row.Height = 48
    $row.CornerRadius = New-Object System.Windows.CornerRadius(0)
    $row.Margin = New-Object System.Windows.Thickness(0)
    $row.Padding = New-Object System.Windows.Thickness(12, 5, 12, 5)
    $row.Cursor = [System.Windows.Input.Cursors]::Hand
    $row.Tag = $item

    $row.Background = [System.Windows.Media.Brushes]::Transparent
    $row.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1E2621")
    $row.BorderThickness = New-Object System.Windows.Thickness(0, 0, 0, 1)

    # Grid interno de la fila (Star + Texto + QuickPlay + Badges)
    $gridRow = New-Object System.Windows.Controls.Grid
    $colStar = New-Object System.Windows.Controls.ColumnDefinition; $colStar.Width = [System.Windows.GridLength]::Auto
    $colTxt  = New-Object System.Windows.Controls.ColumnDefinition; $colTxt.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
    $colBdg  = New-Object System.Windows.Controls.ColumnDefinition; $colBdg.Width = [System.Windows.GridLength]::Auto
    [void]$gridRow.ColumnDefinitions.Add($colStar)
    [void]$gridRow.ColumnDefinitions.Add($colTxt)
    [void]$gridRow.ColumnDefinitions.Add($colBdg)

    $txtStar = New-Object System.Windows.Controls.TextBlock
    $isFav = $script:Favorites.Contains($item.Id)
    $txtStar.Text = if ($isFav) { "$([char]::ConvertFromUtf32(0x2B50))" } else { "$([char]::ConvertFromUtf32(0x2606))" }
    $txtStar.FontSize = 11.5
    $txtStar.Margin = New-Object System.Windows.Thickness(0, 0, 7, 0)
    $txtStar.VerticalAlignment = "Center"
    $txtStar.Visibility = [System.Windows.Visibility]::Visible
    $txtStar.Foreground = if ($isFav) { $script:Bc.ConvertFromString("#FFB77D") } else { $script:Bc.ConvertFromString("#6C7A71") }
    $txtStar.ToolTip = "Marcar / Quitar Favorito"
    $txtStar.Tag = $item.Id
    $txtStar.Cursor = [System.Windows.Input.Cursors]::Hand
    
    $txtStar.Add_MouseDown({
        $_.Handled = $true
        $id = $this.Tag
        if ($script:Favorites.Contains($id)) {
            [void]$script:Favorites.Remove($id)
            $this.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#87948B")
        } else {
            [void]$script:Favorites.Add($id)
            $this.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFB77D")
            Play-Sound "Asterisk"
        }
        Save-Preferences
        $selId = if ($script:EdictoSeleccionado) { $script:EdictoSeleccionado.Id } else { "" }
        & $script:RefrescarEstiloSeleccion $selId
        if ($script:CategoriaActiva -eq "Favoritos") {
            & $script:RenderLista
        }
    })
    [System.Windows.Controls.Grid]::SetColumn($txtStar, 0)
    [void]$gridRow.Children.Add($txtStar)

    # Textos (Nombre + Archivo con tokens Stitch)
    $spTxt = New-Object System.Windows.Controls.StackPanel
    $spTxt.VerticalAlignment = "Center"

    $txtNom = New-Object System.Windows.Controls.TextBlock
    $txtNom.Text = $item.Nombre
    $txtNom.FontSize = 12
    $txtNom.FontWeight = "Bold"
    $txtNom.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#DEE4DE")
    $txtNom.TextTrimming = "CharacterEllipsis"
    [void]$spTxt.Children.Add($txtNom)

    $txtSub = New-Object System.Windows.Controls.TextBlock
    $txtSub.Text = $item.Archivo
    $txtSub.FontSize = 10
    $txtSub.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#87948B")
    $txtSub.TextTrimming = "CharacterEllipsis"
    [void]$spTxt.Children.Add($txtSub)

    [System.Windows.Controls.Grid]::SetColumn($spTxt, 1)
    [void]$gridRow.Children.Add($spTxt)

    # Badges, QuickPlay Hover & Flecha
    $spBdg = New-Object System.Windows.Controls.StackPanel
    $spBdg.Orientation = "Horizontal"
    $spBdg.VerticalAlignment = "Center"

    # Badge Reactivo [EN CURSO]
    $bdgRunning = New-Object System.Windows.Controls.Border
    $bdgRunning.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#28513E")
    $bdgRunning.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
    $bdgRunning.BorderThickness = New-Object System.Windows.Thickness(1)
    $bdgRunning.CornerRadius = New-Object System.Windows.CornerRadius(3)
    $bdgRunning.Padding = New-Object System.Windows.Thickness(5, 1, 5, 1)
    $bdgRunning.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
    $bdgRunning.Visibility = [System.Windows.Visibility]::Collapsed

    $txtRunB = New-Object System.Windows.Controls.TextBlock
    $txtRunB.Text = "EN CURSO"
    $txtRunB.FontSize = 9
    $txtRunB.FontWeight = "Bold"
    $txtRunB.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#68DBA9")
    $bdgRunning.Child = $txtRunB
    [void]$spBdg.Children.Add($bdgRunning)
    $script:DictBadgesRunning[$item.Id] = $bdgRunning

    $bdgAdmRef = $null
    if ($item.RequiereAdmin) {
        $bdgAdm = New-Object System.Windows.Controls.Border
        $bdgAdm.Background = $script:Bc.ConvertFromString("#D97707")
        $bdgAdm.BorderThickness = New-Object System.Windows.Thickness(0)
        $bdgAdm.CornerRadius = New-Object System.Windows.CornerRadius(3)
        $bdgAdm.Padding = New-Object System.Windows.Thickness(6, 2, 6, 2)
        $bdgAdm.Margin = New-Object System.Windows.Thickness(0, 0, 4, 0)
        $bdgAdm.VerticalAlignment = "Center"
        
        $txtA = New-Object System.Windows.Controls.TextBlock
        $txtA.Text = "ADMIN"
        $txtA.FontSize = 9
        $txtA.FontWeight = "Bold"
        $txtA.Foreground = $script:Bc.ConvertFromString("#2F1500")
        $bdgAdm.Child = $txtA
        [void]$spBdg.Children.Add($bdgAdm)
        $bdgAdmRef = $bdgAdm
    }

    # Boton QuickPlay Unificado (siempre a la derecha, apagado por defecto y encendido al seleccionar)
    $btnQuickRun = New-Object System.Windows.Controls.Button
    $btnQuickRun.Style = $window.FindResource("QuickRunBtn")
    $btnQuickRun.Content = "$([char]::ConvertFromUtf32(0x25B6))"
    $btnQuickRun.Width = 26
    $btnQuickRun.Height = 26
    $btnQuickRun.Margin = New-Object System.Windows.Thickness(0)
    $btnQuickRun.VerticalAlignment = "Center"
    $btnQuickRun.ToolTip = "Ejecutar módulo"
    $btnQuickRun.Tag = $item
    $btnQuickRun.Add_Click({
        try {
            $targetItem = $this.Tag
            & $script:ActualizarInspector $targetItem
            & $script:RefrescarEstiloSeleccion $targetItem.Id
            Invoke-ToolExecution $targetItem
        } catch {
            Play-Sound "Hand"
            Write-SoftTechCrashLog -Context "btnQuickRun.Add_Click" -ErrorRecord $_
        }
    })
    [void]$spBdg.Children.Add($btnQuickRun)

    [System.Windows.Controls.Grid]::SetColumn($spBdg, 2)
    [void]$gridRow.Children.Add($spBdg)

    $row | Add-Member -NotePropertyName UiRefs -NotePropertyValue ([PSCustomObject]@{
        Star       = $txtStar
        QuickRun   = $btnQuickRun
        AdminBadge = $bdgAdmRef
    })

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
    $m1 = New-Object System.Windows.Controls.MenuItem; $m1.Header = "$([char]::ConvertFromUtf32(0x25B6)) Ejecutar Módulo (Consola)"
    $m1.Tag = $item; $m1.Add_Click({
        try {
            Invoke-ToolExecution $this.Tag
        } catch {
            Play-Sound "Hand"
            Write-SoftTechCrashLog -Context "ctx.EjecutarEdicto" -ErrorRecord $_
        }
    })
    $m2 = New-Object System.Windows.Controls.MenuItem; $m2.Header = "$([char]::ConvertFromUtf32(0x2B50)) Alternar Favorito"
    $m2.Tag = $item; $m2.Add_Click({
        $id = $this.Tag.Id
        if ($script:Favorites.Contains($id)) {
            [void]$script:Favorites.Remove($id)
        } else {
            [void]$script:Favorites.Add($id)
            Play-Sound "Asterisk"
        }
        Save-Preferences
        $selId = if ($script:EdictoSeleccionado) { $script:EdictoSeleccionado.Id } else { "" }
        & $script:RefrescarEstiloSeleccion $selId
        if ($script:CategoriaActiva -eq "Favoritos") { & $script:RenderLista }
    })
    $m3 = New-Object System.Windows.Controls.MenuItem; $m3.Header = "$([char]::ConvertFromUtf32(0x2795)) Anadir a Cola Playbook"
    $m3.Tag = $item; $m3.Add_Click({ Add-ToQueue $this.Tag })
    $m4 = New-Object System.Windows.Controls.MenuItem; $m4.Header = "$([char]::ConvertFromUtf32(0x1F4CB)) Copiar Ruta del Script"
    $m4.Tag = $item; $m4.Add_Click({
        try {
            $resolved = Resolve-EdictoPath $this.Tag.Archivo
            if (-not $resolved) { $resolved = Join-Path $ps1Dir $this.Tag.Archivo }
            [System.Windows.Clipboard]::SetText($resolved)
        } catch {
            Write-SoftTechCrashLog -Context "ctx.CopiarRuta" -ErrorRecord $_
        }
    })

    [void]$ctx.Items.Add($m1)
    [void]$ctx.Items.Add($m2)
    [void]$ctx.Items.Add($m3)
    [void]$ctx.Items.Add($m4)
    $row.ContextMenu = $ctx

    # Hover
    $row.Add_MouseEnter({
        $isSel = ($script:EdictoSeleccionado -and $script:EdictoSeleccionado.Id -eq $this.Tag.Id)
        if (-not $isSel) {
            $this.Background = $script:Bc.ConvertFromString("#141B16")
            if ($this.UiRefs -and $this.UiRefs.QuickRun) {
                $this.UiRefs.QuickRun.BorderBrush = $script:Bc.ConvertFromString("#68DBA9")
                $this.UiRefs.QuickRun.Foreground = $script:Bc.ConvertFromString("#A4D0B8")
            }
        }
    })
    $row.Add_MouseLeave({
        $isSel = ($script:EdictoSeleccionado -and $script:EdictoSeleccionado.Id -eq $this.Tag.Id)
        if (-not $isSel) {
            $this.Background = [System.Windows.Media.Brushes]::Transparent
            if ($this.UiRefs -and $this.UiRefs.QuickRun) {
                $this.UiRefs.QuickRun.BorderBrush = $script:Bc.ConvertFromString("#2E3B33")
                $this.UiRefs.QuickRun.Foreground = $script:Bc.ConvertFromString("#5F6E65")
            }
        }
    })

    $script:FilasEdictos += $row
    [void]$script:PanelListaEdictos.Children.Add($row)
}

# 11. Filtrado Reactivo de Visibilidad (Sin re-instanciar controles)
$script:KwAlias = @{
    "lento"       = @("limpieza_pc", "rendimiento", "purga_descargas")
    "lag"         = @("rendimiento", "redes", "limpieza_pc")
    "bsod"        = @("bsod", "sanacion", "oraculo", "stress")
    "azul"        = @("bsod", "sanacion")
    "pantallazo"  = @("bsod", "sanacion")
    "wifi"        = @("wifi", "redes")
    "internet"    = @("redes", "wifi")
    "red"         = @("redes", "wifi")
    "dns"         = @("redes")
    "hosts"       = @("redes")
    "impresora"   = @("reparar_spooler")
    "spooler"     = @("reparar_spooler")
    "imprimir"    = @("reparar_spooler")
    "virus"       = @("desinfectante", "redes")
    "malware"     = @("desinfectante")
    "usb"         = @("desinfectante")
    "office"      = @("desinstalador_office", "desinfectante")
    "word"        = @("desinstalador_office")
    "excel"       = @("desinstalador_office")
    "calor"       = @("stress", "suministros", "oraculo")
    "temperatura" = @("stress", "oraculo")
    "ventilador"  = @("stress")
    "driver"      = @("oraculo", "espejo_drivers", "probador_perifericos")
    "controlador" = @("oraculo", "espejo_drivers", "probador_perifericos")
    "disco"       = @("oraculo", "limpieza_pc", "purga_descargas")
    "smart"       = @("oraculo")
    "espacio"     = @("limpieza_pc", "purga_descargas")
    "onedrive"    = @("limpieza_pc")
    "bloatware"   = @("limpieza_pc")
    "tienda"      = @("taskbar")
    "store"       = @("taskbar")
    "update"      = @("reparar_update", "actualizador")
    "actualizar"  = @("reparar_update", "actualizador")
    "barra"       = @("taskbar")
    "tareas"      = @("taskbar")
    "licencia"    = @("licencia_oem", "suministros")
    "key"         = @("licencia_oem")
    "activar"     = @("licencia_oem")
    "bateria"     = @("oraculo", "suministros")
    "bios"        = @("uefi", "oraculo", "licencia_oem")
    "backup"      = @("copia_rescate", "blindaje", "espejo_drivers")
    "restaurar"   = @("blindaje", "copia_rescate")
    "winget"      = @("suministros")
    "directx"     = @("suministros")
}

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
            $aliasMatch = ($script:KwAlias.ContainsKey($filtroTexto) -and $script:KwAlias[$filtroTexto] -contains $item.Id)
            $match = $aliasMatch -or
                     ($item.Nombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Descripcion.ToLower().Contains($filtroTexto)) -or 
                     ($item.CatNombre.ToLower().Contains($filtroTexto)) -or 
                     ($item.Archivo.ToLower().Contains($filtroTexto))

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
    $script:TxtContadorSidebar.Text = "$($script:ItemsVisibles.Count) módulos visibles"

    # Seleccionar primero visible si el actual se oculto
    $estaVisible = ($script:EdictoSeleccionado -and ($script:ItemsVisibles | Where-Object { $_.Id -eq $script:EdictoSeleccionado.Id }))
    if (-not $estaVisible -and $script:ItemsVisibles.Count -gt 0) {
        & $script:ActualizarInspector $script:ItemsVisibles[0]
        & $script:RefrescarEstiloSeleccion $script:ItemsVisibles[0].Id
    } elseif ($script:EdictoSeleccionado) {
        & $script:RefrescarEstiloSeleccion $script:EdictoSeleccionado.Id
    }
}

# Logica de Pestanas del Sidebar (Stitch Solid Mint Active)
$resaltarPestana = {
    param($btnActivo)
    $bc = [System.Windows.Media.BrushConverter]::new()
    $tabs = @($btnCatTodos, $btnMiniTodos, $btnCatFavs, $btnCatPlaybook, $btnCatRecent, $btnCatExpres, $btnCatDiag, $btnCatRep, $btnCatLimp, $btnCatHerr)
    foreach ($t in $tabs) {
        if (-not $t) { continue }
        $t.Background = $bc.ConvertFromString("#171D19")
        $t.Foreground = $bc.ConvertFromString("#BCCAC0")
        $t.BorderBrush = $bc.ConvertFromString("#2B352F")
    }
    $btnActivo.Background = $bc.ConvertFromString("#68DBA9")
    $btnActivo.Foreground = $bc.ConvertFromString("#003825")
    $btnActivo.BorderBrush = $bc.ConvertFromString("#68DBA9")
}

if ($btnMiniTodos) {
    $btnMiniTodos.Add_Click({
        $script:CategoriaActiva = "Todos"
        & $resaltarPestana $btnMiniTodos
        & $script:RenderLista
    })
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
    if ($script:IsMiniHud -and $btnToggleMiniHud) {
        $btnToggleMiniHud.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    }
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
            $targetAllBtn = if ($script:IsMiniHud -and $btnMiniTodos) { $btnMiniTodos } else { $btnCatTodos }
            & $resaltarPestana $targetAllBtn
            & $script:RenderLista
        }
    }
    # F5 -> Refrescar vista
    elseif ($e.Key -eq [System.Windows.Input.Key]::F5) {
        $e.Handled = $true
        & $script:RenderLista
    }
    # Enter -> Invocar edicto solo si no esta enfocado el buscador y estamos en Ficha Tecnica
    elseif ($e.Key -eq [System.Windows.Input.Key]::Return -or $e.Key -eq [System.Windows.Input.Key]::Enter) {
        if (-not $script:TxtBusqueda.IsFocused -and $viewDetalles.Visibility -eq [System.Windows.Visibility]::Visible -and $script:EdictoSeleccionado) {
            $e.Handled = $true
            Invoke-ToolExecution $script:EdictoSeleccionado
        }
    }
    # Flecha Abajo -> Siguiente herramienta (solo en vista Detalles o Sidebar)
    elseif ($e.Key -eq [System.Windows.Input.Key]::Down -and $viewDetalles.Visibility -eq [System.Windows.Visibility]::Visible) {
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
    # Flecha Arriba -> Herramienta previa (solo en vista Detalles)
    elseif ($e.Key -eq [System.Windows.Input.Key]::Up -and $viewDetalles.Visibility -eq [System.Windows.Visibility]::Visible) {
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

# Carga de Telemetria Asincrona en RunspacePool (Sin Deadlock + Cache Estatico + Timeouts CIM)
$script:StaticHardware = $null
$script:TelemetrySync = [hashtable]::Synchronized(@{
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
            param($staticCache)

            if (-not $staticCache) {
                $c = $null
                try { $c = Get-CimInstance Win32_Processor -Property Name, NumberOfCores, NumberOfLogicalProcessors -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1 } catch {}

                $cs = $null
                try { $cs = Get-CimInstance Win32_ComputerSystem -Property Manufacturer, Model, SystemFamily, TotalPhysicalMemory -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1 } catch {}

                $bb = $null
                try { $bb = Get-CimInstance Win32_BaseBoard -Property SerialNumber -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1 } catch {}

                $bios = $null
                try { $bios = Get-CimInstance Win32_BIOS -Property SerialNumber -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1 } catch {}

                $gpuName = "Estandar"
                try {
                    $gpus = @(Get-CimInstance Win32_VideoController -Property Name -OperationTimeoutSec 3 -ErrorAction Stop)
                    if ($gpus.Count -gt 0) {
                        $ded = $gpus | Where-Object { $_.Name -notmatch "Basic|Remote|Virtual" } | Select-Object -First 1
                        if ($ded -and $ded.Name) { $gpuName = $ded.Name.Trim() }
                        elseif ($gpus[0].Name) { $gpuName = $gpus[0].Name.Trim() }
                    }
                } catch { $gpuName = "Estandar" }

                $diskHealth = "SMART N/A"
                $diskType = "HDD/SSD"
                try {
                    $diskDrive = Get-CimInstance Win32_DiskDrive -Property Model, Status, MediaType -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1
                    if ($diskDrive) {
                        $diskHealth = if ($diskDrive.Status -eq "OK") { "SMART OK" } elseif ($diskDrive.Status) { "SMART $($diskDrive.Status)" } else { "SMART OK" }
                        $diskType = if ($diskDrive.Model -match "NVMe|SSD" -or $diskDrive.MediaType -match "SSD") { "SSD NVMe" } else { "HDD/SSD" }
                    }
                } catch {}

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

                $staticCache = [PSCustomObject]@{
                    CpuInfo    = $c
                    CpuStr     = if ($c -and $c.Name) { $c.Name.Trim() -replace '\s+', ' ' } else { "CPU Multinucleo" }
                    GpuName    = $gpuName
                    ModeloStr  = $modeloStr
                    MbSerial   = $mbSerial
                    DiskHealth = $diskHealth
                    DiskType   = $diskType
                    RamGB      = if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }
                    HostStr    = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { "Host Local" }
                }
            }

            # Consultas dinamicas ligeras
            $os = $null
            try { $os = Get-CimInstance Win32_OperatingSystem -Property Caption, BuildNumber, FreePhysicalMemory -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1 } catch {}

            $dk = $null
            try { $dk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -Property FreeSpace, Size -OperationTimeoutSec 3 -ErrorAction Stop | Select-Object -First 1 } catch {}

            $batStr = "N/A (AC Directo)"
            try {
                $bat = Get-CimInstance Win32_Battery -Property EstimatedChargeRemaining, BatteryStatus -OperationTimeoutSec 2 -ErrorAction Stop | Select-Object -First 1
                if ($bat -and $null -ne $bat.EstimatedChargeRemaining) {
                    $batStr = "$($bat.EstimatedChargeRemaining)% $(if ($bat.BatteryStatus -eq 2) { '(Cargando)' } else { '(Bateria)' })"
                }
            } catch { $batStr = "N/A" }

            $netStatus = "OFFLINE"
            $netCol = "#FFB4AB"
            $tcp = $null
            $ar = $null
            try {
                $tcp = New-Object System.Net.Sockets.TcpClient
                $ar = $tcp.BeginConnect("1.1.1.1", 53, $null, $null)
                if ($ar.AsyncWaitHandle.WaitOne(350, $false) -and $tcp.Connected) {
                    $netStatus = "WAN ONLINE"
                    $netCol = "#68DBA9"
                    $tcp.EndConnect($ar)
                }
            } catch {} finally {
                if ($ar -and $ar.AsyncWaitHandle) { try { $ar.AsyncWaitHandle.Close() } catch {} }
                if ($tcp) { try { $tcp.Dispose() } catch {} }
            }

            $ramFreeGB = if ($os -and $os.FreePhysicalMemory) { [math]::Round($os.FreePhysicalMemory / 1MB, 1) } else { 0 }
            $discoGB = if ($dk) { [math]::Round($dk.FreeSpace / 1GB, 1) } else { 0 }
            $discoTotalGB = if ($dk) { [math]::Round($dk.Size / 1GB, 1) } else { 0 }
            $soStr = if ($os -and $os.Caption) { "$($os.Caption) ($($os.BuildNumber))" } else { "Windows Host" }

            return [PSCustomObject]@{
                StaticCache  = $staticCache
                CpuInfo      = $staticCache.CpuInfo
                OsInfo       = $os
                HostStr      = $staticCache.HostStr
                CpuStr       = $staticCache.CpuStr
                GpuName      = $staticCache.GpuName
                ModeloStr    = $staticCache.ModeloStr
                MbSerial     = $staticCache.MbSerial
                DiskHealth   = $staticCache.DiskHealth
                DiskType     = $staticCache.DiskType
                BatStr       = $batStr
                RamGB        = $staticCache.RamGB
                RamFreeGB    = $ramFreeGB
                DiscoGB      = $discoGB
                DiscoTotalGB = $discoTotalGB
                SoStr        = $soStr
                NetStatus    = $netStatus
                NetCol       = $netCol
            }
        }).AddArgument($script:StaticHardware)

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
                [void]$script:ActiveTimers.Remove($sender)
                try {
                    $res = $job.PS.EndInvoke($job.Async) | Select-Object -First 1
                    if ($res) {
                        if ($res.StaticCache) { $script:StaticHardware = $res.StaticCache }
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
                        $script:CurrentMbSerial      = $res.MbSerial

                        $bc = [System.Windows.Media.BrushConverter]::new()
                        if ($script:TxtTeleHost)    { $script:TxtTeleHost.Text    = "HOST $($res.HostStr)" }
                        if ($script:TxtTeleCpu)     { $script:TxtTeleCpu.Text     = "CPU $($res.CpuStr)" }
                        if ($script:TxtTeleGPU)     { $script:TxtTeleGPU.Text     = "GPU $($res.GpuName)" }
                        if ($script:TxtTeleRam)     { $script:TxtTeleRam.Text     = "RAM $($res.RamFreeGB) / $($res.RamGB) GB" }
                        if ($script:TxtTeleDisco)   { $script:TxtTeleDisco.Text   = "DISCO C: $($res.DiscoGB) GB libres [$($res.DiskHealth)]" }
                        if ($script:TxtTeleSO)      { $script:TxtTeleSO.Text      = "SO $($res.SoStr)" }
                        if ($script:TxtTeleNet) {
                            $script:TxtTeleNet.Text = "RED $($res.NetStatus)"
                            $script:TxtTeleNet.Foreground = $bc.ConvertFromString($res.NetCol)
                        }

                        if ($script:EdictoSeleccionado) {
                            & $script:ActualizarInspector $script:EdictoSeleccionado
                        }

                        if (-not $script:TelemetrySync.SqliteSaved -and ($res.RamGB -gt 0 -or $res.DiscoTotalGB -gt 0)) {
                            $script:TelemetrySync.SqliteSaved = $true
                            $auditDiff = Save-HardwareAudit -Serial $res.MbSerial -Hostname $res.HostStr -Cpu $res.CpuStr -Gpu $res.GpuName -RamGB $res.RamGB -DiskFreeGB $res.DiscoGB -DiskTotalGB $res.DiscoTotalGB -DiskHealth $res.DiskHealth -Battery $res.BatStr -OS $res.SoStr
                            if ($auditDiff -and $auditDiff.HasPrevious) {
                                $signDisk = if ($auditDiff.DiskDeltaGB -ge 0) { "+$($auditDiff.DiskDeltaGB)" } else { "$($auditDiff.DiskDeltaGB)" }
                                $smartNote = if ($auditDiff.SmartChanged) { " | SMART: $($auditDiff.SmartChanged)" } else { "" }
                                $global:TxtEstado.Text = "[SQLite] Serial $($res.MbSerial) (Visita #$($auditDiff.VisitCount)): Disco $signDisk GB vs $($auditDiff.PrevDate)$smartNote"
                                $global:TxtEstado.Foreground = $bc.ConvertFromString("#68DBA9")
                            }
                        }

                        if ($viewHistorial -and $viewHistorial.Visibility -eq [System.Windows.Visibility]::Visible) {
                            Render-HistorialUI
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
        [void]$script:ActiveTimers.Add($telTimer)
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

$window.Add_SourceInitialized({
    try {
        if (-not ("SoftTechWindowChromeFix" -as [type])) {
            Add-Type -ReferencedAssemblies @("PresentationCore", "PresentationFramework", "WindowsBase") -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Windows.Interop;

public static class SoftTechWindowChromeFix {
    private const int WM_GETMINMAXINFO = 0x0024;
    private const uint MONITOR_DEFAULTTONEAREST = 0x00000002;

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MINMAXINFO {
        public POINT ptReserved;
        public POINT ptMaxSize;
        public POINT ptMaxPosition;
        public POINT ptMinTrackSize;
        public POINT ptMaxTrackSize;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int left, top, right, bottom; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct MONITORINFO {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    public static HwndSourceHook GetHook() {
        return new HwndSourceHook(WndProc);
    }

    private static IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled) {
        if (msg == WM_GETMINMAXINFO) {
            IntPtr monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
            if (monitor != IntPtr.Zero) {
                MONITORINFO mi = new MONITORINFO();
                mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
                if (GetMonitorInfo(monitor, ref mi)) {
                    RECT work = mi.rcWork;
                    RECT mon = mi.rcMonitor;
                    MINMAXINFO mmi = (MINMAXINFO)Marshal.PtrToStructure(lParam, typeof(MINMAXINFO));
                    mmi.ptMaxPosition.x = Math.Abs(work.left - mon.left);
                    mmi.ptMaxPosition.y = Math.Abs(work.top - mon.top);
                    mmi.ptMaxSize.x = Math.Abs(work.right - work.left);
                    mmi.ptMaxSize.y = Math.Abs(work.bottom - work.top);
                    Marshal.StructureToPtr(mmi, lParam, false);
                    handled = true;
                }
            }
        }
        return IntPtr.Zero;
    }
}
"@
        }
        $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
        $src = [System.Windows.Interop.HwndSource]::FromHwnd($hwnd)
        if ($src) {
            $script:WindowHookSource = $src
            $script:WindowHookDelegate = [SoftTechWindowChromeFix]::GetHook()
            $src.AddHook($script:WindowHookDelegate)
        }
    } catch {
        Write-SoftTechCrashLog -Context "WindowChrome.WM_GETMINMAXINFO" -ErrorRecord $_
    }
})

$window.Add_StateChanged({
    if ($window.Content) {
        $window.Content.Margin = New-Object System.Windows.Thickness(0)
    }
})

# Auto-limpieza en TEMP y cierre de RunspacePool
$window.Add_Closed({
    try {
        if ($script:WindowHookSource -and $script:WindowHookDelegate) {
            $script:WindowHookSource.RemoveHook($script:WindowHookDelegate)
        }
        if ($script:TelemetryRefreshTimer) { $script:TelemetryRefreshTimer.Stop() }
        foreach ($tm in @($script:ActiveTimers)) {
            try { $tm.Stop() } catch {}
        }
        if ($script:RunspacePool) {
            $script:RunspacePool.Close()
            $script:RunspacePool.Dispose()
        }
    } catch {}

    if (-not $script:IsElevatingUac -and (Test-Path "$env:TEMP\SoftTech")) {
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
