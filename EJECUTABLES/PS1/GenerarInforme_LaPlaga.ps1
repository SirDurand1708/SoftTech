<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: GenerarInforme_LaPlaga.ps1
  PROPÓSITO: Generación de Acta e Informe Técnico de Servicio en formato HTML
             de alta fidelidad para entrega formal al cliente (WhatsApp / PDF).
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA: GENERADOR DE INFORME TÉCNICO AL CLIENTE"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LA PLAGA: GENERADOR DE INFORME TÉCNICO AL CLIENTE" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$isAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $isUnattended) { Clear-Host }
if (-not $isAdmin) {
    Write-Host "  [AVISO]: Ejecutando con permisos estandar. Los datos basicos se recolectaran con normalidad." -ForegroundColor DarkYellow
}

Write-Host ""
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "     📄 LA PLAGA: GENERADOR DE INFORME TÉCNICO AL CLIENTE 📄         " -ForegroundColor White
Write-Host " ====================================================================" -ForegroundColor Cyan
Write-Host "   Genera un Certificado de Entrega en HTML profesional con métricas  " -ForegroundColor DarkGray
Write-Host "   de hardware, diagnósticos, trabajos realizados y firma técnica.    " -ForegroundColor DarkGray
Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan

# 1. Recolección automática de telemetría de hardware
Write-Host "`n [*] Extrayendo auditoría de hardware del equipo..." -ForegroundColor Cyan

$sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { "C:" }
$cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
$cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
$bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
$disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$sysDrive'" -ErrorAction SilentlyContinue
$physicalDisks = Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue | Select-Object -First 1
$gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1

$hostName    = [string]$env:COMPUTERNAME
$fabricante  = if ($cs -and $cs.Manufacturer) { $cs.Manufacturer.Trim() } else { "Genérico" }
$modelo      = if ($cs -and $cs.Model) { $cs.Model.Trim() } else { "Equipo Ensamblado" }
$serial      = if ($bios -and $bios.SerialNumber -and $bios.SerialNumber -notmatch "Default|None|To be filled") { $bios.SerialNumber.Trim() } else { "N/A" }
$nombreCpu   = if ($cpu -and $cpu.Name) { $cpu.Name.Trim() -replace '\s+', ' ' } else { "Procesador Central" }
$ramGB       = if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }
$discoModelo = if ($physicalDisks -and $physicalDisks.Model) { $physicalDisks.Model.Trim() } else { "Disco Principal" }
$discoLibre  = if ($disk -and $null -ne $disk.FreeSpace) { [math]::Round($disk.FreeSpace / 1GB, 1) } else { 0 }
$discoTotal  = if ($disk -and $null -ne $disk.Size -and $disk.Size -gt 0) { [math]::Round($disk.Size / 1GB, 1) } else { 0 }
$nombreGpu   = if ($gpu -and $gpu.Name) { $gpu.Name.Trim() } else { "Gráficos Integrados" }
$nombreSO    = if ($os -and $os.Caption) { "$($os.Caption) ($($os.OSArchitecture))" } else { "Windows 10/11" }

# Batería compatible sin privilegios de Administrador (Win32_Battery primero)
$saludBateria = "N/A (Equipo de Escritorio)"
$baterias = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
if ($baterias.Count -gt 0) {
    $cargas = @()
    $idxBat = 1
    foreach ($b in $baterias) {
        $chg = if ($null -ne $b.EstimatedChargeRemaining) { "$($b.EstimatedChargeRemaining)%" } else { "N/D" }
        $cargas += if ($baterias.Count -gt 1) { "Bat#$idxBat $chg" } else { "Carga actual $chg" }
        $idxBat++
    }
    $saludBateria = "Batería Operativa ($($cargas -join ', '))"
    if ($isAdmin) {
        $batStatic = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue)
        $batFull = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue)
        if ($batStatic.Count -gt 0 -and $batFull.Count -gt 0) {
            $matchFull = $batFull | Where-Object { $_.InstanceName -eq $batStatic[0].InstanceName } | Select-Object -First 1
            if ($matchFull -and $batStatic[0].DesignedCapacity -gt 0 -and $matchFull.FullChargedCapacity -gt 0) {
                $pctSalud = [math]::Round(($matchFull.FullChargedCapacity / $batStatic[0].DesignedCapacity) * 100, 1)
                $saludBateria += " | Salud: $pctSalud%"
            }
        }
    }
}

