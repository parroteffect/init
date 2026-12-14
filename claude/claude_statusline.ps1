$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\settings_init\windows-files.ps1"
. "$PSScriptRoot\..\settings_init\windows-packages.ps1"
$python = Get-InitPython
$root = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" }
$settings = Join-Path $root 'settings.json'
$renderer = Join-Path $root 'statusline.py'
$text = if (Test-Path -LiteralPath $settings) { [IO.File]::ReadAllText($settings) } else { '' }
$config = if ($text.Trim()) { $text | ConvertFrom-Json } else { [pscustomobject]@{} }
# Forward slashes and quoting also work if Claude invokes the command via Git Bash.
$command = '"{0}" "{1}"' -f $python.Replace('\','/'), $renderer.Replace('\','/')
$status = [ordered]@{ type='command'; command=$command; padding=0 }
Set-InitFile $renderer ([IO.File]::ReadAllText("$PSScriptRoot\statusline.py"))
if ($config.statusLine.type -ne 'command' -or $config.statusLine.command -cne $command -or $config.statusLine.padding -ne 0) {
    $config | Add-Member -NotePropertyName statusLine -NotePropertyValue $status -Force
    Set-InitFile $settings (($config | ConvertTo-Json -Depth 100) + [Environment]::NewLine)
}
