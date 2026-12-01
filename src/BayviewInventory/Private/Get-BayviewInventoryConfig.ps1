function Get-BayviewInventoryConfig {
    <#
    .SYNOPSIS
        Loads the module settings from config\BayviewInventory.config.psd1.
    .DESCRIPTION
        All paths, search bases, Snipe-IT IDs and field names live in one data file,
        so nothing environment-specific is hard-coded in the functions.
        Import-PowerShellDataFile only reads data: it can't run code hidden in the file.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [string]$Path = $script:DefaultConfigPath
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "BayviewInventory config file not found: $Path"
    }

    Write-Verbose "Loading config from $Path"
    Import-PowerShellDataFile -LiteralPath $Path
}
