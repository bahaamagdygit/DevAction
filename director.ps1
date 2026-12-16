<#
  DevAction director - fills every monitor with fast-moving terminal windows
  that open, type, stream output and close, then ends with a banner on each screen.

  .\director.ps1 -Duration 90 -Text "SHIPPED"
#>
param(
  [int]$Duration = 90,          # seconds of action before the finale
  [string]$Text = 'SHIPPED',    # finale banner text (A-Z, space, ! . -)
  [int]$Countdown = 3,          # seconds to get your recorder ready
  [switch]$NoBurst,             # no small pop-up windows
  [switch]$NoPages,             # terminals only, no browser pages
  [int]$PageChance = 45,        # % chance a window is a page instead of a terminal
  [switch]$KeepDesktop,         # don't minimize your other windows during the show
  [switch]$NoFinale,
  [switch]$Fake,                # simulated terminal output instead of real commands
  [string]$ProjectsRoot = '',   # where to look for git repos (default: the folder above DevAction)
  [string]$Repos = '',          # only these repos, comma separated, wildcards ok: "NetWatch,Work*"
  [string]$Exclude = '',        # never show these repos, comma separated, wildcards ok
  [switch]$Build,               # allow REAL builds (dotnet build / ng build) - writes bin/obj/dist
  [switch]$NoIntro,             # skip the boot sequence
  [switch]$NoSwarm              # no AI-agent cursors flying over the screens
)
$ErrorActionPreference = 'Stop'
$root  = $PSScriptRoot
$scene = Join-Path $root 'scene.ps1'
$dll   = Join-Path $root 'bin\DevActionNative.dll'

$src = @'
using System;
using System.Runtime.InteropServices;
namespace DevAction {
  public static class Native {
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  }
}
'@
if (-not (Test-Path $dll)) {
  New-Item -ItemType Directory -Force (Split-Path $dll) | Out-Null
  Add-Type -TypeDefinition $src -OutputAssembly $dll -OutputType Library
}
Add-Type -Path $dll
[void][DevAction.Native]::SetProcessDPIAware()
Add-Type -TypeDefinition @'
using System; using System.Text; using System.Diagnostics; using System.Runtime.InteropServices;
namespace DevAction {
  public static class Win {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
    public static int GetPid(IntPtr h) { uint pid; GetWindowThreadProcessId(h, out pid); return (int)pid; }
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    public static void Close(IntPtr h) { PostMessage(h, 0x0010, IntPtr.Zero, IntPtr.Zero); }
    // first visible browser window whose title contains `part`
    public static IntPtr FindBrowserWindow(string part) {
      IntPtr found = IntPtr.Zero;
      EnumWindows((h, l) => {
        if (!IsWindowVisible(h)) return true;
        var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
        if (sb.ToString().IndexOf(part, StringComparison.OrdinalIgnoreCase) < 0) return true;
        uint pid; GetWindowThreadProcessId(h, out pid);
        try { var n = Process.GetProcessById((int)pid).ProcessName.ToLowerInvariant(); if (n != "msedge" && n != "chrome") return true; } catch { return true; }
        found = h; return false;
      }, IntPtr.Zero);
      return found;
    }
  }
}
'@
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
# AI-agent cursors over every monitor (click-through overlay, see swarm.cs)
if (-not $NoSwarm) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $root 'swarm.cs'))) -ReferencedAssemblies System.Windows.Forms, System.Drawing
}
$agentNames  = @('planner', 'api-agent', 'web-agent', 'ui-agent', 'test-agent', 'db-agent', 'devops-agent', 'review-agent', 'sec-agent', 'perf-agent', 'mobile-agent', 'docs-agent')
$agentColors = @(0xFFA78BFA, 0xFF22D3EE, 0xFF60A5FA, 0xFFF472B6, 0xFF34D399, 0xFFFBBF24, 0xFFFB923C, 0xFFF87171, 0xFFE879F9, 0xFFA3E635, 0xFF38BDF8, 0xFF2DD4BF)
# what the agent's tag says while it works on a window
$jobLabel = @{ rgit = 'git history'; rdotnet = 'dotnet build graph'; rnode = 'npm / ng'; rflutter = 'flutter deps'; rsys = 'system probe'; rhex = 'binary inspect'
               probe = 'probing endpoints'; rmonitor = 'watching CPU'; matrix = 'decrypting'; rcode = 'reading code'; rcommits = 'merging timelines'; rflash = 'quick check'
               agents = 'orchestrating'; dashboard = 'prod overview'; globe = 'edge network'; code = 'pairing in IDE'; network = 'service mesh'; metrics = 'golden signals'; pipeline = 'shipping CI/CD' }