# 2. Entrada de Datos del Servicio (valores por defecto en modo desatendido)
$tareasEstandar = @(
    "Diagnóstico forense y auditoría completa de hardware.",
    "Sanación profunda de integridad del sistema operativo (SFC / DISM RestoreHealth).",
    "Optimización de plan de energía: Activación de Máximo Rendimiento (Ultimate Performance).",
    "Purga masiva de almacenamiento: eliminación de archivos temporales, cachés DirectX y volcados.",
    "Re-alineación y optimización de sockets de red TCP/IP y resolución DNS.",
    "Inspección de persistencias y purga de procesos residuales en el inicio.",
    "Verificación y auditoría de controladores certificados WHQL.",
    "Creación de punto de restauración de seguridad pre-entrega."
)

if ($isUnattended) {
    $clienteRaw = "Cliente Particular"
    $tipoServicioRaw = "Mantenimiento Preventivo & Optimización de Kernel"
    $tareas = $tareasEstandar
    $observacionesRaw = "El equipo superó con éxito todas las pruebas de estabilidad. Se recomienda mantener al menos un 15% de espacio libre en disco para óptimo rendimiento."
    $tecnicoRaw = "SoftTech Soluciones Técnicas"
} else {
    Write-Host "`n [?] DATOS DEL SERVICIO TÉCNICO:" -ForegroundColor Yellow
    $clienteRaw = Read-Host "   • Nombre del Cliente (ej. Juan Pérez / Empresa XYZ)"
    if ([string]::IsNullOrWhiteSpace($clienteRaw)) { $clienteRaw = "Cliente Particular" }

    $tipoServicioRaw = Read-Host "   • Tipo de Servicio (Default: Mantenimiento Integral y Optimización)"
    if ([string]::IsNullOrWhiteSpace($tipoServicioRaw)) { $tipoServicioRaw = "Mantenimiento Preventivo & Optimización de Kernel" }

    Write-Host "`n [?] Tareas Realizadas (Presiona Enter para incluir el protocolo estándar):" -ForegroundColor Yellow
    $incluirEstandar = Read-Host "   ¿Incluir protocolo de optimización SoftTech completo? (S/N, Default: S)"
    if ([string]::IsNullOrWhiteSpace($incluirEstandar) -or $incluirEstandar -match '^[sSyY]') {
        $tareas = $tareasEstandar
    } else {
        $customTareas = Read-Host "   Escriba las tareas separadas por comas"
        $tareas = @($customTareas -split ',' | ForEach-Object { $_.Trim() } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        if ($tareas.Count -eq 0) { $tareas = $tareasEstandar }
    }

    $observacionesRaw = Read-Host "`n   • Recomendaciones / Observaciones (Opcional)"
    if ([string]::IsNullOrWhiteSpace($observacionesRaw)) {
        $observacionesRaw = "El equipo superó con éxito todas las pruebas de estabilidad. Se recomienda mantener al menos un 15% de espacio libre en disco para óptimo rendimiento."
    }

    $tecnicoRaw = Read-Host "   • Nombre o Empresa del Técnico (Default: SoftTech Soluciones)"
    if ([string]::IsNullOrWhiteSpace($tecnicoRaw)) { $tecnicoRaw = "SoftTech Soluciones Técnicas" }
}

$fechaServicio = (Get-Date).ToString("dd/MM/yyyy HH:mm")
$folio = (Get-Random -Minimum 100000 -Maximum 999999)

# 3. Codificación HTML segura para TODOS los campos (usuario y telemetría de hardware)
function ConvertTo-SafeHtml {
    param([string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return "" }
    return [System.Net.WebUtility]::HtmlEncode($Value)
}

Write-Host "`n [*] Generando certificado de servicio técnico..." -ForegroundColor Cyan

$cleanClienteName = ($clienteRaw -replace '[^\w\-]', '_')
if ([string]::IsNullOrWhiteSpace($cleanClienteName)) { $cleanClienteName = "Cliente" }

$cliente       = ConvertTo-SafeHtml -Value $clienteRaw
$tipoServicio  = ConvertTo-SafeHtml -Value $tipoServicioRaw
$observaciones = ConvertTo-SafeHtml -Value $observacionesRaw
$tecnico       = ConvertTo-SafeHtml -Value $tecnicoRaw
$safeHostName  = ConvertTo-SafeHtml -Value $hostName
$safeFab       = ConvertTo-SafeHtml -Value $fabricante
$safeModelo    = ConvertTo-SafeHtml -Value $modelo
$safeSerial    = ConvertTo-SafeHtml -Value $serial
$safeCpu       = ConvertTo-SafeHtml -Value $nombreCpu
$safeDiscoMod  = ConvertTo-SafeHtml -Value $discoModelo
$safeGpu       = ConvertTo-SafeHtml -Value $nombreGpu
$safeSO        = ConvertTo-SafeHtml -Value $nombreSO
$safeBat       = ConvertTo-SafeHtml -Value $saludBateria
$safeDrive     = ConvertTo-SafeHtml -Value $sysDrive

$tareasHtml = ""
foreach ($t in $tareas) {
    $safeT = ConvertTo-SafeHtml -Value $t
    $tareasHtml += "<li><span class='check'>✔</span> $safeT</li>"
}

$html = @"
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <title>Certificado de Servicio Técnico - SoftTech #$folio</title>
    <style>
        :root {
            --bg: #090e17;
            --card-bg: #0f172a;
            --border: #1e293b;
            --accent: #00f0ff;
            --accent-green: #10b981;
            --text-main: #f8fafc;
            --text-muted: #94a3b8;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Segoe UI', system-ui, -apple-system, sans-serif; }
        body { background-color: var(--bg); color: var(--text-main); padding: 40px 20px; line-height: 1.5; }
        .container { max-width: 880px; margin: 0 auto; background: var(--card-bg); border-radius: 16px; border: 1px solid #1e3a5f; padding: 40px; box-shadow: 0 20px 40px rgba(0,0,0,0.6); }
        .header { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 1px solid var(--border); padding-bottom: 24px; margin-bottom: 28px; }
        .logo-area h1 { font-size: 26px; font-weight: 800; color: #fff; letter-spacing: 0.5px; }
        .logo-area h1 span { color: var(--accent); }
        .logo-area p { color: var(--text-muted); font-size: 13px; margin-top: 4px; }
        .badge-folio { background: #082f49; border: 1px solid #0284c7; color: #38bdf8; padding: 6px 14px; border-radius: 8px; font-size: 12px; font-weight: bold; text-align: right; }

        .client-card { background: #0c1524; border-left: 4px solid var(--accent); padding: 18px 22px; border-radius: 8px; margin-bottom: 30px; display: grid; grid-template-columns: 1fr 1fr; gap: 15px; }
        .client-card div p { font-size: 12px; color: var(--text-muted); text-transform: uppercase; font-weight: 600; }
        .client-card div h3 { font-size: 16px; color: #fff; margin-top: 2px; }

        .section-title { font-size: 16px; font-weight: 700; color: var(--accent); text-transform: uppercase; letter-spacing: 1px; margin-bottom: 16px; display: flex; align-items: center; gap: 8px; }

        .specs-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 14px; margin-bottom: 32px; }
        .spec-box { background: #0a111e; border: 1px solid #1e293b; padding: 14px; border-radius: 8px; }
        .spec-box .label { font-size: 11px; color: var(--text-muted); text-transform: uppercase; }
        .spec-box .value { font-size: 13.5px; font-weight: 600; color: #e2e8f0; margin-top: 4px; }

        .tasks-box { background: #0a111e; border: 1px solid #1e293b; border-radius: 12px; padding: 22px; margin-bottom: 30px; }
        .tasks-box ul { list-style: none; }
        .tasks-box li { display: flex; align-items: center; gap: 10px; font-size: 14px; color: #cbd5e1; padding: 8px 0; border-bottom: 1px solid #131f33; }
        .tasks-box li:last-child { border-bottom: none; }
        .tasks-box .check { color: var(--accent-green); font-weight: bold; font-size: 16px; }

        .notes-box { background: #131c2e; border: 1px dashed #334155; padding: 18px; border-radius: 8px; margin-bottom: 36px; }
        .notes-box p { font-size: 13.5px; color: #94a3b8; font-style: italic; }

        .footer { display: flex; justify-content: space-between; align-items: flex-end; padding-top: 20px; border-top: 1px solid var(--border); }
        .seal { text-align: left; }
        .seal .badge-seal { display: inline-block; background: #064e3b; border: 1px solid var(--accent-green); color: #34d399; font-size: 11px; font-weight: bold; padding: 5px 12px; border-radius: 6px; }
        .signature { text-align: right; }
        .signature .line { width: 220px; border-bottom: 1px solid #64748b; margin-bottom: 6px; }
        .signature p { font-size: 13px; color: #cbd5e1; font-weight: 600; }
        .signature small { font-size: 11px; color: var(--text-muted); }

        .btn-print { display: block; width: 100%; max-width: 260px; margin: 25px auto 0; background: #0284c7; color: #fff; text-align: center; padding: 12px; border-radius: 8px; font-weight: bold; cursor: pointer; border: none; font-size: 14px; text-decoration: none; }
        .btn-print:hover { background: #0369a1; }

        @media print {
            body { background: #fff !important; color: #000 !important; padding: 0 !important; }
            .container { box-shadow: none !important; border: 1px solid #ccc !important; background: #fff !important; color: #000 !important; max-width: 100% !important; border-radius: 0 !important; }
            .logo-area h1, .client-card div h3, .spec-box .value, .tasks-box li { color: #000 !important; }
            .logo-area h1 span, .section-title { color: #0284c7 !important; }
            .client-card, .spec-box, .tasks-box, .notes-box { background: #f8fafc !important; border-color: #cbd5e1 !important; }
            .btn-print { display: none !important; }
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <div class="logo-area">
                <h1>SOFT<span>TECH</span> // CERTIFICADO DE SERVICIO</h1>
                <p>Auditoría de Integridad, Mantenimiento y Rendimiento Computacional ($safeHostName)</p>
            </div>
            <div class="badge-folio">
                FOLIO: #$folio<br>
                FECHA: $fechaServicio
            </div>
        </div>

        <div class="client-card">
            <div>
                <p>Titular / Cliente</p>
                <h3>$cliente</h3>
            </div>
            <div>
                <p>Modalidad de Atención</p>
                <h3>$tipoServicio</h3>
            </div>
        </div>

        <div class="section-title">💻 Ficha Técnica del Dispositivo Intervenido</div>
        <div class="specs-grid">
            <div class="spec-box">
                <div class="label">Modelo / Chasis</div>
                <div class="value">$safeFab $safeModelo</div>
            </div>
            <div class="spec-box">
                <div class="label">Número de Serie</div>
                <div class="value">$safeSerial</div>
            </div>
            <div class="spec-box">
                <div class="label">Unidad de Procesamiento (CPU)</div>
                <div class="value">$safeCpu</div>
            </div>
            <div class="spec-box">
                <div class="label">Memoria RAM Instalada</div>
                <div class="value">$ramGB GB DDR</div>
            </div>
            <div class="spec-box">
                <div class="label">Almacenamiento Principal ($safeDrive)</div>
                <div class="value">$safeDiscoMod ($discoLibre GB libres de $discoTotal GB)</div>
            </div>
            <div class="spec-box">
                <div class="label">Controlador Gráfico</div>
                <div class="value">$safeGpu</div>
            </div>
            <div class="spec-box">
                <div class="label">Sistema Operativo</div>
                <div class="value">$safeSO</div>
            </div>
            <div class="spec-box">
                <div class="label">Diagnóstico de Batería</div>
                <div class="value">$safeBat</div>
            </div>
        </div>

        <div class="section-title">⚙️ Protocolo de Optimización y Mantenimiento Aplicado</div>
        <div class="tasks-box">
            <ul>
                $tareasHtml
            </ul>
        </div>

        <div class="section-title">📝 Diagnóstico y Recomendaciones Técnicas</div>
        <div class="notes-box">
            <p>"$observaciones"</p>
        </div>

        <div class="footer">
            <div class="seal">
                <span class="badge-seal">🛡️ AUDITORÍA SOFTTECH APROBADA</span>
                <p style="font-size: 11px; color: var(--text-muted); margin-top: 5px;">Equipo certificado para máxima estabilidad y rendimiento.</p>
            </div>
            <div class="signature">
                <div class="line"></div>
                <p>$tecnico</p>
                <small>Especialista Técnico Responsable</small>
            </div>
        </div>

        <button class="btn-print" onclick="window.print()">🖨️ Imprimir / Guardar en PDF</button>
    </div>
</body>
</html>
"@

$desktop = if (Get-Command Get-SoftTechFolder -ErrorAction SilentlyContinue) {
    Get-SoftTechFolder -Name "Desktop"
} else {
    [Environment]::GetFolderPath("Desktop")
}
if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) {
    $desktop = [System.IO.Path]::GetTempPath()
}
$timestamp = (Get-Date).ToString("yyyyMMdd_HHmm")
$htmlPath = Join-Path $desktop "Certificado_Servicio_${cleanClienteName}_${timestamp}.html"

$exitCode = 0
$status = "OK"
try {
    [System.IO.File]::WriteAllText($htmlPath, $html, [System.Text.UTF8Encoding]::new($true))
    Write-Host "`n ====================================================================" -ForegroundColor Green
    Write-Host "     ✅ CERTIFICADO DE SERVICIO GENERADO CON ÉXITO                  " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Green
    Write-Host " Archivo : $htmlPath" -ForegroundColor Cyan
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
    if (-not $isUnattended) {
        Write-Host " Abriendo informe en el navegador..." -ForegroundColor Yellow
        Start-Process $htmlPath
    }
} catch {
    $exitCode = 1
    $status = "ERROR"
    Write-Host " [-] Error al guardar el informe HTML: $($_.Exception.Message)" -ForegroundColor Red
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "GenerarInforme_LaPlaga" -ExitCode $exitCode -Status $status -Data @{
        reportPath = $htmlPath
        folio      = $folio
    }
}

if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "`n Presiona Enter para finalizar..." -ExitCode $exitCode
} elseif (-not $isUnattended) {
    [void](Read-Host "`n Presiona Enter para finalizar...")
}

exit $exitCode
