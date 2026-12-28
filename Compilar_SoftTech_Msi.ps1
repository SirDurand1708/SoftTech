param(
    [switch]$SkipSigning,
    [switch]$FailIfLocked,
    [string]$CertificateThumbprint = $env:SOFTTECH_CERT_THUMBPRINT,
    [string]$TimestampServer = $env:SOFTTECH_TIMESTAMP_SERVER
)

# ==============================================================================
#   COMPILADOR DE INSTALADOR NATIVO WINDOWS (MSI): SoftTech_Setup.msi
# ==============================================================================

$ErrorActionPreference = "Stop"

$root = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/') }
. (Join-Path $root "Build_Helpers.ps1")

$ps1Dir = Join-Path $root "EJECUTABLES\PS1"
$iconFile = Join-Path $root "SoftTech_Icon.ico"
$outputMsi = Join-Path $root "SoftTech_Setup.msi"

$semver = Get-SoftTechVersion -RootPath $root
$appVersion = "$semver.0"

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

$baseFiles = Get-SoftTechBaseFiles
$baseXml = New-Object System.Text.StringBuilder
$idx = 0
foreach ($bf in $baseFiles) {
    $src = Join-Path $root $bf
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Host "[X] Archivo base obligatorio faltante para MSI: $bf" -ForegroundColor Red
        exit 1
    }
    $idx++
    $kp = if ($bf -eq "SoftTech_Suite.exe") { ' KeyPath="yes"' } else { '' }
    [void]$baseXml.AppendLine("        <File Id=`"BaseFile_$idx`" Source=`"$(& $escXml $src)`"$kp />")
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

# Un componente por cada libreria .psm1 en EJECUTABLES\LIB
$libDir = Join-Path $root "EJECUTABLES\LIB"
$libGroupXml = ""
$libFeatureRef = ""
if (Test-Path -LiteralPath $libDir) {
    $libs = @(Get-ChildItem -Path "$libDir\*.psm1" -File | Sort-Object Name)
    if ($libs.Count -gt 0) {
        $libCompXml = New-Object System.Text.StringBuilder
        foreach ($lib in $libs) {
            $safeLibId = ($lib.BaseName -replace '[^A-Za-z0-9_]', '_')
            [void]$libCompXml.AppendLine("      <Component Id=`"CompLib_$safeLibId`" Guid=`"*`">")
            [void]$libCompXml.AppendLine("        <File Id=`"FileLib_$safeLibId`" Source=`"$(& $escXml $lib.FullName)`" KeyPath=`"yes`" />")
            [void]$libCompXml.AppendLine("      </Component>")
        }
        $libGroupXml = @"
    <ComponentGroup Id="LibComponents" Directory="LIBFOLDER">
$($libCompXml.ToString().TrimEnd())
    </ComponentGroup>
"@
        $libFeatureRef = '      <ComponentGroupRef Id="LibComponents" />'
    }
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
          <Directory Id="LIBFOLDER" Name="LIB" />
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

$libGroupXml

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
$libFeatureRef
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

if (Test-FileLocked -FilePath $outputMsi) {
    if ($FailIfLocked) {
        Write-Host "[X] SoftTech_Setup.msi esta bloqueado o en ejecucion. Cierrelo antes de compilar." -ForegroundColor Red
        exit 1
    }
    Write-Host "[X] SoftTech_Setup.msi esta bloqueado por otro proceso." -ForegroundColor Red
    exit 1
}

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
        Invoke-SoftTechAuthenticodeSign -FilePath $outputMsi -CertificateThumbprint $CertificateThumbprint -TimestampServer $TimestampServer | Out-Null
    } catch {
        Write-Host "[X] Error critico al firmar MSI: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

$tamKB = [math]::Round((Get-Item -LiteralPath $outputMsi).Length / 1KB, 1)
Write-Host "`n==============================================================================" -ForegroundColor Green
Write-Host "  INSTALADOR NATIVO WINDOWS GENERADO: SoftTech_Setup.msi ($tamKB KB)" -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
