# Pruebas unitarias y regresiones de Etapa 3 (8 modulos de reparacion y diagnostico)
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:Ps1Dir = Join-Path $script:RepoRoot "EJECUTABLES\PS1"
    $script:Stage3Files = @(
        "RepararWindows_LaPlaga.ps1",
        "MaximoRendimiento_LaPlaga.ps1",
        "AuditoriaWiFi_LaPlaga.ps1",
        "OraculoHardware_LaPlaga.ps1",
        "BlindajeRestauracion_LaPlaga.ps1",
        "EntrarBIOS_LaPlaga.ps1",
        "RepararSpoolerImpresion_LaPlaga.ps1",
        "AnalizadorBSOD_LaPlaga.ps1"
    )

    function Get-CodeWithoutComments {
        param([string]$FilePath)
        $raw = Get-Content -LiteralPath $FilePath -Raw -Encoding UTF8
        return (($raw -split "`r?`n") | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
    }

    function Import-AstFunction {
        param(
            [string]$FilePath,
            [string]$FunctionName
        )
        $tokens = $null
        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($FilePath, [ref]$tokens, [ref]$errors)
        $fnAst = $ast.Find({
            param($node)
            $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $FunctionName
        }, $true)
        if (-not $fnAst) {
            throw "Funcion '$FunctionName' no encontrada en $FilePath"
        }
        return [scriptblock]::Create($fnAst.Extent.Text)
    }
}

Describe "Higiene y compatibilidad PS 5.1/7+ en Etapa 3" {
    It "Ninguno de los 8 modulos usa Get-WmiObject, [wmiclass], Pause ni ReadKey(" {
        foreach ($name in $script:Stage3Files) {
            $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir $name)
            $code | Should -Not -Match '\bGet-WmiObject\b'
            $code | Should -Not -Match '\[wmiclass\]'
            $code | Should -Not -Match '(?m)^\s*[Pp]ause\s*$'
            $code | Should -Not -Match '\.ReadKey\('
        }
    }

    It "Todos los 8 modulos importan defensivamente SoftTech.Common.psm1" {
        foreach ($name in $script:Stage3Files) {
            $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir $name)
            $code | Should -Match 'SoftTech\.Common\.psm1'
            $code | Should -Match 'Import-Module\s+-Name\s+\$commonLibPath'
        }
    }
}

Describe "AuditoriaWiFi_LaPlaga.ps1 - Regresion regex de estado, tasas y XML" {
    It "La regex anclada en el script reconoce Conectado/Connected y rechaza Desconectado/Disconnected" {
        $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir "AuditoriaWiFi_LaPlaga.ps1") -Raw -Encoding UTF8
        $raw | Should -Match '\^\(\?:conectado\|connected\)\$'
        $pattern = '^(?:conectado|connected)$'
        "Conectado"    | Should -Match $pattern
        "Connected"    | Should -Match $pattern
        "Desconectado" | Should -Not -Match $pattern
        "Disconnected" | Should -Not -Match $pattern
    }

    It "Soporta (Mbps) antes de ':' en tasas Rx/Tx, WPA3-Enterprise, exportacion XML y Test-SoftTechWan" {
        $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir "AuditoriaWiFi_LaPlaga.ps1") -Raw -Encoding UTF8
        $raw | Should -Match ([regex]::Escape('Receive rate)(?:\s*\([^)]+\))?'))
        $raw | Should -Match 'WPA\[23\]\?\$'
        $raw | Should -Match 'netsh\.exe wlan export profile'
        $raw | Should -Match 'Test-SoftTechWan'

        $sampleLine = "    Velocidad de recepción (Mbps)     : 866.7"
        $fn = Import-AstFunction -FilePath (Join-Path $script:Ps1Dir "AuditoriaWiFi_LaPlaga.ps1") -FunctionName "Get-FirstRegexValue"
        . $fn
        (Get-FirstRegexValue -Text $sampleLine -Pattern '(?:Velocidad de recepci.?n|Receive rate)(?:\s*\([^)]+\))?\s*:\s*(.+)$' -Default "N/A") | Should -Be "866.7"
    }
}

Describe "MaximoRendimiento_LaPlaga.ps1 - GUIDs agnosticos, sub_usb y S0ix" {
    It "No usa sub_usb, usa GUID oficial USB, Win32_PowerPlan y aisla bloque disponible de powercfg /a" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "MaximoRendimiento_LaPlaga.ps1")
        $code | Should -Not -Match '\bsub_usb\b'
        $code | Should -Match '2a737441-1930-4402-8d77-b2bebba308a3'
        $code | Should -Match 'Win32_PowerPlan'
        $code | Should -Match '\$availableBlock'
    }

    It "Extract-GuidFromText real extrae GUID sin depender del idioma" {
        $fn = Import-AstFunction -FilePath (Join-Path $script:Ps1Dir "MaximoRendimiento_LaPlaga.ps1") -FunctionName "Extract-GuidFromText"
        . $fn
        (Extract-GuidFromText -Text "GUID de combinaci¢n de energ¡a: e9a42b02-d5df-448d-aa00-03f14749eb61  (M ximo rendimiento)") | Should -Be "e9a42b02-d5df-448d-aa00-03f14749eb61"
        (Extract-GuidFromText -Text "Power Scheme GUID: 8C5E7FDA-E8BF-4A96-9A85-A6E23A8C635C  (High performance)") | Should -Be "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
        (Extract-GuidFromText -Text "Microsoft:PowerPlan\{381b4222-f694-41f0-9685-ff5bb260df2e}") | Should -Be "381b4222-f694-41f0-9685-ff5bb260df2e"
    }
}

