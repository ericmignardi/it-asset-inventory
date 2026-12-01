#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0'; MaximumVersion = '5.99.99' }

# Unit tests for Get-BayviewInventory. Every CIM and AD call is mocked:
# nothing here touches a real computer, WinRM or Active Directory.
# Run from the repo root:  Invoke-Pester .\tests -Output Detailed

BeforeAll {
    # Get-ADComputer only exists where the ActiveDirectory module is installed (DC01, RSAT).
    # On the laptop, create an empty stand-in so Pester has something to mock.
    $script:createdAdStub = $false
    if (-not (Get-Command Get-ADComputer -ErrorAction SilentlyContinue)) {
        function global:Get-ADComputer {
            [CmdletBinding()]
            param($Filter, $SearchBase, $Properties)
        }
        $script:createdAdStub = $true
    }

    Import-Module (Join-Path $PSScriptRoot '..\src\BayviewInventory\BayviewInventory.psd1') -Force

    # Fake config: same shape as config\BayviewInventory.config.psd1, output to Pester's temp drive.
    $script:defaultOutput = Join-Path $TestDrive 'default-output'
    Mock -ModuleName BayviewInventory Get-BayviewInventoryConfig {
        @{
            ComputerSearchBases = @('OU=Workstations,OU=Computers,OU=Bayview,DC=bayview,DC=internal',
                                    'OU=Domain Controllers,DC=bayview,DC=internal')
            OutputPath          = $script:defaultOutput
        }
    }

    # Fake hardware, roughly what a VMware VM reports.
    function Set-FakeCim {
        # Safety net: any CIM query not mocked below fails loudly instead of querying the real laptop.
        Mock -ModuleName BayviewInventory Get-CimInstance { throw "Unexpected CIM query: $ClassName" }

        Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_BIOS' } {
            [pscustomobject]@{ SerialNumber = 'VMware-56 4d 1a 2b 3c 4d 5e 6f-70 81 92 a3 b4 c5 d6 e7 ' }
        }
        Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_ComputerSystem' } {
            [pscustomobject]@{ Name = 'CLIENT01'; Manufacturer = 'VMware, Inc.'; Model = 'VMware Virtual Platform'; TotalPhysicalMemory = 8589398016 }
        }
        Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_Processor' } {
            # Two sockets: the function should keep only the first.
            [pscustomobject]@{ Name = '  Intel(R) Core(TM) i7-1255U  ' }
            [pscustomobject]@{ Name = '  Intel(R) Core(TM) i7-1255U  ' }
        }
        Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_LogicalDisk' } {
            [pscustomobject]@{ DeviceID = 'C:'; Size = 64422408192; FreeSpace = 21474836480 }
        }
        Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_OperatingSystem' } {
            [pscustomobject]@{ Caption = 'Microsoft Windows 11 Enterprise Evaluation'; BuildNumber = '26100'; LastBootUpTime = [datetime]'2026-12-01 08:15:30' }
        }
        Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_NetworkAdapterConfiguration' } {
            [pscustomobject]@{ IPAddress = @('10.10.10.105', 'fe80::1c2d:3e4f:5a6b:7c8d') }
        }
    }

    function Set-FakeSession {
        Mock -ModuleName BayviewInventory New-CimSession {
            New-MockObject -Type 'Microsoft.Management.Infrastructure.CimSession'
        }
        Mock -ModuleName BayviewInventory Remove-CimSession { }
    }
}

AfterAll {
    Remove-Module BayviewInventory -Force -ErrorAction SilentlyContinue
    if ($script:createdAdStub) {
        Remove-Item function:global:Get-ADComputer -ErrorAction SilentlyContinue
    }
}

