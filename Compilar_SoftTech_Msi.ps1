param(
    [switch]$SkipSigning
)

# ==============================================================================
#   COMPILADOR DE INSTALADOR NATIVO WINDOWS (MSI): SoftTech_Setup.msi
# ==============================================================================

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$iconFile = Join-Path $root "SoftTech_Icon.ico"
$manifestFile = Join-Path $root "SoftTech_Manifest.json"
$outputMsi = Join-Path $root "SoftTech_Setup.msi"

$appVersion = "4.5.0.0"
if (Test-Path -LiteralPath $manifestFile) {
    try {
        $mf = Get-Content -LiteralPath $manifestFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($mf.version) {
            $cleanVer = ($mf.version -replace '^v', '' -replace '-.*$', '').Trim()
            if ($cleanVer -match '^\d+\.\d+\.\d+$') { $appVersion = "$cleanVer.0" }
            elseif ($cleanVer -match '^\d+\.\d+\.\d+\.\d+$') { $appVersion = $cleanVer }
        }
    } catch {}
}

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "     COMPILADOR DE INSTALADOR NATIVO WINDOWS -> SoftTech_Setup.msi            " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan

$wixExe = $null
$wixCmd = Get-Command wix.exe -ErrorAction SilentlyContinue
if ($wixCmd) {
    $wixExe = $wixCmd.Source
} else {
    $wixCandidates = @(
        (Join-Path $env:LOCALAPPDATA "Programs\WiX7\PFiles64\WiX Toolset v7.0\bin\wix.exe"),
        (Join-Path $env:ProgramFiles "WiX Toolset v7.0\bin\wix.exe"),
        (Join-Path $env:ProgramFiles "WiX Toolset v6.0\bin\wix.exe"),
        (Join-Path $env:ProgramFiles "WiX Toolset v5.0\bin\wix.exe")
    )
    foreach ($cand in $wixCandidates) {
        if (Test-Path -LiteralPath $cand) { $wixExe = $cand; break }
    }
}

if (-not $wixExe) {
    Write-Host "[X] Error: WiX Toolset (wix.exe) no encontrado." -ForegroundColor Red
    exit 1
}
Write-Host "  -> Motor WiX : $wixExe" -ForegroundColor DarkCyan
Write-Host "  -> Version   : $appVersion" -ForegroundColor DarkCyan

$escXml = {
    param([string]$s)
    return [System.Security.SecurityElement]::Escape($s)
}

$baseFiles = @(
    "SoftTech_Suite.exe",
    "SoftTech_Launcher.ps1",
    "SoftTech_Launcher.bat",
    "SoftTech_Icon.ico",
    "SoftTech_Manifest.json",
    "README.md"
)