Describe "OraculoHardware_LaPlaga.ps1 - SMART multi-disco, DDR, VRAM y batteryreport" {
    It "No bloquea alerta SMART en Count -eq 1 ni colisiona por Split(' ')[0]" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "OraculoHardware_LaPlaga.ps1")
        $code | Should -Not -Match 'Count\s*-eq\s*1'
        $code | Should -Not -Match "Split\(' '\)\[0\]"
        $code | Should -Match 'Get-StorageReliabilityCounter'
        $code | Should -Match 'WildcardPattern\]::Escape'
        $code | Should -Match '\(\?:</span>\)\?'
    }

    It "Get-DdrType real mapea SMBIOSMemoryType correctamente y ConvertTo-VramBytes maneja int32 negativo" {
        $oraculoPath = Join-Path $script:Ps1Dir "OraculoHardware_LaPlaga.ps1"
        . (Import-AstFunction -FilePath $oraculoPath -FunctionName "Get-DdrType")
        . (Import-AstFunction -FilePath $oraculoPath -FunctionName "ConvertTo-VramBytes")

        (Get-DdrType -SmbiosType 26 -LegacyType 0) | Should -Be "DDR4"
        (Get-DdrType -SmbiosType 34 -LegacyType 0) | Should -Be "DDR5"
        (Get-DdrType -SmbiosType 35 -LegacyType 0) | Should -Be "LPDDR5"
        (Get-DdrType -SmbiosType 0  -LegacyType 19) | Should -Be "DDR2"
        (ConvertTo-VramBytes -RawVal ([int]-2147483648)) | Should -Be 2147483648
    }
}

Describe "EntrarBIOS_LaPlaga.ps1 - Deteccion UEFI, confirmacion estricta y modo desatendido" {
    It "No usa Test-Path sobre EFI, verifica PEFirmwareType/firmware_type, aborta en desatendido y exige S/SI/Y/YES exacto" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "EntrarBIOS_LaPlaga.ps1")
        $code | Should -Not -Match 'Test-Path.*EFI'
        $code | Should -Match 'PEFirmwareType'
        $code | Should -Match 'firmware_type'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        "salir" | Should -Not -Match '^(?i)(?:s|si|sí|y|yes)$'
        "si"    | Should -Match '^(?i)(?:s|si|sí|y|yes)$'
    }
}

Describe "RepararSpoolerImpresion_LaPlaga.ps1 - UAC, trabajos con coma y modo desatendido" {
    It "Invoca Assert-SoftTechAdmin, soporta SOFTTECH_UNATTENDED y limpia solo sufijo , <id> en Win32_PrintJob" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "RepararSpoolerImpresion_LaPlaga.ps1")
        $code | Should -Match 'Assert-SoftTechAdmin'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        $code | Should -Match ',\\s\*\\d\+\$'
        ("HP Office, Floor 2, 42" -replace ',\s*\d+$', '').Trim() | Should -Be "HP Office, Floor 2"
    }
}

Describe "AnalizadorBSOD_LaPlaga.ps1 - WER 1001, hex 0x y limite de 4 MB" {
    It "Filtra ProviderName WER-SystemErrorReporting y limita lectura de dump a 4 MB" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "AnalizadorBSOD_LaPlaga.ps1")
        $code | Should -Match 'Microsoft-Windows-WER-SystemErrorReporting'
        $code | Should -Match '4\s*\*\s*1024\s*\*\s*1024'
    }

    It "Format-BugCheckHex real normaliza prefijo 0x en minuscula y cuerpo en mayuscula" {
        . (Import-AstFunction -FilePath (Join-Path $script:Ps1Dir "AnalizadorBSOD_LaPlaga.ps1") -FunctionName "Format-BugCheckHex")
        (Format-BugCheckHex -RawCode "0X0000011a") | Should -BeExactly "0x0000011A"
        (Format-BugCheckHex -RawCode "0x50")       | Should -BeExactly "0x00000050"
    }
}

Describe "BlindajeRestauracion_LaPlaga.ps1 y RepararWindows_LaPlaga.ps1" {
    It "BlindajeRestauracion restaura SystemRestorePointCreationFrequency en finally, usa SystemDrive y ErrorAction Stop" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "BlindajeRestauracion_LaPlaga.ps1")
        $code | Should -Match '(?s)finally\s*\{.*SystemRestorePointCreationFrequency'
        $code | Should -Match '\$env:SystemDrive'
        $code | Should -Match 'Enable-ComputerRestore\s+-Drive\s+\$sysDriveRoot\s+-ErrorAction\s+Stop'
    }

    It "RepararWindows evalua DISM irreparable, verifica netsh LASTEXITCODE, usa ReadToEndAsync y SystemDrive" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "RepararWindows_LaPlaga.ps1")
        $code | Should -Match 'StandardOutputEncoding'
        $code | Should -Match 'ReadToEndAsync\(\)'
        $code | Should -Match '\$env:SystemDrive'
        $code | Should -Match 'no se puede reparar'
        $code | Should -Match '\$winsockExit\s*=\s*\$LASTEXITCODE'
    }
}
