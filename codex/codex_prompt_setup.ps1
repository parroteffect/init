param([string]$PromptDirectory = $env:SHARED_PROMPT_DIR)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\settings_init\windows-files.ps1"
if (!$PromptDirectory) { $PromptDirectory = "$PSScriptRoot\..\settings_prompt" }
$dir = (Get-Item -LiteralPath $PromptDirectory).FullName
if (!(Test-Path -LiteralPath $dir -PathType Container) -or $dir.Contains('`')) {
    throw "Invalid prompt directory: $dir"
}
$dir = $dir.Replace('\','/').TrimEnd('/')
$root = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { "$HOME\.codex" }
$file = Join-Path $root 'AGENTS.md'
$content = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllText($file) } else { '' }
$marker = '<!-- shared-settings-prompt -->'
$prefix = '- 어떤 프로젝트에서든 작업을 시작하기 전에 `'
$line = $prefix + $dir + '/` 아래의 모든 `.txt` 파일을 하위 디렉터리까지 찾아 전체 내용을 읽는다.'
$notice = '- 해당 디렉터리와 하위 디렉터리에 `.txt` 파일이 하나도 없다면 사용자에게 그 사실을 알린다.'
if ($content.Contains($marker)) {
    $rule = [regex]::new('(?m)^' + [regex]::Escape($prefix) + '[^\r\n]*')
    $match = $rule.Match($content, $content.IndexOf($marker))
    if (!$match.Success) { throw "Check the shared prompt section in $file" }
    $content = $content.Remove($match.Index, $match.Length).Insert($match.Index, $line)
} else {
    $content += @"

$marker
# 공통 작업 지침

$line
- 읽은 지침 중 현재 작업에 해당하는 지침을 준수한다.
- 디렉터리가 없거나 파일을 읽을 수 없다면 사용자에게 그 사실을 알리고, 해당 지침을 읽었다고 가정하지 않는다.
- 세션 시작 시 공통 .txt 파일을 경로순으로 전체 읽는다. 같은 세션에서 내용이 바뀌지 않았다면 다시 읽을 필요는 없다.
- 공통 지침은 해당 범위에만 적용하며 기존 agent 역할과 작업 분담을 대체하지 않는다.
- 관련 작업을 subagent에 위임할 때 적용할 공통 정책의 위치와 확정된 프로젝트별 설정을 전달한다.
"@
}
if (!$content.Contains($notice)) { $content += "`n$notice`n" }
Set-InitFile $file $content
