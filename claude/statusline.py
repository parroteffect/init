#!/usr/bin/env python3
import json, sys, time

try:
    d = json.load(sys.stdin)
except Exception:
    d = {}

RESET, DIM = "\033[0m", "\033[2m"

def color(pct_used):
    # 사용률 기준 색: <50 초록, <80 노랑, 그 이상 빨강
    if pct_used is None:
        return ""
    return "\033[32m" if pct_used < 50 else "\033[33m" if pct_used < 80 else "\033[31m"

def until(ts):
    if not ts:
        return ""
    s = max(0, int(ts - time.time()))
    d_, h, m = s // 86400, s % 86400 // 3600, s % 3600 // 60
    return f"{d_}d{h}h" if d_ else f"{h}h{m}m"

parts = []

model = (d.get("model") or {}).get("display_name") or "?"
parts.append(f"\033[36m{model}\033[0m")

effort = (d.get("effort") or {}).get("level")
parts.append(f"effort:{effort}" if effort else f"{DIM}effort:-{RESET}")

week = ((d.get("rate_limits") or {}).get("seven_day") or {})
wu = week.get("used_percentage")
if wu is not None:
    left = 100 - wu
    r = until(week.get("resets_at"))
    parts.append(f"week left:{color(wu)}{left:.0f}%{RESET}" + (f"{DIM} (reset {r}){RESET}" if r else ""))
else:
    parts.append(f"{DIM}week left:-{RESET}")

cw = d.get("context_window") or {}
cu = cw.get("used_percentage")
if cu is not None:
    size = cw.get("context_window_size")
    sz = f"/{size // 1000}k" if size else ""
    parts.append(f"ctx:{color(cu)}{cu:.0f}%{RESET}{DIM}{sz}{RESET}")
else:
    parts.append(f"{DIM}ctx:-{RESET}")

print(" | ".join(parts))