function Swarm-Open($slot, [bool]$page, [double]$appear, [double]$life) {
  if ($NoSwarm) { return }
  $lbl = $jobLabel[$slot.Type]; if (-not $lbl) { $lbl = $slot.Type }
  [DevAction.Swarm]::Open($slot.X, $slot.Y, $slot.W, $slot.H, $page, $lbl, $appear, $life)
}

$screens = @([System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.Bounds.X }, { $_.Bounds.Y })

# Layout per screen, as fractions (x, y, w, h) of the screen's working area.
$layouts = @(
  @( @(0, 0, .5, .5), @(.5, 0, .5, .5), @(0, .5, .5, .5), @(.5, .5, .5, .5) ),        # 2x2
  @( @(0, 0, .6, 1), @(.6, 0, .4, .5), @(.6, .5, .4, .5) ),                           # big + 2
  @( @(0, 0, 1, .58), @(0, .58, .34, .42), @(.34, .58, .33, .42), @(.67, .58, .33, .42) )  # wide + 3
)
$portrait = @( @(0, 0, 1, .42), @(0, .42, 1, .29), @(0, .71, 1, .29) )
# dense phase: 3x3 on landscape screens, 2x4 on portrait screens
function Get-Grid([int]$cols, [int]$rows) { foreach ($r in 0..($rows - 1)) { foreach ($c in 0..($cols - 1)) { , @(($c / $cols), ($r / $rows), (1 / $cols), (1 / $rows)) } } }
$denseLand = @(Get-Grid 3 3); $densePort = @(Get-Grid 2 4)
# the primary screen keeps one hero cell (2/3 x 2/3) in the dense phases, so the agent swarm still has room
$denseHero = @( @(0, 0, (2/3), (2/3)), @((2/3), 0, (1/3), (1/3)), @((2/3), (1/3), (1/3), (1/3)), @(0, (2/3), (1/3), (1/3)), @((1/3), (2/3), (1/3), (1/3)), @((2/3), (2/3), (1/3), (1/3)) )

function New-Slots([string]$mode) {
  $list = New-Object System.Collections.Generic.List[object]
  for ($i = 0; $i -lt $screens.Count; $i++) {
    $wa = $screens[$i].WorkingArea; $port = $wa.Height -gt $wa.Width
    $lay = if ($mode -eq 'dense') { if ($port) { $densePort } elseif ($screens[$i].Primary) { $denseHero } else { $denseLand } } elseif ($port) { $portrait } else { $layouts[$i % $layouts.Count] }
    foreach ($f in $lay) {
      $list.Add([pscustomobject]@{
        X = [int]($wa.X + $f[0] * $wa.Width); Y = [int]($wa.Y + $f[1] * $wa.Height)
        W = [int]($f[2] * $wa.Width);         H = [int]($f[3] * $wa.Height)
        Big = (($f[2] * $f[3]) -ge .35); Proc = $null; Type = ''; Wait = $null
        Id = $list.Count; Kind = 'term'; Until = [datetime]::MaxValue; Open = $false; Found = [datetime]::MinValue; Opened = [datetime]::MinValue; Hwnd = [IntPtr]::Zero; TermEnd = [datetime]::MaxValue; KillAt = [datetime]::MaxValue
      })
    }
  }
  , $list
}
$slots = New-Slots 'normal'