$baseXml = New-Object System.Text.StringBuilder
$idx = 0
foreach ($bf in $baseFiles) {
    $src = Join-Path $root $bf
    if (Test-Path -LiteralPath $src) {
        $idx++
        $kp = if ($bf -eq "SoftTech_Suite.exe") { ' KeyPath="yes"' } else { '' }
        [void]$baseXml.AppendLine("        <File Id=`"BaseFile_$idx`" Source=`"$(& $escXml $src)`"$kp />")
    }
}

$purificadorExe = Join-Path $root "EJECUTABLES\Purificador_Descargas.exe"
$hasPurificador = (Test-Path -LiteralPath $purificadorExe)
$ejecutablesGroupXml = ""
$ejecutablesFeatureRef = ""
if ($hasPurificador) {
    $ejecutablesGroupXml = @"
    <ComponentGroup Id="EjecutablesComponents" Directory="EJECUTABLESFOLDER">
      <Component Id="PurificadorComponent" Guid="2F7B19C4-4E11-4890-B2A7-1D9C33F8E502">
        <File Id="PurificadorExe" Source="$(& $escXml $purificadorExe)" KeyPath="yes" />
      </Component>
    </ComponentGroup>
"@
    $ejecutablesFeatureRef = '      <ComponentGroupRef Id="EjecutablesComponents" />'
}

# Un componente por cada script .ps1 con Guid="*" y KeyPath="yes" para tracking limpio entre upgrades
$ps1CompXml = New-Object System.Text.StringBuilder
$scripts = Get-ChildItem -Path "$ps1Dir\*.ps1" -File | Sort-Object Name
foreach ($s in $scripts) {
    $safeId = ($s.BaseName -replace '[^A-Za-z0-9_]', '_')
    [void]$ps1CompXml.AppendLine("      <Component Id=`"Comp_$safeId`" Guid=`"*`">")
    [void]$ps1CompXml.AppendLine("        <File Id=`"File_$safeId`" Source=`"$(& $escXml $s.FullName)`" KeyPath=`"yes`" />")
    [void]$ps1CompXml.AppendLine("      </Component>")
}

$iconXml = ""
$arpIconXml = ""
$shortcutIconAttr = ""
if (Test-Path -LiteralPath $iconFile) {
    $iconXml = "    <Icon Id=`"SoftTechIcon.ico`" SourceFile=`"$(& $escXml $iconFile)`" />"
    $arpIconXml = "    <Property Id=`"ARPPRODUCTICON`" Value=`"SoftTechIcon.ico`" />"
    $shortcutIconAttr = " Icon=`"SoftTechIcon.ico`""
}

$wxsContent = @"
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://wixtoolset.org/schemas/v4/wxs">
  <Package Name="SoftTech Sovereign Suite"
           Manufacturer="SoftTech Solutions // SirDurand1708"
           Version="$appVersion"
           UpgradeCode="7B9E3A14-8F22-4C91-B5D6-9E0A41C28B77"
           Scope="perMachine"
           Language="1033">

    <MajorUpgrade DowngradeErrorMessage="Ya existe una version mas reciente de SoftTech Sovereign Suite instalada."
                  Schedule="afterInstallInitialize" />
    <MediaTemplate EmbedCab="yes" CompressionLevel="high" />

$iconXml
$arpIconXml
    <Property Id="ARPURLINFOABOUT" Value="https://github.com/SirDurand1708/SoftTech" />

    <StandardDirectory Id="ProgramFiles64Folder">
      <Directory Id="INSTALLFOLDER" Name="SoftTech">
        <Directory Id="EJECUTABLESFOLDER" Name="EJECUTABLES">
          <Directory Id="PS1FOLDER" Name="PS1" />
        </Directory>
      </Directory>
    </StandardDirectory>

    <StandardDirectory Id="ProgramMenuFolder">
      <Directory Id="ApplicationProgramsFolder" Name="SoftTech Sovereign" />
    </StandardDirectory>

    <StandardDirectory Id="DesktopFolder" />

    <ComponentGroup Id="ProductComponents" Directory="INSTALLFOLDER">
      <Component Id="MainFilesComponent" Guid="8E4D21F0-5C12-4A89-9D31-6F8B1E20A411">
$($baseXml.ToString().TrimEnd())
      </Component>
    </ComponentGroup>

$ejecutablesGroupXml

    <ComponentGroup Id="Ps1Components" Directory="PS1FOLDER">
$($ps1CompXml.ToString().TrimEnd())
    </ComponentGroup>

    <ComponentGroup Id="ShortcutComponents" Directory="ApplicationProgramsFolder">
      <Component Id="StartMenuShortcut" Guid="6C15A8B2-7D33-4F45-A1E9-5B2D48C73E04">
        <Shortcut Id="ApplicationStartMenuShortcut"
                  Name="SoftTech Sovereign Suite"
                  Description="Suite Tecnica Soberana de Diagnostico y Cirugia del Kernel"
                  Target="[INSTALLFOLDER]SoftTech_Suite.exe"
                  WorkingDirectory="INSTALLFOLDER"$shortcutIconAttr />
        <RemoveFolder Id="CleanUpShortCut" Directory="ApplicationProgramsFolder" On="uninstall" />
        <RegistryValue Root="HKLM" Key="Software\SoftTech\Sovereign" Name="installed" Type="integer" Value="1" KeyPath="yes" />
      </Component>
    </ComponentGroup>

    <ComponentGroup Id="DesktopShortcutComponents" Directory="DesktopFolder">
      <Component Id="DesktopShortcut" Guid="9D32B7C1-1A45-4E88-9C23-7E4F61D82A05">
        <Shortcut Id="ApplicationDesktopShortcut"
                  Name="SoftTech Sovereign Suite"
                  Description="Suite Tecnica Soberana de Diagnostico y Cirugia del Kernel"
                  Target="[INSTALLFOLDER]SoftTech_Suite.exe"
                  WorkingDirectory="INSTALLFOLDER"$shortcutIconAttr />
        <RegistryValue Root="HKLM" Key="Software\SoftTech\Sovereign" Name="desktop_shortcut" Type="integer" Value="1" KeyPath="yes" />
      </Component>
    </ComponentGroup>

    <Feature Id="ProductFeature" Title="SoftTech Sovereign Suite" Level="1">
      <ComponentGroupRef Id="ProductComponents" />
$ejecutablesFeatureRef
      <ComponentGroupRef Id="Ps1Components" />
      <ComponentGroupRef Id="ShortcutComponents" />
      <ComponentGroupRef Id="DesktopShortcutComponents" />
    </Feature>
  </Package>
</Wix>
"@

$workDir = Join-Path $env:TEMP "SoftTech_WixBuild"
if (-not (Test-Path -LiteralPath $workDir)) { New-Item -ItemType Directory -Path $workDir -Force | Out-Null }
$wxsPath = Join-Path $workDir "SoftTech_Setup.wxs"
[System.IO.File]::WriteAllText($wxsPath, $wxsContent, [System.Text.UTF8Encoding]::new($false))

Write-Host "`n[*] Compilando SoftTech_Setup.msi con WiX..." -ForegroundColor Cyan
& $wixExe eula accept wix7 2>$null | Out-Null
& $wixExe build $wxsPath -arch x64 -o $outputMsi
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outputMsi)) {
    Write-Host "[X] Fallo la compilacion MSI (codigo $LASTEXITCODE)." -ForegroundColor Red
    exit 1
}

if (-not $SkipSigning) {
    Write-Host "`n[*] Aplicando firma digital Authenticode al MSI..." -ForegroundColor Cyan
    try {
        $certSubject = "CN=SoftTech Sovereign Code Signing"
        $cert = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object { $_.Subject -eq $certSubject -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
        if (-not $cert) {
            $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $certSubject -FriendlyName "SoftTech Sovereign Enterprise Signing" -CertStoreLocation "Cert:\CurrentUser\My" -NotAfter (Get-Date).AddYears(5)
        }
        $sig = Set-AuthenticodeSignature -FilePath $outputMsi -Certificate $cert -HashAlgorithm SHA256
        if (-not $sig -or ($sig.Status -notin @("Valid", "UnknownError"))) {
            throw "Estado de firma invalido: $($sig.Status)"
        }
        Write-Host "  [OK] Firma aplicada a SoftTech_Setup.msi: Estado = $($sig.Status)" -ForegroundColor Green
    } catch {
        Write-Host "[X] Error critico al firmar MSI: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

$tamKB = [math]::Round((Get-Item $outputMsi).Length / 1KB, 1)
Write-Host "`n==============================================================================" -ForegroundColor Green
Write-Host "  INSTALADOR NATIVO WINDOWS GENERADO: SoftTech_Setup.msi ($tamKB KB)" -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
