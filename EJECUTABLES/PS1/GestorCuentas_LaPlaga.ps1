<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: GestorCuentas_LaPlaga.ps1
  PROPÓSITO: Quitar o cambiar contraseñas de cuentas locales, configurar AutoLogon,
             desbloquear PIN / Windows Hello, activar Administrador y crear accesos.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { "" }
$commonLibPath = if ($scriptRoot) { Join-Path (Split-Path -Parent $scriptRoot) "LIB\SoftTech.Common.psm1" } else { "" }
if ($commonLibPath -and (Test-Path -LiteralPath $commonLibPath)) {
    Import-Module -Name $commonLibPath -Force -ErrorAction SilentlyContinue
}

if (Get-Command Initialize-SoftTechConsole -ErrorAction SilentlyContinue) {
    Initialize-SoftTechConsole -Title "LA PLAGA: GESTOR Y DESBLOQUEADOR DE ACCESOS Y CUENTAS"
} else {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding = [System.Text.Encoding]::UTF8
        $global:OutputEncoding = [System.Text.Encoding]::UTF8
        if ([System.Console]::Title) { $Host.UI.RawUI.WindowTitle = "LA PLAGA: GESTOR Y DESBLOQUEADOR DE ACCESOS Y CUENTAS" }
    } catch {
        Write-Verbose "Init consola omitida: $($_.Exception.Message)"
    }
}

$isUnattended = ($env:SOFTTECH_UNATTENDED -eq "1" -or [Console]::IsInputRedirected)
if ($isUnattended) {
    Write-Warning "[ABORTADO] GestorCuentas_LaPlaga requiere interacción explícita del técnico y no se ejecuta en modo desatendido."
    if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
        Write-SoftTechModuleResult -ModuleId "GestorCuentas_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "UnattendedNotAllowed" }
    }
    exit 2
}

$selfPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
if (Get-Command Assert-SoftTechAdmin -ErrorAction SilentlyContinue) {
    if (-not (Assert-SoftTechAdmin -ScriptPath $selfPath)) {
        if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
            Write-SoftTechModuleResult -ModuleId "GestorCuentas_LaPlaga" -ExitCode 2 -Status "ABORTED" -Data @{ reason = "RequiresAdmin" }
        }
        exit 2
    }
} else {
    $isAdminFallback = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdminFallback) {
        try {
            $hostExe = (Get-Process -Id $PID).Path
            $procElev = Start-Process -FilePath $hostExe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$selfPath`"") -Verb RunAs -Wait -PassThru
            exit $(if ($procElev) { $procElev.ExitCode } else { 2 })
        } catch {
            Write-Warning "Elevacion UAC cancelada: $($_.Exception.Message)"
            exit 2
        }
    }
}

function Wait-CuentasPause {
    if (Get-Command Wait-SoftTechExit -ErrorAction SilentlyContinue) {
        Wait-SoftTechExit -Prompt "`n Presiona Enter para continuar..."
    } else {
        [void](Read-Host "`n Presiona Enter para continuar...")
    }
}

function ConvertFrom-SecureStringToPlain {
    param([System.Security.SecureString]$SecureValue)
    if ($null -eq $SecureValue -or $SecureValue.Length -eq 0) { return "" }
    $bstr = [System.IntPtr]::Zero
    try {
        $bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureValue)
        return [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        if ($bstr -ne [System.IntPtr]::Zero) {
            [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
        }
    }
}

function Test-SecureStringsEqual {
    param(
        [System.Security.SecureString]$First,
        [System.Security.SecureString]$Second
    )
    if ($null -eq $First -or $null -eq $Second) { return $false }
    if ($First.Length -ne $Second.Length) { return $false }
    if ($First.Length -eq 0) { return $true }
    $b1 = [System.IntPtr]::Zero
    $b2 = [System.IntPtr]::Zero
    try {
        $b1 = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($First)
        $b2 = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Second)
        for ($i = 0; $i -lt $First.Length; $i++) {
            $c1 = [System.Runtime.InteropServices.Marshal]::ReadInt16($b1, $i * 2)
            $c2 = [System.Runtime.InteropServices.Marshal]::ReadInt16($b2, $i * 2)
            if ($c1 -ne $c2) { return $false }
        }
        return $true
    } finally {
        if ($b1 -ne [System.IntPtr]::Zero) { [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b1) }
        if ($b2 -ne [System.IntPtr]::Zero) { [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b2) }
    }
}

