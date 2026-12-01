# BayviewInventory module loader.
# Each function lives in its own file: Public\ for commands people run, Private\ for helpers.

# The config file sits at the repo root: <repo>\config\BayviewInventory.config.psd1
# This file is at <repo>\src\BayviewInventory\, so the config is two folders up.
$script:DefaultConfigPath = [System.IO.Path]::GetFullPath(
    (Join-Path $PSScriptRoot '..\..\config\BayviewInventory.config.psd1')
)

foreach ($folder in @('Private', 'Public')) {
    $folderPath = Join-Path $PSScriptRoot $folder
    if (Test-Path -LiteralPath $folderPath) {
        foreach ($file in Get-ChildItem -LiteralPath $folderPath -Filter '*.ps1') {
            . $file.FullName
        }
    }
}

Export-ModuleMember -Function 'Get-BayviewInventory', 'Sync-BayviewSnipeAsset'