$all     = @('build', 'ng', 'docker', 'tests', 'api', 'git', 'hex', 'sql', 'k8s', 'deploy', 'curl', 'matrix', 'monitor')
$bigPref = @('matrix', 'monitor', 'docker', 'api', 'k8s', 'hex')
$flashType = 'flash'

# ---- real mode: find the user's git repos and what kind of project each one is ----
# shallow search (root + 2 levels, skipping node_modules/bin/obj/.git): Get-ChildItem -Include ignores -Depth in PS 5.1
function Find-Shallow([string]$dir, [string[]]$patterns, [int]$depth = 2) {
  foreach ($pat in $patterns) { $f = [IO.Directory]::EnumerateFiles($dir, $pat) | Select-Object -First 1; if ($f) { return $f } }
  if ($depth -le 0) { return $null }
  foreach ($sub in [IO.Directory]::EnumerateDirectories($dir)) {
    if ((Split-Path $sub -Leaf) -in 'node_modules', 'bin', 'obj', '.git', '.vs', '.angular', 'dist', 'build', '.dart_tool') { continue }
    $f = Find-Shallow $sub $patterns ($depth - 1); if ($f) { return $f }
  }
  $null
}
$repoList = @()
if (-not $Fake) {
  if (-not $ProjectsRoot) { $ProjectsRoot = Split-Path $root -Parent }
  $inc = @($Repos.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
  $exc = @($Exclude.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
  $repoList = @(Get-ChildItem $ProjectsRoot -Directory -Recurse -Depth 2 -Force -Filter .git -ErrorAction SilentlyContinue |
    ForEach-Object { $_.Parent.FullName } | Where-Object { $_ -ne $root } |
    Where-Object { $p = $_; $rel = $p.Substring($ProjectsRoot.Length).TrimStart('\'); $name = Split-Path $p -Leaf
      $ok = ($inc.Count -eq 0) -or @($inc | Where-Object { $name -like $_ -or $rel -like $_ }).Count
      $ok -and -not @($exc | Where-Object { $name -like $_ -or $rel -like $_ }).Count } |
    ForEach-Object {
      $path = $_; $n = 0; $files = 0
      try { $ErrorActionPreference = 'SilentlyContinue'; $n = [int](& git -C $path rev-list --count HEAD 2>$null); $files = @(& git -C $path ls-files 2>$null).Count } catch {}
      if ($n -gt 0) {
        [pscustomobject]@{
          Path    = $path
          Commits = $n
          Files   = $files
          Dotnet  = [bool](Find-Shallow $path @('*.sln', '*.slnx', '*.csproj'))
          Node    = Test-Path (Join-Path $path 'package.json')
          Flutter = Test-Path (Join-Path $path 'pubspec.yaml')
        }
      } })
  # hand the repo list + totals to the boot / commit-stream / finale scenes
  $repoList | ForEach-Object { "$($_.Path)|$($_.Commits)|$($_.Files)" } | Set-Content (Join-Path $root 'bin\repos.txt') -Encoding UTF8
  $all = @('rgit', 'rgit', 'rsys', 'probe', 'rmonitor', 'matrix', 'rcode', 'rcode', 'rcommits')
  if (@($repoList | Where-Object Dotnet).Count)  { $all += 'rdotnet', 'rdotnet', 'rhex' }
  if (@($repoList | Where-Object Node).Count)    { $all += 'rnode', 'rnode' }
  if (@($repoList | Where-Object Flutter).Count) { $all += 'rflutter' }
  if ($repoList.Count -eq 0) { $all = @('rsys', 'probe', 'rmonitor', 'matrix') }
  $bigPref = @('rmonitor', 'rgit', 'probe', 'matrix', 'rdotnet', 'rcode', 'rcommits')
  $flashType = 'rflash'
}
function Get-RepoFor([string]$type) {
  $pool = switch ($type) {
    'rdotnet'  { @($repoList | Where-Object Dotnet) }
    'rhex'     { @($repoList | Where-Object Dotnet) }
    'rnode'    { @($repoList | Where-Object Node) }
    'rflutter' { @($repoList | Where-Object Flutter) }
    'rgit'     { $repoList }
    'rcode'    { $repoList }
    default    { @() }
  }
  if (@($pool).Count) { (@($pool) | Get-Random).Path } else { '' }
}
$spawned = New-Object System.Collections.Generic.List[System.Diagnostics.Process]
$pageList = @('agents', 'dashboard', 'globe', 'code', 'network', 'metrics', 'pipeline')
# a piece of each page's <title>, used to find its window
$pageTitle = @{ agents = 'Agent Swarm'; dashboard = 'Production Overview'; globe = 'Global Edge Network'; code = 'forge-platform'; network = 'Service Mesh'; metrics = 'Forge Metrics'; pipeline = 'CI/CD' }
$browser = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
             "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") |
           Where-Object { Test-Path $_ } | Select-Object -First 1
if ($NoPages) { $browser = $null }
# Edge re-launches itself under another PID, so pages are tracked by their profile folder, not by process.
function Stop-Edge([string]$pattern) {
  Get-CimInstance Win32_Process -Filter "Name='msedge.exe' OR Name='chrome.exe'" |
    Where-Object { $_.CommandLine -like $pattern } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}
function Stop-AllEdge { Stop-Edge "*$root\bin\edge\*" }

# All pages are app windows of ONE shared browser instance (light on memory); each window is closed with WM_CLOSE.
function Close-Page($slot) {
  $hw = $slot.Hwnd
  if ($hw -eq [IntPtr]::Zero) { $hw = [DevAction.Win]::FindBrowserWindow($pageTitle[$slot.Type]) }
  if ($hw -ne [IntPtr]::Zero) { [DevAction.Win]::Close($hw) }
  $slot.Open = $false; $slot.Hwnd = [IntPtr]::Zero
}

function Start-Page([string]$page, $slot) {
  $prof = Join-Path $root 'bin\edge\shared'
  $url  = 'file:///' + ((Join-Path $root "pages\$page.html") -replace '\\', '/')
  $a = @("--app=$url", "--user-data-dir=`"$prof`"", '--no-first-run', '--no-default-browser-check', '--disable-sync',
         '--hide-crash-restore-bubble', '--disable-session-crashed-bubble', '--disable-features=Translate,msEdgeShopping,msUndersideButton',
         "--window-position=$($slot.X),$($slot.Y)", "--window-size=$($slot.W),$($slot.H)")
  [void](Start-Process -FilePath $browser -ArgumentList $a)
}

function Start-Scene([string]$type, [int]$x, [int]$y, [int]$w, [int]$h, [int]$life, [string]$repo = '', [string]$label = '', [int]$part = 0, [long]$sync = 0) {
  if (-not $label) { $label = $script:Text }
  $cmd = "powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$scene`" -Type $type -X:$x -Y:$y -W:$w -H:$h -Life:$life -Text `"$label`" -Part:$part -Sync:$sync"
  if ($repo) { $cmd += " -RepoPath `"$repo`"" }
  if ($Build) { $cmd += ' -Build' }
  $p = Start-Process -FilePath 'conhost.exe' -ArgumentList $cmd -PassThru
  $spawned.Add($p); $p
}

function Get-NextType($slot) {
  $running = @($slots | Where-Object { $_.Open -or ($_.Proc -and -not $_.Proc.HasExited) } | ForEach-Object { $_.Type })
  $pool = if ($slot.Big) { $bigPref + $all } else { $all }
  $cand = @($pool | Where-Object { $_ -notin $running -and $_ -ne $slot.Type })
  if ($cand.Count -eq 0) { $cand = $pool }
  $cand | Get-Random
}

function Open-Slot($slot, [datetime]$deadline) {
  $left = [int]($deadline - (Get-Date)).TotalSeconds
  if ($left -lt 3) { return }
  $chance = if ($slot.Big) { $script:CurPageChance + 15 } else { $script:CurPageChance }
  # the agent swarm needs room: big slots only, and a big slot takes it most of the time while it is free
  $swarmFree = -not @($slots | Where-Object { $_.Open -and $_.Type -eq 'agents' }).Count
  if ($slot.Big -and $swarmFree) { $chance = 101 }
  if ($browser -and $left -ge 8 -and (Get-Random -Maximum 100) -lt $chance) {
    # each page may be open only once (its window is found by title); otherwise fall back to a terminal
    $running = @($slots | Where-Object { $_.Open } | ForEach-Object { $_.Type })
    $cand = @($pageList | Where-Object { $_ -notin $running -and $_ -ne $slot.Type -and ($slot.Big -or $_ -ne 'agents') })
    if ($cand.Count -gt 0) {
      # the agent swarm is the showpiece: a big slot takes it whenever it is free
      $slot.Kind = 'page'; $slot.Type = if ($slot.Big -and 'agents' -in $cand) { 'agents' } else { $cand | Get-Random }
      $slot.Until = (Get-Date).AddSeconds([Math]::Min((Get-Random -Minimum 11 -Maximum 20), $left))
      $slot.Proc = $null; $slot.Open = $true; $slot.Found = [datetime]::MinValue; $slot.Opened = Get-Date; $slot.Hwnd = [IntPtr]::Zero
      Start-Page $slot.Type $slot
      Swarm-Open $slot $true 1.6 ($slot.Until - (Get-Date)).TotalSeconds
      Log "slot$($slot.Id) open page $($slot.Type)"
      return
    }
  }
  $life = [Math]::Min((Get-Random -Minimum $script:LifeMin -Maximum $script:LifeMax), $left)
  $slot.Kind = 'term'; $slot.Until = [datetime]::MaxValue; $slot.TermEnd = (Get-Date).AddSeconds($life + 8)
  $slot.Type = Get-NextType $slot
  $repo = Get-RepoFor $slot.Type
  $slot.Proc = Start-Scene $slot.Type $slot.X $slot.Y $slot.W $slot.H $life $repo
  # the terminal is closed exactly when its agent clicks the X
  $slot.KillAt = (Get-Date).AddSeconds($life)
  Swarm-Open $slot $false 0.7 $life
  Log "slot$($slot.Id) open term $($slot.Type) pid=$($slot.Proc.Id) life=$life repo=$repo"
}

$logFile = Join-Path $root 'bin\director.log'
Set-Content $logFile "run $(Get-Date -Format s)" -ErrorAction SilentlyContinue
function Log([string]$m) { Add-Content $logFile ("{0:HH:mm:ss.fff} {1}" -f (Get-Date), $m) -ErrorAction SilentlyContinue }
foreach ($s in $slots) { Log "slot$($s.Id) rect $($s.X),$($s.Y) $($s.W)x$($s.H) big=$($s.Big)" }
Log "mode=$(if ($Fake) { 'fake' } else { 'real' }) repos=$($repoList.Count) types=$($all -join ',')"
foreach ($r in $repoList) { Log "repo $($r.Path) dotnet=$($r.Dotnet) node=$($r.Node) flutter=$($r.Flutter)" }

$me = [DevAction.Native]::GetConsoleWindow()
Write-Host ''
Write-Host "  DevAction  |  $($screens.Count) screen(s), $($slots.Count) windows, $Duration s" -ForegroundColor Green
Write-Host '  Start your screen recorder now. Run STOP.bat to abort.' -ForegroundColor DarkGray
for ($c = $Countdown; $c -gt 0; $c--) { Write-Host "  $c..." -ForegroundColor Cyan; Start-Sleep -Seconds 1 }
$shell = New-Object -ComObject Shell.Application
if (-not $KeepDesktop) { $shell.MinimizeAll(); Start-Sleep -Milliseconds 400 }   # clean desktop for the recording
[void][DevAction.Native]::ShowWindow($me, 6)   # minimize the director
if (-not $NoSwarm) { [DevAction.Swarm]::LogPath = (Join-Path $root 'bin\swarm.log'); [DevAction.Swarm]::Start([string[]]$agentNames, [int[]]$agentColors) }

# full-screen scene on every monitor (boot / glitch transition / finale); waits until they are done
function Show-Fullscreen([string]$type, [int]$secs, [string]$label = '') {
  # every screen starts its animation at the same instant (windows take ~1 s to come up)
  $sync = (Get-Date).AddMilliseconds(2400).ToFileTimeUtc()
  if (-not $NoSwarm) { [DevAction.Swarm]::Orbit([int[]]@($screens | ForEach-Object { $_.Bounds.X, $_.Bounds.Y, $_.Bounds.Width, $_.Bounds.Height })) }
  $ps = for ($i = 0; $i -lt $screens.Count; $i++) { $b = $screens[$i].WorkingArea; Start-Scene $type $b.X $b.Y $b.Width $b.Height ($secs + 3) '' $label $i $sync }
  foreach ($p in $ps) { if (-not $p.WaitForExit(($secs + 10) * 1000)) { try { $p.Kill() } catch {} } }
  if (-not $NoSwarm) { [DevAction.Swarm]::Release() }
}
# slam: every window closes at the same moment
function Close-Everything {
  if (-not $NoSwarm) { [DevAction.Swarm]::ClearJobs() }
  foreach ($s in $slots) { if ($s.Open) { Close-Page $s }; $s.Open = $false }
  foreach ($p in $spawned) { if (-not $p.HasExited) { try { $p.Kill() } catch {} } }
  Start-Sleep -Milliseconds 250
  if ($browser) { Stop-AllEdge }
}

function Run-Phase([string]$name, [string]$layout, [int]$secs, [int]$lifeMin, [int]$lifeMax, [int]$pageChance, [int]$staggerMs, [int]$burstMin, [int]$burstMax) {
  Log "=== phase $name ($layout, ${secs}s)"
  $script:slots = New-Slots $layout
  $script:LifeMin = $lifeMin; $script:LifeMax = $lifeMax; $script:CurPageChance = $pageChance
  $deadline = (Get-Date).AddSeconds($secs)

  # opening: windows pop in one after another
  foreach ($s in $slots) { Open-Slot $s $deadline; Start-Sleep -Milliseconds $staggerMs }

  $nextBurst = (Get-Date).AddSeconds((Get-Random -Minimum $burstMin -Maximum $burstMax))
  while ((Get-Date) -lt $deadline) {
    foreach ($s in $slots) {
      if ($s.Open) {
        # keep pinning the page window to its slot for ~2.5s after it appears (Edge restores its own placement)
        $now = Get-Date
        if (($s.Found -eq [datetime]::MinValue -and ($now - $s.Opened).TotalSeconds -lt 8) -or ($s.Found -ne [datetime]::MinValue -and ($now - $s.Found).TotalSeconds -lt 2.5)) {
          $hw = [DevAction.Win]::FindBrowserWindow($pageTitle[$s.Type])
          if ($hw -ne [IntPtr]::Zero) {
            if ($s.Found -eq [datetime]::MinValue) { $s.Found = $now; $s.Hwnd = $hw; Log "slot$($s.Id) page $($s.Type) window found after $([int]($now - $s.Opened).TotalMilliseconds)ms" }
            if ([DevAction.Win]::IsZoomed($hw)) { [void][DevAction.Win]::ShowWindow($hw, 9) }
            [void][DevAction.Win]::MoveWindow($hw, $s.X, $s.Y, $s.W, $s.H, $true)
          }
        }
        if ($now -ge $s.Until) { Log "slot$($s.Id) close page $($s.Type) found=$($s.Hwnd -ne [IntPtr]::Zero)"; Close-Page $s }
      }
      if ($s.Kind -eq 'term' -and $s.Proc -and -not $s.Proc.HasExited -and (Get-Date) -ge $s.KillAt -and -not $NoSwarm) { try { $s.Proc.Kill() } catch {} }
      # watchdog: a terminal that froze (e.g. low memory) is killed so its slot keeps moving
      if ($s.Kind -eq 'term' -and $s.Proc -and -not $s.Proc.HasExited -and (Get-Date) -gt $s.TermEnd) { Log "slot$($s.Id) WATCHDOG kill $($s.Type)"; try { $s.Proc.Kill() } catch {} }
      $free = if ($s.Kind -eq 'page') { -not $s.Open } else { $null -eq $s.Proc -or $s.Proc.HasExited }
      if ($free) {
        if ($null -eq $s.Wait) { $s.Wait = (Get-Date).AddMilliseconds((Get-Random -Minimum 120 -Maximum 800)) }
        elseif ((Get-Date) -ge $s.Wait) { $s.Wait = $null; Open-Slot $s $deadline }
      }
    }
    if (-not $NoBurst -and (Get-Date) -ge $nextBurst -and ($deadline - (Get-Date)).TotalSeconds -gt 6) {
      $n = Get-Random -Minimum 3 -Maximum 7
      for ($k = 0; $k -lt $n; $k++) {
        $wa = ($screens | Get-Random).WorkingArea
        $w = [int]($wa.Width * (Get-Random -Minimum 30 -Maximum 46) / 100)
        $h = [int]($wa.Height * (Get-Random -Minimum 28 -Maximum 42) / 100)
        $x = $wa.X + (Get-Random -Minimum 0 -Maximum ([Math]::Max(1, $wa.Width - $w)))
        $y = $wa.Y + (Get-Random -Minimum 0 -Maximum ([Math]::Max(1, $wa.Height - $h)))
        [void](Start-Scene $flashType $x $y $w $h (Get-Random -Minimum 3 -Maximum 6))
        if (-not $NoSwarm -and $k -lt 2) { [DevAction.Swarm]::Open($x, $y, $w, $h, $false, 'quick check', 0.5, 0) }
        Start-Sleep -Milliseconds 110
      }
      $nextBurst = (Get-Date).AddSeconds((Get-Random -Minimum $burstMin -Maximum $burstMax))
    }
    Start-Sleep -Milliseconds 120
  }
  Close-Everything
}

try {
  if ($browser) { Stop-AllEdge }   # leftovers from an aborted run
  if (-not $Fake -and -not $NoIntro) { Show-Fullscreen 'boot' 8 }

  if ($Duration -lt 45) {
    Run-Phase 'one' 'normal' $Duration 10 19 $PageChance 170 6 10
  } else {
    # escalation: normal -> SCALING OUT (dense grid) -> OVERDRIVE (dense, short-lived windows, constant bursts)
    $p1 = [int]($Duration * .42); $p2 = [int]($Duration * .33); $p3 = $Duration - $p1 - $p2
    Run-Phase 'normal' 'normal' $p1 10 19 $PageChance 170 6 10
    Show-Fullscreen 'glitch' 2 'SCALING OUT'
    Run-Phase 'dense' 'dense' $p2 8 15 ([Math]::Max(10, $PageChance - 20)) 70 4 7
    Show-Fullscreen 'glitch' 2 'OVERDRIVE'
    Run-Phase 'overdrive' 'dense' $p3 4 9 ([Math]::Max(10, $PageChance - 25)) 40 2 4
  }

  if (-not $NoFinale) { Start-Sleep -Milliseconds 300; Show-Fullscreen 'banner' 11 }
}
finally {
  if (-not $NoSwarm) { try { [DevAction.Swarm]::Stop() } catch {} }
  Stop-AllEdge
  foreach ($p in $spawned) { if (-not $p.HasExited) { try { $p.Kill() } catch {} } }
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like "*$scene*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  if (-not $KeepDesktop) { $shell.UndoMinimizeALL() }
  [void][DevAction.Native]::ShowWindow($me, 9)
  Write-Host '  Done.' -ForegroundColor Green
}
