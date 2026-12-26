# ==============================================================================
# SOFTTECH SOVEREIGN - SUITE DE PRUEBAS AUTOMATIZADAS & DIAGNOSTICO DE INTEGRIDAD
# ==============================================================================
param(
    [switch]$SkipRuntime
)

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

try {
    $Host.UI.RawUI.WindowTitle = "SOFTTECH TEST SUITE // VERIFICACION DEL ARSENAL"
} catch {}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "         SUITE DE PRUEBAS DE CALIDAD E INTEGRIDAD // SOFTTECH SOVEREIGN       " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando verificacion profunda de arquitectura, sintaxis, hashes y calidad..." -ForegroundColor DarkGray
Write-Host ""

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$launcherFile = Join-Path $root "SoftTech_Launcher.ps1"
$manifestFile = Join-Path $root "SoftTech_Manifest.json"
$versionFile = Join-Path $root "VERSION"

$allModules = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name
$allRepoPs1 = Get-ChildItem -Path $root -Recurse -Filter "*.ps1" -File | Where-Object { $_.FullName -notmatch '\\\.git\\' } | Sort-Object FullName
Write-Host "[*] Modulos en EJECUTABLES\PS1 : $($allModules.Count)" -ForegroundColor White
Write-Host "[*] Scripts .ps1 totales       : $($allRepoPs1.Count)" -ForegroundColor White

# ------------------------------------------------------------------------------
# FASE 1: ANALISIS SINTACTICO AST (TODOS LOS .PS1)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 1] Verificacion Sintactica AST de PowerShell 5.1/7+..." -ForegroundColor Cyan
$astFails = @()

foreach ($s in $allRepoPs1) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($s.FullName, [ref]$tokens, [ref]$errors)
    if ($errors -and $errors.Count -gt 0) {
        $astFails += [PSCustomObject]@{
            Archivo = $s.FullName.Replace("$root\", "")
            Errores = ($errors | ForEach-Object { $_.Message }) -join "; "
        }
    }
}

if ($astFails.Count -eq 0) {
    Write-Host "  [OK] Todos los $($allRepoPs1.Count) scripts superaron el analisis sintactico (0 errores)." -ForegroundColor Green
} else {
    Write-Host "  [FAIL] Se detectaron errores de sintaxis en $($astFails.Count) archivo(s):" -ForegroundColor Red
    $astFails | Format-Table -AutoSize
}

# ------------------------------------------------------------------------------
# FASE 2: ANALISIS DE EDICTOS EN EL LAUNCHER (CONTRATO DE ARSENAL)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 2] Verificacion de Enlaces del Catalogo de Edictos..." -ForegroundColor Cyan

$launcherCode = Get-Content -LiteralPath $launcherFile -Raw -Encoding UTF8
$missingFiles = @()
$scriptFiles = $allModules | ForEach-Object { $_.Name }

$matches = [regex]::Matches($launcherCode, 'Archivo\s*=\s*"([^"]+)"')
$catalogCount = $matches.Count
Write-Host "  -> Edictos registrados en el Launcher: $catalogCount" -ForegroundColor White

foreach ($m in $matches) {
    $targetScript = $m.Groups[1].Value
    if ($scriptFiles -notcontains $targetScript) {
        $missingFiles += $targetScript
    }
}

if ($missingFiles.Count -eq 0) {
    Write-Host "  [OK] El 100% de los $catalogCount edictos del Launcher existen en EJECUTABLES\PS1." -ForegroundColor Green
} else {
    Write-Host "  [FAIL] Edictos con enlaces rotos en el Launcher:" -ForegroundColor Red
    $missingFiles | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
}

# ------------------------------------------------------------------------------
# FASE 3: INTEGRIDAD DEL MANIFIESTO SHA-256 & SINCRONIA DE VERSION
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 3] Verificacion de VERSION y SoftTech_Manifest.json (SHA-256)..." -ForegroundColor Cyan
$manifestIssues = @()

$expectedVersion = ""
if (-not (Test-Path -LiteralPath $versionFile)) {
    $manifestIssues += "Falta archivo VERSION en la raiz del repositorio."
} else {
    $expectedVersion = (Get-Content -LiteralPath $versionFile -Raw -Encoding UTF8).Trim()
    if ($expectedVersion -notmatch '^\d+\.\d+\.\d+$') {
        $manifestIssues += "Formato SemVer invalido en VERSION: '$expectedVersion'"
    }
}

