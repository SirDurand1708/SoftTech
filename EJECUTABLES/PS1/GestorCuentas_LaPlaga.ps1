<#
================================================================================
  PROYECTO: SOFTTECH - SUITE DE MANTENIMIENTO TÉCNICO "LA PLAGA"
  HERRAMIENTA: GestorCuentas_LaPlaga.ps1
  PROPÓSITO: Quitar o cambiar contraseñas de cuentas locales, configurar AutoLogon,
             desbloquear PIN / Windows Hello, activar Administrador y crear accesos.
  AUTOR: La Plaga / SoftTech Solutions
================================================================================
#>

# Forzar consola UTF-8
try {
    $OutputEncoding = [System.Text.Encoding]::UTF8
    if ([System.Console]::Title) {
        try {
            if ([System.Console]::Title) {
                [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            }
        } catch {}
    }
} catch {}

# Verificación de privilegios de Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host " [!] Elevando privilegios de nigromante a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"") -Verb RunAs
    exit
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
        $users = Get-LocalUser -ErrorAction Stop
        $adminsGroup = Get-LocalGroupMember -Group "Administradores" -ErrorAction SilentlyContinue
        if (-not $adminsGroup) {
            $adminsGroup = Get-LocalGroupMember -Group "Administrators" -ErrorAction SilentlyContinue
        }
        $adminSIDs = $adminsGroup | ForEach-Object { $_.SID.Value }

        foreach ($u in $users) {
            $esAdmin = if ($adminSIDs -contains $u.SID.Value) { "Sí (Admin)" } else { "Estándar" }
            $estado = if ($u.Enabled) { "Activa" } else { "Deshabilitada" }
            $passReq = if ($u.PasswordRequired) { "Sí" } else { "No" }
            $builtIn500 = $u.SID.Value.EndsWith("-500")

            # Detectar si es cuenta Microsoft (MSA) o Local
            $origen = if ($u.PrincipalSource -eq "MicrosoftAccount") {
                "MICROSOFT (MSA)"
            } elseif ($builtIn500) {
                "ROOT NATIVO"
            } else {
                "LOCAL PURA"
            }

            $lista += [PSCustomObject]@{
                Nombre         = $u.Name
                Origen         = $origen
                Estado         = $estado
                Tipo           = $esAdmin
                PassRequerida  = $passReq
                SID            = $u.SID.Value
                EsNativo500    = $builtIn500
                EsMicrosoft    = ($u.PrincipalSource -eq "MicrosoftAccount")
            }
        }
    } catch {
        # Fallback si no está disponible el módulo
        $netUsers = net user | Select-String -Pattern "---|El comando" -NotMatch | Where-Object { $_.Line.Trim() -ne "" }
        foreach ($line in $netUsers) {
            $tokens = $line.Line -split '\s{2,}' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            foreach ($t in $tokens) {
                $uName = $t.Trim()
                if ($uName) {
                    $lista += [PSCustomObject]@{
                        Nombre         = $uName
                        Origen         = "LOCAL"
                        Estado         = "Activa"
                        Tipo           = "Desconocido"
                        PassRequerida  = "Sí"
                        SID            = ""
                        EsNativo500    = ($uName -match '^(Administrador|Administrator)$')
                        EsMicrosoft    = $false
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
    $cuentas = Obtener-CuentasDetalladas
    Listar-CuentasUI $cuentas

    Write-Host "`n Operaciones de Acceso de La Plaga:" -ForegroundColor Yellow
    Write-Host "   [1] 🔓 Quitar Contraseña de Cuenta Local (Dejarla completamente vacía)" -ForegroundColor Green
    Write-Host "   [2] ⚡ AutoLogon: Encender directo al Escritorio SIN pedir clave ni PIN" -ForegroundColor Cyan
    Write-Host "   [3] 🛑 Desbloquear Windows Hello / Restaurar casilla oculta de Netplwiz" -ForegroundColor Cyan
    Write-Host "   [4] 🧹 Eliminar / Resetear PIN de Windows Hello bloqueado (Wipe Ngc)" -ForegroundColor Yellow
    Write-Host "   [5] 👑 Despertar Administrador Nativo Oculto (SID 500) SIN CLAVE" -ForegroundColor Yellow
    Write-Host "   [6] ➕ Crear Cuenta Local Nueva Limpia 'SoporteTecnico' (Sin clave)" -ForegroundColor White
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
            # Quitar contraseña de cuenta local
            Write-Host "`n [!] QUITAR CONTRASEÑA DE CUENTA" -ForegroundColor Yellow
            $uNum = Read-Host " Ingrese el número del usuario a dejar sin clave"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    $esMs = $cuentas[$idx].EsMicrosoft

                    if ($esMs) {
                        Write-Host "`n ⚠️ AVISO CRÍTICO:" -ForegroundColor Yellow
                        Write-Host "   La cuenta '$targetUser' es una CUENTA MICROSOFT (vinculada a la nube / Hotmail / Outlook)." -ForegroundColor White
                        Write-Host "   Windows almacena la clave en los servidores de Microsoft y exige PIN de Windows Hello.`n" -ForegroundColor DarkGray
                        Write-Host "   'net user' no puede cambiar contraseñas de la nube de Microsoft." -ForegroundColor Red
                        Write-Host "   💡 PARA ESTA CUENTA, TU MEJOR OPCIÓN ES:" -ForegroundColor Green
                        Write-Host "      -> Opción [2]: AutoLogon (hace que Windows inicie sesión solo sin pedir clave)." -ForegroundColor Yellow
                        Write-Host "      -> Opción [4]: Resetear el PIN de Windows Hello si está bloqueado." -ForegroundColor Yellow
                        Write-Host "      -> Opción [5]: Despertar el Administrador nativo local sin contraseña.`n" -ForegroundColor Yellow
                        
                        $proceder = Read-Host " ¿Deseas configurar AutoLogon para entrar directo sin clave a '$targetUser'? (S/N)"
                        if ($proceder -match '^[sSyY]') {
                            $nextOpcion = "2"
                            continue
                        }
                    } else {
                        Write-Host " [*] Eliminando contraseña local de '$targetUser'..." -ForegroundColor Cyan
                        $res = net user "$targetUser" "" 2>&1
                        if ($LASTEXITCODE -eq 0) {
                            try {
                                Set-LocalUser -Name $targetUser -PasswordNeverExpires $true -ErrorAction SilentlyContinue
                            } catch {}
                            Write-Host " [OK] ¡Contraseña local de '$targetUser' eliminada exitosamente!" -ForegroundColor Green
                            Write-Host "      Ahora se puede iniciar sesión pulsando Enter sin escribir clave." -ForegroundColor DarkGray
                        } else {
                            Write-Host " [-] Error al limpiar contraseña: $res" -ForegroundColor Red
                        }
                    }
                } else {
                    Write-Host " [-] Selección inválida." -ForegroundColor Red
                }
            }
            pause
        }
        "2" {
            # AutoLogon sin pedir clave ni PIN al encender
            Write-Host "`n [!] CONFIGURAR INICIO DE SESIÓN AUTOMÁTICO (AUTOLOGON)" -ForegroundColor Yellow
            Write-Host " Esta opción hace que al encender la PC o reiniciar, Windows entre DIRECTO" -ForegroundColor DarkGray
            Write-Host " al Escritorio sin detenerse en la pantalla de bloqueo pidiendo clave o PIN.`n" -ForegroundColor DarkGray
            
            $uNum = Read-Host " Ingrese el número del usuario a iniciar automáticamente"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    $pass = Read-Host " Ingrese la contraseña actual de '$targetUser' (Dejar en blanco si no tiene)"

                    try {
                        # 1. Desactivar exigencia de Windows Hello en el registro (habilita AutoLogon)
                        $pwlessPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device"
                        if (-not (Test-Path $pwlessPath)) { New-Item -Path $pwlessPath -Force | Out-Null }
                        Set-ItemProperty -Path $pwlessPath -Name "DevicePasswordLessBuildVersion" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue

                        # 2. Configurar claves Winlogon
                        $winlogonPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
                        Set-ItemProperty -Path $winlogonPath -Name "AutoAdminLogon" -Value "1" -Force
                        Set-ItemProperty -Path $winlogonPath -Name "DefaultUserName" -Value "$targetUser" -Force
                        Set-ItemProperty -Path $winlogonPath -Name "DefaultPassword" -Value "$pass" -Force
                        Set-ItemProperty -Path $winlogonPath -Name "DefaultDomainName" -Value "$env:COMPUTERNAME" -Force -ErrorAction SilentlyContinue

                        Write-Host "`n [OK] ¡AutoLogon configurado con éxito para '$targetUser'!" -ForegroundColor Green
                        Write-Host "      Al reiniciar, el equipo entrará directamente al Escritorio." -ForegroundColor White
                    } catch {
                        Write-Host " [-] Error al configurar el registro: $($_.Exception.Message)" -ForegroundColor Red
                    }
                }
            }
            pause
        }
        "3" {
            # Desbloquear Windows Hello / Restaurar casilla Netplwiz
            Write-Host "`n [!] DESBLOQUEAR EXIGENCIA DE PIN / RESTAURAR CASILLA NETPLWIZ" -ForegroundColor Yellow
            Write-Host " En Windows 10/11, Microsoft oculta la opción de usar contraseñas comunes" -ForegroundColor DarkGray
            Write-Host " y esconde la casilla de 'Los usuarios deben ingresar contraseña' en Netplwiz." -ForegroundColor DarkGray

            try {
                $pwlessPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device"
                if (-not (Test-Path $pwlessPath)) { New-Item -Path $pwlessPath -Force | Out-Null }
                Set-ItemProperty -Path $pwlessPath -Name "DevicePasswordLessBuildVersion" -Value 0 -Type DWord -Force
                Write-Host "`n [OK] Política 'PasswordLess' desactivada (Valor = 0)." -ForegroundColor Green
                Write-Host "      Ahora la pantalla de bloqueo vuelve a permitir iniciar sesión con contraseña." -ForegroundColor White
                Write-Host "      Y la casilla oculta en Netplwiz ha sido RESTAURADA." -ForegroundColor Green
            } catch {
                Write-Host " [-] Error: $($_.Exception.Message)" -ForegroundColor Red
            }
            pause
        }
        "4" {
            # Wipe de carpeta Ngc (Eliminar PIN de Windows Hello bloqueado)
            Write-Host "`n [!] RESETEAR / ELIMINAR PIN DE WINDOWS HELLO BLOQUEADO" -ForegroundColor Yellow
            Write-Host " Elimina la base de datos de credenciales biométricas y PIN (Carpeta Ngc)." -ForegroundColor DarkGray
            Write-Host " Útil si el cliente olvidó su PIN o dice 'Tu PIN ya no está disponible'." -ForegroundColor DarkGray

            $ngcPath = "C:\Windows\ServiceProfiles\LocalService\AppData\Local\Microsoft\Ngc"
            if (Test-Path -LiteralPath $ngcPath) {
                Write-Host " [*] Tomando posesión de la carpeta de seguridad Ngc..." -ForegroundColor Cyan
                & takeown.exe /F "$ngcPath" /R /D Y | Out-Null
                & icacls.exe "$ngcPath" /grant "Administradores:F" /T | Out-Null
                & icacls.exe "$ngcPath" /grant "Administrators:F" /T | Out-Null

                try {
                    $timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
                    Rename-Item -LiteralPath $ngcPath -NewName "Ngc.old_$timestamp" -Force -ErrorAction Stop
                    Write-Host " [OK] Contenedor de PIN archivado y eliminado exitosamente." -ForegroundColor Green
                    Write-Host "      El PIN ha sido borrado. Al iniciar sesión, Windows solicitará la clave normal o configurar un PIN nuevo." -ForegroundColor White
                } catch {
                    Remove-Item -LiteralPath "$ngcPath\*" -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Host " [OK] Archivos de PIN purgados de la carpeta Ngc." -ForegroundColor Green
                }
            } else {
                Write-Host " [i] No se detectó carpeta Ngc activa o no hay PIN configurado." -ForegroundColor DarkGray
            }
            pause
        }
        "5" {
            # Activar Administrador nativo oculto (SID -500) SIN CLAVE
            Write-Host "`n [!] DESPERTAR ADMINISTRADOR OCULTO DE WINDOWS (SIN CLAVE)" -ForegroundColor Yellow
            $admin500 = $cuentas | Where-Object { $_.EsNativo500 } | Select-Object -First 1
            $adminName = if ($admin500) { $admin500.Nombre } else { "Administrador" }
            
            Write-Host " [*] Activando cuenta nativa raíz '$adminName'..." -ForegroundColor Cyan
            $res = net user "$adminName" /active:yes 2>&1
            if ($LASTEXITCODE -ne 0) {
                $adminName = "Administrator"
                $res = net user "$adminName" /active:yes 2>&1
            }

            if ($LASTEXITCODE -eq 0) {
                Write-Host " [OK] Cuenta '$adminName' activada con éxito." -ForegroundColor Green
                # Dejarla sin contraseña
                net user "$adminName" "" 2>&1 | Out-Null
                Write-Host " [OK] Contraseña de '$adminName' eliminada. Acceso directo total concedido." -ForegroundColor Green
                Write-Host "      Puedes cambiar a este usuario en la pantalla de bloqueo sin ninguna contraseña." -ForegroundColor White
            } else {
                Write-Host " [-] No se pudo activar la cuenta Administrador: $res" -ForegroundColor Red
            }
            pause
        }
        "6" {
            # Crear cuenta de emergencia
            Write-Host "`n [!] CREAR CUENTA LOCAL LIMPIA (SIN CUENTA MICROSOFT NI CLAVE)" -ForegroundColor Yellow
            $emergencyName = Read-Host " Nombre de la cuenta (Default: SoporteTecnico)"
            if ([string]::IsNullOrWhiteSpace($emergencyName)) { $emergencyName = "SoporteTecnico" }
            
            Write-Host " [*] Creando cuenta local '$emergencyName' sin contraseña..." -ForegroundColor Cyan
            $res = net user "$emergencyName" "" /add 2>&1
            if ($LASTEXITCODE -eq 0) {
                net localgroup Administradores "$emergencyName" /add 2>&1 | Out-Null
                net localgroup Administrators "$emergencyName" /add 2>&1 | Out-Null
                Write-Host " [OK] ¡Cuenta local '$emergencyName' creada con derechos de Administrador y SIN contraseña!" -ForegroundColor Green
            } else {
                Write-Host " [-] Error al crear la cuenta: $res" -ForegroundColor Red
            }
            pause
        }
        "7" {
            # Cambiar contraseña
            Write-Host "`n [!] CAMBIAR CONTRASEÑA DE CUENTA LOCAL" -ForegroundColor Yellow
            $uNum = Read-Host " Ingrese el número del usuario a modificar"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    $newPass = Read-Host " Ingrese la nueva contraseña para '$targetUser'"
                    Write-Host " [*] Estableciendo nueva contraseña para '$targetUser'..." -ForegroundColor Cyan
                    
                    $res = net user "$targetUser" "$newPass" 2>&1
                    if ($LASTEXITCODE -eq 0) {
                        Write-Host " [OK] ¡Contraseña de '$targetUser' cambiada correctamente!" -ForegroundColor Green
                    } else {
                        Write-Host " [-] Error al asignar contraseña: $res" -ForegroundColor Red
                    }
                }
            }
            pause
        }
        "8" {
            # Promover a Administrador
            Write-Host "`n [!] PROMOVER A PRIVILEGIOS DE ADMINISTRADOR" -ForegroundColor Yellow
            $uNum = Read-Host " Ingrese el número del usuario a otorgar derechos de Administrador"
            if ($uNum -match '^\d+$') {
                $idx = [int]$uNum - 1
                if ($idx -ge 0 -and $idx -lt $cuentas.Count) {
                    $targetUser = $cuentas[$idx].Nombre
                    Write-Host " [*] Agregando '$targetUser' al grupo de Administradores..." -ForegroundColor Cyan
                    
                    $res = net localgroup Administradores "$targetUser" /add 2>&1
                    if ($LASTEXITCODE -ne 0) {
                        $res = net localgroup Administrators "$targetUser" /add 2>&1
                    }

                    if ($LASTEXITCODE -eq 0 -or $res -match "ya es miembro|already a member") {
                        Write-Host " [OK] '$targetUser' ahora posee privilegios de Administrador." -ForegroundColor Green
                    } else {
                        Write-Host " [-] Error al asignar grupo de administrador: $res" -ForegroundColor Red
                    }
                }
            }
            pause
        }
        "9" {
            Start-Process "netplwiz.exe"
        }
        "0" {
            $salir = $true
        }
        default {
            Write-Host " [-] Opción no reconocida." -ForegroundColor Red
            pause
        }
    }
}

Write-Host "`n Cerrando gestor de accesos de La Plaga..." -ForegroundColor DarkGray
Start-Sleep -Milliseconds 500
