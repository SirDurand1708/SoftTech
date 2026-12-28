# Pruebas finales de Etapa 6 (Test Suite sin iex, sincronia de VERSION y ejecucion real en vivo)
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeDiscovery {
    $script:InteractiveAbortScripts = @(
        @{ Script = "EntrarBIOS_LaPlaga.ps1" },
        @{ Script = "GestorCuentas_LaPlaga.ps1" },
        @{ Script = "Invocar_Titus_LaPlaga.ps1" },
        @{ Script = "InvocadorGodMode_LaPlaga.ps1" },
        @{ Script = "ProbadorPerifericos_LaPlaga.ps1" }
    )
}

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:Ps1Dir = Join-Path $script:RepoRoot "EJECUTABLES\PS1"
    $script:HostPsExe = (Get-Process -Id $PID).Path
    $script:ExpectedVersion = (Get-Content -LiteralPath (Join-Path $script:RepoRoot "VERSION") -Raw -Encoding UTF8).Trim()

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

    function Invoke-ModuleUnattended {
        param(
            [Parameter(Mandatory = $true)][string]$ScriptName,
            [int]$TimeoutMs = 15000
        )
        $scriptPath = Join-Path $script:Ps1Dir $ScriptName
        $tmpResult = Join-Path ([System.IO.Path]::GetTempPath()) ("softtech_p6_" + [guid]::NewGuid().ToString("N") + ".json")
        $proc = $null
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $script:HostPsExe
            $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $psi.RedirectStandardInput = $true
            $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
            $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.EnvironmentVariables["SOFTTECH_UNATTENDED"] = "1"
            $psi.EnvironmentVariables["SOFTTECH_RESULT_FILE"] = $tmpResult

            $proc = [System.Diagnostics.Process]::Start($psi)
            $proc.StandardInput.Close()
            $outTask = $proc.StandardOutput.ReadToEndAsync()
            $errTask = $proc.StandardError.ReadToEndAsync()
            $completed = $proc.WaitForExit($TimeoutMs)
            if (-not $completed) {
                try { $proc.Kill() } catch { Write-Verbose $_.Exception.Message }
                return [PSCustomObject]@{ Completed = $false; ExitCode = -1; StdOut = ""; StdErr = ""; Result = $null }
            }
            $stdout = $outTask.GetAwaiter().GetResult()
            $stderr = $errTask.GetAwaiter().GetResult()
            $resObj = $null
            if (Test-Path -LiteralPath $tmpResult) {
                $resObj = Get-Content -LiteralPath $tmpResult -Raw -Encoding UTF8 | ConvertFrom-Json
            }
            return [PSCustomObject]@{
                Completed = $true
                ExitCode  = $proc.ExitCode
                StdOut    = $stdout
                StdErr    = $stderr
                Result    = $resObj
            }
        } finally {
            if ($proc) { $proc.Dispose() }
            if (Test-Path -LiteralPath $tmpResult) {
                Remove-Item -LiteralPath $tmpResult -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

Describe "Test_Suite_SoftTech.ps1 - Fase 6 sin Invoke-Expression" {
    It "No contiene Invoke-Expression ni stubs function Pause, y usa -File + SOFTTECH_UNATTENDED + SOFTTECH_RESULT_FILE" {
        $code = Get-CodeWithoutComments -FilePath (Join-Path $script:RepoRoot "Test_Suite_SoftTech.ps1")
        $code | Should -Not -Match '\bInvoke-Expression\b'
        $code | Should -Not -Match 'function\s+[Pp]ause\b'
        $code | Should -Match '-File\s+`"\$scriptPath`"'
        $code | Should -Match 'SOFTTECH_UNATTENDED'
        $code | Should -Match 'SOFTTECH_RESULT_FILE'
    }
}

Describe "Sincronia de VERSION en codigo, manifiesto y changelog" {
    It "Coincide con SoftTech_Manifest.json, Launcher, Instalar, Actualizador y CHANGELOG" {
        $v = $script:ExpectedVersion
        $v | Should -Match '^\d+\.\d+\.\d+$'

        $manifest = Get-Content -LiteralPath (Join-Path $script:RepoRoot "SoftTech_Manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
        $manifest.version | Should -Be $v

        $launcher = Get-Content -LiteralPath (Join-Path $script:RepoRoot "SoftTech_Launcher.ps1") -Raw -Encoding UTF8
        $launcher | Should -Match ([regex]::Escape("v$v"))

        $instalar = Get-Content -LiteralPath (Join-Path $script:RepoRoot "Instalar_SoftTech.ps1") -Raw -Encoding UTF8
        $instalar | Should -Match ([regex]::Escape($v))

        $updater = Get-Content -LiteralPath (Join-Path $script:Ps1Dir "Actualizador_LaPlaga.ps1") -Raw -Encoding UTF8
        $updater | Should -Match ([regex]::Escape("`$currentVersion = `"v$v`""))

        $changelog = Get-Content -LiteralPath (Join-Path $script:RepoRoot "CHANGELOG.md") -Raw -Encoding UTF8
        $changelog | Should -Match ([regex]::Escape("## [$v]"))
    }
}

Describe "Aborto seguro desatendido en vivo (ExitCode=2, Status=ABORTED)" {
    It "Script interactivo <Script> aborta en <= 15s con JSON ABORTED" -ForEach $script:InteractiveAbortScripts {
        $r = Invoke-ModuleUnattended -ScriptName $Script -TimeoutMs 15000
        $r.Completed | Should -BeTrue
        $r.ExitCode | Should -Be 2
        $r.Result | Should -Not -BeNullOrEmpty
        $r.Result.status | Should -Be "ABORTED"
        $r.Result.exitCode | Should -Be 2
    }
}

Describe "Lectura segura desatendida en vivo (ExtractorLicenciaOEM_LaPlaga.ps1)" {
    It "Retorna ExitCode=0, Status=OK y no filtra claves de 25 caracteres en stdout/stderr/JSON" {
        $r = Invoke-ModuleUnattended -ScriptName "ExtractorLicenciaOEM_LaPlaga.ps1" -TimeoutMs 35000
        $r.Completed | Should -BeTrue
        $r.ExitCode | Should -Be 0
        $r.Result | Should -Not -BeNullOrEmpty
        $r.Result.status | Should -Be "OK"
        $keyPattern = '[BCDFGHJKMPQRTVWXYN2346789]{5}(?:-[BCDFGHJKMPQRTVWXYN2346789]{5}){4}'
        $r.StdOut | Should -Not -Match $keyPattern
        $r.StdErr | Should -Not -Match $keyPattern
        ($r.Result | ConvertTo-Json -Depth 6) | Should -Not -Match $keyPattern
    }
}
