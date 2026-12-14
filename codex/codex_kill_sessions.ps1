# Run manually from a separate terminal. Preview with -WhatIf.
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')]
param()
$ErrorActionPreference = 'Stop'
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$processes = Get-CimInstance Win32_Process -Filter "Name='codex.exe' OR Name='codex-code-mode-host.exe'"
foreach ($process in $processes) {
    # Query ownership even during a dry run. Only stopping a process needs confirmation.
    if ((Invoke-CimMethod -InputObject $process -MethodName GetOwnerSid -WhatIf:$false -Confirm:$false).Sid -ne $sid) { continue }
    $target = Get-Process -Id $process.ProcessId -ErrorAction SilentlyContinue
    if (!$target -or $target.ProcessName -notin 'codex','codex-code-mode-host') { continue }
    if ($PSCmdlet.ShouldProcess("$($process.Name) PID $($process.ProcessId)", 'Stop session')) {
        if (!$target.CloseMainWindow() -or !$target.WaitForExit(3000)) {
            Stop-Process -InputObject $target -ErrorAction SilentlyContinue
        }
    }
}
