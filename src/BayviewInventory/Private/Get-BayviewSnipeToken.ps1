function Get-BayviewSnipeToken {
    <#
    .SYNOPSIS
        Reads the Snipe-IT API token from its DPAPI-encrypted file and returns it as plain text.
    .DESCRIPTION
        The file was created with:
            Read-Host 'Snipe-IT API token' -AsSecureString | Export-Clixml C:\BayviewInventory\snipe-token.xml
        Export-Clixml protects a SecureString with Windows DPAPI, so only the same Windows
        account on the same computer can decrypt it. The plain-text token exists only in
        memory, long enough to build the Authorization header. It is never written to
        output, logs or verbose messages.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw ("Snipe-IT API token file not found: $Path. Create it on this computer, signed in as the account " +
               "that will run the sync: Read-Host 'Snipe-IT API token' -AsSecureString | Export-Clixml '$Path'")
    }

    try {
        $secureToken = Import-Clixml -LiteralPath $Path -ErrorAction Stop
    }
    catch {
        throw ("Could not decrypt the token file $Path. It can only be read by the Windows account, on the " +
               "computer, that created it. $($_.Exception.Message)")
    }

    if ($secureToken -isnot [securestring]) {
        throw "The token file $Path doesn't contain an encrypted token (SecureString). Create it again with Read-Host -AsSecureString."
    }

    # Copy the SecureString into unmanaged memory, read it as a normal string, then
    # overwrite and free that unmanaged copy straight away.
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureToken)
    try {
        [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
    }
}
