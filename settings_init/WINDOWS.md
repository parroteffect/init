# Windows setup

Run the installer from the root of this checkout in Windows PowerShell 5.1 or PowerShell 7 with WinGet available.

```powershell
.\settings_init\init_common.ps1
```

The default keeps your Git identity. Pass `-GitIdentity Personal` or `-GitIdentity Mobilint` to set your global name and email. Authentication stays with your existing credential helper.

- Installs missing Git, PowerShell 7, Oh My Posh, eza, Zellij, ripgrep, fd, Node.js and Miniconda. WinGet runs silently and accepts package and source agreements.
- Configures both PowerShell profiles and downloads [Simplerich](https://github.com/parroteffect/zsh-theme/tree/powershell-theme) at install time. Rerun the installer to refresh the local theme. In a new tab use `cws` to enter `C:\workspace` and `ls`, `ll`, `la` or `lt` for eza.
- Defaults `BULK_ROOT` to `C:\workspace\_bulk` when unset. Set a custom storage path before setup to use another drive.
- Updates Codex and Claude Code status lines and registers this checkout's `settings_prompt` directory in Codex. Rerun setup if you move the checkout. Existing configuration files get timestamped backups when changed. The session termination utility is manual.

Open a new tab and run the read-only checks from this checkout.

```powershell
.\settings_init\init_common.ps1 -Check
```
