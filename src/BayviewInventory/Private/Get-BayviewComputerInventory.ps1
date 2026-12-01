function Get-BayviewComputerInventory {
    <#
    .SYNOPSIS
        Collects the hardware details of ONE computer and returns one inventory row.
    .DESCRIPTION
        Never throws: if the computer can't be reached or a query fails, it returns a row
        with Status = Unreachable and an Error message naming the computer and the step,
        so the caller can carry on with the next computer.
        Every row has the same columns, whether it succeeded or not, so the CSV export
        always has the full header.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string]$ComputerName
    )

    $session = $null
    $step = 'opening a CIM session'

    try {
        # Parameters shared by every Get-CimInstance call. -ErrorAction Stop turns CIM
        # errors into exceptions so the catch block below sees them.
        $cimParams = @{ ErrorAction = 'Stop' }

        if (Test-BayviewLocalComputer -ComputerName $ComputerName) {
            Write-Verbose "$($ComputerName): local computer, querying CIM without a session"
        }
        else {
            Write-Verbose "$($ComputerName): opening CIM session (WSMan)"
            $session = New-CimSession -ComputerName $ComputerName -ErrorAction Stop
            $cimParams.CimSession = $session
        }

        $step = 'reading Win32_BIOS'
        $bios = Get-CimInstance -ClassName Win32_BIOS @cimParams

        $step = 'reading Win32_ComputerSystem'
        $computerSystem = Get-CimInstance -ClassName Win32_ComputerSystem @cimParams

        $step = 'reading Win32_Processor'
        # A machine with two CPU sockets returns two objects; they're the same model, so take the first.
        $processor = Get-CimInstance -ClassName Win32_Processor @cimParams | Select-Object -First 1

        $step = 'reading Win32_LogicalDisk (C:)'
        $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='C:'" @cimParams

        $step = 'reading Win32_OperatingSystem'
        $os = Get-CimInstance -ClassName Win32_OperatingSystem @cimParams

        $step = 'reading Win32_NetworkAdapterConfiguration'
        $adapters = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' @cimParams

        # IPAddress holds IPv4 and IPv6 addresses together. Keep IPv4 only, and drop
        # 169.254.x.x (APIPA: the adapter couldn't get a real address from DHCP).
        $ipv4 = @(
            $adapters | ForEach-Object { $_.IPAddress } |
                Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' -and $_ -notlike '169.254.*' }
        )

        # Win32_ComputerSystem.Name is the real name, so '.' or 'localhost' is reported as e.g. DC01.
        $reportedName = $ComputerName
        if ($computerSystem.Name) { $reportedName = $computerSystem.Name }

        $diskGB = $null
        $freeDiskGB = $null
        if ($disk) {
            $diskGB = [math]::Round($disk.Size / 1GB, 1)
            $freeDiskGB = [math]::Round($disk.FreeSpace / 1GB, 1)
        }

        $lastBoot = $null
        if ($os.LastBootUpTime) { $lastBoot = $os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss') }

        [pscustomobject]@{
            ComputerName  = $reportedName
            Status        = 'OK'
            SerialNumber  = "$($bios.SerialNumber)".Trim()
            Manufacturer  = $computerSystem.Manufacturer
            Model         = $computerSystem.Model
            CPU           = "$($processor.Name)".Trim()
            RamGB         = [math]::Round($computerSystem.TotalPhysicalMemory / 1GB, 1)
            DiskGB        = $diskGB
            FreeDiskGB    = $freeDiskGB
            OS            = $os.Caption
            OSBuild       = $os.BuildNumber
            IPAddress     = $ipv4 -join ', '
            LastBoot      = $lastBoot
            InventoryTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            Error         = $null
        }
    }
    catch {
        $message = "$($ComputerName): failed while $step. $($_.Exception.Message)"
        Write-Verbose $message

        [pscustomobject]@{
            ComputerName  = $ComputerName
            Status        = 'Unreachable'
            SerialNumber  = $null
            Manufacturer  = $null
            Model         = $null
            CPU           = $null
            RamGB         = $null
            DiskGB        = $null
            FreeDiskGB    = $null
            OS            = $null
            OSBuild       = $null
            IPAddress     = $null
            LastBoot      = $null
            InventoryTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            Error         = $message
        }
    }
    finally {
        # Runs whether the try block succeeded or failed, so a session is never left open.
        if ($session) {
            Write-Verbose "$($ComputerName): closing CIM session"
            Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue
        }
    }
}