function Get-AdminsGroupName {
    try {
        $grp = Get-LocalGroup -SID 'S-1-5-32-544' -ErrorAction Stop
        if ($grp -and $grp.Name) { return $grp.Name }
    } catch {
        Write-Verbose "No se pudo resolver grupo por SID S-1-5-32-544: $($_.Exception.Message)"
    }
    foreach ($fallbackName in @("Administradores", "Administrators")) {
        $g = Get-LocalGroup -Name $fallbackName -ErrorAction SilentlyContinue
        if ($g) { return $g.Name }
    }
    return "Administrators"
}

function Mostrar-Banner {
    Clear-Host
    Write-Host ""
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host "       🔑 LA PLAGA: GESTOR Y DESBLOQUEADOR DE ACCESOS Y CUENTAS 🔑   " -ForegroundColor White
    Write-Host " ====================================================================" -ForegroundColor Cyan
    Write-Host "   Quita claves locales, configura AutoLogon sin contraseña, elimina  " -ForegroundColor DarkGray
    Write-Host "   bloqueos de PIN / Windows Hello y despierta el Administrador raíz." -ForegroundColor DarkGray
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkCyan
}

function Obtener-CuentasDetalladas {
    $lista = @()
    try {
        $users = @(Get-LocalUser -ErrorAction Stop)
        $adminGroupName = Get-AdminsGroupName
        $adminsGroup = @(Get-LocalGroupMember -Group $adminGroupName -ErrorAction SilentlyContinue)
        $adminSIDs = @($adminsGroup | ForEach-Object { $_.SID.Value })

        foreach ($u in $users) {
            $esAdmin = if ($adminSIDs -contains $u.SID.Value) { "Sí (Admin)" } else { "Estándar" }
            $estado = if ($u.Enabled) { "Activa" } else { "Deshabilitada" }
            $passReq = if ($u.PasswordRequired) { "Sí" } else { "No" }
            $builtIn500 = $u.SID.Value.EndsWith("-500")

            $origen = if ($u.PrincipalSource -eq "MicrosoftAccount") {
                "MICROSOFT (MSA)"
            } elseif ($builtIn500) {
                "ROOT NATIVO"
            } else {
                "LOCAL PURA"
            }

            $lista += [PSCustomObject]@{
                Nombre        = $u.Name
                Origen        = $origen
                Estado        = $estado
                Tipo          = $esAdmin
                PassRequerida = $passReq
                SID           = $u.SID.Value
                EsNativo500   = $builtIn500
                EsMicrosoft   = ($u.PrincipalSource -eq "MicrosoftAccount")
            }
        }
    } catch {
        $netUsers = & net.exe user | Select-String -Pattern "---|El comando|The command|Cuentas de usuario|User accounts" -NotMatch | Where-Object { $_.Line.Trim() -ne "" }
        foreach ($line in $netUsers) {
            $tokens = $line.Line -split '\s{2,}' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            foreach ($t in $tokens) {
                $uName = $t.Trim()
                if ($uName) {
                    $lista += [PSCustomObject]@{
                        Nombre        = $uName
                        Origen        = "LOCAL"
                        Estado        = "Activa"
                        Tipo          = "Desconocido"
                        PassRequerida = "Sí"
                        SID           = ""
                        EsNativo500   = ($uName -match '^(Administrador|Administrator)$')
                        EsMicrosoft   = $false
                    }
                }
            }
        }
    }
    return $lista
}

