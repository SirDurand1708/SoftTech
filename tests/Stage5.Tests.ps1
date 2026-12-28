# Pruebas unitarias y regresiones de Etapa 5 + Invariante global 28/28 modulos
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeDiscovery {
    $discRepoRoot = Split-Path -Parent $PSScriptRoot
    $discPs1Dir = Join-Path $discRepoRoot "EJECUTABLES\PS1"
    $script:AllModulesDiscovery = @(Get-ChildItem -LiteralPath $discPs1Dir -Filter "*.ps1" | Sort-Object Name | ForEach-Object { @{ name = $_.Name } })
}

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:Ps1Dir = Join-Path $script:RepoRoot "EJECUTABLES\PS1"
    $script:AllModulesRun = @(Get-ChildItem -LiteralPath $script:Ps1Dir -Filter "*.ps1" | Sort-Object Name)

    function Get-CodeWithoutComments {
        param([string]$FilePath)
        $raw = Get-Content -LiteralPath $FilePath -Raw -Encoding UTF8
        $tokens = $null
        $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseInput($raw, [ref]$tokens, [ref]$errors)
        if ($errors -and $errors.Count -gt 0) {
            throw "Errores de sintaxis AST en ${FilePath}: $($errors[0].Message)"
        }
        $comments = @($tokens | Where-Object { $_.Kind -eq 'Comment' } | Sort-Object { $_.Extent.StartOffset } -Descending)
        $sb = [System.Text.StringBuilder]::new($raw)
        foreach ($c in $comments) {
            [void]$sb.Remove($c.Extent.StartOffset, ($c.Extent.EndOffset - $c.Extent.StartOffset))
        }
        return $sb.ToString()
    }

    function Import-AstFunction {
        param(
            [string]$FilePath,
            [string]$FunctionName
        )
        $tokens = $null
        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($FilePath, [ref]$tokens, [ref]$errors)
        if ($errors -and $errors.Count -gt 0) {
            throw "Errores de sintaxis AST en ${FilePath}: $($errors[0].Message)"
        }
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

Describe "Invariante Global 28/28 modulos - SoftTech.Common.psm1, higiene y desatendido" {
    It "Exactamente 28 modulos existen en EJECUTABLES\PS1" {
        $script:AllModulesRun.Count | Should -Be 28
    }

    It "Modulo <name> cumple contrato global (SoftTech.Common, SOFTTECH_UNATTENDED y cero APIs prohibidas)" -ForEach $script:AllModulesDiscovery {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir $name)
        $code | Should -Match 'Import-Module\s+-Name\s+\$commonLibPath'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        $code | Should -Not -Match '\b(?:Get-WmiObject|gwmi)\b'
        $code | Should -Not -Match '\[wmiclass\]'
        $code | Should -Not -Match '(?m)(?:^|[;{}|&])\s*pause\b'
        $code | Should -Not -Match '\$Host\.UI\.RawUI\.ReadKey\('
        $code | Should -Not -Match '\bInvoke-Expression\b'
        $code | Should -Not -Match '\biex\b'
        $code | Should -Not -Match '-AsPlainText'
    }
}

Describe "GenerarInforme_LaPlaga.ps1 - Escape HTML completo y telemetria segura" {
    It "Codifica campos de usuario y hardware, usa SystemDrive, Win32_Battery y Get-SoftTechFolder" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "GenerarInforme_LaPlaga.ps1")
        $code | Should -Match '\$env:SystemDrive'
        $code | Should -Match 'Win32_Battery'
        $code | Should -Match 'Get-SoftTechFolder'
        foreach ($varName in @('clienteRaw', 'tipoServicioRaw', 'observacionesRaw', 'tecnicoRaw', 'hostName', 'fabricante', 'modelo', 'serial', 'nombreCpu', 'discoModelo', 'nombreGpu', 'nombreSO', 'saludBateria', 'sysDrive')) {
            $code | Should -Match ("ConvertTo-SafeHtml\s+-Value\s+\$" + $varName + "\b")
        }
    }

    It "ConvertTo-SafeHtml real escapa caracteres XSS y tolera vacios" {
        . (Import-AstFunction -FilePath (Join-Path $script:Ps1Dir "GenerarInforme_LaPlaga.ps1") -FunctionName "ConvertTo-SafeHtml")
        (ConvertTo-SafeHtml -Value '<script>alert("x") & ''y''</script>') | Should -Be '&lt;script&gt;alert(&quot;x&quot;) &amp; &#39;y&#39;&lt;/script&gt;'
        (ConvertTo-SafeHtml -Value "") | Should -Be ""
        (ConvertTo-SafeHtml -Value $null) | Should -Be ""
    }
}

