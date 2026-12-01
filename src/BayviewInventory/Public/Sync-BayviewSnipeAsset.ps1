function Sync-BayviewSnipeAsset {
    <#
    .SYNOPSIS
        Creates or updates Snipe-IT assets from Get-BayviewInventory results, matched by serial number.

    .DESCRIPTION
        For each computer with Status = OK:
          1. Look up the serial number in Snipe-IT (/api/v1/hardware/byserial/{serial}).
          2. Exactly one match: update its name and the Computer Inventory custom fields.
          3. No match: look for an asset with the same NAME.
               - Found: report a Conflict and change nothing. The record probably has a
                 mistyped serial, and creating a second asset would make a duplicate (AST-006).
               - Not found: create a new asset with the default model, status, company and
                 location from config. Snipe-IT assigns the next asset tag (BPF-00xx).
          4. More than one match: report a Conflict and change nothing.
        Computers that weren't reachable during the inventory are Skipped.

        The API token is read from the DPAPI-encrypted file in config (TokenPath) and is
        never shown in output, verbose messages or errors.

        Supports -WhatIf: the lookups still run (they only read), so you see exactly what
        would be created or updated, but nothing is sent that changes Snipe-IT.

    .PARAMETER InputObject
        Inventory rows from Get-BayviewInventory (pipeline input).

    .PARAMETER InventoryCsv
        Path to a CSV written by Get-BayviewInventory, instead of pipeline input.

    .EXAMPLE
        Get-BayviewInventory | Sync-BayviewSnipeAsset -WhatIf

        Inventories the computers and shows what would be created or updated in Snipe-IT,
        without changing anything.

    .EXAMPLE
        Get-BayviewInventory | Sync-BayviewSnipeAsset | Format-Table ComputerName, Action, AssetTag, Message -Wrap

        Inventories the computers, syncs them to Snipe-IT and shows one result line per computer.

    .EXAMPLE
        Sync-BayviewSnipeAsset -InventoryCsv C:\BayviewInventory\inventory-2026-12-01.csv -Verbose

        Syncs a saved inventory file and shows each API call (method and URL only).

    .OUTPUTS
        PSCustomObject: ComputerName, Serial, Action (Created / Updated / Conflict / Skipped / Failed),
        AssetId, AssetTag, Message
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Pipeline')]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Pipeline')]
        [psobject[]]$InputObject,

        [Parameter(Mandatory, ParameterSetName = 'Csv')]
        [ValidateNotNullOrEmpty()]
        [string]$InventoryCsv
    )

    begin {
        $config = Get-BayviewInventoryConfig
        $snipe = $config.Snipe

        # Stop early, with a clear message, if Phase 2's IDs or field names were never filled in.
        foreach ($idName in @('DefaultModelId', 'DefaultStatusId', 'DefaultCompanyId', 'DefaultLocationId')) {
            if (-not ($snipe[$idName] -gt 0)) {
                throw "Config value Snipe.$idName is not set. Fill it in config\BayviewInventory.config.psd1 (RUNBOOK Phase 2)."
            }
        }

        # Which inventory column feeds which Snipe-IT custom field (keys match config Snipe.Fields).
        $fieldSources = [ordered]@{
            CPU           = 'CPU'
            RamGB         = 'RamGB'
            DiskGB        = 'DiskGB'
            FreeDiskGB    = 'FreeDiskGB'
            OS            = 'OS'
            OSBuild       = 'OSBuild'
            IPAddress     = 'IPAddress'
            LastBoot      = 'LastBoot'
            LastInventory = 'InventoryTime'
        }
        foreach ($fieldKey in $fieldSources.Keys) {
            $column = $snipe.Fields[$fieldKey]
            if (-not $column -or $column -like '*_X') {
                throw "Config value Snipe.Fields.$fieldKey is not set. Copy the DB column name from Admin > Custom Fields (RUNBOOK Phase 2)."
            }
        }

        $token = Get-BayviewSnipeToken -Path $config.TokenPath
        $api = @{
            BaseUrl = $snipe.BaseUrl
            Headers = @{
                Accept        = 'application/json'
                Authorization = "Bearer $token"
            }
        }
        $token = $null   # the header is the only copy we need

        if ($PSCmdlet.ParameterSetName -eq 'Csv') {
            if (-not (Test-Path -LiteralPath $InventoryCsv)) {
                throw "Inventory CSV not found: $InventoryCsv"
            }
        }
    }

    process {
        if ($PSCmdlet.ParameterSetName -eq 'Csv') {
            $rows = Import-Csv -LiteralPath $InventoryCsv
        }
        else {
            $rows = $InputObject
        }

        foreach ($row in $rows) {
            $name = $row.ComputerName
            $serial = "$($row.SerialNumber)".Trim()

            $result = [pscustomobject]@{
                ComputerName = $name
                Serial       = $serial
                Action       = $null
                AssetId      = $null
                AssetTag     = $null
                Message      = $null
            }

            if ($row.Status -ne 'OK') {
                $result.Action = 'Skipped'
                $result.Message = "Not synced: inventory status is '$($row.Status)'."
                $result
                continue
            }
            if (-not $serial) {
                $result.Action = 'Skipped'
                $result.Message = 'Not synced: the computer reported no serial number.'
                $result
                continue
            }

            # The custom field values, using the DB column names from config.
            $assetData = @{ name = $name }
            foreach ($fieldKey in $fieldSources.Keys) {
                $assetData[$snipe.Fields[$fieldKey]] = "$($row.($fieldSources[$fieldKey]))"
            }

            $step = 'looking up the serial number'
            try {
                # 1. Match by serial. EscapeDataString turns the spaces in VMware serials into %20.
                $found = Invoke-BayviewSnipeApi @api -Method GET -NotFoundAsEmpty `
                    -Path ('/api/v1/hardware/byserial/{0}' -f [uri]::EscapeDataString($serial))
                $serialMatches = @()
                if ($found) { $serialMatches = @($found.rows) }

                if ($serialMatches.Count -gt 1) {
                    # 4. More than one asset with this serial: someone has to decide which is real.
                    $result.Action = 'Conflict'
                    $result.Message = "Serial $serial is on $($serialMatches.Count) assets ($((@($serialMatches.asset_tag)) -join ', ')). Nothing changed; merge or fix the duplicates by hand."
                }
                elseif ($serialMatches.Count -eq 1) {
                    # 2. Exactly one: update it.
                    $asset = $serialMatches[0]
                    $result.AssetId = $asset.id
                    $result.AssetTag = $asset.asset_tag

                    $step = "updating asset $($asset.asset_tag)"
                    if ($PSCmdlet.ShouldProcess("$name ($($asset.asset_tag), serial $serial)", 'Update Snipe-IT asset')) {
                        Invoke-BayviewSnipeApi @api -Method PATCH -Path "/api/v1/hardware/$($asset.id)" -Body $assetData | Out-Null
                        $result.Action = 'Updated'
                        $result.Message = 'Inventory fields updated.'
                    }
                    else {
                        $result.Action = 'Skipped'
                        $result.Message = "WhatIf: would update $($asset.asset_tag)."
                    }
                }
                else {
                    # 3. No asset has this serial. Is there one with the same name?
                    $step = 'searching by name'
                    $search = Invoke-BayviewSnipeApi @api -Method GET `
                        -Path ('/api/v1/hardware?limit=50&search={0}' -f [uri]::EscapeDataString($name))
                    # search is a "contains" match across many columns, so keep exact name matches only.
                    $sameName = @($search.rows | Where-Object { $_.name -eq $name })

                    if ($sameName.Count -gt 0) {
                        $existing = $sameName[0]
                        $result.Action = 'Conflict'
                        $result.AssetId = $existing.id
                        $result.AssetTag = $existing.asset_tag
                        $result.Message = ("No asset has serial '$serial', but $($existing.asset_tag) is named $name " +
                                           "with serial '$($existing.serial)'. Nothing changed. Confirm the real serial " +
                                           "on the computer, correct the record, then sync again (see AST-006).")
                    }
                    else {
                        $step = 'creating the asset'
                        $newAsset = $assetData.Clone()
                        $newAsset.serial = $serial
                        $newAsset.model_id = $snipe.DefaultModelId
                        $newAsset.status_id = $snipe.DefaultStatusId
                        $newAsset.company_id = $snipe.DefaultCompanyId
                        $newAsset.rtd_location_id = $snipe.DefaultLocationId
                        # No asset_tag: Snipe-IT assigns the next BPF- number itself.

                        if ($PSCmdlet.ShouldProcess("$name (serial $serial)", 'Create Snipe-IT asset')) {
                            $created = Invoke-BayviewSnipeApi @api -Method POST -Path '/api/v1/hardware' -Body $newAsset
                            $result.Action = 'Created'
                            $result.AssetId = $created.payload.id
                            $result.AssetTag = $created.payload.asset_tag
                            $result.Message = 'New asset created.'
                        }
                        else {
                            $result.Action = 'Skipped'
                            $result.Message = 'WhatIf: would create a new asset.'
                        }
                    }
                }
            }
            catch {
                $result.Action = 'Failed'
                $result.Message = "$($name): failed while $step. $($_.Exception.Message)"
            }

            $result
        }
    }
}