if (-not (Test-Path -LiteralPath $manifestFile)) {
    $manifestIssues += "Falta SoftTech_Manifest.json."
} else {
    $mf = Get-Content -LiteralPath $manifestFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($expectedVersion -and $mf.version -ne $expectedVersion) {
        $manifestIssues += "Version en manifiesto ('$($mf.version)') != VERSION ('$expectedVersion')."
    }
    if ($mf.count -ne $allModules.Count) {
        $manifestIssues += "Conteo en manifiesto ($($mf.count)) != modulos en disco ($($allModules.Count))."
    }
    foreach ($s in $allModules) {
        $prop = $mf.files.PSObject.Properties[$s.Name]
        if (-not $prop -or [string]::IsNullOrWhiteSpace($prop.Value)) {
            $manifestIssues += "Modulo sin hash en manifiesto: $($s.Name)"
            continue
        }
        $actualHash = (Get-FileHash -LiteralPath $s.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($actualHash -ne $prop.Value) {
            $manifestIssues += "Hash desincronizado en $($s.Name): manifiesto=$($prop.Value.Substring(0,8)) actual=$($actualHash.Substring(0,8))"
        }
    }
}

if ($manifestIssues.Count -eq 0) {
    Write-Host "  [OK] VERSION ($expectedVersion) y $($allModules.Count) hashes SHA-256 coinciden al 100%." -ForegroundColor Green
} else {
    Write-Host "  [FAIL] Problemas de integridad detectados ($($manifestIssues.Count)):" -ForegroundColor Red
    $manifestIssues | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
}

# ------------------------------------------------------------------------------
# FASE 4: CODIFICACION UTF-8 BOM (COMPATIBILIDAD POWERSHELL 5.1)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 4] Verificacion de codificacion UTF-8 con BOM..." -ForegroundColor Cyan
$bomMissing = @()
foreach ($s in $allRepoPs1) {
    $bytes = [System.IO.File]::ReadAllBytes($s.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    if (-not $hasBom) {
        $bomMissing += $s.FullName.Replace("$root\", "")
    }
}

if ($bomMissing.Count -eq 0) {
    Write-Host "  [OK] Todos los $($allRepoPs1.Count) scripts .ps1 tienen UTF-8 con BOM." -ForegroundColor Green
} else {
    Write-Host "  [FAIL] Scripts sin UTF-8 BOM ($($bomMissing.Count)):" -ForegroundColor Red
    $bomMissing | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
}

# ------------------------------------------------------------------------------
# FASE 5: ANALISIS ESTATICO PSScriptAnalyzer (OPCIONAL SI ESTA INSTALADO)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 5] Analisis Estatico (PSScriptAnalyzer)..." -ForegroundColor Cyan
$psaErrors = 0
$psaSettings = Join-Path $root "PSScriptAnalyzerSettings.psd1"
if (Get-Module -ListAvailable -Name PSScriptAnalyzer) {
    $psaArgs = @{
        Path        = $root
        Recurse     = $true
        Severity    = @("Error", "Warning")
        ErrorAction = "SilentlyContinue"
    }
    if (Test-Path -LiteralPath $psaSettings) {
        $psaArgs["Settings"] = $psaSettings
    }
    $psaAll = @(Invoke-ScriptAnalyzer @psaArgs | Where-Object { $_.ScriptPath -notmatch '\\\.git\\' })
    $psaFindings = @($psaAll | Where-Object { $_.Severity -eq "Error" })
    $psaWarnings = @($psaAll | Where-Object { $_.Severity -eq "Warning" })
    $psaErrors = $psaFindings.Count
    if ($psaErrors -eq 0) {
        Write-Host "  [OK] PSScriptAnalyzer: 0 errores criticos ($($psaWarnings.Count) advertencias informativas)." -ForegroundColor Green
        if ($psaWarnings.Count -gt 0) {
            $psaWarnings | Group-Object RuleName | Sort-Object Count -Descending | Select-Object Count, Name | Format-Table -AutoSize
        }
    } else {
        Write-Host "  [FAIL] PSScriptAnalyzer: $psaErrors error(es) critico(s):" -ForegroundColor Red
        $psaFindings | Select-Object RuleName, ScriptName, Line, Message | Format-Table -AutoSize
    }
} else {
    Write-Host "  [SKIP] PSScriptAnalyzer no esta instalado localmente (se ejecutara en CI)." -ForegroundColor Yellow
}

# ------------------------------------------------------------------------------
# FASE 6: PRUEBAS EN VIVO DE SCRIPTS DE DIAGNOSTICO (OPCIONAL)
# ------------------------------------------------------------------------------
$testResults = @()
if ($SkipRuntime) {
    Write-Host "`n[FASE 6] Pruebas funcionales en vivo omitidas (-SkipRuntime)." -ForegroundColor DarkGray
} else {
    Write-Host "`n[FASE 6] Evaluacion Funcional en Procesos Aislados..." -ForegroundColor Cyan

    $diagScripts = @(
        "OraculoHardware_LaPlaga.ps1",
        "AuditoriaWiFi_LaPlaga.ps1",
        "AuditoriaSuministros_LaPlaga.ps1",
        "ExtractorLicenciaOEM_LaPlaga.ps1",
        "AnalizadorBSOD_LaPlaga.ps1",
        "InvocadorDrivers_LaPlaga.ps1",
        "InvocadorSpicetify_LaPlaga.ps1",
        "Actualizador_LaPlaga.ps1"
    )

    foreach ($ds in $diagScripts) {
        $scriptPath = Join-Path $ps1Dir $ds
        if (-not (Test-Path -LiteralPath $scriptPath)) { continue }

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = "powershell.exe"
        $wrapperCmd = "function Pause {}; function pause {}; function Read-Host { param([object]`$p) return '0' }; `$raw = Get-Content -LiteralPath '$scriptPath' -Raw; `$clean = `$raw -replace '\`$Host\.UI\.RawUI\.ReadKey\([^)]*\)', '`$null'; Invoke-Expression `$clean"
        $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -Command `"$wrapperCmd`""
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true

        $proc = [System.Diagnostics.Process]::Start($psi)
        $completed = $proc.WaitForExit(25000)
        if (-not $completed) {
            try { $proc.Kill() } catch {}
            $stdout = "Timeout: El script tardo mas de 25 segundos."
            $stderr = ""
        } else {
            $stdout = $proc.StandardOutput.ReadToEnd()
            $stderr = $proc.StandardError.ReadToEnd()
        }
        $sw.Stop()

        $outLines = ($stdout -split "`r?`n") | Where-Object { $_.Trim() }
        $lineCount = $outLines.Count

        $calidad = "BUENA"
        $detalles = "Ejecucion limpia ($lineCount lineas en $($sw.ElapsedMilliseconds)ms)"

        if (-not $completed) {
            $calidad = "TIMEOUT"
            $detalles = "Excedio 25000ms"
        } elseif ($stderr -and $stderr.Trim()) {
            $calidad = "ERROR"
            $detalles = ($stderr -split "`r?`n")[0]
        } elseif ($lineCount -lt 4) {
            $calidad = "DEFICIENTE"
            $detalles = "Salida muy escasa ($lineCount lineas)"
        } elseif ($stdout -match "\?\?\s|\?\?\?") {
            $calidad = "MOJIBAKE"
            $detalles = "Se detectaron caracteres '??' de codificacion"
        }

        $testResults += [PSCustomObject]@{
            Script   = $ds
            Estado   = $calidad
            Lineas   = $lineCount
            Detalle  = $detalles
            Duracion = "$($sw.ElapsedMilliseconds) ms"
        }
    }

    $testResults | Format-Table Script, Estado, Lineas, Duracion, Detalle -AutoSize
}

# ------------------------------------------------------------------------------
# RESUMEN Y VEREDICTO GENERAL
# ------------------------------------------------------------------------------
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "                           VEREDICTO FINAL DE CALIDAD                         " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

$mojibakeCount = ($testResults | Where-Object { $_.Estado -eq "MOJIBAKE" }).Count
$errorCount = ($testResults | Where-Object { $_.Estado -eq "ERROR" }).Count
$deficienteCount = ($testResults | Where-Object { $_.Estado -eq "DEFICIENTE" -or $_.Estado -eq "TIMEOUT" }).Count

$colorAst = if ($astFails.Count -eq 0) { "Green" } else { "Red" }
$colorLinks = if ($missingFiles.Count -eq 0) { "Green" } else { "Red" }
$colorMf = if ($manifestIssues.Count -eq 0) { "Green" } else { "Red" }
$colorBom = if ($bomMissing.Count -eq 0) { "Green" } else { "Red" }
$colorPsa = if ($psaErrors -eq 0) { "Green" } else { "Red" }
$colorErr = if ($errorCount -eq 0) { "Green" } else { "Red" }
$colorMoji = if ($mojibakeCount -eq 0) { "Green" } else { "Yellow" }
$colorDef = if ($deficienteCount -eq 0) { "Green" } else { "Yellow" }

Write-Host "  -> Total Scripts .ps1         : $($allRepoPs1.Count) ($($allModules.Count) modulos)" -ForegroundColor White
Write-Host "  -> Edictos en Launcher        : $catalogCount" -ForegroundColor White
Write-Host "  -> Fallos de Sintaxis AST     : $($astFails.Count)" -ForegroundColor $colorAst
Write-Host "  -> Enlaces Rotos en Catalogo  : $($missingFiles.Count)" -ForegroundColor $colorLinks
Write-Host "  -> Fallos Manifiesto/VERSION  : $($manifestIssues.Count)" -ForegroundColor $colorMf
Write-Host "  -> Scripts sin UTF-8 BOM      : $($bomMissing.Count)" -ForegroundColor $colorBom
Write-Host "  -> Errores PSScriptAnalyzer   : $psaErrors" -ForegroundColor $colorPsa
if (-not $SkipRuntime) {
    Write-Host "  -> Scripts con Errores        : $errorCount" -ForegroundColor $colorErr
    Write-Host "  -> Scripts con Mojibake (??)  : $mojibakeCount" -ForegroundColor $colorMoji
    Write-Host "  -> Scripts con Timeout/Poco   : $deficienteCount" -ForegroundColor $colorDef
}
Write-Host "==============================================================================" -ForegroundColor Cyan

$failed = ($astFails.Count -gt 0) -or ($missingFiles.Count -gt 0) -or ($manifestIssues.Count -gt 0) -or ($bomMissing.Count -gt 0) -or ($psaErrors -gt 0) -or ($errorCount -gt 0)
if ($failed) {
    Write-Host "[FAIL] La suite de pruebas detecto fallos bloqueantes." -ForegroundColor Red
    exit 1
}

Write-Host "[PASS] Suite de pruebas aprobada." -ForegroundColor Green
exit 0