function Listar-CuentasUI ($cuentas) {
    Write-Host "`n Cuentas detectadas en este equipo:" -ForegroundColor Yellow
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
    for ($i = 0; $i -lt $cuentas.Count; $i++) {
        $c = $cuentas[$i]
        $colorEstado = if ($c.Estado -eq "Activa") { [ConsoleColor]::Green } else { [ConsoleColor]::DarkRed }
        $colorTipo = if ($c.Tipo -like "*Admin*") { [ConsoleColor]::Yellow } else { [ConsoleColor]::Gray }
        $colorOrigen = if ($c.EsMicrosoft) { [ConsoleColor]::Cyan } else { [ConsoleColor]::DarkGray }

        Write-Host "   [$($i + 1)] " -NoNewline -ForegroundColor Cyan
        Write-Host ("{0,-18}" -f $c.Nombre) -NoNewline -ForegroundColor White
        Write-Host " | " -NoNewline -ForegroundColor DarkGray
        Write-Host ("{0,-15}" -f $c.Origen) -NoNewline -ForegroundColor $colorOrigen
        Write-Host " | Estado: " -NoNewline -ForegroundColor DarkGray
        Write-Host ("{0,-12}" -f $c.Estado) -NoNewline -ForegroundColor $colorEstado
        Write-Host " | Nivel: " -NoNewline -ForegroundColor DarkGray
        Write-Host ("{0,-10}" -f $c.Tipo) -ForegroundColor $colorTipo
    }
    Write-Host " --------------------------------------------------------------------" -ForegroundColor DarkGray
}

