param(
    [switch]$DeElevated
)

# ==============================================================================
# INVOCADOR DE SPICETIFY CLI - PERSONALIZACION AVANZADA SPOTIFY - LA PLAGA
# ==============================================================================

$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($esAdmin -and -not $DeElevated) {
    try {
        $scriptSelf = $MyInvocation.MyCommand.Path
        if ($scriptSelf) {
            $pInfo = New-Object System.Diagnostics.ProcessStartInfo
            $pInfo.FileName = "runas.exe"
            $pInfo.Arguments = "/trustlevel:0x20000 `"powershell.exe -NoProfile -ExecutionPolicy Bypass -File \`"$scriptSelf\`" -DeElevated`""
            $pInfo.WorkingDirectory = (Split-Path -Parent $scriptSelf)
            $pInfo.UseShellExecute = $true
            $pInfo.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Normal
            [void][System.Diagnostics.Process]::Start($pInfo)
            exit 0
        }
    } catch {
        Write-Host "[!] Aviso: No se pudo relanzar sin privilegios de Administrador ($($_.Exception.Message))." -ForegroundColor Yellow
    }
} elseif ($esAdmin -and $DeElevated) {
    Write-Host "[!] ADVERTENCIA: Windows no permitio reducir privilegios automaticamente (UAC deshabilitado o cuenta Administrator)." -ForegroundColor Red
    Write-Host "    Spicetify recomienda NO ejecutarse como Administrador." -ForegroundColor Yellow
    $contAdm = Read-Host "¿Deseas continuar bajo cuenta elevada de todas formas? (S/N)"
    if ($contAdm -notmatch "^[sS]") { exit 0 }
}

