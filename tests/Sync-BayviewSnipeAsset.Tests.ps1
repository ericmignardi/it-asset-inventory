#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0'; MaximumVersion = '5.99.99' }

# Unit tests for Sync-BayviewSnipeAsset. Every Invoke-RestMethod call is mocked:
# nothing here talks to a real Snipe-IT. Run from the repo root:  Invoke-Pester .\tests -Output Detailed

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\BayviewInventory\BayviewInventory.psd1') -Force

    $script:fakeToken = 'test-token-abc123-DO-NOT-LEAK'
    $script:tokenFile = Join-Path $TestDrive 'snipe-token.xml'
    Set-Content -LiteralPath $script:tokenFile -Value 'placeholder: Import-Clixml is mocked'

    function New-TestConfig {
        @{
            TokenPath = $script:tokenFile
            Snipe     = @{
                BaseUrl           = 'http://10.10.10.1:8081'
                DefaultModelId    = 9
                DefaultStatusId   = 5
                DefaultCompanyId  = 1
                DefaultLocationId = 4
                Fields            = @{
                    CPU = '_snipeit_cpu_2'; RamGB = '_snipeit_ram_gb_3'; DiskGB = '_snipeit_disk_gb_4'
                    FreeDiskGB = '_snipeit_free_disk_gb_5'; OS = '_snipeit_os_6'; OSBuild = '_snipeit_os_build_7'
                    IPAddress = '_snipeit_ip_address_8'; LastBoot = '_snipeit_last_boot_9'
                    LastInventory = '_snipeit_last_inventory_10'
                }
            }
        }
    }

    # One inventory row, as Get-BayviewInventory returns it.
    function New-TestRow {
        param($Name = 'CLIENT01', $Serial = 'VMware-56 4d 1a 2b', $Status = 'OK')
        [pscustomobject]@{
            ComputerName = $Name; Status = $Status; SerialNumber = $Serial
            Manufacturer = 'VMware, Inc.'; Model = 'VMware Virtual Platform'
            CPU = 'Intel(R) Core(TM) i7-1255U'; RamGB = 4; DiskGB = 59.4; FreeDiskGB = 31.2
            OS = 'Microsoft Windows 11 Enterprise Evaluation'; OSBuild = '26100'; IPAddress = '10.10.10.105'
            LastBoot = '2026-12-01 08:15:30'; InventoryTime = '2026-12-01 10:00:00'; Error = $null
        }
    }

    # The JSON body the module sent, decoded from bytes back into an object.
    # Returns $null for requests without a body (GETs), because Should -Invoke runs the
    # filter against every recorded call, not just the POST/PATCH ones.
    function Get-SentBody {
        param($Body)
        if ($null -eq $Body) { return $null }
        [System.Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json
    }

    # Canned Snipe-IT responses
    $script:notFound   = [pscustomobject]@{ status = 'error'; messages = 'Asset does not exist.'; payload = $null }
    $script:oneMatch   = [pscustomobject]@{ total = 1; rows = @([pscustomobject]@{ id = 14; asset_tag = 'BPF-0014'; name = 'CLIENT01'; serial = 'VMware-56 4d 1a 2b' }) }
    $script:twoMatches = [pscustomobject]@{ total = 2; rows = @(
        [pscustomobject]@{ id = 14; asset_tag = 'BPF-0014'; name = 'CLIENT01'; serial = 'VMware-56 4d 1a 2b' }
        [pscustomobject]@{ id = 20; asset_tag = 'BPF-0020'; name = 'CLIENT01-old'; serial = 'VMware-56 4d 1a 2b' }) }
    $script:noRows     = [pscustomobject]@{ total = 0; rows = @() }
}

AfterAll {
    Remove-Module BayviewInventory -Force -ErrorAction SilentlyContinue
}

