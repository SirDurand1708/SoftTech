@{
    # Reglas excluidas intencionalmente para herramientas de consola interactiva.
    # La severidad bloqueante se controla desde el comando invocador (-Severity Error).
    ExcludeRules = @(
        'PSAvoidUsingWriteHost',
        'PSUseShouldProcessForStateChangingFunctions',
        'PSUseApprovedVerbs'
    )
}
