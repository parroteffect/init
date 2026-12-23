#Requires -Version 5.1

<#
.SYNOPSIS
    Set up or check the Windows development environment.
.DESCRIPTION
    Run from the checkout root in Windows PowerShell 5.1 or PowerShell 7.
    Setup uses WinGet to silently install missing tools and accepts package
    and source agreements. Tools include Git, PowerShell 7, Oh My Posh, eza,
    Zellij, ripgrep, fd, Node.js and Miniconda.

    Setup registers the Simplerich profile for both shells, configures the
    Codex and Claude Code status lines and links Codex to settings_prompt.
    Rerun after moving this checkout or to refresh the theme. Setup backs up
    changed configuration files. Session termination is a separate manual step.

    Set BULK_ROOT before setup to override C:\workspace\_bulk. In a new tab,
    use cws to enter C:\workspace and ls, ll, la or lt to list files with eza.
.PARAMETER GitIdentity
    Keep the current global Git identity (default), or select Personal or
    Mobilint to update the name and email. The credential helper is preserved.
.PARAMETER Check
    Only verify the installation. Run in a new tab after setup.
.EXAMPLE
    .\settings_init\init_common.ps1
.EXAMPLE
    .\settings_init\init_common.ps1 -GitIdentity Personal
.EXAMPLE
    .\settings_init\init_common.ps1 -Check
#>
[CmdletBinding()]
param(
    [ValidateSet('Keep','Personal','Mobilint')]
    [string]$GitIdentity = 'Keep',
    [switch]$Check
)

# Shared helpers for the Git, Codex and Claude scripts.
function Update-SetupPath {
    $paths = @([Environment]::GetEnvironmentVariable('Path','Machine'),
               [Environment]::GetEnvironmentVariable('Path','User'), $env:Path)
    $env:Path = (($paths -split ';' | Where-Object { $_ } | Select-Object -Unique) -join ';')
}

function Find-SetupConda {
    $cmd = Get-Command conda.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    foreach ($prefix in @($env:CONDA_PREFIX, "$HOME\miniconda3", "$env:LOCALAPPDATA\miniconda3",
                          "$env:ProgramData\miniconda3", "$HOME\anaconda3", "$env:ProgramData\anaconda3")) {
        if ($prefix -and (Test-Path -LiteralPath "$prefix\Scripts\conda.exe")) {
            return "$prefix\Scripts\conda.exe"
        }
    }
}

function Find-SetupTool([string]$Tool) {
    if ($Tool -eq 'conda.exe') { return Find-SetupConda }
    # An editor or agent can include its private copy of rg on the process PATH.
    Get-Command $Tool -CommandType Application -All -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notmatch '[\\/]vendor[\\/].*[\\/]codex-path[\\/]' } |
        Select-Object -First 1 -ExpandProperty Source
}

# Write only changed files. Keep the previous version next to the original.
function Set-InitFile {
    param([string]$Path, [string]$Text, [switch]$Bom)
    $dir = [IO.Path]::GetDirectoryName($Path)
    [void][IO.Directory]::CreateDirectory($dir)
    $exists = [IO.File]::Exists($Path)
    if ($exists -and [IO.File]::ReadAllText($Path) -ceq $Text) { return }
    $temp = Join-Path $dir ([IO.Path]::GetRandomFileName())
    try {
        [IO.File]::WriteAllText($temp, $Text, [Text.UTF8Encoding]::new($Bom.IsPresent))
        if ($exists) {
            $backup = "$Path.bak.$(Get-Date -Format yyyyMMdd-HHmmss-fffffff)"
            [IO.File]::Replace($temp, $Path, $backup)
            Write-Host "Backup: $backup"
        } else {
            [IO.File]::Move($temp, $Path)
        }
        Write-Host "Configured $Path"
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

function Get-InitPython {
    $conda = Find-SetupConda
    if ($conda) {
        $python = Join-Path (Split-Path (Split-Path $conda)) 'python.exe'
        if (Test-Path -LiteralPath $python -PathType Leaf) { return $python }
    }
    $python = Get-Command python.exe -CommandType Application -All -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notlike '*\Microsoft\WindowsApps\*' } | Select-Object -First 1
    if ($python) { return $python.Source }
    throw 'Install Miniconda or Python first.'
}

function Set-InitGitIdentity {
    param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$Email)
    $ErrorActionPreference = 'Stop'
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
}

# Dot-sourcing exposes the helpers without running setup or verification.
if ($MyInvocation.InvocationName -eq '.') { return }

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Use init_common.sh on Linux.' }

$setupPackages = [ordered]@{
    'git.exe'         = 'Git.Git'
    'pwsh.exe'        = 'Microsoft.PowerShell'
    'oh-my-posh.exe'  = 'JanDeDobbeleer.OhMyPosh'
    'eza.exe'         = 'eza-community.eza'
    'zellij.exe'      = 'Zellij.Zellij'
    'rg.exe'          = 'BurntSushi.ripgrep.MSVC'
    'fd.exe'          = 'sharkdp.fd'
    'node.exe'        = 'OpenJS.NodeJS.LTS'
    'conda.exe'       = 'Anaconda.Miniconda3'
}

