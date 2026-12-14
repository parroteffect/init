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
if (Get-Module -ListAvailable PSReadLine) {
    $readLine = "$PSScriptRoot\PSReadLine\PSReadLine.psd1"
    if ($PSVersionTable.PSVersion.Major -eq 5 -and (Test-Path -LiteralPath $readLine)) {
        Import-Module $readLine
    } else {
        Import-Module PSReadLine
    }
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
