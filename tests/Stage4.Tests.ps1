# Pruebas unitarias y regresiones de Etapa 4 (7 modulos de seguridad, cuentas, suministros, drivers y actualizador)
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:Ps1Dir = Join-Path $script:RepoRoot "EJECUTABLES\PS1"
    $script:Stage4Files = @(
        "Actualizador_LaPlaga.ps1",
        "AuditoriaSuministros_LaPlaga.ps1",
        "InvocadorDrivers_LaPlaga.ps1",
        "GestorCuentas_LaPlaga.ps1",
        "ExtractorLicenciaOEM_LaPlaga.ps1",
        "InvocadorSpicetify_LaPlaga.ps1",
        "Invocar_Titus_LaPlaga.ps1"
    )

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

Describe "Higiene, seguridad y compatibilidad PS 5.1/7+ en Etapa 4" {
    It "Modulo <name> no usa Get-WmiObject/gwmi, [wmiclass], Pause, ReadKey, Invoke-Expression, iex ni -AsPlainText" -ForEach @(
        @{ name = "Actualizador_LaPlaga.ps1" },
        @{ name = "AuditoriaSuministros_LaPlaga.ps1" },
        @{ name = "InvocadorDrivers_LaPlaga.ps1" },
        @{ name = "GestorCuentas_LaPlaga.ps1" },
        @{ name = "ExtractorLicenciaOEM_LaPlaga.ps1" },
        @{ name = "InvocadorSpicetify_LaPlaga.ps1" },
        @{ name = "Invocar_Titus_LaPlaga.ps1" }
    ) {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir $name)
        $code | Should -Not -Match '\b(?:Get-WmiObject|gwmi)\b'
        $code | Should -Not -Match '\[wmiclass\]'
        $code | Should -Not -Match '(?m)(?:^|;)\s*pause\b'
        $code | Should -Not -Match '\.ReadKey\('
        $code | Should -Not -Match '\bInvoke-Expression\b'
        $code | Should -Not -Match '\biex\b'
        $code | Should -Not -Match '-AsPlainText'
        $code | Should -Match 'Import-Module\s+-Name\s+\$commonLibPath'
    }
}

Describe "Actualizador_LaPlaga.ps1 - SHA256SUMS, Authenticode y URL segura" {
    It "Exige SHA256SUMS.txt, Get-FileHash, rechaza HashMismatch/NotTrusted, usa ACL privada y protege gh cli" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "Actualizador_LaPlaga.ps1")
        $code | Should -Match 'SHA256SUMS\.txt'
        $code | Should -Match 'Get-FileHash'
        $code | Should -Match 'HashMismatch'
        $code | Should -Match 'NotTrusted'
        $code | Should -Match 'MaximumRedirection\s+0'
        $code | Should -Match '\(\$ghJson\s+-join\s+"`n"\)\s*\|\s*ConvertFrom-Json'
        $code | Should -Match 'ExpectedSha256'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        $code | Should -Match 'Set-PrivateDirAcl'
    }

    It "ConvertFrom-Sha256SumsText y Get-SafeReleaseUrl reales funcionan y bloquean traversal" {
        $path = Join-Path $script:Ps1Dir "Actualizador_LaPlaga.ps1"
        . (Import-AstFunction -FilePath $path -FunctionName "ConvertFrom-Sha256SumsText")
        . (Import-AstFunction -FilePath $path -FunctionName "Get-SafeReleaseUrl")

        $h1 = "A" * 64
        $h2 = "b" * 64
        $sample = "# comment`n$h1  SoftTech_Suite.exe`n$h2 *./SoftTech_Setup.exe`ninvalid line"
        $map = ConvertFrom-Sha256SumsText -Content $sample
        $map.Count | Should -Be 2
        $map["softtech_suite.exe"] | Should -Be ("A" * 64)
        $map["softtech_setup.exe"] | Should -Be ("B" * 64)

        (Get-SafeReleaseUrl -CandidateUrl "https://github.com/SirDurand1708/SoftTech/releases/tag/v4.5.1" -Owner "SirDurand1708" -Repo "SoftTech") | Should -Be "https://github.com/SirDurand1708/SoftTech/releases/tag/v4.5.1"
        (Get-SafeReleaseUrl -CandidateUrl "https://github.com/SirDurand1708/SoftTech/../OtherRepo/releases" -Owner "SirDurand1708" -Repo "SoftTech") | Should -Be "https://github.com/SirDurand1708/SoftTech/releases"
        (Get-SafeReleaseUrl -CandidateUrl "https://evil.example/payload" -Owner "SirDurand1708" -Repo "SoftTech") | Should -Be "https://github.com/SirDurand1708/SoftTech/releases"
    }
}

Describe "AuditoriaSuministros_LaPlaga.ps1 - --source winget, firma Microsoft anclada y WAN" {
    It "Todas las llamadas winget install incluyen --source winget y valida CN=Microsoft Corporation" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "AuditoriaSuministros_LaPlaga.ps1")
        $installLines = @($code -split "`n" | Where-Object { $_ -match 'install\s+--id\s+' })
        $installLines.Count | Should -BeGreaterThan 0
        foreach ($line in $installLines) {
            $line | Should -Match '--source\s+winget'
        }
        $code | Should -Match '\$env:SystemDrive'
        $code | Should -Match 'Test-SoftTechWan'
        $code | Should -Match 'CN=Microsoft Corporation,'
        $code | Should -Match '55c92734-d682-4d71-98e3-d6ec3f16059f'
    }
}

