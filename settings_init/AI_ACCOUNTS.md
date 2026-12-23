# Codex와 Claude Code 계정별 실행

Codex와 Claude Code를 설치한 뒤 `init` 폴더에서 운영체제에 맞는 스크립트를 한 번 실행한다.
전체 환경 초기화나 관리자 권한은 필요 없다.

## Windows PowerShell 5.1 및 PowerShell 7

```powershell
.\settings_init\init_ai_accounts.ps1
# 트래커가 다른 위치에 있다면
.\settings_init\init_ai_accounts.ps1 -AccountsFile D:\tools\usage_tracker\accounts.toml
```

`$HOME\.local\bin`에 PowerShell 스크립트 네 개를 설치한다.
이 폴더가 PATH에 없으면 사용자 PATH에 추가한다. 이미 열려 있는 다른 창에서는 새 탭을 연다.

## Linux

```bash
bash settings_init/init_ai_accounts.sh
# 트래커가 다른 위치에 있다면
bash settings_init/init_ai_accounts.sh /path/to/usage_tracker/accounts.toml
```

명령은 `~/.local/bin`에 설치된다. 이 경로가 PATH에 없으면
`export PATH="$HOME/.local/bin:$PATH"`를 셸 설정에 추가한다.
`init_common.sh`로 설정한 zsh에는 이미 포함되어 있다.

## 계정 선택과 로그인

| 명령 | ../usage_tracker/accounts.toml에서 선택하는 항목 | 해당 항목이 없을 때 |
| --- | --- | --- |
| `codex-a` | 첫 번째 codex | `~/.codex` |
| `codex-b` | 두 번째 codex | `~/.codex-b` |
| `claude-a` | 첫 번째 claude | `~/.claude` |
| `claude-b` | 두 번째 claude | `~/.claude-b` |

설치할 때 Python 3으로 각 항목의 `home` 경로를 읽는다. TOML을 읽으려면 Python 3.11 이상이 필요하다.
상대 경로는 TOML 파일 기준이다. 순서나 경로를 변경하면 설치를 다시 실행한다.
설치된 명령은 트래커를 실행하지 않는다. Claude 상태 표시줄은 Python을 사용한다.

로그인이 남아 있으면 바로 `codex-a`, `codex-b`, `claude-a`, `claude-b`를 실행한다.
다른 터미널에서 동시에 사용할 수 있고 `codex-b resume`, `claude-a --continue`처럼 인자도 전달된다.
처음 쓰는 폴더에서만 다음과 같이 로그인한다. Claude는 브라우저에서 각 조직을 따로 선택한다.

```sh
codex-a login
codex-b login
claude-a auth login
claude-b auth login
```

`codex-a login status`, `claude-b auth status` 등으로 확인한다.
각 명령은 실행 중에만 [Codex의 `CODEX_HOME`](https://learn.chatgpt.com/docs/config-file/config-advanced)
또는 [Claude Code의 `CLAUDE_CONFIG_DIR`](https://code.claude.com/docs/en/authentication)을 지정한다.
기본 Claude 폴더는 기존 `~/.claude.json`을 사용하도록 변수를 해제한다.
기존 `codex`, `claude` 명령은 그대로 유지된다. 같은 폴더를 사용하는 명령과 트래커는
로그인과 로그아웃도 공유한다. 계정을 전환할 때는 로그아웃 없이 원하는 명령을 실행한다.

대화 기록, 설정, 플러그인은 폴더별로 관리된다. 설치 스크립트는 토큰이나 기존 설정을 복사하지 않는다.
누락된 Codex 설정 파일과 공통 지침, Claude 상태 표시줄은 `init`의 스크립트로 초기화한다.
이미 있는 설정은 유지한다. 삭제하려면 설치한 명령 파일만 지우고 로그인 폴더는 보존한다.
