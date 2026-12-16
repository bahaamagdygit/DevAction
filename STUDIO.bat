@echo off
REM Realistic mode: an AI team working on a (fictional) legal CRM product, one tool per monitor.
REM   left: sprint board   middle: VS Code   right: pull request + CI/CD + staging app
REM Usage: STUDIO.bat                    (3 minutes)
REM        STUDIO.bat -Duration 300
REM        STUDIO.bat -Duration 0        (until you close the window or run STOP.bat)
REM        STUDIO.bat -KeepDesktop       (don't minimize your other windows)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0studio.ps1" %*
