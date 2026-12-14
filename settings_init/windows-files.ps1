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
