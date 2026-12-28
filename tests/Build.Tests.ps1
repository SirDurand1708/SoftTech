# Pruebas unitarias de helpers de build, VERSION y manifiesto SHA-256
# Compatible con Pester 5.x (ejecutado en CI sobre windows-latest)

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    . (Join-Path $script:RepoRoot "Build_Helpers.ps1")
}

Describe "Get-SoftTechVersion" {
    It "Lee una version SemVer valida desde VERSION" {
        $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("st_ver_" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            Set-Content -LiteralPath (Join-Path $tmpDir "VERSION") -Value "4.5.0" -Encoding UTF8
            (Get-SoftTechVersion -RootPath $tmpDir) | Should -Be "4.5.0"
        } finally {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It "Lanza error si VERSION no existe" {
        $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("st_ver_miss_" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            { Get-SoftTechVersion -RootPath $tmpDir } | Should -Throw "*VERSION*"
        } finally {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It "Lanza error si VERSION no cumple SemVer X.Y.Z" {
        $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("st_ver_bad_" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            Set-Content -LiteralPath (Join-Path $tmpDir "VERSION") -Value "v4.5" -Encoding UTF8
            { Get-SoftTechVersion -RootPath $tmpDir } | Should -Throw "*SemVer*"
        } finally {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Describe "Get-SoftTechBaseFiles" {
    It "Incluye VERSION y SoftTech_Suite.exe en la lista base" {
        $files = Get-SoftTechBaseFiles
        $files | Should -Contain "VERSION"
        $files | Should -Contain "SoftTech_Suite.exe"
        $files | Should -Contain "SoftTech_Manifest.json"
    }

    It "Incluye Build_Helpers.ps1 y Desinstalar_SoftTech.ps1 cuando se usa -IncludeInstallerExtras" {
        $files = Get-SoftTechBaseFiles -IncludeInstallerExtras
        $files | Should -Contain "Build_Helpers.ps1"
        $files | Should -Contain "Desinstalar_SoftTech.ps1"
        $files | Should -Contain "Compilar_SoftTech_Exe.ps1"
    }
}

Describe "Generar_Manifiesto_SHA256.ps1 -CheckOnly" {
    It "Aprueba el manifiesto real del repositorio" {
        $scriptPath = Join-Path $script:RepoRoot "Generar_Manifiesto_SHA256.ps1"
        & $scriptPath -CheckOnly
        $LASTEXITCODE | Should -Be 0
    }

    It "Sella libraries.SoftTech.Common.psm1 con hash SHA-256 valido de 64 hex" {
        $manifestPath = Join-Path $script:RepoRoot "SoftTech_Manifest.json"
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $manifest.libraries | Should -Not -BeNullOrEmpty
        $hash = $manifest.libraries."SoftTech.Common.psm1"
        $hash | Should -Match '^[A-F0-9]{64}$'
    }
}
