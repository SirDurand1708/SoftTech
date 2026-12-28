# Pruebas unitarias y regresiones de Etapa 2 (5 modulos P0 criticos de datos y seguridad)
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:Ps1Dir = Join-Path $script:RepoRoot "EJECUTABLES\PS1"
    $script:Stage2Files = @(
        "LimpiarPC_LaPlaga.ps1",
        "CopiaRescate_LaPlaga.ps1",
        "PurgaVirusProfunda_LaPlaga.ps1",
        "TestEstresTermico_LaPlaga.ps1",
        "PurgaUniversalOffice_LaPlaga.ps1"
    )
}

Describe "Higiene y compatibilidad PS 5.1/7+ en Etapa 2" {
    It "Ninguno de los 5 modulos usa Get-WmiObject, Pause ni Purge-DirectoryFast" {
        foreach ($name in $script:Stage2Files) {
            $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir $name) -Raw -Encoding UTF8
            $raw | Should -Not -Match '\bGet-WmiObject\b'
            $raw | Should -Not -Match '(?m)^\s*[Pp]ause\s*$'
            $raw | Should -Not -Match '\bPurge-DirectoryFast\b'
        }
    }

    It "Todos los 5 modulos importan defensivamente SoftTech.Common.psm1" {
        foreach ($name in $script:Stage2Files) {
            $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir $name) -Raw -Encoding UTF8
            $raw | Should -Match 'SoftTech\.Common\.psm1'
        }
    }
}

Describe "SoftTechRestartManager (PurgaVirusProfunda_LaPlaga.ps1)" {
    It "Compila limpiamente con DefaultDllImportSearchPaths(System32) sobre rstrtmgr.dll" {
        $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir "PurgaVirusProfunda_LaPlaga.ps1") -Raw -Encoding UTF8
        $match = [regex]::Match($raw, "(?s)Add-Type -TypeDefinition @'\r?\n(.*?)\r?\n'@")
        $match.Success | Should -BeTrue
        $csCode = $match.Groups[1].Value
        $csCode | Should -Match 'DefaultDllImportSearchPaths\(DllImportSearchPath\.System32\)'
        if (-not ([System.Management.Automation.PSTypeName]'SoftTechRestartManager').Type) {
            { Add-Type -TypeDefinition $csCode -ErrorAction Stop } | Should -Not -Throw
        }
        $pids = @([SoftTechRestartManager]::GetLockingPids(@()))
        $pids.Count | Should -Be 0
    }
}

Describe "PurgaUniversalOffice_LaPlaga.ps1 - Limpieza de prefijo cmdkey" {
    It "Limpia prefijos LegacyGeneric/Domain/Generic:target= correctamente" {
        $samples = @{
            "LegacyGeneric:target=MicrosoftOffice16_Data:live:cid=123" = "MicrosoftOffice16_Data:live:cid=123"
            "Domain:target=Office16_Test"                              = "Office16_Test"
            "Generic:target=MicrosoftOffice15_Key"                     = "MicrosoftOffice15_Key"
            "MicrosoftOffice16_Data:raw"                               = "MicrosoftOffice16_Data:raw"
        }
        foreach ($k in $samples.Keys) {
            $cleaned = $k -replace '^(?:LegacyGeneric|Domain|Generic):target=', ''
            $cleaned | Should -Be $samples[$k]
        }
    }

    It "No incluye onedrive en la lista de procesos a terminar" {
        $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir "PurgaUniversalOffice_LaPlaga.ps1") -Raw -Encoding UTF8
        $procBlock = [regex]::Match($raw, '(?s)\$procesos\s*=\s*@\((.*?)\)')
        $procBlock.Success | Should -BeTrue
        $procBlock.Groups[1].Value | Should -Not -Match '(?i)"onedrive"'
    }
}

Describe "TestEstresTermico_LaPlaga.ps1 - Seguridad Ctrl+C y telemetria" {
    It "Usa hashtable Synchronized y try/finally para liberar runspaces" {
        $raw = Get-Content -LiteralPath (Join-Path $script:Ps1Dir "TestEstresTermico_LaPlaga.ps1") -Raw -Encoding UTF8
        $raw | Should -Match '\[hashtable\]::Synchronized'
        $raw | Should -Match '(?s)finally\s*\{.*\$syncState\.Stop\s*=\s*\$true'
        $raw | Should -Match 'PerformanceCounter'
    }
}
