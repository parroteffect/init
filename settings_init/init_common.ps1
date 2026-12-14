#Requires -Version 5.1
# Run from a Windows PowerShell or PowerShell 7 console.
# .\settings_init\init_common.ps1 -GitIdentity Personal
# .\settings_init\init_common.ps1 -Check
[CmdletBinding()]
param(
    [ValidateSet('Keep','Personal','Mobilint')]
    [string]$GitIdentity = 'Keep',
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Use init_common.sh on Linux.' }
. "$PSScriptRoot\windows-packages.ps1"
. "$PSScriptRoot\windows-files.ps1"
. "$PSScriptRoot\windows-profile.ps1"

if (!$Check) {
    Install-SetupPackages
    Install-InitProfile
    switch ($GitIdentity) {
        'Personal' { & "$PSScriptRoot\init_githubpersonal.ps1" }
        'Mobilint' { & "$PSScriptRoot\init_githubmobilint.ps1" }
    }
    & "$PSScriptRoot\..\codex\codex_statusline.ps1"
    & "$PSScriptRoot\..\codex\codex_prompt_setup.ps1"
    & "$PSScriptRoot\..\claude\claude_statusline.ps1"
}
& "$PSScriptRoot\verify_setup.ps1"
if (!$Check) { Write-Host 'Open a new PowerShell tab to load the new profile.' }
