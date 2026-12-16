@echo off
REM Real commands (read-only) on your real git repos in the folder above DevAction.
REM
REM Usage: START.bat                                   (90 seconds, banner "SHIPPED")
REM        START.bat -Duration 120 -Text "FULL STACK"
REM        START.bat -Repos "NetWatch,WorkFlow*,portfolio*"   (only these repos appear)
REM        START.bat -Exclude "Dawam*,jumia*"               (never show these repos)
REM        START.bat -Build                            (also run REAL dotnet build / ng build - writes bin/obj/dist)
REM        START.bat -Fake                             (old mode: simulated output, no real repos)
REM        START.bat -PageChance 70                    (more animated pages, fewer terminals)
REM        START.bat -NoPages                          (terminals only)
REM        START.bat -KeepDesktop                      (don't minimize your other windows)
REM        START.bat -NoIntro                          (skip the boot sequence at the start)
REM        START.bat -NoFinale                         (skip the 3-2-1 countdown + banner at the end)
REM        START.bat -NoSwarm                          (no AI-agent cursors flying over the 3 screens)
REM
REM Show: boot intro -> normal -> SCALING OUT (dense grid) -> OVERDRIVE -> 3-2-1 -> banner.
REM The AI agent swarm page (pages\agents.html) always takes a big window when it is free.
REM Under 45 seconds there is one phase only.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0director.ps1" %*