try {
    if ([System.Console]::Title) {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
} catch {}

$Host.UI.RawUI.WindowTitle = "INVOCADOR DE SPICETIFY CLI - SOFTTECH SOVEREIGN"
Clear-Host

Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "      INVOCADOR DE SPICETIFY CLI & MARKETPLACE // PERSONALIZACION SPOTIFY     " -ForegroundColor Cyan
Write-Host "==============================================================================" -ForegroundColor Cyan
Write-Host "Verificando ecosistema de Spotify, dependencias y conectividad..." -ForegroundColor DarkGray
Write-Host ""

# 1. Comprobacion de Conectividad con GitHub
$internetOk = $false
try {
    $req = [System.Net.WebRequest]::Create("https://raw.githubusercontent.com")
    $req.Timeout = 4000
    $resp = $req.GetResponse()
    try {
        $internetOk = $true
        Write-Host "  [OK] Conectividad con servidores de GitHub verificada." -ForegroundColor Green
    } finally {
        if ($resp) { $resp.Close() }
    }
} catch {
    Write-Host "  [!] Advertencia: No se pudo verificar conexion directa a raw.githubusercontent.com." -ForegroundColor Yellow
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
    Write-Host "      Puedes instalar Spicetify ahora, pero requeriras Spotify para aplicar temas." -ForegroundColor Gray
}

# 3. Comprobacion de Spicetify previo
$spicetifyExe = Join-Path $env:LOCALAPPDATA "spicetify\spicetify.exe"
$estaInstalado = Test-Path -LiteralPath $spicetifyExe
if (-not $estaInstalado) {
    if (Get-Command "spicetify" -ErrorAction SilentlyContinue) {
        $spicetifyExe = (Get-Command "spicetify").Source
        $estaInstalado = $true
    }
}

if ($estaInstalado) {
    Write-Host "  [OK] Spicetify CLI ya se encuentra instalado en: $spicetifyExe" -ForegroundColor Cyan
} else {
    Write-Host "  [*] Spicetify CLI aun no esta instalado en este equipo." -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "SELECCIONA LA OPERACION A REALIZAR:" -ForegroundColor Yellow
Write-Host "  [1] Instalar Spicetify CLI Oficial (iwr ... install.ps1 | iex)" -ForegroundColor White
Write-Host "  [2] Instalar Spicetify + Marketplace Completo (Temas y Extensiones)" -ForegroundColor White
Write-Host "  [3] Aplicar Parche y Backup a Spotify (spicetify backup apply)" -ForegroundColor White
Write-Host "  [4] Actualizar Spicetify a la Ultima Version (spicetify upgrade)" -ForegroundColor White
Write-Host "  [5] Restaurar Spotify Original de Fabrica (spicetify restore)" -ForegroundColor White
Write-Host "  [6] Desinstalar Spicetify por Completo de esta maquina" -ForegroundColor White
Write-Host "  [7] Salir sin cambios" -ForegroundColor DarkGray
Write-Host "------------------------------------------------------------------------------" -ForegroundColor DarkGray

$opcion = Read-Host "Ingresa el numero de tu eleccion (1-7)"

switch ($opcion.Trim()) {
    "1" {
        Write-Host "`n[*] Descargando e instalando Spicetify CLI desde repositorio oficial..." -ForegroundColor Cyan
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-Expression "& { $(Invoke-RestMethod -UseBasicParsing 'https://raw.githubusercontent.com/spicetify/cli/main/install.ps1') }"
            Write-Host "`n[EXITO] Instalacion de Spicetify CLI completada." -ForegroundColor Green
        } catch {
            Write-Host "`n[ERROR] Fallo la descarga o instalacion: $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    "2" {
        Write-Host "`n[*] [Paso 1/2] Instalando Spicetify CLI..." -ForegroundColor Cyan
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-Expression "& { $(Invoke-RestMethod -UseBasicParsing 'https://raw.githubusercontent.com/spicetify/cli/main/install.ps1') }"
            
            Write-Host "`n[*] [Paso 2/2] Instalando Spicetify Marketplace..." -ForegroundColor Cyan
            Start-Sleep -Seconds 2
            Invoke-Expression "& { $(Invoke-RestMethod -UseBasicParsing 'https://raw.githubusercontent.com/spicetify/marketplace/main/resources/install.ps1') }"
            
            Write-Host "`n[EXITO] Spicetify CLI y Marketplace desplegados correctamente!" -ForegroundColor Green
            Write-Host "Abre Spotify para explorar la tienda de temas, extensiones y snippets." -ForegroundColor Cyan
        } catch {
            Write-Host "`n[ERROR] Fallo el despliegue: $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    "3" {
        if (-not $estaInstalado) {
            Write-Host "`n[!] Spicetify no esta instalado. Instala primero la opcion 1 o 2." -ForegroundColor Red
        } else {
            Write-Host "`n[*] Creando respaldo y aplicando parches a Spotify..." -ForegroundColor Cyan
            & "$spicetifyExe" backup apply
            Write-Host "`n[EXITO] Inyeccion runica completada en Spotify." -ForegroundColor Green
        }
    }
    "4" {
        if (-not $estaInstalado) {
            Write-Host "`n[!] Spicetify no esta instalado." -ForegroundColor Red
        } else {
            Write-Host "`n[*] Verificando actualizaciones de Spicetify..." -ForegroundColor Cyan
            & "$spicetifyExe" upgrade
        }
    }
    "5" {
        if (-not $estaInstalado) {
            Write-Host "`n[!] Spicetify no esta instalado." -ForegroundColor Red
        } else {
            Write-Host "`n[*] Restaurando archivos originales de Spotify..." -ForegroundColor Yellow
            & "$spicetifyExe" restore
            Write-Host "`n[OK] Spotify ha sido devuelto a su estado original de fabrica." -ForegroundColor Green
        }
    }
    "6" {
        $confirm = Read-Host "Estas seguro de erradicar Spicetify de esta maquina? (S/N)"
        if ($confirm -match "^[sS]") {
            Write-Host "`n[*] Eliminando Spicetify y sus configuraciones..." -ForegroundColor Yellow
            if ($estaInstalado) {
                try { & "$spicetifyExe" restore } catch {}
            }
            $dirsToPurge = @(
                (Join-Path $env:LOCALAPPDATA "spicetify"),
                (Join-Path $env:APPDATA "spicetify")
            )
            foreach ($d in $dirsToPurge) {
                if (Test-Path -LiteralPath $d) {
                    Remove-Item -LiteralPath $d -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Host "  [OK] Eliminado: $d" -ForegroundColor Green
                }
            }
            Write-Host "`n[EXITO] Spicetify ha sido completamente erradicado." -ForegroundColor Green
        } else {
            Write-Host "`nOperacion cancelada." -ForegroundColor DarkGray
        }
    }
    default {
        Write-Host "`nOperacion cancelada. No se realizaron modificaciones." -ForegroundColor DarkGray
    }
}

Write-Host ""
Read-Host "Presiona Enter para cerrar la consola..."
