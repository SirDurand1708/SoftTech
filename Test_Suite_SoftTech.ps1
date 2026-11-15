# ==============================================================================
# SOFTTECH SOVEREIGN - SUITE DE PRUEBAS AUTOMATIZADAS & DIAGNOSTICO DE INTEGRIDAD
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "SOFTTECH TEST SUITE // VERIFICACION DEL ARSENAL"
Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "         SUITE DE PRUEBAS DE CALIDAD E INTEGRIDAD // SOFTTECH SOVEREIGN       " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Iniciando verificacion profunda de arquitectura, sintaxis y rendimiento..." -ForegroundColor DarkGray
Write-Host ""

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$launcherFile = Join-Path $root "SoftTech_Launcher.ps1"

$allScripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File
Write-Host "[*] Scripts detectados en cripta EJECUTABLES\PS1: $($allScripts.Count)" -ForegroundColor White

# ------------------------------------------------------------------------------
# FASE 1: ANALISIS SINTACTICO AST (Abstract Syntax Tree)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 1] Verificacion Sintactica AST de PowerShell 5.1/7+..." -ForegroundColor Cyan
$astFails = @()

foreach ($s in $allScripts) {
    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($s.FullName, [ref]$tokens, [ref]$errors)
    if ($errors -and $errors.Count -gt 0) {
        $astFails += [PSCustomObject]@{
            Archivo = $s.Name
            Errores = ($errors | ForEach-Object { $_.Message }) -join "; "
        }
    }
}

# Verificar Launcher
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($launcherFile, [ref]$tokens, [ref]$errors)
if ($errors -and $errors.Count -gt 0) {
    $astFails += [PSCustomObject]@{
        Archivo = "SoftTech_Launcher.ps1"
        Errores = ($errors | ForEach-Object { $_.Message }) -join "; "
    }
}

if ($astFails.Count -eq 0) {
    Write-Host "  [OK] Todos los $($allScripts.Count) scripts y el Launcher superaron el analisis sintactico (0 errores)." -ForegroundColor Green
} else {
    Write-Host "  [FAIL] Se detectaron errores de sintaxis en $($astFails.Count) archivo(s):" -ForegroundColor Red
    $astFails | Format-Table -AutoSize
}

# ------------------------------------------------------------------------------
# FASE 2: ANALISIS DE EDICTOS EN EL LAUNCHER (CONTRATO DE ARSENAL)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 2] Verificacion de Enlaces del Catalogo de Edictos..." -ForegroundColor Cyan

$launcherCode = Get-Content $launcherFile -Raw
$missingFiles = @()
$scriptFiles = $allScripts | ForEach-Object { $_.Name }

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
    Write-Host "  [OK] El 100% de los $catalogCount edictos del Launcher estan presentes fisicamente en EJECUTABLES\PS1." -ForegroundColor Green
} else {
    Write-Host "  [FAIL] Edictos con enlaces rotos en el Launcher:" -ForegroundColor Red
    $missingFiles | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
}

# ------------------------------------------------------------------------------
# FASE 3: PRUEBAS EN VIVO DE SCRIPTS DE DIAGNOSTICO Y TELEMETRIA (PROCESO HIJO)
# ------------------------------------------------------------------------------
Write-Host "`n[FASE 3] Evaluacion Funcional en Procesos Aislados..." -ForegroundColor Cyan

$diagScripts = @(
    "ModeloEquipo_LaPlaga.ps1",
    "OraculoHardware_LaPlaga.ps1",
    "SemaforoDiscos_LaPlaga.ps1",
    "AuditoriaBateria_LaPlaga.ps1",
    "AuditoriaWiFi_LaPlaga.ps1",
    "AuditoriaSuministros_LaPlaga.ps1",
    "ExtractorLicenciaOEM_LaPlaga.ps1",
    "AuditorConexiones_LaPlaga.ps1",
    "AnalizadorBSOD_LaPlaga.ps1",
    "InvocadorDrivers_LaPlaga.ps1",
    "InvocadorSpicetify_LaPlaga.ps1"
)

$testResults = @()

foreach ($ds in $diagScripts) {
    $scriptPath = Join-Path $ps1Dir $ds
    if (-not (Test-Path -LiteralPath $scriptPath)) { continue }
    
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    
    # Ejecucion aislada con timeout maximo de 25 segundos y mock interactivo multi-paso
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "powershell.exe"
    # Mock de entradas simuladas: retorna '0' para menus y '' para confirmaciones
    $wrapperCmd = "function Pause {}; function pause {}; function Read-Host { param([object]`$p) return '0' }; `$raw = Get-Content -LiteralPath '$scriptPath' -Raw; `$clean = `$raw -replace '\`$Host\.UI\.RawUI\.ReadKey\([^)]*\)', '`$null'; Invoke-Expression `$clean"
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -Command `"$wrapperCmd`""
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    
    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = ""
    $stderr = ""
    
    $completed = $proc.WaitForExit(25000)
    if (-not $completed) {
        try { $proc.Kill() } catch {}
        $stdout = "Timeout: El script tardo mas de 25 segundos."
    } else {
        $stdout = $proc.StandardOutput.ReadToEnd()
        $stderr = $proc.StandardError.ReadToEnd()
    }
    $sw.Stop()
    
    $outLines = ($stdout -split "`r?`n") | Where-Object { $_.Trim() }
    $lineCount = $outLines.Count
    
    $calidad = "BUENA"
    $detalles = "Ejecucion limpia ($lineCount lineas de datos en $($sw.ElapsedMilliseconds)ms)"
    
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
        $detalles = "Se detectaron caracteres '??' de fuente o codificacion"
    }
    
    $testResults += [PSCustomObject]@{
        Script    = $ds
        Estado    = $calidad
        Lineas    = $lineCount
        Detalle   = $detalles
        Duracion  = "$($sw.ElapsedMilliseconds) ms"
    }
}

$testResults | Format-Table Script, Estado, Lineas, Duracion, Detalle -AutoSize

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
$colorErr = if ($errorCount -eq 0) { "Green" } else { "Red" }
$colorMoji = if ($mojibakeCount -eq 0) { "Green" } else { "Yellow" }
$colorDef = if ($deficienteCount -eq 0) { "Green" } else { "Yellow" }

Write-Host "  -> Total Scripts en Arsenal   : $($allScripts.Count)" -ForegroundColor White
Write-Host "  -> Edictos en Launcher        : $catalogCount" -ForegroundColor White
Write-Host "  -> Fallos de Sintaxis AST     : $($astFails.Count)" -ForegroundColor $colorAst
Write-Host "  -> Scripts con Errores        : $errorCount" -ForegroundColor $colorErr
Write-Host "  -> Scripts con Mojibake (??)  : $mojibakeCount" -ForegroundColor $colorMoji
Write-Host "  -> Scripts con Timeout/Poco   : $deficienteCount" -ForegroundColor $colorDef
Write-Host "==============================================================================" -ForegroundColor Cyan
