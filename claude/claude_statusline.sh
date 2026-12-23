#!/usr/bin/env bash
# Claude Code status line 설정: 모델 | effort | 주간 남은 사용량 | context 사용량
# 사용법: bash claude_statusline.sh
set -euo pipefail

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SCRIPT="$CLAUDE_DIR/statusline.py"
SETTINGS="$CLAUDE_DIR/settings.json"

command -v python3 >/dev/null || { echo "python3가 필요합니다." >&2; exit 1; }
mkdir -p "$CLAUDE_DIR"

# 1) status line 렌더링 스크립트 작성
cp "$(dirname -- "${BASH_SOURCE[0]}")/statusline.py" "$SCRIPT"
chmod +x "$SCRIPT"

# 2) settings.json에 statusLine 등록 (기존 설정 유지, 백업 생성)
[ -f "$SETTINGS" ] && cp "$SETTINGS" "$SETTINGS.bak.$(date +%Y%m%d%H%M%S)"
python3 - "$SETTINGS" "$SCRIPT" <<'PY'
import json, os, shlex, sys
path, script = sys.argv[1], sys.argv[2]
cfg = {}
if os.path.exists(path):
    with open(path) as f:
        txt = f.read().strip()
        cfg = json.loads(txt) if txt else {}
cfg["statusLine"] = {"type": "command", "command": f"python3 {shlex.quote(script)}", "padding": 0}
with open(path, "w") as f:
    json.dump(cfg, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY

echo "✓ status line 설정 완료: $SCRIPT"
echo "  미리보기:"
echo '{"model":{"display_name":"Opus"},"effort":{"level":"high"},"rate_limits":{"seven_day":{"used_percentage":41.2,"resets_at":'$(( $(date +%s) + 300000 ))'}},"context_window":{"used_percentage":8,"context_window_size":1000000}}' \
  | python3 "$SCRIPT"
echo "  (다음 응답부터 반영됩니다. 안 보이면 Claude Code를 재시작하세요)"
