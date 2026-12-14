#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\windows-packages.ps1"
. "$PSScriptRoot\windows-files.ps1"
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
