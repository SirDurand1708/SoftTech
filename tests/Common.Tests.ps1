# Pruebas unitarias de la micro-libreria compartida SoftTech.Common.psm1
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:ModulePath = Join-Path $script:RepoRoot "EJECUTABLES\LIB\SoftTech.Common.psm1"
    Import-Module -Name $script:ModulePath -Force
}

Describe "Initialize-SoftTechConsole" {
    It "No lanza excepcion en entorno de pruebas/CI" {
        { Initialize-SoftTechConsole -Title "SoftTech Test" } | Should -Not -Throw
    }
}

Describe "Test-SoftTechAdmin" {
    It "Retorna un valor booleano" {
        $result = Test-SoftTechAdmin
        $result | Should -BeOfType [bool]
    }
}

Describe "Get-SoftTechFolder" {
    It "Retorna rutas no vacias para Desktop, Documents, Downloads, LocalAppData y Temp" {
        foreach ($name in @("Desktop", "Documents", "Downloads", "LocalAppData", "Temp")) {
            $path = Get-SoftTechFolder -Name $name
            $path | Should -Not -BeNullOrEmpty
        }
    }
}

Describe "Wait-SoftTechExit" {
    It "No bloquea cuando SOFTTECH_UNATTENDED=1" {
        $prev = $env:SOFTTECH_UNATTENDED
        try {
            $env:SOFTTECH_UNATTENDED = "1"
            { Wait-SoftTechExit -Prompt "No deberia bloquear" } | Should -Not -Throw
        } finally {
            $env:SOFTTECH_UNATTENDED = $prev
        }
    }
}

Describe "Write-SoftTechModuleResult" {
    It "Escribe JSON valido cuando SOFTTECH_RESULT_FILE esta definido" {
        $tmpFile = Join-Path ([System.IO.Path]::GetTempPath()) ("st_res_" + [Guid]::NewGuid().ToString("N") + ".json")
        $prev = $env:SOFTTECH_RESULT_FILE
        try {
            $env:SOFTTECH_RESULT_FILE = $tmpFile
            Write-SoftTechModuleResult -ModuleId "test_mod" -ExitCode 0 -Status "OK" -Data @{ items = 3 }
            Test-Path -LiteralPath $tmpFile | Should -BeTrue
            $parsed = Get-Content -LiteralPath $tmpFile -Raw -Encoding UTF8 | ConvertFrom-Json
            $parsed.moduleId | Should -Be "test_mod"
            $parsed.exitCode | Should -Be 0
            $parsed.status | Should -Be "OK"
            $parsed.data.items | Should -Be 3
        } finally {
            $env:SOFTTECH_RESULT_FILE = $prev
            if (Test-Path -LiteralPath $tmpFile) {
                Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

Describe "Test-SoftTechWan" {
    It "Retorna false rapidamente ante un puerto local cerrado sin lanzar excepcion" {
        $result = Test-SoftTechWan -TargetHost "127.0.0.1" -Port 59999 -TimeoutMs 250
        $result | Should -BeFalse
    }
}