# Bucle principal de operaciones
$salir = $false
$nextOpcion = $null
while (-not $salir) {
    Mostrar-Banner
    $cuentas = @(Obtener-CuentasDetalladas)
    Listar-CuentasUI $cuentas

    Write-Host "`n Operaciones de Acceso de La Plaga:" -ForegroundColor Yellow
    Write-Host "   [1] 🔓 Quitar Contraseña de Cuenta Local (Dejarla completamente vacía)" -ForegroundColor Green
    Write-Host "   [2] ⚡ AutoLogon: Encender directo al Escritorio SIN pedir clave ni PIN" -ForegroundColor Cyan
    Write-Host "   [3] 🛑 Desbloquear Windows Hello / Restaurar casilla oculta de Netplwiz" -ForegroundColor Cyan
    Write-Host "   [4] 🧹 Eliminar / Resetear PIN de Windows Hello bloqueado (Wipe Ngc)" -ForegroundColor Yellow
    Write-Host "   [5] 👑 Despertar Administrador Nativo Oculto (SID 500) SIN CLAVE" -ForegroundColor Yellow
    Write-Host "   [6] ➕ Crear Cuenta Local Nueva Limpia 'SoporteTecnico'" -ForegroundColor White
    Write-Host "   [7] 🔑 Cambiar / Asignar Nueva Contraseña a Cuenta Local" -ForegroundColor DarkCyan
    Write-Host "   [8] 🛡️ Promover Cuenta a Administrador" -ForegroundColor DarkCyan
    Write-Host "   [9] 🪟 Abrir Panel de Cuentas Avanzado (Netplwiz)" -ForegroundColor DarkGray
    Write-Host "   [0] 🚪 Salir" -ForegroundColor DarkGray

    if ($nextOpcion) {
        $opcion = $nextOpcion
        $nextOpcion = $null
    } else {
        $opcion = Read-Host "`n Ingrese el número de la opción deseada"
    }

    switch ($opcion) {
        "1" {
            Write-Host "`n [!] QUITAR CONTRASEÑA DE CUENTA" -ForegroundColor Yellow
            $uNum = Read-Host " Ingrese el número del usuario a dejar sin clave"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    $esMs = $cuentas[$idx].EsMicrosoft

                    if ($esMs) {
                        Write-Host "`n ⚠️ AVISO CRÍTICO:" -ForegroundColor Yellow
                        Write-Host "   La cuenta '$targetUser' es una CUENTA MICROSOFT (nube)." -ForegroundColor White
                        Write-Host "   Windows almacena la clave en los servidores de Microsoft y exige PIN de Windows Hello.`n" -ForegroundColor DarkGray
                        Write-Host "   💡 ALTERNATIVAS:" -ForegroundColor Green
                        Write-Host "      -> Opción [2]: AutoLogon." -ForegroundColor Yellow
                        Write-Host "      -> Opción [4]: Resetear el PIN de Windows Hello si está bloqueado." -ForegroundColor Yellow
                        Write-Host "      -> Opción [5]: Despertar el Administrador nativo local.`n" -ForegroundColor Yellow

                        $proceder = Read-Host " ¿Deseas configurar AutoLogon para '$targetUser'? (S/N)"
                        if ($proceder -match '^(?i)(?:s|si|sí|y|yes)$') {
                            $nextOpcion = "2"
                            continue
                        }
                    } else {
                        $confClear = Read-Host " ¿Confirmas dejar SIN contraseña la cuenta local '$targetUser'? (S/N)"
                        if ($confClear -match '^(?i)(?:s|si|sí|y|yes)$') {
                            Write-Host " [*] Eliminando contraseña local de '$targetUser'..." -ForegroundColor Cyan
                            $emptySec = New-Object System.Security.SecureString
                            try {
                                Set-LocalUser -Name $targetUser -Password $emptySec -PasswordNeverExpires $true -ErrorAction Stop
                                Write-Host " [OK] ¡Contraseña local de '$targetUser' eliminada exitosamente!" -ForegroundColor Green
                            } catch {
                                Write-Host " [-] Error al limpiar contraseña: $($_.Exception.Message)" -ForegroundColor Red
                            } finally {
                                if ($emptySec) { $emptySec.Dispose() }
                            }
                        } else {
                            Write-Host " [i] Operación cancelada." -ForegroundColor DarkGray
                        }
                    }
                } else {
                    Write-Host " [-] Selección inválida." -ForegroundColor Red
                }
            }
            Wait-CuentasPause
        }
        "2" {
            Write-Host "`n [!] CONFIGURAR INICIO DE SESIÓN AUTOMÁTICO (AUTOLOGON)" -ForegroundColor Yellow
            Write-Host " [ADVERTENCIA DE SEGURIDAD]: Winlogon\DefaultPassword almacena la contraseña" -ForegroundColor Red
            Write-Host "   en TEXTO PLANO en el Registro de Windows (HKLM). En equipos compartidos" -ForegroundColor Red
            Write-Host "   se recomienda usar Microsoft Sysinternals Autologon.exe (cifrado LSA)." -ForegroundColor Yellow
            Write-Host ""

            $uNum = Read-Host " Ingrese el número del usuario a iniciar automáticamente"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    $confirmAuto = Read-Host " ¿Confirmas guardar credenciales de AutoLogon en el Registro para '$targetUser'? (S/N)"
                    if ($confirmAuto -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
                        Write-Host " [i] Operación cancelada." -ForegroundColor DarkGray
                        Wait-CuentasPause
                        break
                    }
                    $secPass = Read-Host " Ingrese la contraseña actual de '$targetUser' (entrada oculta; Enter si vacía)" -AsSecureString
                    $plainPass = ""
                    try {
                        $plainPass = ConvertFrom-SecureStringToPlain -SecureValue $secPass

                        $pwlessPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device"
                        if (-not (Test-Path $pwlessPath)) { New-Item -Path $pwlessPath -Force | Out-Null }
                        Set-ItemProperty -Path $pwlessPath -Name "DevicePasswordLessBuildVersion" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue

                        $winlogonPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
                        Set-ItemProperty -Path $winlogonPath -Name "AutoAdminLogon" -Value "1" -Force
                        Set-ItemProperty -Path $winlogonPath -Name "DefaultUserName" -Value "$targetUser" -Force
                        Set-ItemProperty -Path $winlogonPath -Name "DefaultPassword" -Value "$plainPass" -Force
                        Set-ItemProperty -Path $winlogonPath -Name "DefaultDomainName" -Value "$env:COMPUTERNAME" -Force -ErrorAction SilentlyContinue

                        Write-Host "`n [OK] ¡AutoLogon configurado para '$targetUser'!" -ForegroundColor Green
                    } catch {
                        Write-Host " [-] Error al configurar el registro: $($_.Exception.Message)" -ForegroundColor Red
                    } finally {
                        $plainPass = ""
                        if ($secPass) { $secPass.Dispose() }
                    }
                } else {
                    Write-Host " [-] Selección inválida." -ForegroundColor Red
                }
            }
            Wait-CuentasPause
        }
        "3" {
            Write-Host "`n [!] DESBLOQUEAR EXIGENCIA DE PIN / RESTAURAR CASILLA NETPLWIZ" -ForegroundColor Yellow
            try {
                $pwlessPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device"
                if (-not (Test-Path $pwlessPath)) { New-Item -Path $pwlessPath -Force | Out-Null }
                Set-ItemProperty -Path $pwlessPath -Name "DevicePasswordLessBuildVersion" -Value 0 -Type DWord -Force
                Write-Host "`n [OK] Política 'PasswordLess' desactivada (Valor = 0)." -ForegroundColor Green
                Write-Host "      La casilla oculta en Netplwiz ha sido RESTAURADA." -ForegroundColor Green
            } catch {
                Write-Host " [-] Error: $($_.Exception.Message)" -ForegroundColor Red
            }
            Wait-CuentasPause
        }
        "4" {
            Write-Host "`n [!] RESETEAR / ELIMINAR PIN DE WINDOWS HELLO BLOQUEADO" -ForegroundColor Yellow
            Write-Host " [ADVERTENCIA]: Tras borrar la carpeta Ngc se requerirá conocer la contraseña" -ForegroundColor Yellow
            Write-Host "   de la cuenta de Windows o Microsoft para volver a iniciar sesión." -ForegroundColor Yellow
            $confNgc = Read-Host " ¿Confirmas archivar/purgar el contenedor de PIN (Ngc)? (S/N)"
            if ($confNgc -match '^(?i)(?:s|si|sí|y|yes)$') {
                $ngcPath = Join-Path $env:SystemRoot "ServiceProfiles\LocalService\AppData\Local\Microsoft\Ngc"
                if (Test-Path -LiteralPath $ngcPath) {
                    $ngcItem = Get-Item -LiteralPath $ngcPath -Force -ErrorAction SilentlyContinue
                    if ($ngcItem -and (($ngcItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
                        Write-Host " [-] Ruta Ngc es un enlace/junction inesperado. Operación abortada por seguridad." -ForegroundColor Red
                        Wait-CuentasPause
                        break
                    }
                    $icaclsExe = Join-Path $env:SystemRoot "System32\icacls.exe"
                    Write-Host " [*] Tomando posesión de la carpeta de seguridad Ngc (SID S-1-5-32-544)..." -ForegroundColor Cyan
                    & $icaclsExe "$ngcPath" /setowner "*S-1-5-32-544" /T /C /Q | Out-Null
                    $ownRc = $LASTEXITCODE
                    & $icaclsExe "$ngcPath" /grant "*S-1-5-32-544:F" /T /C /Q | Out-Null
                    $grantRc = $LASTEXITCODE
                    if ($ownRc -ne 0 -or $grantRc -ne 0) {
                        Write-Host " [!] Advertencia: icacls retornó owner=$ownRc, grant=$grantRc." -ForegroundColor Yellow
                    }

                    try {
                        $timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
                        Rename-Item -LiteralPath $ngcPath -NewName "Ngc.old_$timestamp" -Force -ErrorAction Stop
                        Write-Host " [OK] Contenedor de PIN archivado exitosamente." -ForegroundColor Green
                    } catch {
                        $delOk = 0
                        $delFail = 0
                        $ngcItems = @(Get-ChildItem -LiteralPath $ngcPath -Force -ErrorAction SilentlyContinue)
                        foreach ($item in $ngcItems) {
                            try {
                                Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
                                $delOk++
                            } catch {
                                $delFail++
                            }
                        }
                        if ($delFail -eq 0 -and $delOk -gt 0) {
                            Write-Host " [OK] Archivos de PIN purgados de Ngc ($delOk elemento(s))." -ForegroundColor Green
                        } elseif ($delFail -gt 0) {
                            Write-Host " [!] Purga parcial de Ngc: $delOk eliminados, $delFail bloqueados por el sistema." -ForegroundColor Yellow
                        } else {
                            Write-Host " [-] No se pudo archivar ni purgar Ngc: $($_.Exception.Message)" -ForegroundColor Red
                        }
                    }
                } else {
                    Write-Host " [i] No se detectó carpeta Ngc activa o no hay PIN configurado." -ForegroundColor DarkGray
                }
            } else {
                Write-Host " [i] Operación cancelada." -ForegroundColor DarkGray
            }
            Wait-CuentasPause
        }
        "5" {
            Write-Host "`n [!] DESPERTAR ADMINISTRADOR NATIVO DE WINDOWS (SID -500)" -ForegroundColor Yellow
            Write-Host " [ADVERTENCIA DE SEGURIDAD]: Habilitar la cuenta raíz SIN contraseña" -ForegroundColor Red
            Write-Host "   expone control total local. Recuerda desactivarla o asignarle clave al terminar." -ForegroundColor Yellow
            $conf500 = Read-Host " ¿Confirmas habilitar el Administrador nativo sin clave? (S/N)"
            if ($conf500 -match '^(?i)(?:s|si|sí|y|yes)$') {
                try {
                    $adminUser = Get-LocalUser -ErrorAction Stop | Where-Object { $_.SID.Value.EndsWith("-500") } | Select-Object -First 1
                    if (-not $adminUser) { throw "No se encontró ninguna cuenta local con SID -500." }
                    Enable-LocalUser -Name $adminUser.Name -ErrorAction Stop
                    $emptySec = New-Object System.Security.SecureString
                    try {
                        Set-LocalUser -Name $adminUser.Name -Password $emptySec -ErrorAction Stop
                        Write-Host " [OK] Cuenta raíz '$($adminUser.Name)' activada y sin contraseña." -ForegroundColor Green
                    } finally {
                        if ($emptySec) { $emptySec.Dispose() }
                    }
                } catch {
                    Write-Host " [-] Fallo activando SID -500: $($_.Exception.Message)" -ForegroundColor Red
                }
            } else {
                Write-Host " [i] Operación cancelada." -ForegroundColor DarkGray
            }
            Wait-CuentasPause
        }
        "6" {
            Write-Host "`n [!] CREAR CUENTA LOCAL LIMPIA (CON PRIVILEGIOS DE ADMINISTRADOR)" -ForegroundColor Yellow
            $emergencyName = Read-Host " Nombre de la cuenta (Default: SoporteTecnico)"
            if ([string]::IsNullOrWhiteSpace($emergencyName)) { $emergencyName = "SoporteTecnico" }
            $emergencyName = $emergencyName.Trim()

            if ($emergencyName -notmatch '^(?:[A-Za-z0-9][A-Za-z0-9._-]{0,18}[A-Za-z0-9]|[A-Za-z0-9])$') {
                Write-Host " [-] Nombre inválido. Usa solo letras, números, punto, guion o guion bajo (máx. 20 caracteres, sin punto/guion al inicio o final)." -ForegroundColor Red
                Wait-CuentasPause
                break
            }

            $secNew = Read-Host " Contraseña opcional para '$emergencyName' (entrada oculta; Enter para dejar vacía)" -AsSecureString
            try {
                if ($null -eq $secNew -or $secNew.Length -eq 0) {
                    Write-Host " [ADVERTENCIA DE SEGURIDAD] Vas a crear una cuenta ADMINISTRADORA SIN contraseña." -ForegroundColor Red
                    $confNoPw = Read-Host " ¿Confirmas crear '$emergencyName' como Administrador sin clave? (S/N)"
                    if ($confNoPw -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
                        Write-Host " [i] Operación cancelada." -ForegroundColor DarkGray
                        Wait-CuentasPause
                        break
                    }
                    $newParams = @{ Name = $emergencyName; NoPassword = $true; ErrorAction = "Stop" }
                } else {
                    $newParams = @{ Name = $emergencyName; Password = $secNew; ErrorAction = "Stop" }
                }
                New-LocalUser @newParams | Out-Null
                try {
                    Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $emergencyName -ErrorAction Stop
                    Write-Host " [OK] ¡Cuenta local '$emergencyName' creada y agregada al grupo de Administradores!" -ForegroundColor Green
                } catch {
                    Write-Host " [!] Cuenta '$emergencyName' creada como ESTÁNDAR, pero falló su promoción a Admin: $($_.Exception.Message)" -ForegroundColor Yellow
                }
            } catch {
                Write-Host " [-] Error al crear la cuenta: $($_.Exception.Message)" -ForegroundColor Red
            } finally {
                if ($secNew) { $secNew.Dispose() }
            }
            Wait-CuentasPause
        }
        "7" {
            Write-Host "`n [!] CAMBIAR CONTRASEÑA DE CUENTA LOCAL" -ForegroundColor Yellow
            $uNum = Read-Host " Ingrese el número del usuario a modificar"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    if ($cuentas[$idx].EsMicrosoft) {
                        Write-Host " [-] '$targetUser' es cuenta Microsoft; cambia su clave en account.microsoft.com." -ForegroundColor Red
                        Wait-CuentasPause
                        break
                    }
                    $sec1 = Read-Host " Ingrese la nueva contraseña para '$targetUser' (entrada oculta)" -AsSecureString
                    $sec2 = Read-Host " Confirme la nueva contraseña para '$targetUser' (entrada oculta)" -AsSecureString
                    try {
                        if ($null -eq $sec1 -or $sec1.Length -eq 0) {
                            Write-Host " [-] Contraseña vacía. Usa la opción [1] si deseas quitar la clave." -ForegroundColor Yellow
                        } elseif (-not (Test-SecureStringsEqual -First $sec1 -Second $sec2)) {
                            Write-Host " [-] Las contraseñas no coinciden. Operación cancelada." -ForegroundColor Red
                        } else {
                            Set-LocalUser -Name $targetUser -Password $sec1 -ErrorAction Stop
                            Write-Host " [OK] ¡Contraseña de '$targetUser' actualizada correctamente!" -ForegroundColor Green
                        }
                    } catch {
                        Write-Host " [-] Error al asignar contraseña: $($_.Exception.Message)" -ForegroundColor Red
                    } finally {
                        if ($sec1) { $sec1.Dispose() }
                        if ($sec2) { $sec2.Dispose() }
                    }
                } else {
                    Write-Host " [-] Selección inválida." -ForegroundColor Red
                }
            }
            Wait-CuentasPause
        }
        "8" {
            Write-Host "`n [!] PROMOVER A PRIVILEGIOS DE ADMINISTRADOR" -ForegroundColor Yellow
            $uNum = Read-Host " Ingrese el número del usuario a otorgar derechos de Administrador"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    $targetMember = if ($cuentas[$idx].SID) { $cuentas[$idx].SID } else { $targetUser }
                    $confProm = Read-Host " ¿Confirmas otorgar privilegios de Administrador a '$targetUser'? (S/N)"
                    if ($confProm -notmatch '^(?i)(?:s|si|sí|y|yes)$') {
                        Write-Host " [i] Operación cancelada." -ForegroundColor DarkGray
                        Wait-CuentasPause
                        break
                    }
                    Write-Host " [*] Agregando '$targetUser' al grupo Administradores (SID S-1-5-32-544)..." -ForegroundColor Cyan
                    try {
                        Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $targetMember -ErrorAction Stop
                        Write-Host " [OK] '$targetUser' ahora posee privilegios de Administrador." -ForegroundColor Green
                    } catch {
                        if ($_.Exception.Message -match 'already a member|ya es miembro') {
                            Write-Host " [OK] '$targetUser' ya era miembro del grupo Administradores." -ForegroundColor Green
                        } else {
                            Write-Host " [-] Error al asignar grupo de administrador: $($_.Exception.Message)" -ForegroundColor Red
                        }
                    }
                } else {
                    Write-Host " [-] Selección inválida." -ForegroundColor Red
                }
            }
            Wait-CuentasPause
        }
        "9" {
            Start-Process "netplwiz.exe"
        }
        "0" {
            $salir = $true
        }
        default {
            Write-Host " [-] Opción no reconocida." -ForegroundColor Red
            Wait-CuentasPause
        }
    }
}

if (Get-Command Write-SoftTechModuleResult -ErrorAction SilentlyContinue) {
    Write-SoftTechModuleResult -ModuleId "GestorCuentas_LaPlaga" -ExitCode 0 -Status "OK" -Data @{}
}
Write-Host "`n Cerrando gestor de accesos de La Plaga..." -ForegroundColor DarkGray
Start-Sleep -Milliseconds 300
exit 0
