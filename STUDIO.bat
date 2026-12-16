@echo off
REM Realistic mode: 11 AI agents working on the LawMax CRM module, one tool per monitor.
REM   left: sprint board + PR + CI/CD   middle: VS Code (backend top / frontend bottom)   right: LawMax CRM + DevTools
REM Usage: STUDIO.bat                    (3 minutes)
REM        STUDIO.bat -Duration 300
REM        STUDIO.bat -Duration 0        (until you close the window or run STOP.bat)
REM        STUDIO.bat -KeepDesktop       (don't minimize your other windows)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0studio.ps1" %*
