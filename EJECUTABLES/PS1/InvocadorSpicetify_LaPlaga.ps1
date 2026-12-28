param(
    [switch]$DeElevated
)

# ==============================================================================
# INVOCADOR DE SPICETIFY CLI - PERSONALIZACION AVANZADA SPOTIFY - LA PLAGA
# ==============================================================================

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
$esAdmin = if (Get-Command Test-SoftTechAdmin -ErrorAction SilentlyContinue) {
    Test-SoftTechAdmin
} else {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Solo des-elevar interactivamente (nunca ejecutar runas.exe en modo desatendido)
if ($esAdmin -and -not $DeElevated -and -not $isUnattended) {
    try {
        $scriptSelf = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        if ($scriptSelf) {
            $runasExe = Join-Path $env:SystemRoot "System32\runas.exe"
            $hostPsExe = (Get-Process -Id $PID).Path
            $pInfo = New-Object System.Diagnostics.ProcessStartInfo
            $pInfo.FileName = $runasExe
            $pInfo.Arguments = "/trustlevel:0x20000 `"`"$hostPsExe`" -NoProfile -ExecutionPolicy Bypass -File \`"$scriptSelf\`" -DeElevated`""
            $pInfo.WorkingDirectory = $env:SystemRoot
            $pInfo.UseShellExecute = $true
            $pInfo.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Normal
            [void][System.Diagnostics.Process]::Start($pInfo)
            exit 0
        }
    } catch {
        Write-Host "[!] Aviso: No se pudo relanzar sin privilegios de Administrador ($($_.Exception.Message))." -ForegroundColor Yellow
    }
} elseif ($esAdmin -and $DeElevated -and -not $isUnattended) {
    Write-Host "[!] ADVERTENCIA: Windows no permitio reducir privilegios automaticamente (UAC deshabilitado o cuenta Administrator)." -ForegroundColor Red
    Write-Host "    Spicetify recomienda NO ejecutarse como Administrador." -ForegroundColor Yellow
    $contAdm = Read-Host "¿Deseas continuar bajo cuenta elevada de todas formas? (S/N)"
    if ($contAdm -notmatch '^(?i)(?:s|si|sí|y|yes)$') { exit 0 }
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "INVOCADOR DE SPICETIFY CLI - SOFTTECH SOVEREIGN"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "INVOCADOR DE SPICETIFY CLI - SOFTTECH SOVEREIGN" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

if (-not $isUnattended) { Clear-Host }

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "      INVOCADOR DE SPICETIFY CLI & MARKETPLACE // PERSONALIZACION SPOTIFY     " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Verificando ecosistema de Spotify, dependencias y conectividad..." -ForegroundColor DarkGray
Write-Host ""

function Invoke-VerifiedRemotePs1 {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$Label
    )
    if ($Url -notmatch '^https://raw\.githubusercontent\.com/') {
        Write-Host "  [ERROR] Origen remoto no permitido por lista blanca: $Url" -ForegroundColor Red
        return 1
    }

    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("SoftTech_Spicetify_" + [guid]::NewGuid().ToString("N"))
    $tmpFile = Join-Path $tmpDir "install.ps1"
    try {
        New-Item -ItemType Directory -Path $tmpDir -Force -ErrorAction Stop | Out-Null
        try {
            $acl = Get-Acl -LiteralPath $tmpDir -ErrorAction Stop
            $acl.SetAccessRuleProtection($true, $false)
            foreach ($er in @($acl.Access)) { [void]$acl.RemoveAccessRule($er) }
            foreach ($sid in @([System.Security.Principal.WindowsIdentity]::GetCurrent().User, [System.Security.Principal.SecurityIdentifier]::new("S-1-5-18"), [System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-544"))) {
                $acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($sid, "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"))
            }
            Set-Acl -LiteralPath $tmpDir -AclObject $acl -ErrorAction Stop
        } catch { Write-Verbose "ACL temp dir: $($_.Exception.Message)" }

        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Write-Host "`n[*] Descargando instalador oficial '$Label' para verificacion..." -ForegroundColor Cyan
        $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 25 -ErrorAction Stop
        $content = if ($resp.Content -is [byte[]]) { [System.Text.Encoding]::UTF8.GetString($resp.Content) } else { [string]$resp.Content }
        if ([string]::IsNullOrWhiteSpace($content) -or ($content.TrimStart() -match '^(?i)(?:<!DOCTYPE\s+html|<html\b)')) {
            throw "El contenido descargado esta vacio o no es un script PowerShell valido."
        }

        [System.IO.File]::WriteAllText($tmpFile, $content, [System.Text.UTF8Encoding]::new($true))
        $fInfo = Get-Item -LiteralPath $tmpFile
        $sha = (Get-FileHash -LiteralPath $tmpFile -Algorithm SHA256).Hash.ToUpperInvariant()

        Write-Host "  URL     : $Url" -ForegroundColor White
        Write-Host "  Tamano  : $($fInfo.Length) bytes" -ForegroundColor White
        Write-Host "  SHA-256 : $sha" -ForegroundColor Cyan

        $confirm = Read-Host "  ¿Confirmas ejecutar este script oficial de $Label? (S/N)"
        if ($confirm -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
            Write-Host "  [i] Instalacion cancelada por el usuario." -ForegroundColor DarkGray
            return 2
        }

        $recheck = (Get-FileHash -LiteralPath $tmpFile -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($recheck -ne $sha) {
            throw "Integridad comprometida (TOCTOU): el hash SHA-256 cambio antes de ejecutarse."
        }

        $hostExe = (Get-Process -Id $PID).Path
        & $hostExe -NoProfile -ExecutionPolicy Bypass -File "$tmpFile"
        return $LASTEXITCODE
    } catch {
        Write-Host "`n[ERROR] Fallo descarga o ejecucion de '$Label': $($_.Exception.Message)" -ForegroundColor Red
        return 1
    } finally {
        if (Test-Path -LiteralPath $tmpDir) {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# 1. Comprobacion de Conectividad con GitHub (sin WebRequest bloqueante)
$internetOk = if (Get-Command Test-SoftTechWan -ErrorAction SilentlyContinue) {
    Test-SoftTechWan -TargetHost "raw.githubusercontent.com" -Port 443 -TimeoutMs 2500
} else {
    $false
}

if ($internetOk) {
    Write-Host "  [OK] Conectividad con raw.githubusercontent.com:443 verificada." -ForegroundColor Green
} else {
    Write-Host "  [!] Advertencia: Sin conectividad hacia raw.githubusercontent.com:443." -ForegroundColor Yellow
}

# 2. Deteccion del Cliente Spotify
$spotifyPaths = @(
    (Join-Path $env:APPDATA "Spotify\Spotify.exe"),
    (Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\Spotify.exe"),
    (Join-Path $env:ProgramFiles "Spotify\Spotify.exe")
)

$spotifyEncontrado = $null
foreach ($sp in $spotifyPaths) {
    if (Test-Path -LiteralPath $sp) {
        $spotifyEncontrado = $sp
        break
    }
}

if ($spotifyEncontrado) {
    Write-Host "  [OK] Cliente Spotify detectado en: $spotifyEncontrado" -ForegroundColor Green
    if ($spotifyEncontrado -match "WindowsApps") {
        Write-Host "  [AVISO]: Se detecto la version de Microsoft Store." -ForegroundColor Yellow
        Write-Host "           Spicetify recomienda la version oficial de escritorio (Win32)." -ForegroundColor DarkYellow
    }
} else {
    Write-Host "  [!] Spotify no fue localizado en las rutas habituales de instalacion." -ForegroundColor DarkYellow
}

# 3. Comprobacion de Spicetify previo
$spicetifyExe = Join-Path $env:LOCALAPPDATA "spicetify\spicetify.exe"
$estaInstalado = Test-Path -LiteralPath $spicetifyExe
if (-not $estaInstalado) {
    $spCmd = Get-Command "spicetify" -ErrorAction SilentlyContinue
    if ($spCmd -and $spCmd.Source) {
        $spicetifyExe = $spCmd.Source
        $estaInstalado = $true
    }
}

if ($estaInstalado) {
    Write-Host "  [OK] Spicetify CLI ya se encuentra instalado en: $spicetifyExe" -ForegroundColor Cyan
} else {
    Write-Host "  [*] Spicetify CLI aun no esta instalado en este equipo." -ForegroundColor DarkGray
}

# Modo desatendido: solo diagnostico de deteccion
if ($isUnattended) {
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "InvocadorSpicetify_LaPlaga" -ExitCode 0 -Status "OK" -Data @{
            internetOk         = $internetOk
            spotifyInstalled   = [bool]$spotifyEncontrado
            spicetifyInstalled = $estaInstalado
            isAdmin            = $esAdmin
        }
    }
    exit 0
}

Write-Host ""
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "SELECCIONA LA OPERACION A REALIZAR:" -ForegroundColor Yellow
Write-Host "  [1] Instalar Spicetify CLI Oficial (descarga + SHA-256 + -File)" -ForegroundColor White
Write-Host "  [2] Instalar Spicetify + Marketplace Completo (Temas y Extensiones)" -ForegroundColor White
Write-Host "  [3] Aplicar Parche y Backup a Spotify (spicetify backup apply)" -ForegroundColor White
Write-Host "  [4] Actualizar Spicetify a la Ultima Version (spicetify upgrade)" -ForegroundColor White
Write-Host "  [5] Restaurar Spotify Original de Fabrica (spicetify restore)" -ForegroundColor White
Write-Host "  [6] Desinstalar Spicetify por Completo de esta maquina" -ForegroundColor White
Write-Host "  [7] Salir sin cambios" -ForegroundColor DarkGray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray

$opcion = Read-Host "Ingresa el numero de tu eleccion (1-7)"
$finalExit = 0

switch ($opcion.Trim()) {
    "1" {
        if (-not $internetOk) {
            Write-Host "`n[ERROR] Sin conexion a GitHub. Imposible instalar Spicetify CLI." -ForegroundColor Red
            $finalExit = 1
        } else {
            $rc = Invoke-VerifiedRemotePs1 -Url "https://raw.githubusercontent.com/spicetify/cli/main/install.ps1" -Label "Spicetify CLI"
            if ($rc -eq 0) {
                Write-Host "`n[EXITO] Instalacion de Spicetify CLI completada." -ForegroundColor Green
            } elseif ($rc -eq 2) {
                $finalExit = 2
            } else {
                Write-Host "`n[ERROR] El instalador de Spicetify CLI retorno codigo $rc." -ForegroundColor Red
                $finalExit = 1
            }
        }
    }
    "2" {
        if (-not $internetOk) {
            Write-Host "`n[ERROR] Sin conexion a GitHub. Imposible desplegar Spicetify + Marketplace." -ForegroundColor Red
            $finalExit = 1
        } else {
            $rc1 = Invoke-VerifiedRemotePs1 -Url "https://raw.githubusercontent.com/spicetify/cli/main/install.ps1" -Label "Spicetify CLI"
            if ($rc1 -eq 0) {
                $rc2 = Invoke-VerifiedRemotePs1 -Url "https://raw.githubusercontent.com/spicetify/marketplace/main/resources/install.ps1" -Label "Spicetify Marketplace"
                if ($rc2 -eq 0) {
                    Write-Host "`n[EXITO] Spicetify CLI y Marketplace desplegados correctamente!" -ForegroundColor Green
                } elseif ($rc2 -eq 2) {
                    $finalExit = 2
                } else {
                    Write-Host "`n[ERROR] El instalador de Marketplace retorno codigo $rc2." -ForegroundColor Red
                    $finalExit = 1
                }
            } elseif ($rc1 -eq 2) {
                $finalExit = 2
            } else {
                Write-Host "`n[ERROR] El instalador de Spicetify CLI retorno codigo $rc1." -ForegroundColor Red
                $finalExit = 1
            }
        }
    }
    "3" {
        if (-not $estaInstalado) {
            Write-Host "`n[!] Spicetify no esta instalado. Instala primero la opcion 1 o 2." -ForegroundColor Red
            $finalExit = 1
        } else {
            Write-Host "`n[*] Creando respaldo y aplicando parches a Spotify..." -ForegroundColor Cyan
            & "$spicetifyExe" backup apply
            if ($LASTEXITCODE -eq 0) {
                Write-Host "`n[EXITO] Inyeccion runica completada en Spotify." -ForegroundColor Green
            } else {
                Write-Host "`n[ERROR] spicetify backup apply retorno codigo $LASTEXITCODE." -ForegroundColor Red
                $finalExit = 1
            }
        }
    }
    "4" {
        if (-not $estaInstalado) {
            Write-Host "`n[!] Spicetify no esta instalado." -ForegroundColor Red
            $finalExit = 1
        } elseif (-not $internetOk) {
            Write-Host "`n[ERROR] Sin conexion a GitHub. Imposible actualizar Spicetify." -ForegroundColor Red
            $finalExit = 1
        } else {
            Write-Host "`n[*] Verificando actualizaciones de Spicetify..." -ForegroundColor Cyan
            & "$spicetifyExe" upgrade
            if ($LASTEXITCODE -eq 0) {
                Write-Host "`n[OK] Actualizacion finalizada." -ForegroundColor Green
            } else {
                Write-Host "`n[ERROR] spicetify upgrade retorno codigo $LASTEXITCODE." -ForegroundColor Red
                $finalExit = 1
            }
        }
    }
    "5" {
        if (-not $estaInstalado) {
            Write-Host "`n[!] Spicetify no esta instalado." -ForegroundColor Red
            $finalExit = 1
        } else {
            Write-Host "`n[*] Restaurando archivos originales de Spotify..." -ForegroundColor Yellow
            & "$spicetifyExe" restore
            if ($LASTEXITCODE -eq 0) {
                Write-Host "`n[OK] Spotify ha sido devuelto a su estado original de fabrica." -ForegroundColor Green
            } else {
                Write-Host "`n[ERROR] spicetify restore retorno codigo $LASTEXITCODE." -ForegroundColor Red
                $finalExit = 1
            }
        }
    }
    "6" {
        $confirm = Read-Host "Estas seguro de erradicar Spicetify de esta maquina? (S/N)"
        if ($confirm -match '^[sSyY]') {
            Write-Host "`n[*] Eliminando Spicetify y sus configuraciones..." -ForegroundColor Yellow
            $restoreFailed = $false
            if ($estaInstalado) {
                try {
                    & "$spicetifyExe" restore
                    if ($LASTEXITCODE -ne 0) {
                        $restoreFailed = $true
                        Write-Host "  [AVISO] spicetify restore retorno codigo $LASTEXITCODE." -ForegroundColor Yellow
                    }
                } catch {
                    $restoreFailed = $true
                    Write-Host "  [AVISO] No se pudo ejecutar restore: $($_.Exception.Message)" -ForegroundColor Yellow
                }
            }
            $dirsToPurge = @(
                (Join-Path $env:LOCALAPPDATA "spicetify"),
                (Join-Path $env:APPDATA "spicetify")
            )
            $purgeErrors = 0
            foreach ($d in $dirsToPurge) {
                if (Test-Path -LiteralPath $d) {
                    try {
                        Remove-Item -LiteralPath $d -Recurse -Force -ErrorAction Stop
                        Write-Host "  [OK] Eliminado: $d" -ForegroundColor Green
                    } catch {
                        $purgeErrors++
                        Write-Host "  [ERROR] No se pudo eliminar '$d' (cierra Spotify si esta abierto): $($_.Exception.Message)" -ForegroundColor Red
                    }
                }
            }
            if ($purgeErrors -eq 0 -and -not $restoreFailed) {
                Write-Host "`n[EXITO] Spicetify ha sido completamente erradicado." -ForegroundColor Green
            } else {
                Write-Host "`n[AVISO] Desinstalacion incompleta (restoreFailed=$restoreFailed, carpetasBloqueadas=$purgeErrors)." -ForegroundColor Yellow
                $finalExit = 1
            }
        } else {
            Write-Host "`nOperacion cancelada." -ForegroundColor DarkGray
            $finalExit = 2
        }
    }
    default {
        Write-Host "`nOperacion cancelada. No se realizaron modificaciones." -ForegroundColor DarkGray
    }
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "InvocadorSpicetify_LaPlaga" -ExitCode $finalExit -Status $(if ($finalExit -eq 0) { "OK" } elseif ($finalExit -eq 2) { "ABORTED" } else { "ERROR" }) -Data @{
        internetOk         = $internetOk
        spotifyInstalled   = [bool]$spotifyEncontrado
        spicetifyInstalled = $estaInstalado
    }
}

Write-Host ""
if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
    Wait-SoftTechExit -Prompt "Presiona Enter para cerrar la consola..." -ExitCode $finalExit
} elseif (-not $isUnattended) {
    [void](Read-Host "Presiona Enter para cerrar la consola...")
}
exit $finalExit