function Install-SetupPackages {
    Update-SetupPath
    $admin = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    $failed = @()
    foreach ($tool in $setupPackages.Keys) {
        $id = $setupPackages[$tool]
        $installed = Find-SetupTool $tool
        if ($installed) {
            Write-Host "Found $tool"
            continue
        }
        Write-Host "Installing $id"
        $options = @('install','--id',$id,'--exact','--source','winget','--silent',
                     '--no-upgrade','--disable-interactivity','--accept-source-agreements','--accept-package-agreements')
        if ($tool -eq 'conda.exe') { $options += @('--scope','user') }
        # Elevated WinGet refuses user-scoped portable packages.
        if ($admin -and $tool -in 'eza.exe','rg.exe','fd.exe') {
            $options += @('--scope','machine')
        }
        & winget.exe @options
        $code = $LASTEXITCODE
        Update-SetupPath
        if ($code -ne 0) {
            Write-Warning "WinGet $id returned $code"
            $failed += $id
        }
    }
    if ($failed) { throw "Package installation failed: $($failed -join ', ')" }
}

function Install-InitProfile {
    $documents = [Environment]::GetFolderPath('MyDocuments')
    $target = "$env:LOCALAPPDATA\workspace-init"
    $conda = Find-SetupConda
    if (!$conda) { throw 'Unable to locate Miniconda.' }
    Set-InitFile "$target\conda-path.txt" $conda
    $theme = "$target\simplerich.omp.json"
    $uri = 'https://raw.githubusercontent.com/parroteffect/zsh-theme/powershell-theme/simplerich.omp.json'
    try {
        $response = Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 30
        $json = [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray())
        if (!($json | ConvertFrom-Json).blocks) { throw 'Invalid Oh My Posh theme' }
        Write-Host 'Fetched Simplerich from parroteffect/zsh-theme (powershell-theme)'
    } catch {
        if (!(Test-Path -LiteralPath $theme -PathType Leaf)) { throw }
        Write-Warning "Theme download failed. Using the installed copy. $_"
        $json = [IO.File]::ReadAllText($theme)
        if (!($json | ConvertFrom-Json).blocks) { throw 'Invalid cached theme' }
    }
    Set-InitFile $theme $json
    Set-InitFile "$target\profile.ps1" @'
# Loaded by both Windows PowerShell and PowerShell 7.
if (-not $env:BULK_ROOT) { $env:BULK_ROOT = 'C:\workspace\_bulk' }
function global:Enter-Workspace { Set-Location -LiteralPath 'C:\workspace' }
Set-Alias -Scope Global -Name cws -Value Enter-Workspace
if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
    function global:Invoke-EzaList { eza.exe --icons=auto @args }
    function global:Invoke-EzaLong { eza.exe -al --icons=auto --group-directories-first @args }
    function global:Invoke-EzaAll  { eza.exe -a --icons=auto @args }
    function global:Invoke-EzaTree { eza.exe -T --icons=auto @args }
    Set-Alias -Scope Global -Name ll -Value Invoke-EzaLong
    Set-Alias -Scope Global -Name la -Value Invoke-EzaAll
    Set-Alias -Scope Global -Name lt -Value Invoke-EzaTree
}

# Do not inject an interactive prompt into automation or redirected pipelines.
if ($Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }
if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
    Set-Alias -Scope Global -Name ls -Value Invoke-EzaList -Option AllScope
}
$initConda = Get-Content -LiteralPath "$PSScriptRoot\conda-path.txt" -Encoding UTF8 -ErrorAction SilentlyContinue
if ($initConda -and (Test-Path -LiteralPath $initConda) -and !(Get-Module Conda)) {
    $env:CONDA_CHANGEPS1 = 'false'
    $hook = & $initConda shell.powershell hook | Out-String
    if ($LASTEXITCODE -eq 0 -and $hook) { Invoke-Expression $hook }
}
# The console loads PSReadLine before the profile. Mixing versions breaks input.
if (!(Get-Module PSReadLine) -and (Get-Module -ListAvailable PSReadLine)) {
    Import-Module PSReadLine
}
if (Get-Module PSReadLine) {
    Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
    Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    if ((Get-Command Set-PSReadLineOption).Parameters.ContainsKey('PredictionSource') -and $Host.UI.SupportsVirtualTerminal) {
        Set-PSReadLineOption -PredictionSource History
    }
}
if (Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue) {
    oh-my-posh.exe init pwsh --config "$PSScriptRoot\simplerich.omp.json" | Invoke-Expression
}

