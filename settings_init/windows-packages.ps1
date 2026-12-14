# Shared between the installer and its verification command.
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

function Find-SetupTool([string]$Tool) {
    if ($Tool -eq 'conda.exe') { return Find-SetupConda }
    # An editor or agent can include its private copy of rg on the process PATH.
    Get-Command $Tool -CommandType Application -All -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notmatch '[\\/]vendor[\\/].*[\\/]codex-path[\\/]' } |
        Select-Object -First 1 -ExpandProperty Source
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
