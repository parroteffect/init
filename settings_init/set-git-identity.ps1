param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$Email)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\windows-packages.ps1"
Update-SetupPath
$oldName = git.exe config --global --get user.name
$oldEmail = git.exe config --global --get user.email
if ($oldName -ceq $Name -and $oldEmail -ceq $Email) { return }
$path = if ($env:GIT_CONFIG_GLOBAL) { $env:GIT_CONFIG_GLOBAL } else { "$HOME\.gitconfig" }
if (Test-Path -LiteralPath $path -PathType Leaf) {
    Copy-Item -LiteralPath $path -Destination "$path.bak.$(Get-Date -Format yyyyMMdd-HHmmss-fffffff)"
}
git.exe config --global user.name $Name
if ($LASTEXITCODE) { throw 'Failed to set user.name' }
git.exe config --global user.email $Email
if ($LASTEXITCODE) { throw 'Failed to set user.email' }
# Keep the credential helper already selected by Git for Windows.
Write-Host "Git identity: $Name <$Email>"