'@

    # Let Windows PowerShell discover a compatible PSReadLine before it runs
    # the profile. Leave existing user modules and newer installations alone.
    $readLineDir = "$documents\WindowsPowerShell\Modules\PSReadLine"
    $installed = powershell.exe -NoProfile -NonInteractive -Command '[string](Get-Module -ListAvailable PSReadLine | Select-Object -First 1).Version'
    if ((!$installed -or [version]$installed -lt [version]'2.1') -and !(Test-Path -LiteralPath $readLineDir)) {
        $module = pwsh.exe -NoProfile -NonInteractive -Command '(Join-Path $PSHOME Modules\PSReadLine\PSReadLine.psd1)'
        if ($module -and (Test-Path -LiteralPath $module)) {
            $manifest = Import-PowerShellDataFile -LiteralPath $module
            if ([version]$manifest.PowerShellVersion -le [version]'5.1' -and [version]$manifest.ModuleVersion -ge [version]'2.1') {
                [void][IO.Directory]::CreateDirectory($readLineDir)
                Copy-Item -LiteralPath (Split-Path $module) -Destination "$readLineDir\$($manifest.ModuleVersion)" -Recurse
            }
        }
    }
    $marker = '# workspace-init'
    $line = '. "$env:LOCALAPPDATA\workspace-init\profile.ps1" ' + $marker
    foreach ($edition in 'PowerShell','WindowsPowerShell') {
        $path = "$documents\$edition\Microsoft.PowerShell_profile.ps1"
        $text = if (Test-Path -LiteralPath $path) { [IO.File]::ReadAllText($path) } else { '' }
        if (($text -split '\r?\n') -notcontains $line) {
            Set-InitFile $path ($text.TrimEnd() + [Environment]::NewLine + $line + [Environment]::NewLine) -Bom
        }
    }
    $bulk = [Environment]::GetEnvironmentVariable('BULK_ROOT','User')
    if (!$bulk -and !$env:BULK_ROOT -and ![Environment]::GetEnvironmentVariable('BULK_ROOT','Machine')) {
        [void][IO.Directory]::CreateDirectory('C:\workspace\_bulk')
        [Environment]::SetEnvironmentVariable('BULK_ROOT','C:\workspace\_bulk','User')
        $env:BULK_ROOT = 'C:\workspace\_bulk'
    }
}

function Test-InitSetup {
    Update-SetupPath
    $issues = @()
    foreach ($tool in @($setupPackages.Keys) + @('npm.cmd')) {
        $path = Find-SetupTool $tool
        if (!$path) { $issues += $tool; continue }
        $version = & $path --version
        if ($LASTEXITCODE) { $issues += $tool; continue }
        Write-Host "$tool $(@($version)[0])"
    }
    $documents = [Environment]::GetFolderPath('MyDocuments')
    $codexDir = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { "$HOME\.codex" }
    $claudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" }
    $profileDir = "$env:LOCALAPPDATA\workspace-init"
    foreach ($edition in 'PowerShell','WindowsPowerShell') {
        $file = "$documents\$edition\Microsoft.PowerShell_profile.ps1"
        if (!(Test-Path -LiteralPath $file) -or ![IO.File]::ReadAllText($file).Contains('# workspace-init')) {
            $issues += $file
        }
    }
    foreach ($file in @("$profileDir\profile.ps1","$profileDir\simplerich.omp.json","$profileDir\conda-path.txt",
                        "$codexDir\config.toml","$codexDir\AGENTS.md","$claudeDir\settings.json","$claudeDir\statusline.py")) {
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { $issues += $file }
    }
    if ($issues) { throw "Missing or failed: $($issues -join ', ')" }
    $python = Get-InitPython
    & $python -c 'import sys,tomllib,pathlib; cfg=tomllib.loads(pathlib.Path(sys.argv[1]).read_text(encoding=sys.argv[2])); print(cfg[sys.argv[3]][sys.argv[4]])' "$codexDir\config.toml" utf-8 tui status_line
    if ($LASTEXITCODE) { throw 'Codex status line is not configured.' }
    if (![IO.File]::ReadAllText("$codexDir\AGENTS.md").Contains('<!-- shared-settings-prompt -->')) {
        throw 'Missing Codex shared prompt.'
    }
    $settings = [IO.File]::ReadAllText("$claudeDir\settings.json") | ConvertFrom-Json
    if (!$settings.statusLine.command.Contains('statusline.py')) { throw 'Claude Code status line is not configured.' }
    '{"model":{"display_name":"Preview"},"context_window":{"used_percentage":8}}' | & $python "$claudeDir\statusline.py"
    if ($LASTEXITCODE) { throw 'Claude Code status line failed.' }
    $bulk = if ($env:BULK_ROOT) { $env:BULK_ROOT } else { [Environment]::GetEnvironmentVariable('BULK_ROOT','User') }
    if (!$bulk -or !(Test-Path -LiteralPath $bulk -PathType Container)) { throw "Check BULK_ROOT ($bulk)" }
    Write-Host "BULK_ROOT=$bulk"
    Write-Host 'Windows setup verified.'
}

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
Test-InitSetup
if (!$Check) {
    Write-Host 'Open a new PowerShell tab to load the new profile.'
    Write-Host 'Optional Codex/Claude accounts: .\settings_init\init_ai_accounts.ps1'
}
