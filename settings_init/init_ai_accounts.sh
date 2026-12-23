#!/usr/bin/env bash
# Usage: bash settings_init/init_ai_accounts.sh [path/to/accounts.toml]
set -euo pipefail
umask 077
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
bin="$HOME/.local/bin"
marker='# Managed by workspace-init/init_ai_accounts.sh'
homes=$(python3 -X utf8 "$here/ai_account_homes.py" -- "$@")

mkdir -p "$bin"
while IFS=$'\t' read -r name home; do
    file="$bin/$name"
    if [[ -L "$file" || ( -e "$file" && ! -f "$file" ) ]] ||
       { [[ -f "$file" ]] && ! grep -Fxq "$marker" "$file"; }; then
        echo "Refusing to replace $file" >&2
        exit 1
    fi
done <<< "$homes"

while IFS=$'\t' read -r name home; do
    tool=${name%-*}
    mkdir -p "$home"
    if [[ "$tool" == codex ]]; then
        [[ -e "$home/config.toml" ]] || CODEX_HOME="$home" bash "$here/../codex/codex_statusline.sh"
        [[ -e "$home/AGENTS.md" ]] || CODEX_HOME="$home" sh "$here/../codex/codex_prompt_setup.sh"
    elif [[ ! -e "$home/settings.json" && ! -e "$home/statusline.py" ]]; then
        CLAUDE_CONFIG_DIR="$home" bash "$here/../claude/claude_statusline.sh"
    fi

    file="$bin/$name"
    {
        printf '#!/usr/bin/env bash\n%s\n' "$marker"
        if [[ "$tool" == codex ]]; then
            printf 'export CODEX_HOME=%q\n' "$home"
        elif [[ "$home" -ef "$HOME/.claude" ]]; then
            # The default login uses ~/.claude.json, outside ~/.claude/.
            printf 'unset CLAUDE_CONFIG_DIR\n'
        else
            printf 'export CLAUDE_CONFIG_DIR=%q\n' "$home"
        fi
        printf 'exec %s "$@"\n' "$tool"
    } > "$file"
    chmod 700 "$file"
    printf '%s -> %s\n' "$name" "$home"
done <<< "$homes"

if [[ ":$PATH:" != *":$bin:"* ]]; then
    echo 'Add ~/.local/bin to PATH: export PATH="$HOME/.local/bin:$PATH"'
fi
