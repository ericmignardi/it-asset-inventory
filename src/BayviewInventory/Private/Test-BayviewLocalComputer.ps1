function Test-BayviewLocalComputer {
    <#
    .SYNOPSIS
        Returns $true if a name refers to the computer the script is running on.
    .DESCRIPTION
        The local computer is queried without a CIM session: it's faster and doesn't
        depend on WinRM. Matches '.', 'localhost', loopback addresses, the short name
        (DC01) and the FQDN (DC01.bayview.internal).
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$ComputerName
    )

    if ($ComputerName -in @('.', 'localhost', '127.0.0.1', '::1')) {
        return $true
    }

    # 'DC01.bayview.internal' -> 'DC01'. -eq is case-insensitive in PowerShell.
    $shortName = ($ComputerName -split '\.')[0]
    return ($shortName -eq $env:COMPUTERNAME)
}
