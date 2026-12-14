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
    Set-InitFile "$target\profile.ps1" ([IO.File]::ReadAllText("$PSScriptRoot\profile.ps1"))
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
