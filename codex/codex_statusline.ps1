$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\settings_init\windows-files.ps1"
. "$PSScriptRoot\..\settings_init\windows-packages.ps1"
$root = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { "$HOME\.codex" }
$file = Join-Path $root 'config.toml'
$content = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllText($file) } else { '' }
$setting = 'status_line = ["model-with-reasoning", "five-hour-limit", "weekly-limit", "context-remaining"]'
$section = [regex]::Match($content, '(?ms)^[ \t]*\[tui\][ \t]*(?:#[^\r\n]*)?(?=\r?$)(?<body>.*?)(?=^[ \t]*\[|\z)')
if ($section.Success) {
    $body = $section.Groups['body']
    $existing = [regex]::Match($body.Value, '(?ms)^[ \t]*status_line[ \t]*=[ \t]*\[.*?\]')
    if ($existing.Success) {
        $offset = $body.Index + $existing.Index
        $content = $content.Remove($offset, $existing.Length).Insert($offset, $setting)
    } else {
        $newline = if ($content.Contains("`r`n")) { "`r`n" } else { "`n" }
        $content = $content.Insert($body.Index, $newline + $setting)
    }
} else {
    $content = $content.TrimEnd() + [Environment]::NewLine + '[tui]' + [Environment]::NewLine + $setting + [Environment]::NewLine
}
# Validate before writing, including existing multiline TOML and other tables.
$python = Get-InitPython
$encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($content))
$encoded | & $python -c 'import base64,sys,tomllib; tomllib.loads(base64.b64decode(sys.stdin.read()).decode())'
if ($LASTEXITCODE) { throw "Invalid TOML, skipped $file" }
Set-InitFile $file $content
