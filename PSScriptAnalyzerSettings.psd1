@{
    # Severidades evaluadas por defecto en CI
    Severity = @('Error', 'Warning')

    # Reglas excluidas intencionalmente para herramientas de consola interactiva
    ExcludeRules = @(
        'PSAvoidUsingWriteHost',
        'PSUseShouldProcessForStateChangingFunctions',
        'PSUseApprovedVerbs'
    )
}
