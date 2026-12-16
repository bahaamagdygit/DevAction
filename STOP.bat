@echo off
REM Closes every DevAction window (terminals, pages) and the director.
powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -ne $PID -and $_.Name -in 'powershell.exe','conhost.exe','msedge.exe','chrome.exe' -and $_.CommandLine -like '*%~dp0*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