Describe "InvocadorDrivers_LaPlaga.ps1 - Intel ID, root drive y validacion INF" {
    It "Usa Intel.IntelDriverAndSupportAssistant, preserva raiz de unidad, EscapeDataString y confirma INF" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "InvocadorDrivers_LaPlaga.ps1")
        $code | Should -Match 'Intel\.IntelDriverAndSupportAssistant'
        $code | Should -Not -Match 'Intel\.DriverAndSupportAssistant'
        $code | Should -Match 'EscapeDataString'
        $code | Should -Match ([regex]::Escape('^[A-Za-z]:\\$'))
        $code | Should -Match 'DriveLetter\.TrimEnd'
        $code | Should -Match 'ReparsePoint'
        $code | Should -Match 'Assert-SoftTechAdmin'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
    }
}

Describe "GestorCuentas_LaPlaga.ps1 - Endurecimiento OWASP, SID S-1-5-32-544 y sin takeown localizado" {
    It "Usa AsSecureString, ZeroFreeBSTR, icacls /setowner por SID, SystemRoot y aborta en desatendido" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "GestorCuentas_LaPlaga.ps1")
        $code | Should -Match '-AsSecureString'
        $code | Should -Match 'ZeroFreeBSTR'
        $code | Should -Match 'S-1-5-32-544'
        $code | Should -Match '/setowner'
        $code | Should -Not -Match 'takeown\.exe.*/D\s+Y'
        $code | Should -Match '\$env:SystemRoot'
        $code | Should -Not -Match '(?i)c:\\windows\\serviceprofiles'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        $code | Should -Match 'Test-SecureStringsEqual'
    }
}

Describe "ExtractorLicenciaOEM_LaPlaga.ps1 - Base24 con N, filtro Windows y sin ScriptBlock::Create" {
    It "Filtra por ApplicationID Windows, lee RequestMessage.RequestUri (PS 7) y agrupa HTML regex" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "ExtractorLicenciaOEM_LaPlaga.ps1")
        $code | Should -Match '55c92734-d682-4d71-98e3-d6ec3f16059f'
        $code | Should -Match 'Get-SoftTechFolder'
        $code | Should -Not -Match 'ScriptBlock\]::Create'
        $code | Should -Match 'RequestMessage\.RequestUri'
        $code | Should -Match ([regex]::Escape('(?:<!DOCTYPE\s+html|<html\b)'))
        $code | Should -Match 'Get-FileHash'
    }

    It "Test-ValidProductKey real acepta claves Windows 8/10/11 con N y rechaza invalidas" {
        . (Import-AstFunction -FilePath (Join-Path $script:Ps1Dir "ExtractorLicenciaOEM_LaPlaga.ps1") -FunctionName "Test-ValidProductKey")
        (Test-ValidProductKey -Candidate "VK7JG-NPHTM-C97JM-9MPGT-3V66T") | Should -BeTrue
        (Test-ValidProductKey -Candidate "BBBBB-CCCCC-DDDDD-FFFFF-GGGGG") | Should -BeTrue
        (Test-ValidProductKey -Candidate "NNNNN-CCCCC-DDDDD-FFFFF-GGGGG") | Should -BeFalse
        (Test-ValidProductKey -Candidate "AAAAA-EEEEE-IIIII-OOOOO-UUUUU") | Should -BeFalse
        (Test-ValidProductKey -Candidate "BBBBB-CCCCC-DDDDD-FFFFF-GGGG;calc") | Should -BeFalse
    }
}

Describe "InvocadorSpicetify_LaPlaga.ps1 - runas.exe System32, escape preservado y sin iex" {
    It "Usa System32\runas.exe con escape exacto \`$scriptSelf\` y verifica SHA-256 antes de ejecutar" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "InvocadorSpicetify_LaPlaga.ps1")
        $code | Should -Match 'System32\\runas\.exe'
        $code | Should -Match ([regex]::Escape('\`"$scriptSelf\`"'))
        $code | Should -Match 'Test-SoftTechWan'
        $code | Should -Match 'Get-FileHash'
        $code | Should -Match ([regex]::Escape('(?:<!DOCTYPE\s+html|<html\b)'))
    }
}

Describe "Invocar_Titus_LaPlaga.ps1 - Aborto desatendido, RequestMessage.RequestUri y -File" {
    It "Aborta en desatendido, usa Test-SoftTechWan (sin Test-Connection) y ejecuta -File tras SHA-256" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:Ps1Dir "Invocar_Titus_LaPlaga.ps1")
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        $code | Should -Match 'Test-SoftTechWan'
        $code | Should -Not -Match '\bTest-Connection\b'
        $code | Should -Match 'RequestMessage\.RequestUri'
        $code | Should -Match 'Get-FileHash'
        $code | Should -Match '[''"]-File[''"]'
    }
}

Describe "CI Workflow (.github/workflows/ci.yml) - Gate LASTEXITCODE en PS 7 y PS 5.1" {
    It "Verifica LASTEXITCODE tras Test_Suite_SoftTech.ps1 y Generar_Manifiesto_SHA256.ps1 en ambos runtimes" {
        $ciRaw = Get-Content -LiteralPath (Join-Path $script:RepoRoot ".github\workflows\ci.yml") -Raw -Encoding UTF8
        $matchesExit = [regex]::Matches($ciRaw, 'if \(\$LASTEXITCODE -ne 0\) \{ exit \$LASTEXITCODE \}')
        $matchesExit.Count | Should -BeGreaterOrEqual 4
    }
}