Describe 'Get-BayviewInventory' {

    BeforeEach {
        Set-FakeCim
        Set-FakeSession
        $outDir = Join-Path $TestDrive ([guid]::NewGuid().ToString())
    }

    Context 'Remote computer that answers' {

        It 'returns one OK row with the hardware values converted and cleaned up' {
            $row = Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir

            $row.ComputerName | Should -Be 'CLIENT01'
            $row.Status       | Should -Be 'OK'
            $row.SerialNumber | Should -Be 'VMware-56 4d 1a 2b 3c 4d 5e 6f-70 81 92 a3 b4 c5 d6 e7'
            $row.Manufacturer | Should -Be 'VMware, Inc.'
            $row.Model        | Should -Be 'VMware Virtual Platform'
            $row.CPU          | Should -Be 'Intel(R) Core(TM) i7-1255U'
            $row.RamGB        | Should -Be 8.0
            $row.DiskGB       | Should -Be 60.0
            $row.FreeDiskGB   | Should -Be 20.0
            $row.OS           | Should -Be 'Microsoft Windows 11 Enterprise Evaluation'
            $row.OSBuild      | Should -Be '26100'
            $row.IPAddress    | Should -Be '10.10.10.105'
            $row.LastBoot     | Should -Be '2026-12-01 08:15:30'
            $row.InventoryTime | Should -Match '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$'
            $row.Error        | Should -BeNullOrEmpty
        }

        It 'opens one WSMan session and always closes it' {
            Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir | Out-Null

            Should -Invoke New-CimSession -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter { $ComputerName -eq 'CLIENT01' }
            Should -Invoke Remove-CimSession -ModuleName BayviewInventory -Times 1 -Exactly
        }

        It 'queries the C: drive and only IP-enabled adapters' {
            Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir | Out-Null

            Should -Invoke Get-CimInstance -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter { $ClassName -eq 'Win32_LogicalDisk' -and $Filter -eq "DeviceID='C:'" }
            Should -Invoke Get-CimInstance -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter { $ClassName -eq 'Win32_NetworkAdapterConfiguration' -and $Filter -eq 'IPEnabled = True' }
        }
    }

    Context 'Local computer' {

        It 'queries CIM without opening a session' {
            $row = Get-BayviewInventory -ComputerName $env:COMPUTERNAME -OutputPath $outDir

            $row.Status | Should -Be 'OK'
            Should -Invoke New-CimSession -ModuleName BayviewInventory -Times 0 -Exactly
            Should -Invoke Remove-CimSession -ModuleName BayviewInventory -Times 0 -Exactly
            Should -Invoke Get-CimInstance -ModuleName BayviewInventory -Times 0 -Exactly -ParameterFilter { $null -ne $CimSession }
        }

        It 'reports the real name when asked for "localhost"' {
            $row = Get-BayviewInventory -ComputerName 'localhost' -OutputPath $outDir
            $row.ComputerName | Should -Be 'CLIENT01'   # the name Win32_ComputerSystem returned
            Should -Invoke New-CimSession -ModuleName BayviewInventory -Times 0 -Exactly
        }
    }

    Context 'Unreachable computer' {

        BeforeEach {
            Mock -ModuleName BayviewInventory New-CimSession -ParameterFilter { $ComputerName -eq 'CLIENT01' } {
                throw 'WinRM cannot complete the operation.'
            }
        }

        It 'returns an Unreachable row naming the computer and the step' {
            $row = Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir -WarningAction SilentlyContinue

            $row.Status       | Should -Be 'Unreachable'
            $row.ComputerName | Should -Be 'CLIENT01'
            $row.SerialNumber | Should -BeNullOrEmpty
            $row.Error        | Should -Match 'CLIENT01'
            $row.Error        | Should -Match 'opening a CIM session'
            $row.Error        | Should -Match 'WinRM cannot complete the operation'
        }

        It 'carries on with the next computer' {
            $rows = Get-BayviewInventory -ComputerName 'CLIENT01', 'CLIENT02' -OutputPath $outDir -WarningAction SilentlyContinue

            $rows.Count     | Should -Be 2
            $rows[0].Status | Should -Be 'Unreachable'
            $rows[1].Status | Should -Be 'OK'
        }

        It 'warns which computers were unreachable' {
            Get-BayviewInventory -ComputerName 'CLIENT01', 'CLIENT02' -OutputPath $outDir -WarningVariable warnings -WarningAction SilentlyContinue | Out-Null
            $warnings -join ' ' | Should -Match '1 of 2 computer\(s\) unreachable: CLIENT01'
        }

        It 'does not try to close a session that never opened' {
            Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir -WarningAction SilentlyContinue | Out-Null
            Should -Invoke Remove-CimSession -ModuleName BayviewInventory -Times 0 -Exactly
        }
    }

    Context 'A query fails after the session is open' {

        BeforeEach {
            Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_OperatingSystem' } {
                throw 'Access is denied.'
            }
        }

        It 'still closes the session (finally block) and reports the failing step' {
            $row = Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir -WarningAction SilentlyContinue

            $row.Status | Should -Be 'Unreachable'
            $row.Error  | Should -Match 'Win32_OperatingSystem'
            $row.Error  | Should -Match 'Access is denied'
            Should -Invoke Remove-CimSession -ModuleName BayviewInventory -Times 1 -Exactly
        }
    }

    Context 'Network adapters' {

        It 'keeps every IPv4 address and drops IPv6 and APIPA (169.254.x.x)' {
            Mock -ModuleName BayviewInventory Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_NetworkAdapterConfiguration' } {
                [pscustomobject]@{ IPAddress = @('10.10.10.10', 'fe80::1') }
                [pscustomobject]@{ IPAddress = @('169.254.12.34') }
                [pscustomobject]@{ IPAddress = @('192.168.50.20') }
            }
            $row = Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir
            $row.IPAddress | Should -Be '10.10.10.10, 192.168.50.20'
        }
    }

    Context 'Computer list from Active Directory' {

        BeforeEach {
            Mock -ModuleName BayviewInventory Get-ADComputer -ParameterFilter { $SearchBase -like 'OU=Workstations*' } {
                [pscustomobject]@{ Name = 'CLIENT01' }
            }
            Mock -ModuleName BayviewInventory Get-ADComputer -ParameterFilter { $SearchBase -like 'OU=Domain Controllers*' } {
                [pscustomobject]@{ Name = 'DC01' }
                [pscustomobject]@{ Name = 'CLIENT01' }   # duplicate on purpose
            }
        }

        It 'reads every configured search base, enabled computers only' {
            Get-BayviewInventory -OutputPath $outDir | Out-Null

            Should -Invoke Get-ADComputer -ModuleName BayviewInventory -Times 2 -Exactly
            Should -Invoke Get-ADComputer -ModuleName BayviewInventory -Times 2 -Exactly -ParameterFilter { $Filter -eq 'Enabled -eq $true' }
        }

        It 'inventories each computer once, even if it appears in two OUs' {
            $rows = Get-BayviewInventory -OutputPath $outDir
            $rows.Count | Should -Be 2
            Should -Invoke New-CimSession -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter { $ComputerName -eq 'DC01' }
            Should -Invoke New-CimSession -ModuleName BayviewInventory -Times 1 -Exactly -ParameterFilter { $ComputerName -eq 'CLIENT01' }
        }

        It 'does not query AD when -ComputerName is given' {
            Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir | Out-Null
            Should -Invoke Get-ADComputer -ModuleName BayviewInventory -Times 0 -Exactly
        }

        It 'stops with a clear message if AD cannot be read' {
            # Needs its own -ParameterFilter: Pester prefers filtered mocks, so an unfiltered one
            # would lose to the working mocks from BeforeEach.
            Mock -ModuleName BayviewInventory Get-ADComputer -ParameterFilter { $SearchBase -like 'OU=Workstations*' } {
                throw 'Unable to contact the server.'
            }
            { Get-BayviewInventory -OutputPath $outDir } | Should -Throw '*Could not read computers from Active Directory*Unable to contact the server*'
        }
    }

    Context 'CSV export' {

        It 'writes inventory-yyyy-MM-dd.csv in the output folder, creating the folder if needed' {
            Test-Path $outDir | Should -BeFalse
            Get-BayviewInventory -ComputerName 'CLIENT01' -OutputPath $outDir | Out-Null

            $csv = Join-Path $outDir ('inventory-{0}.csv' -f (Get-Date -Format 'yyyy-MM-dd'))
            Test-Path $csv | Should -BeTrue
            (Get-Content $csv -First 1) | Should -Not -Match '#TYPE'
        }

        It 'keeps every column even when the first row is Unreachable' {
            Mock -ModuleName BayviewInventory New-CimSession -ParameterFilter { $ComputerName -eq 'CLIENT01' } { throw 'offline' }
            Get-BayviewInventory -ComputerName 'CLIENT01', 'CLIENT02' -OutputPath $outDir -WarningAction SilentlyContinue | Out-Null

            $rows = Import-Csv (Join-Path $outDir ('inventory-{0}.csv' -f (Get-Date -Format 'yyyy-MM-dd')))
            $rows.Count | Should -Be 2
            $rows[1].SerialNumber | Should -Not -BeNullOrEmpty
            $rows[0].PSObject.Properties.Name | Should -Be @(
                'ComputerName', 'Status', 'SerialNumber', 'Manufacturer', 'Model', 'CPU', 'RamGB',
                'DiskGB', 'FreeDiskGB', 'OS', 'OSBuild', 'IPAddress', 'LastBoot', 'InventoryTime', 'Error')
        }

        It 'uses OutputPath from the config file by default' {
            Get-BayviewInventory -ComputerName 'CLIENT01' | Out-Null
            Test-Path (Join-Path $script:defaultOutput ('inventory-{0}.csv' -f (Get-Date -Format 'yyyy-MM-dd'))) | Should -BeTrue
        }
    }
}

Describe 'Test-BayviewLocalComputer' {

    It 'treats <Name> as local: <Expected>' -TestCases @(
        @{ Name = '.';                                Expected = $true }
        @{ Name = 'localhost';                        Expected = $true }
        @{ Name = '127.0.0.1';                        Expected = $true }
        @{ Name = $env:COMPUTERNAME;                  Expected = $true }
        @{ Name = $env:COMPUTERNAME.ToLower();        Expected = $true }
        @{ Name = "$env:COMPUTERNAME.bayview.internal"; Expected = $true }
        @{ Name = 'CLIENT01';                         Expected = $false }
        @{ Name = '10.10.10.10';                      Expected = $false }
    ) {
        InModuleScope BayviewInventory -Parameters @{ Name = $Name } {
            Test-BayviewLocalComputer -ComputerName $Name
        } | Should -Be $Expected
    }
}