Describe "InvocadorGodMode_LaPlaga.ps1 y ProbadorPerifericos_LaPlaga.ps1" {
    It "GodMode usa shell:::, ReleaseComObject, Get-SoftTechFolder, guarda EOF y aborta en desatendido" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "InvocadorGodMode_LaPlaga.ps1")
        $code | Should -Match 'shell:::\{ED7BA470-8E54-465E-825C-99712043E01C\}'
        $code | Should -Match 'ReleaseComObject'
        $code | Should -Match 'Get-SoftTechFolder'
        $code | Should -Match 'IsNullOrEmpty\(\$opcion\)'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
    }

    It "ProbadorPerifericos usa Get-SoftTechFolder, IsInputRedirected, guarda EOF y reenvia streams STA" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "ProbadorPerifericos_LaPlaga.ps1")
        $code | Should -Match 'Get-SoftTechFolder'
        $code | Should -Match 'IsInputRedirected'
        $code | Should -Match 'Streams\.Information'
        $code | Should -Match 'IsNullOrEmpty\(\$opcion\)'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
    }
}

Describe "MantenimientoExpres_LaPlaga.ps1 - GUID USB, CIM, junctions y frecuencia" {
    It "Usa GUID USB 48e6b7a6-50f5-4782-a5d4-53bb8f07e226, restaura frecuencia en un bloque finally AST y verifica ancestros ReparsePoint" {
        $path = Join-Path $script:Ps1Dir "MantenimientoExpres_LaPlaga.ps1"
        $code = Get-CodeWithoutComments -FilePath $path
        $code | Should -Match '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
        $code | Should -Not -Match '48e6b7a6-50f5-4760-a54b-ebc0d4f137e4'
        $code | Should -Match 'Win32_PowerPlan'
        $code | Should -Match 'Test-NoReparseAncestors'
        $code | Should -Match '\$child\.Name\s+-ieq\s+''SoftTech'''

        $tokens = $null; $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
        $errors.Count | Should -Be 0
        $finallyBlocks = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.TryStatementAst] -and $null -ne $n.Finally }, $true) |
            Where-Object { $_.Finally.Extent.Text -match 'SystemRestorePointCreationFrequency' })
        $finallyBlocks.Count | Should -BeGreaterThan 0
    }
}

Describe "Purificador_Descargas_LaPlaga.ps1 - Sin Shell.Application, VBS Unicode y deteccion de daemon PS" {
    It "Usa Get-SoftTechFolder -Name Downloads, VBS Unicode, Win32_Process daemon, ErrorAction Stop y guarda EOF" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "Purificador_Descargas_LaPlaga.ps1")
        $code | Should -Match 'Get-SoftTechFolder\s+-Name\s+"Downloads"'
        $code | Should -Not -Match 'Shell\.Application'
        $code | Should -Match 'System32\\wscript\.exe'
        $code | Should -Match '\[System\.Text\.Encoding\]::Unicode'
        $code | Should -Match 'Win32_Process'
        $code | Should -Match 'Remove-Item\s+-LiteralPath\s+\$r\s+-Force\s+-ErrorAction\s+Stop'
        $code | Should -Match 'Replace\(''"'', ''""''\)'
    }
}

Describe "RepararBarraTareas, RepararConexion y RepararWindowsUpdate" {
    It "RepararBarraTareas usa timeout con Kill/Dispose en wsreset, AppXManifest y build 22000" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "RepararBarraTareas_LaPlaga.ps1")
        $code | Should -Match 'WaitForExit\(30000\)'
        $code | Should -Match '\$pWs\.Kill\(\)'
        $code | Should -Match 'AppXManifest\.xml'
        $code | Should -Match '22000'
    }

    It "RepararConexion usa Test-SoftTechWan, log GUID y fail-closed ReparsePoint en hosts" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "RepararConexion_LaPlaga.ps1")
        $code | Should -Match 'Test-SoftTechWan'
        $code | Should -Match 'softtech_ipreset_'
        $code | Should -Match 'if\s*\(-not\s+\$hostsItem\)'
        $code | Should -Match 'ReparsePoint'
    }

    It "RepararWindowsUpdate asigna msiserver=Manual (nunca Automatic) y verifica DLLs antes de regsvr32" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "RepararWindowsUpdate_LaPlaga.ps1")
        $code | Should -Match '"msiserver"\s*=\s*"Manual"'
        $code | Should -Not -Match '"msiserver"\s*=\s*"Automatic"'
        $code | Should -Match 'Test-Path\s+-LiteralPath\s+\$dllFull'
        $code | Should -Match 'Stop-ServiceAndWait'
    }
}
