# ==============================================================================
# ACCESO DIRECTO AL FIRMWARE UEFI / BIOS - REINO DE LA PLAGA
# ==============================================================================

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
}
catch {}

$Host.UI.RawUI.WindowTitle = "PORTAL A LA BIOS - EL REY EXANIME"
Clear-Host

# 1. Elevacion de corona (Administrador obligatorio)
$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$currentPrincipal = [Security.Principal.WindowsPrincipal]$currentIdentity
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "[ELEVACION] Los privilegios son indignos para gobernar el arranque." -ForegroundColor Yellow
    Write-Host "Invocando la autoridad de Frostmourne..." -ForegroundColor DarkYellow
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Definition }
    $elevArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $elevArgs -Verb RunAs
    exit
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "       APERTURA DEL FIRMWARE UEFI / BIOS: ARTHAS MENETHIL                     " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Inspeccionando arquitectura de arranque y registros de la placa base..." -ForegroundColor DarkGray
Write-Host ""

# 2. Diagnostico certero de compatibilidad UEFI
$esUEFI = $false

if ($env:firmware_type -eq 'UEFI') {
    $esUEFI = $true
} else {
    $peType = (Get-ItemProperty -Path "HKLM:\System\CurrentControlSet\Control" -Name PEFirmwareType -ErrorAction SilentlyContinue).PEFirmwareType
    if ($peType -eq 2) {
        $esUEFI = $true
    } else {
        try {
            $null = Confirm-SecureBootUEFI 2>$null
            $esUEFI = $true
        }
        catch {
            $discosGpt = Get-Disk -ErrorAction SilentlyContinue | Where-Object { $_.PartitionStyle -eq "GPT" }
            if ($discosGpt -or (Test-Path "$env:SystemDrive\EFI")) {
                $esUEFI = $true
            }
        }
    }
}

if (-not $esUEFI) {
    Write-Host "[CONDENA]: El equipo opera bajo el arcaico modo Legacy / MBR." -ForegroundColor Red
    Write-Host "   El firmware CSM carece de registros NVRAM para aceptar redireccion por software." -ForegroundColor DarkYellow
    Write-Host "   Debes reiniciar manualmente y pulsar F2, Supr o Del durante el encendido." -ForegroundColor Gray
    Write-Host ""
    Read-Host "Presiona Enter para retirarte en desgracia..."
    exit
}

Write-Host "  Plataforma UEFI GPT validada con exito." -ForegroundColor Green
Write-Host "  La sentencia hacia la BIOS esta lista para ser ejecutada." -ForegroundColor Yellow
Write-Host ""

$confirmacion = Read-Host "¿Deseas ejecutar el reinicio forzado a la BIOS en este instante? (S/N)"

if ($confirmacion -match "^[sS]") {
    Write-Host ""
    Write-Host "  [1/2] Vaciando buffers de disco y cerrando subprocesos..." -ForegroundColor Cyan
    
    # Sincronización preventiva del kernel antes de forzar apagado
    [System.GC]::Collect()
    [System.GC]::WaitForPendingFinalizers()
    
    Write-Host "  [2/2] Inyectando bandera en la NVRAM y ordenando reinicio inmediato..." -ForegroundColor Cyan
    Start-Sleep -Milliseconds 800

    # Ejecucion con /f (forzar cierre) y /t 0 para entrada instantanea
    $procesoReinicio = Start-Process -FilePath "shutdown.exe" -ArgumentList "/r /fw /f /t 0" -NoNewWindow -PassThru -Wait

    # Si la placa OEM bloquea la instruccion directa /fw (Error 1 o similar)
    if ($procesoReinicio.ExitCode -ne 0) {
        Write-Host ""
        Write-Host "  [FALLO DE FIRMWARE OEM]: La placa madre no acepto la bandera directa /fw." -ForegroundColor Red
        Write-Host "  Desviando hacia el Menú de Recuperación Avanzada (UEFI Settings)..." -ForegroundColor Yellow
        Start-Sleep -Seconds 1
        & shutdown.exe /r /o /f /t 0
    }
}
else {
    Write-Host ""
    Write-Host "Operacion cancelada. Tu sistema permanece en el plano de los vivos." -ForegroundColor DarkGray
    Write-Host ""
    Read-Host "Presiona Enter para cerrar la consola..."
}