Describe 'Sync-BayviewSnipeAsset' {

    BeforeEach {
        Mock -ModuleName BayviewInventory Get-BayviewInventoryConfig { New-TestConfig }
        Mock -ModuleName BayviewInventory Import-Clixml { ConvertTo-SecureString $script:fakeToken -AsPlainText -Force }

        # Safety net: any API call not mocked below fails loudly.
        Mock -ModuleName BayviewInventory Invoke-RestMethod { throw "Unexpected API call: $Method $Uri" }

        # Default world: serial not found, no asset with that name, create and update succeed.
        Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware/byserial/*' } { $script:notFound }
        Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware?limit=50&search=*' } { $script:noRows }
        Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'POST' } {
            [pscustomobject]@{ status = 'success'; messages = 'Asset created successfully.'; payload = [pscustomobject]@{ id = 15; asset_tag = 'BPF-0015' } }
        }
        Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'PATCH' } {
            [pscustomobject]@{ status = 'success'; messages = 'Asset updated successfully.'; payload = [pscustomobject]@{ id = 14; asset_tag = 'BPF-0014' } }
        }
    }

    Context 'Serial found once -> update' {

        BeforeEach {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware/byserial/*' } { $script:oneMatch }
        }

        It 'PATCHes that asset and reports Updated' {
            $result = New-TestRow | Sync-BayviewSnipeAsset

            $result.Action   | Should -Be 'Updated'
            $result.AssetId  | Should -Be 14
            $result.AssetTag | Should -Be 'BPF-0014'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter { $Method -eq 'PATCH' -and $Uri.AbsoluteUri -eq 'http://10.10.10.1:8081/api/v1/hardware/14' }
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter { $Method -eq 'POST' }
        }

        It 'sends the name and every custom field under its DB column name' {
            New-TestRow | Sync-BayviewSnipeAsset | Out-Null

            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter {
                $sent = Get-SentBody $Body
                $Method -eq 'PATCH' -and
                $sent.name -eq 'CLIENT01' -and
                $sent._snipeit_cpu_2 -eq 'Intel(R) Core(TM) i7-1255U' -and
                $sent._snipeit_ram_gb_3 -eq '4' -and
                $sent._snipeit_free_disk_gb_5 -eq '31.2' -and
                $sent._snipeit_os_build_7 -eq '26100' -and
                $sent._snipeit_ip_address_8 -eq '10.10.10.105' -and
                $sent._snipeit_last_inventory_10 -eq '2026-12-01 10:00:00'
            }
        }

        It 'does not change the model, status or serial of an existing asset' {
            New-TestRow | Sync-BayviewSnipeAsset | Out-Null
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter {
                $sent = Get-SentBody $Body
                $Method -eq 'PATCH' -and $null -eq $sent.model_id -and $null -eq $sent.status_id -and $null -eq $sent.serial
            }
        }
    }

    Context 'Serial not found and no asset with that name -> create' {

        It 'POSTs a new asset with the defaults from config and no asset tag' {
            $result = New-TestRow | Sync-BayviewSnipeAsset

            $result.Action   | Should -Be 'Created'
            $result.AssetId  | Should -Be 15
            $result.AssetTag | Should -Be 'BPF-0015'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter {
                $sent = Get-SentBody $Body
                $Method -eq 'POST' -and $Uri.AbsoluteUri -eq 'http://10.10.10.1:8081/api/v1/hardware' -and
                $sent.serial -eq 'VMware-56 4d 1a 2b' -and $sent.name -eq 'CLIENT01' -and
                $sent.model_id -eq 9 -and $sent.status_id -eq 5 -and $sent.company_id -eq 1 -and $sent.rtd_location_id -eq 4 -and
                $sent._snipeit_os_6 -eq 'Microsoft Windows 11 Enterprise Evaluation' -and
                -not ($sent.PSObject.Properties.Name -contains 'asset_tag')
            }
        }

        It 'treats HTTP 200 with "does not exist" from byserial as not found, not as an error' {
            $result = New-TestRow | Sync-BayviewSnipeAsset
            $result.Action | Should -Not -Be 'Failed'
        }
    }

    Context 'Serial not found but the name exists (AST-006)' {

        BeforeEach {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware?limit=50&search=*' } {
                [pscustomobject]@{ total = 2; rows = @(
                    [pscustomobject]@{ id = 30; asset_tag = 'BPF-0030'; name = 'CLIENT010'; serial = 'X' }   # "contains" match only
                    [pscustomobject]@{ id = 14; asset_tag = 'BPF-0014'; name = 'CLIENT01'; serial = 'VMware-56 4d 1a 2c' }) }
            }
        }

        It 'reports a Conflict naming both serials and creates nothing' {
            $result = New-TestRow | Sync-BayviewSnipeAsset

            $result.Action   | Should -Be 'Conflict'
            $result.AssetTag | Should -Be 'BPF-0014'
            $result.Message  | Should -Match 'VMware-56 4d 1a 2b'
            $result.Message  | Should -Match 'VMware-56 4d 1a 2c'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter { $Method -eq 'POST' -or $Method -eq 'PATCH' }
        }
    }

    Context 'A "contains" search match is not a name match' {

        It 'creates the asset when only a similar name exists' {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware?limit=50&search=*' } {
                [pscustomobject]@{ total = 1; rows = @([pscustomobject]@{ id = 30; asset_tag = 'BPF-0030'; name = 'CLIENT010'; serial = 'X' }) }
            }
            (New-TestRow | Sync-BayviewSnipeAsset).Action | Should -Be 'Created'
        }
    }

    Context 'Serial on more than one asset' {

        It 'reports a Conflict listing the tags and changes nothing' {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware/byserial/*' } { $script:twoMatches }

            $result = New-TestRow | Sync-BayviewSnipeAsset

            $result.Action  | Should -Be 'Conflict'
            $result.Message | Should -Match 'BPF-0014, BPF-0020'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter { $Method -eq 'POST' -or $Method -eq 'PATCH' }
        }
    }

    Context 'Snipe-IT errors' {

        It 'treats HTTP 200 with "status":"error" as Failed and shows the messages' {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'POST' } {
                [pscustomobject]@{ status = 'error'; messages = [pscustomobject]@{ model_id = @('The selected model id is invalid.') }; payload = $null }
            }
            $result = New-TestRow | Sync-BayviewSnipeAsset

            $result.Action  | Should -Be 'Failed'
            $result.Message | Should -Match 'CLIENT01'
            $result.Message | Should -Match 'creating the asset'
            $result.Message | Should -Match 'The selected model id is invalid'
        }

        It 'reports an HTTP failure as Failed and carries on with the next computer' {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*byserial/BAD*' } {
                throw 'The remote server returned an error: (500) Internal Server Error.'
            }
            $results = @(New-TestRow -Name 'PC1' -Serial 'BAD1'; New-TestRow -Name 'PC2' -Serial 'GOOD2') | Sync-BayviewSnipeAsset

            $results.Count     | Should -Be 2
            $results[0].Action | Should -Be 'Failed'
            $results[0].Message | Should -Match '500'
            $results[1].Action | Should -Be 'Created'
        }
    }

    Context 'Rows that are not synced' {

        It 'skips Unreachable computers without calling the API' {
            $result = New-TestRow -Status 'Unreachable' -Serial $null | Sync-BayviewSnipeAsset

            $result.Action  | Should -Be 'Skipped'
            $result.Message | Should -Match 'Unreachable'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly
        }

        It 'skips a computer that reported no serial' {
            (New-TestRow -Serial '  ' | Sync-BayviewSnipeAsset).Action | Should -Be 'Skipped'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly
        }
    }

    Context '-WhatIf' {

        It 'plans a create but sends no POST' {
            $result = New-TestRow | Sync-BayviewSnipeAsset -WhatIf

            $result.Action  | Should -Be 'Skipped'
            $result.Message | Should -Match 'WhatIf: would create'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter { $Method -eq 'POST' -or $Method -eq 'PATCH' }
        }

        It 'plans an update but sends no PATCH' {
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*/hardware/byserial/*' } { $script:oneMatch }
            $result = New-TestRow | Sync-BayviewSnipeAsset -WhatIf

            $result.Message | Should -Match 'WhatIf: would update BPF-0014'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter { $Method -eq 'POST' -or $Method -eq 'PATCH' }
        }
    }

    Context 'Requests' {

        It 'URL-encodes the serial (VMware serials contain spaces)' {
            New-TestRow -Serial 'VMware-56 4d 1a 2b' | Sync-BayviewSnipeAsset | Out-Null
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter {
                $Uri.AbsoluteUri -eq 'http://10.10.10.1:8081/api/v1/hardware/byserial/VMware-56%204d%201a%202b'
            }
        }

        It 'sends the token as a Bearer header and asks for JSON on every call' {
            New-TestRow | Sync-BayviewSnipeAsset | Out-Null
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter {
                $Headers.Authorization -ne "Bearer $script:fakeToken" -or $Headers.Accept -ne 'application/json' -or $ContentType -ne 'application/json'
            }
        }

        It 'reads a saved inventory CSV with -InventoryCsv' {
            $csv = Join-Path $TestDrive 'inventory.csv'
            @(New-TestRow -Name 'DC01' -Serial 'VMware-11'; New-TestRow -Name 'CLIENT01' -Serial 'VMware-22') |
                Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8

            $results = Sync-BayviewSnipeAsset -InventoryCsv $csv
            $results.Count | Should -Be 2
            ($results.Action | Sort-Object -Unique) | Should -Be 'Created'
        }
    }

    Context 'Token protection' {

        It 'never shows the token in output, verbose, warning or error streams' {
            # Exercise every path: create, update, conflict and failure.
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*byserial/UPD*' } { $script:oneMatch }
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*byserial/DUP*' } { $script:twoMatches }
            Mock -ModuleName BayviewInventory Invoke-RestMethod -ParameterFilter { $Method -eq 'GET' -and $Uri.AbsoluteUri -like '*byserial/ERR*' } { throw '(401) Unauthorized' }
            $rows = @(
                New-TestRow -Name 'NEW' -Serial 'NEW1'
                New-TestRow -Name 'CLIENT01' -Serial 'UPD1'
                New-TestRow -Name 'DUP' -Serial 'DUP1'
                New-TestRow -Name 'ERR' -Serial 'ERR1'
            )

            $everything = $rows | Sync-BayviewSnipeAsset -Verbose *>&1 | Out-String -Width 4096

            $everything | Should -Match 'POST http://10.10.10.1:8081/api/v1/hardware'   # verbose really was captured
            $everything | Should -Not -Match ([regex]::Escape($script:fakeToken))
        }

        It 'explains how to create the token file when it is missing' {
            Mock -ModuleName BayviewInventory Get-BayviewInventoryConfig {
                $c = New-TestConfig; $c.TokenPath = Join-Path $TestDrive 'missing.xml'; $c
            }
            { New-TestRow | Sync-BayviewSnipeAsset } | Should -Throw '*token file not found*Export-Clixml*'
        }

        It 'explains DPAPI when the token file cannot be decrypted' {
            Mock -ModuleName BayviewInventory Import-Clixml { throw 'Key not valid for use in specified state.' }
            { New-TestRow | Sync-BayviewSnipeAsset } | Should -Throw '*only be read by the Windows account*'
        }
    }

    Context 'Config not filled in' {

        It 'stops before any API call if a default ID is still 0' {
            Mock -ModuleName BayviewInventory Get-BayviewInventoryConfig { $c = New-TestConfig; $c.Snipe.DefaultModelId = 0; $c }
            { New-TestRow | Sync-BayviewSnipeAsset } | Should -Throw '*Snipe.DefaultModelId*'
            Should -Invoke Invoke-RestMethod -ModuleName BayviewInventory -Times 0 -Exactly
        }

        It 'stops if a custom field still has its _X placeholder' {
            Mock -ModuleName BayviewInventory Get-BayviewInventoryConfig { $c = New-TestConfig; $c.Snipe.Fields.CPU = '_snipeit_cpu_X'; $c }
            { New-TestRow | Sync-BayviewSnipeAsset } | Should -Throw '*Snipe.Fields.CPU*'
        }
    }
}
