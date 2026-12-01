# BayviewInventory settings. Fill in the IDs and DB column names in RUNBOOK Phase 2
# (open each item in Snipe-IT: the ID is the number at the end of the URL).
# No secrets in this file: the API token lives in C:\BayviewInventory\snipe-token.xml on DC01 (DPAPI-encrypted).
@{
    # Which computers to inventory (used when -ComputerName isn't given)
    ComputerSearchBases = @(
        'OU=Workstations,OU=Computers,OU=Bayview,DC=bayview,DC=internal'
        'OU=Domain Controllers,DC=bayview,DC=internal'
    )

    OutputPath = 'C:\BayviewInventory'
    TokenPath  = 'C:\BayviewInventory\snipe-token.xml'

    Snipe = @{
        BaseUrl = 'http://10.10.10.1:8081'

        # IDs from Snipe-IT (fill in after Phase 2)
        DefaultModelId    = 0     # 'VMware Virtual Platform'
        DefaultStatusId   = 0     # 'Deployed'
        DefaultCompanyId  = 0     # 'Bayview Precision Fabrication Ltd.'
        DefaultLocationId = 0     # 'Server Room'

        # Custom field DB column names from Admin -> Custom Fields (e.g. '_snipeit_cpu_1')
        Fields = @{
            CPU           = '_snipeit_cpu_X'
            RamGB         = '_snipeit_ram_gb_X'
            DiskGB        = '_snipeit_disk_gb_X'
            FreeDiskGB    = '_snipeit_free_disk_gb_X'
            OS            = '_snipeit_os_X'
            OSBuild       = '_snipeit_os_build_X'
            IPAddress     = '_snipeit_ip_address_X'
            LastBoot      = '_snipeit_last_boot_X'
            LastInventory = '_snipeit_last_inventory_X'
        }
    }
}
