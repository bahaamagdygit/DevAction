<#
  DevAction studio - a calm, realistic "AI team at work" on the LawMax CRM module (Inva.Crm).
  One browser window spans every monitor; each monitor shows a different tool:
    left  : Sprint board + PR + CI/CD (pm moves tasks, lead triages, reviewer merges, devops publishes, docs)
    middle: VS Code       (backend / frontend / db agents write code, build, test, push)
    right : LawMax CRM (customers / requests) + DevTools (qa, ui-agent inspects, api-agent watches Network)

  .\studio.ps1 -Duration 180
#>
param(
  [int]$Duration = 180,      # seconds, 0 = until you close the window (Alt+F4) or run STOP.bat
  [int]$Countdown = 3,
  [switch]$KeepDesktop
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$dll  = Join-Path $root 'bin\DevActionNative.dll'
if (-not (Test-Path $dll)) { throw 'Run START.bat once first (it builds bin\DevActionNative.dll).' }
Add-Type -Path $dll
[void][DevAction.Native]::SetProcessDPIAware()
Add-Type -TypeDefinition @'
using System; using System.Text; using System.Diagnostics; using System.Runtime.InteropServices;
namespace DevAction {
  public static class StudioWin {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
    public static void TopMost(IntPtr h) { SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010); }
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    public static void Close(IntPtr h) { PostMessage(h, 0x0010, IntPtr.Zero, IntPtr.Zero); }
    public static IntPtr Find(string part) {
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

# ---- which monitor shows what ----
$screens = @([System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.Bounds.X }, { $_.Bounds.Y })
function Format-Rect($r) { "$($r.X),$($r.Y),$($r.Width),$($r.Height)" }
function Part($wa, [double]$from, [double]$to) { New-Object System.Drawing.Rectangle ([int]($wa.X + $from * $wa.Width)), $wa.Y, ([int](($to - $from) * $wa.Width)), $wa.Height }
if ($screens.Count -ge 3) {
  # the IDE likes a portrait screen; the others go left to right
  $port = @($screens | Where-Object { $_.WorkingArea.Height -gt $_.WorkingArea.Width })
  $ideS = if ($port.Count) { $port[0] } else { $screens[1] }
  $rest = @($screens | Where-Object { $_ -ne $ideS })
  $boards = $rest[0].WorkingArea; $ide = $ideS.WorkingArea; $ops = $rest[$rest.Count - 1].WorkingArea
} elseif ($screens.Count -eq 2) {
  $boards = $screens[0].WorkingArea; $wa = $screens[1].WorkingArea
  $ide = Part $wa 0 .42; $ops = Part $wa .42 1
} else {
  $wa = $screens[0].WorkingArea
  $boards = Part $wa 0 .33; $ide = Part $wa .33 .6; $ops = Part $wa .6 1
}
$all = @($boards, $ide, $ops)
$minX = ($all | ForEach-Object { $_.X } | Measure-Object -Minimum).Minimum
$minY = ($all | ForEach-Object { $_.Y } | Measure-Object -Minimum).Minimum
$maxX = ($all | ForEach-Object { $_.X + $_.Width } | Measure-Object -Maximum).Maximum
$maxY = ($all | ForEach-Object { $_.Y + $_.Height } | Measure-Object -Maximum).Maximum

$browser = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
             "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") |
           Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw 'Edge or Chrome is needed.' }
$prof = Join-Path $root 'bin\edge\studio'
function Stop-Studio {
  Get-CimInstance Win32_Process -Filter "Name='msedge.exe' OR Name='chrome.exe'" |
    Where-Object { $_.CommandLine -like "*$prof*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

$shell = New-Object -ComObject Shell.Application
try {
  Stop-Studio
  for ($i = $Countdown; $i -gt 0; $i--) { Write-Host "  starting in $i ..." -ForegroundColor Cyan; Start-Sleep 1 }
  if (-not $KeepDesktop) { $shell.MinimizeAll() }
  [DevAction.Native]::ShowWindow([DevAction.Native]::GetConsoleWindow(), 6) | Out-Null   # minimize this console

  $url = 'file:///' + ((Join-Path $root 'pages\studio.html') -replace '\\', '/') + "#boards=$(Format-Rect $boards)&ide=$(Format-Rect $ide)&ops=$(Format-Rect $ops)"
  $a = @("--app=$url", "--user-data-dir=`"$prof`"", '--no-first-run', '--no-default-browser-check', '--disable-sync',
         '--hide-crash-restore-bubble', '--disable-session-crashed-bubble', '--disable-features=Translate,msEdgeShopping,msUndersideButton',
         "--window-position=$minX,$minY", "--window-size=800,600")
  [void](Start-Process -FilePath $browser -ArgumentList $a)

  # find the window, then stretch it over every monitor with its title bar pushed above the top edge
  $hw = [IntPtr]::Zero; $t0 = Get-Date
  while ($hw -eq [IntPtr]::Zero -and ((Get-Date) - $t0).TotalSeconds -lt 20) { Start-Sleep -Milliseconds 200; $hw = [DevAction.StudioWin]::Find('LawMax Studio') }
  if ($hw -eq [IntPtr]::Zero) { throw 'The studio window did not open.' }
  $bar = 48; $edge = 8
  for ($k = 0; $k -lt 6; $k++) {
    if ([DevAction.StudioWin]::IsZoomed($hw)) { [void][DevAction.StudioWin]::ShowWindow($hw, 9) }
    [void][DevAction.StudioWin]::MoveWindow($hw, $minX - $edge, $minY - $bar, ($maxX - $minX) + 2 * $edge, ($maxY - $minY) + $bar + $edge, $true)
    Start-Sleep -Milliseconds 300
  }
  [void][DevAction.StudioWin]::SetForegroundWindow($hw)
  if (-not $KeepDesktop) { [DevAction.StudioWin]::TopMost($hw) }   # nothing covers it while recording (Alt+F4 still closes it)

  $end = if ($Duration -gt 0) { (Get-Date).AddSeconds($Duration) } else { [datetime]::MaxValue }
  while ((Get-Date) -lt $end) {
    Start-Sleep -Milliseconds 500
    if ([DevAction.StudioWin]::Find('LawMax Studio') -eq [IntPtr]::Zero) { break }   # closed by hand
  }
  $hw = [DevAction.StudioWin]::Find('LawMax Studio')
  if ($hw -ne [IntPtr]::Zero) { [DevAction.StudioWin]::Close($hw); Start-Sleep 1 }
}
finally {
  Stop-Studio
  if (-not $KeepDesktop) { $shell.UndoMinimizeAll() }
}
