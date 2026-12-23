#Requires -Version 5.1
<#
.SYNOPSIS
    Install codex-a, codex-b, claude-a and claude-b for PowerShell.
.EXAMPLE
    .\settings_init\init_ai_accounts.ps1
.EXAMPLE
    .\settings_init\init_ai_accounts.ps1 -AccountsFile D:\tools\usage_tracker\accounts.toml
#>
param([string]$AccountsFile)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\init_common.ps1"

$python = Get-InitPython
$options = @('--json')
if ($AccountsFile) { $options += @('--', (Get-Item -LiteralPath $AccountsFile).FullName) }
$json = & $python -X utf8 "$PSScriptRoot\ai_account_homes.py" @options
if ($LASTEXITCODE) { throw 'Unable to resolve the account directories.' }
$accounts = ($json | ConvertFrom-Json).PSObject.Properties
$bin = "$HOME\.local\bin"
$marker = '# Managed by workspace-init/init_ai_accounts.ps1'
foreach ($account in $accounts) {
    $file = "$bin\$($account.Name).ps1"
    if (Test-Path -LiteralPath $file) {
        $item = Get-Item -LiteralPath $file -Force
        if ($item.PSIsContainer -or $item.LinkType -or
            (Get-Content -LiteralPath $file -Encoding UTF8 -TotalCount 1) -cne $marker) {
            throw "Refusing to replace $file"
        }
    }
}

# Initialize only missing settings. Restore both variables even on setup failure.
function Initialize-AccountDirectory([string]$Tool, [string]$Directory) {
    [void][IO.Directory]::CreateDirectory($Directory)
    $codexHome = $env:CODEX_HOME
    $claudeHome = $env:CLAUDE_CONFIG_DIR
    try {
        if ($Tool -eq 'codex') {
            $env:CODEX_HOME = $Directory
            if (!(Test-Path -LiteralPath "$Directory\config.toml")) {
                & "$PSScriptRoot\..\codex\codex_statusline.ps1"
            }
            if (!(Test-Path -LiteralPath "$Directory\AGENTS.md")) {
                & "$PSScriptRoot\..\codex\codex_prompt_setup.ps1"
            }
        } elseif (!(Test-Path -LiteralPath "$Directory\settings.json") -and
                  !(Test-Path -LiteralPath "$Directory\statusline.py")) {
            $env:CLAUDE_CONFIG_DIR = $Directory
            & "$PSScriptRoot\..\claude\claude_statusline.ps1"
        }
    } finally {
        $env:CODEX_HOME = $codexHome
        $env:CLAUDE_CONFIG_DIR = $claudeHome
    }
}

# No param block in the installed scripts. Pass CLI options and piped input through.
$template = @'
{0}
$previous = $env:{1}
try {{
    $env:{1} = {2}
    if ($MyInvocation.ExpectingInput) {{
        $input | & {3} @args
    }} else {{
        & {3} @args
    }}
    exit $LASTEXITCODE
}} finally {{
    $env:{1} = $previous
}}
'@
foreach ($account in $accounts) {
    $tool = $account.Name.Split('-')[0]
    $directory = $account.Value
    Initialize-AccountDirectory $tool $directory
    $variable = if ($tool -eq 'codex') { 'CODEX_HOME' } else { 'CLAUDE_CONFIG_DIR' }
    $value = "'" + $directory.Replace("'", "''") + "'"
    # The default login uses ~/.claude.json, outside ~/.claude/.
    if ($tool -eq 'claude' -and $directory -eq "$HOME\.claude") { $value = '$null' }
    $script = $template -f $marker, $variable, $value, $tool
    Set-InitFile "$bin\$($account.Name).ps1" ($script + [Environment]::NewLine) -Bom
    Write-Host "$($account.Name) -> $directory"
}

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
if (("$userPath;$machinePath" -split ';') -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', ("$userPath;$bin").TrimStart(';'), 'User')
    Write-Host 'Open a new PowerShell tab to load the updated PATH.'
}
if (($env:Path -split ';') -notcontains $bin) { $env:Path += ";$bin" }
