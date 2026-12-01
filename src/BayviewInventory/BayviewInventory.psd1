@{
    RootModule           = 'BayviewInventory.psm1'
    ModuleVersion        = '0.6.0'
    GUID                 = '6f3b0f9e-2d4c-4b71-9a3e-5c1d8e7a4b20'
    Author               = 'Eric Mignardi'
    Description          = 'Collects hardware inventory from Bayview domain computers over CIM/WinRM and syncs it to Snipe-IT.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop')

    # Only the public commands. Helpers in Private\ stay inside the module.
    FunctionsToExport    = @('Get-BayviewInventory', 'Sync-BayviewSnipeAsset')
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
}
