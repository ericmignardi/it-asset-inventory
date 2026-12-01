function Get-BayviewInventory {
    <#
    .SYNOPSIS
        Collects hardware inventory from Bayview domain computers and saves it as a CSV.

    .DESCRIPTION
        For each computer, reads the serial number, manufacturer, model, CPU, RAM, C: drive
        size and free space, OS and build, last boot time and IPv4 address over CIM
        (WinRM for remote computers, no session for the local one).

        Without -ComputerName, the computer list comes from the enabled computer accounts
        in the AD search bases in config\BayviewInventory.config.psd1 (Workstations and
        Domain Controllers).

        A computer that can't be reached gets a row with Status = Unreachable and the
        error message; the run carries on with the rest.

        The results are saved to <OutputPath>\inventory-<yyyy-MM-dd>.csv and returned as
        objects, so they can be shown in a table or piped to another command.

    .PARAMETER ComputerName
        One or more computers to inventory. If omitted, the list comes from Active Directory.

    .PARAMETER OutputPath
        Folder for the CSV file. Defaults to OutputPath in the config file (C:\BayviewInventory).
        The folder is created if it doesn't exist.

    .EXAMPLE
        Get-BayviewInventory | Format-Table ComputerName, Status, SerialNumber, RamGB, FreeDiskGB, OS

        Inventories every computer in the configured AD OUs and shows a summary table.

    .EXAMPLE
        Get-BayviewInventory -ComputerName CLIENT01 -Verbose

        Inventories one computer and shows each step (session, CIM queries, CSV path).

    .EXAMPLE
        Get-BayviewInventory | Where-Object Status -eq 'Unreachable' | Select-Object ComputerName, Error

        Lists only the computers that couldn't be reached, and why.

    .OUTPUTS
        PSCustomObject: ComputerName, Status, SerialNumber, Manufacturer, Model, CPU, RamGB,
        DiskGB, FreeDiskGB, OS, OSBuild, IPAddress, LastBoot, InventoryTime, Error
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [ValidateNotNullOrEmpty()]
        [string[]]$ComputerName,

        [ValidateNotNullOrEmpty()]
        [string]$OutputPath
    )

    $config = Get-BayviewInventoryConfig

    if (-not $PSBoundParameters.ContainsKey('OutputPath')) {
        $OutputPath = $config.OutputPath
    }

    # 1. Which computers?
    if (-not $PSBoundParameters.ContainsKey('ComputerName')) {
        $ComputerName = foreach ($searchBase in $config.ComputerSearchBases) {
            Write-Verbose "Reading enabled computers from $searchBase"
            try {
                Get-ADComputer -Filter 'Enabled -eq $true' -SearchBase $searchBase -ErrorAction Stop |
                    Select-Object -ExpandProperty Name
            }
            catch {
                throw "Could not read computers from Active Directory (search base '$searchBase'). $($_.Exception.Message)"
            }
        }
        $ComputerName = @($ComputerName | Sort-Object -Unique)

        if ($ComputerName.Count -eq 0) {
            Write-Warning 'No computers found in the configured AD search bases. Nothing to inventory.'
            return
        }
    }

    # 2. Collect one row per computer. The helper never throws, so one bad computer
    #    can't stop the run.
    $results = @(
        foreach ($name in $ComputerName) {
            Write-Verbose "Inventorying $name"
            Get-BayviewComputerInventory -ComputerName $name
        }
    )

    $unreachable = @($results | Where-Object Status -ne 'OK')
    if ($unreachable.Count -gt 0) {
        Write-Warning ("{0} of {1} computer(s) unreachable: {2}" -f $unreachable.Count, $results.Count, ($unreachable.ComputerName -join ', '))
    }

    # 3. Save the CSV. Export-Csv won't create a missing folder, so make sure it exists.
    if (-not (Test-Path -LiteralPath $OutputPath)) {
        Write-Verbose "Creating folder $OutputPath"
        New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
    }
    $csvPath = Join-Path $OutputPath ('inventory-{0}.csv' -f (Get-Date -Format 'yyyy-MM-dd'))
    $results | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8
    Write-Verbose "Inventory saved to $csvPath"

    # 4. Return the rows one at a time, so they flow down the pipeline.
    foreach ($row in $results) { $row }
}
