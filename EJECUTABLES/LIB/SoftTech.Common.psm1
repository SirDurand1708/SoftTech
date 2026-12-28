# ==============================================================================
#   SOFTTECH SOVEREIGN - MICRO-LIBRERIA COMPARTIDA (EJECUTABLES\LIB)
#   Compatible con Windows PowerShell 5.1 y PowerShell 7+
# ==============================================================================

function Initialize-SoftTechConsole {
    param(
        [string]$Title = ""
    )
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
    } catch {
        Write-Verbose "No se pudo configurar codificacion UTF-8 de consola: $($_.Exception.Message)"
    }
    if (-not [string]::IsNullOrWhiteSpace($Title)) {
        try {
            if ([System.Console]::Title -or $null -ne $Host.UI.RawUI.WindowTitle) {
                $Host.UI.RawUI.WindowTitle = $Title
            }
        } catch {
            Write-Verbose "No se pudo asignar titulo de ventana: $($_.Exception.Message)"
        }
    }
}

function Test-SoftTechAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-SoftTechAdmin {
    param(
        [Parameter(Mandatory = $true)][string]$ScriptPath,
        [string[]]$PassThruArgs = @()
    )
    if (Test-SoftTechAdmin) {
        return $true
    }
    if ([Console]::IsInputRedirected -or $env:SOFTTECH_UNATTENDED -eq "1") {
        Write-Warning "Se requieren privilegios de Administrador (ejecucion no interactiva/desatendida)."
        return $false
    }
    if (-not (Test-Path -LiteralPath $ScriptPath)) {
        Write-Warning "No se encontro el script para auto-elevacion: $ScriptPath"
        return $false
    }
    try {
        $hostExe = (Get-Process -Id $PID).Path
        $quotedExtras = foreach ($arg in $PassThruArgs) {
            if ($null -eq $arg) { continue }
            if ($arg.Length -eq 0 -or $arg -match '[\s"]') {
                "`"$($arg.Replace('"', '\"'))`""
            } else {
                $arg
            }
        }
        $argList = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$ScriptPath`"") + @($quotedExtras)
        $proc = Start-Process -FilePath $hostExe -ArgumentList $argList -Verb RunAs -Wait -PassThru
        if ($proc) {
            exit $proc.ExitCode
        }
        exit 2
    } catch {
        Write-Warning "Elevacion UAC cancelada o denegada: $($_.Exception.Message)"
        exit 2
    }
}

function Wait-SoftTechExit {
    param(
        [string]$Prompt = "Presiona Enter para continuar...",
        [int]$ExitCode = 0
    )
    if ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected) {
        return
    }
    try {
        [void](Read-Host $Prompt)
    } catch {
        Write-Verbose "Lectura de pausa omitida: $($_.Exception.Message)"
    }
}

function Test-SoftTechWan {
    param(
        [string]$TargetHost = "1.1.1.1",
        [int]$Port = 443,
        [int]$TimeoutMs = 1500
    )
    $tcp = $null
    $iar = $null
    try {
        $tcp = [System.Net.Sockets.TcpClient]::new()
        $iar = $tcp.BeginConnect($TargetHost, $Port, $null, $null)
        $connected = $iar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)
        if (-not $connected) {
            return $false
        }
        $tcp.EndConnect($iar)
        return $true
    } catch {
        Write-Verbose "Fallo sonda WAN ${TargetHost}:${Port} - $($_.Exception.Message)"
        return $false
    } finally {
        if ($iar -and $iar.AsyncWaitHandle) {
            try { $iar.AsyncWaitHandle.Dispose() } catch { Write-Verbose $_.Exception.Message }
        }
        if ($tcp) {
            try { $tcp.Dispose() } catch { Write-Verbose $_.Exception.Message }
        }
    }
}

function Get-SoftTechFolder {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet("Desktop", "Documents", "Downloads", "LocalAppData", "Temp")]
        [string]$Name
    )
    switch ($Name) {
        "Desktop"      { return [Environment]::GetFolderPath("Desktop") }
        "Documents"    { return [Environment]::GetFolderPath("MyDocuments") }
        "LocalAppData" { return [Environment]::GetFolderPath("LocalApplicationData") }
        "Temp"         { return [System.IO.Path]::GetTempPath().TrimEnd('\', '/') }
        "Downloads" {
            $shell = $null
            $nsFolder = $null
            $selfItem = $null
            try {
                $shell = New-Object -ComObject Shell.Application
                $nsFolder = $shell.NameSpace("shell:Downloads")
                if ($nsFolder) {
                    $selfItem = $nsFolder.Self
                    if ($selfItem -and -not [string]::IsNullOrWhiteSpace($selfItem.Path)) {
                        return $selfItem.Path
                    }
                }
            } catch {
                Write-Verbose "Fallback Downloads por error COM: $($_.Exception.Message)"
            } finally {
                if ($selfItem) { try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($selfItem) } catch { Write-Verbose $_.Exception.Message } }
                if ($nsFolder) { try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($nsFolder) } catch { Write-Verbose $_.Exception.Message } }
                if ($shell) { try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch { Write-Verbose $_.Exception.Message } }
            }
            return (Join-Path $env:USERPROFILE "Downloads")
        }
    }
}

function Write-SoftTechModuleResult {
    param(
        [Parameter(Mandatory = $true)][string]$ModuleId,
        [int]$ExitCode = 0,
        [string]$Status = "OK",
        [hashtable]$Data = @{}
    )
    $resultPath = $env:SOFTTECH_RESULT_FILE
    if ([string]::IsNullOrWhiteSpace($resultPath)) {
        return
    }
    try {
        $payload = [ordered]@{
            moduleId  = $ModuleId
            exitCode  = $ExitCode
            status    = $Status
            timestamp = (Get-Date).ToString("o")
            data      = $Data
        }
        $json = $payload | ConvertTo-Json -Depth 6
        [System.IO.File]::WriteAllText($resultPath, $json, [System.Text.UTF8Encoding]::new($false))
    } catch {
        Write-Warning "No se pudo escribir resultado del modulo '$ModuleId': $($_.Exception.Message)"
    }
}

Export-ModuleMember -Function Initialize-SoftTechConsole, Test-SoftTechAdmin, Assert-SoftTechAdmin, Wait-SoftTechExit, Test-SoftTechWan, Get-SoftTechFolder, Write-SoftTechModuleResult
