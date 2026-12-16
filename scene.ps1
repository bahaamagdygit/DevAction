<#
  DevAction - one animated terminal window.
  Scenes starting with "r" (rgit, rdotnet, rnode, rsys, rhex, rmonitor, probe, rflash) run REAL,
  read-only commands against a real repo (-RepoPath) and the real machine.
  The other scenes (build, ng, docker, ...) are simulated output, used with director -Fake.
#>
param(
  [string]$Type = 'build',
  [int]$X = 0, [int]$Y = 0, [int]$W = 0, [int]$H = 0,
  [int]$Life = 12,
  [string]$Text = 'SHIPPED',
  [string]$RepoPath = '',     # real repo for the r* scenes
  [int]$Part = 0,             # which screen a full-screen scene (boot) is on
  [long]$Sync = 0,            # FileTimeUtc: full-screen scenes on all screens start together
  [switch]$Build              # allow real builds (writes bin/obj/dist)
)
$ErrorActionPreference = 'SilentlyContinue'
[Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$End  = (Get-Date).AddSeconds($Life)
$Hard = $End.AddMilliseconds(1200)
$rnd  = New-Object System.Random
$ui   = $Host.UI.RawUI

# ---------- place the window ----------
$dll = Join-Path $PSScriptRoot 'bin\DevActionNative.dll'
if ($W -gt 0 -and (Test-Path $dll)) {
  Add-Type -Path $dll
  [void][DevAction.Native]::SetProcessDPIAware()
  try { $ui.BufferSize = New-Object Management.Automation.Host.Size(400, 3000) } catch {}
  [void][DevAction.Native]::MoveWindow([DevAction.Native]::GetConsoleWindow(), $X, $Y, $W, $H, $true)
  Start-Sleep -Milliseconds 40
  try { $ui.BufferSize = New-Object Management.Automation.Host.Size($ui.WindowSize.Width, 3000) } catch {}
}
$ui.BackgroundColor = 'Black'
Clear-Host
if ($Sync -gt 0) {   # director gave 3 s extra life to cover this wait
  while ([DateTime]::UtcNow.ToFileTimeUtc() -lt $Sync) { Start-Sleep -Milliseconds 5 }
  $End = (Get-Date).AddSeconds([Math]::Max(1, $Life - 3)); $Hard = $End.AddMilliseconds(1200)
}

# ---------- helpers ----------
function Say([string]$t, [ConsoleColor]$c = 'Gray') { [Console]::ForegroundColor = $c; [Console]::Write($t) }
function Line([string]$t = '', [ConsoleColor]$c = 'Gray') { [Console]::ForegroundColor = $c; [Console]::WriteLine($t) }
function Rand([int]$a, [int]$b) { $rnd.Next($a, $b) }
function Pick($arr) { $arr[$rnd.Next($arr.Count)] }
function Alive { (Get-Date) -lt $script:End }
function Nap([int]$ms) { Start-Sleep -Milliseconds $ms; if ((Get-Date) -ge $script:Hard) { [Console]::ResetColor(); exit } }
function Hex([int]$n) { -join (1..$n | ForEach-Object { '0123456789abcdef'[$rnd.Next(16)] }) }
function Stamp { (Get-Date).ToString('HH:mm:ss') }
function Dbl([double]$a, [double]$b) { $a + $rnd.NextDouble() * ($b - $a) }
function Fit([string]$s, [int]$n) { if ($n -lt 1) { return '' }; if ($s.Length -gt $n) { $s.Substring(0, $n) } else { $s.PadRight($n) } }

$OK   = [string][char]0x221A
$FULL = [string][char]0x2588
$LITE = [string][char]0x2591
$BAR  = [string][char]0x2501   # heavy horizontal line
$BAR0 = [string][char]0x2500   # light horizontal line

$Repo   = Pick @('forge-platform', 'orbit-api', 'nova-web', 'atlas-core', 'pulse-gateway', 'vertex-hub')
$Ns     = (Get-Culture).TextInfo.ToTitleCase($Repo.Split('-')[0])
$Branch = Pick @('main', 'develop', 'feature/realtime-sync', 'feature/payments-v2', 'hotfix/token-refresh', 'release/3.4')
$ui.WindowTitle = "dev@forge: ~/src/$Repo  [$Type]"

function Show-Prompt {
  Say 'dev' Green; Say '@' DarkGray; Say 'forge' Green; Say ' '
  Say "~/src/$Repo" Cyan; Say " ($Branch)" Magenta; Say ' $ ' White
}
function Type-Cmd([string]$cmd) {
  Show-Prompt
  foreach ($ch in $cmd.ToCharArray()) { Say ([string]$ch) White; Nap (Rand 8 42) }
  Nap (Rand 100 280); Line
}

# ---------- scenes ----------
function Scene-Build {
  Type-Cmd "dotnet build $Ns.sln -c Release"
  Line '  Determining projects to restore...' DarkGray
  $projs = @("$Ns.Domain", "$Ns.Application", "$Ns.Infrastructure", "$Ns.Persistence", "$Ns.Api", "$Ns.Workers", "$Ns.Tests")
  foreach ($p in $projs) { Line "  Restored D:\dev\$Repo\src\$p\$p.csproj (in $(Rand 60 900) ms)." DarkGray; Nap (Rand 20 90) }
  $warn = 0
  foreach ($p in $projs) {
    Nap (Rand 120 520)
    Say "  $p" White; Say ' -> ' DarkGray; Line "D:\dev\$Repo\src\$p\bin\Release\net9.0\$p.dll"
    if ((Rand 0 4) -eq 0) { $warn++; Line "  warning CS8618: Non-nullable property 'Name' must contain a non-null value when exiting constructor. [$p.csproj]" Yellow }
  }
  Line; Line 'Build succeeded.' Green
  Line "    $warn Warning(s)" Yellow; Line '    0 Error(s)' Green; Line
  Line ('Time Elapsed 00:00:{0:00.00}' -f (Dbl 4 38)); Line
}

function Scene-Ng {
  Type-Cmd 'ng build --configuration production'
  $sp = @('|', '/', '-', '\'); $i = 0
  foreach ($ph in @('setup', 'building', 'sealing', 'optimizing', 'emitting')) {
    $n = Rand 5 12
    for ($k = 0; $k -lt $n; $k++) { Say ("`r" + $sp[$i % 4] + " Generating browser application bundles (phase: $ph)...        ") Cyan; $i++; Nap 55 }
  }
  Line ("`r$OK Browser application bundle generation complete.                    ") Green
  Line "$OK Copying assets complete." Green
  Line "$OK Index html generation complete." Green; Line
  Line ('{0,-32} {1,-14} {2,11}  {3}' -f 'Initial chunk files', 'Names', 'Raw size', 'Estimated transfer size') White
  foreach ($r in @('main', 'polyfills', 'styles', 'runtime')) {
    $ext = if ($r -eq 'styles') { 'css' } else { 'js' }
    Say ('{0,-32} ' -f "$r.$(Hex 16).$ext") Green; Say ('{0,-14} ' -f $r) DarkGray
    Say ('{0,11}  ' -f ('{0:0.00} kB' -f (Dbl 3 980))); Line ('{0:0.00} kB' -f (Dbl 1 220)); Nap 45
  }
  Line; Line ('{0,-32} {1,-14} {2,11}' -f 'Lazy chunk files', 'Names', 'Raw size') White
  foreach ($r in @('dashboard', 'invoices', 'timesheets', 'reports', 'settings', 'auth', 'admin')) {
    Say ('{0,-32} ' -f "chunk-$(Hex 8).js") Green; Say ('{0,-14} ' -f "$r-routes") DarkGray
    Line ('{0,11}' -f ('{0:0.00} kB' -f (Dbl 8 260))); Nap 40
  }
  Line; Say 'Application bundle generation complete. ' Green; Line ('[{0:0.000} seconds]' -f (Dbl 8 24)) DarkGray
  Line "Output location: D:\dev\$Repo\dist\$Repo" DarkGray; Line
}

function Scene-Docker {
  Type-Cmd 'docker compose up --build'
  Line ('[+] Building {0:0.0}s (23/23) FINISHED' -f (Dbl 6 30)) Cyan
  foreach ($s in @('internal] load build definition from Dockerfile', 'api build 1/7] FROM mcr.microsoft.com/dotnet/sdk:9.0', 'api build 4/7] RUN dotnet restore', 'api build 6/7] RUN dotnet publish -c Release -o /app', 'web build 3/5] RUN npm ci', 'web build 5/5] RUN npm run build', 'api] exporting to image')) {
    Line (' => [{0}  {1:0.0}s' -f $s, (Dbl 0.1 9)) DarkCyan; Nap (Rand 60 220)
  }
  Line '[+] Running 5/5' Cyan
  foreach ($c in @('db', 'redis', 'api', 'worker', 'web')) { Say " $OK " Green; Line ("Container $Repo-$c-1  Started") Gray; Nap (Rand 80 250) }
  $svc = @(
    @{ n = 'api-1';    c = 'Cyan';    m = @({ "info: Microsoft.Hosting.Lifetime[14] Now listening on: http://[::]:8080" }, { "info: $Ns.Api[0] HTTP GET /api/v1/orders?page=$(Rand 1 9) responded 200 in $(Rand 3 40)ms" }, { "info: Microsoft.EntityFrameworkCore.Database.Command[20101] Executed DbCommand ($(Rand 1 30)ms)" }, { "info: $Ns.Api[0] HTTP POST /api/v1/invoices responded 201 in $(Rand 10 90)ms" }) }
    @{ n = 'web-1';    c = 'Magenta'; m = @({ "172.18.0.1 - - [$((Get-Date).ToString('dd/MMM/yyyy:HH:mm:ss')) +0200] `"GET /assets/main.$(Hex 8).js HTTP/1.1`" 200 $(Rand 1000 90000)" }, { "172.18.0.1 - - `"GET /api/v1/me HTTP/1.1`" 200 $(Rand 200 900) `"-`" `"Mozilla/5.0`"" }) }
    @{ n = 'db-1';     c = 'Yellow';  m = @({ "LOG:  checkpoint complete: wrote $(Rand 10 900) buffers" }, { "LOG:  duration: $(Rand 1 40).$(Rand 100 999) ms  statement: SELECT * FROM invoices WHERE tenant_id = $(Rand 1 90)" }, { 'LOG:  database system is ready to accept connections' }) }
    @{ n = 'redis-1';  c = 'Red';     m = @({ "1:M * $(Rand 1 50) changes in 60 seconds. Saving..." }, { '1:M * Background saving terminated with success' }, { "1:M * DB saved on disk ($(Rand 1 20) keys)" }) }
    @{ n = 'worker-1'; c = 'Green';   m = @({ "[$(Stamp) INF] Processing job email.send #$(Rand 1000 99999)" }, { "[$(Stamp) INF] Synced $(Rand 10 500) records for tenant $(Rand 1 60) in $(Rand 20 900)ms" }, { "[$(Stamp) INF] Outbox dispatched $(Rand 1 30) messages" }) }
  )
  while (Alive) {
    $s = Pick $svc
    Say ('{0,-10}| ' -f $s.n) $s.c; Line (& (Pick $s.m)); Nap (Rand 15 230)
  }
}

function Scene-Tests {
  Type-Cmd 'dotnet test --no-build --logger "console;verbosity=normal"'
  Line "Starting test execution, please wait..." DarkGray
  Line "A total of 1 test files matched the specified pattern." DarkGray
  $classes = @('OrdersControllerTests', 'CreateInvoiceHandlerTests', 'TokenServiceTests', 'TenantResolverTests', 'PermissionPolicyTests', 'SyncEngineTests', 'PricingRulesTests', 'TimesheetValidatorTests')
  $methods = @('Should_return_200_when_request_is_valid', 'Should_reject_expired_token', 'Should_isolate_data_per_tenant', 'Should_apply_discount_rules', 'Should_rollback_on_failure', 'Should_paginate_results', 'Should_emit_domain_event', 'Should_validate_required_fields', 'Should_cache_hot_queries')
  $n = 0; $max = Rand 30 70
  while ((Alive) -and $n -lt $max) {
    $n++
    if ((Rand 0 25) -eq 0) { Say '  Skipped ' Yellow } else { Say '  Passed ' Green }
    Say "$Ns.Tests.$(Pick $classes).$(Pick $methods)"; Line " [$(Rand 1 140) ms]" DarkGray; Nap (Rand 15 80)
  }
  Line; Line 'Test Run Successful.' Green
  Line "Total tests: $n" White; Line "     Passed: $n" Green
  Line ('Total time: {0:0.0000} Seconds' -f (Dbl 2 9)) DarkGray; Line
}

function Scene-Matrix {
  [Console]::CursorVisible = $false; Clear-Host
  $w = [Console]::WindowWidth; $h = [Console]::WindowHeight - 1
  $chars = '0123456789ABCDEFXZ<>{}[]=+*#$%&@/\|;:'.ToCharArray()
  $cols = [int][Math]::Ceiling($w / 2)
  $drop = New-Object int[] $cols; $tail = New-Object int[] $cols
  for ($i = 0; $i -lt $cols; $i++) { $drop[$i] = Rand (-$h) 0; $tail[$i] = Rand 6 ([Math]::Max(7, $h)) }
  while (Alive) {
    for ($i = 0; $i -lt $cols; $i++) {
      $x = $i * 2; $y = $drop[$i]
      if ($y -ge 0 -and $y -lt $h) { [Console]::SetCursorPosition($x, $y); [Console]::ForegroundColor = 'White'; [Console]::Write($chars[$rnd.Next($chars.Length)]) }
      if ($y - 1 -ge 0 -and $y - 1 -lt $h) { [Console]::SetCursorPosition($x, $y - 1); [Console]::ForegroundColor = 'Green'; [Console]::Write($chars[$rnd.Next($chars.Length)]) }
      $t = $y - $tail[$i]
      if ($t -ge 0 -and $t -lt $h) { [Console]::SetCursorPosition($x, $t); [Console]::Write(' ') }
      $drop[$i]++
      if ($t -ge $h) { $drop[$i] = Rand -15 0; $tail[$i] = Rand 6 ([Math]::Max(7, $h)) }
    }
    Nap 28
  }
}

function Draw-Bar([string]$label, [double]$pct, [int]$bw) {
  $fill = [int][Math]::Round($pct / 100 * $bw)
  $col = if ($pct -lt 50) { 'Green' } elseif ($pct -lt 80) { 'Yellow' } else { 'Red' }
  Say $label Cyan; Say '[' White; Say ('|' * $fill) $col; Say (' ' * ($bw - $fill)); Say ('{0,5:0.0}%' -f $pct) DarkGray; Say ']' White
}

function Scene-Monitor {
  [Console]::CursorVisible = $false; Clear-Host
  $cores = 8
  $load = @(foreach ($i in 1..$cores) { Dbl 5 60 })
  $mem = Dbl 40 70
  $cmds = @("dotnet $Ns.Api.dll", 'node ng serve --port 4200', 'sqlservr -s MSSQLSERVER', 'redis-server *:6379', 'dockerd --group docker-users', 'postgres: writer process', 'nginx: worker process', 'Code.exe --type=renderer', 'dotnet watch run', 'esbuild --service=0.24.0', "dotnet $Ns.Workers.dll", 'kubectl port-forward svc/api 8080', 'pwsh -NoLogo', 'node tsc --watch', 'vmmem', 'msedge.exe --type=gpu-process')
  while (Alive) {
    $w = [Console]::WindowWidth - 1; $h = [Console]::WindowHeight - 1
    [Console]::SetCursorPosition(0, 0)
    $half = [int][Math]::Floor($w / 2); $bw = [Math]::Max(4, $half - 13)
    for ($i = 0; $i -lt $cores; $i += 2) {
      for ($j = 0; $j -lt 2; $j++) {
        $c = $i + $j; $load[$c] = [Math]::Min(99.9, [Math]::Max(1, $load[$c] + (Dbl -18 18)))
        Draw-Bar ('{0,3}' -f $c) $load[$c] $bw; Say ' '
      }
      Line
    }
    $mem = [Math]::Min(95, [Math]::Max(30, $mem + (Dbl -2 2)))
    Draw-Bar 'Mem' $mem ($w - 12); Line
    Draw-Bar 'Swp' 3.1 ($w - 12); Line; Line
    Line (Fit ("  Tasks: $(Rand 280 340), $(Rand 1500 2100) thr; $(Rand 1 9) running") $w) Cyan
    Line (Fit ('  Load average: {0:0.00} {1:0.00} {2:0.00}' -f (Dbl 1 4), (Dbl 1 3), (Dbl 1 2.5)) $w) Cyan
    Line (Fit "  Uptime: 12 days, $(Stamp)" $w) Cyan; Line
    $hdr = Fit '    PID USER      PRI  NI   VIRT    RES S  CPU% MEM%    TIME+  Command' $w
    [Console]::BackgroundColor = 'DarkGreen'; Say $hdr Black; [Console]::BackgroundColor = 'Black'; Line
    $rows = foreach ($cm in $cmds) { [pscustomobject]@{ pid = Rand 300 40000; cpu = Dbl 0 (95 / ([Array]::IndexOf($cmds, $cm) + 1.3)); cmd = $cm } }
    $sel = Rand 0 5; $r = 0
    foreach ($row in ($rows | Sort-Object cpu -Descending)) {
      if ([Console]::CursorTop -ge $h - 1) { break }
      $s = Fit ('{0,7} {1,-8} {2,4} {3,3} {4,6} {5,6} {6} {7,5:0.0} {8,4:0.0} {9,8}  {10}' -f $row.pid, 'dev', 20, 0, ('{0}M' -f (Rand 90 4000)), ('{0}M' -f (Rand 20 900)), (Pick @('S', 'R', 'S', 'S')), $row.cpu, (Dbl 0.1 9), ('{0}:{1:00}.{2:00}' -f (Rand 0 90), (Rand 0 59), (Rand 0 99)), $row.cmd) $w
      if ($r -eq $sel) { [Console]::BackgroundColor = 'DarkCyan'; Say $s Black; [Console]::BackgroundColor = 'Black'; Line }
      else { $col = if ($row.cpu -gt 40) { 'Red' } elseif ($row.cpu -gt 15) { 'Yellow' } else { 'Gray' }; Line $s $col }
      $r++
    }
    Nap 450
  }
}

function Scene-Api {
  Type-Cmd "dotnet watch run --project src/$Ns.Api"
  Line 'dotnet watch : Hot reload enabled. Press "Ctrl + R" to restart.' DarkYellow
  Line 'dotnet watch : Building...' DarkYellow; Nap 400
  Line "  $Ns.Api -> D:\dev\$Repo\src\$Ns.Api\bin\Debug\net9.0\$Ns.Api.dll" DarkGray
  Line 'info: Microsoft.Hosting.Lifetime[14]' Green; Line '      Now listening on: https://localhost:7001' Gray
  Line 'info: Microsoft.Hosting.Lifetime[0]' Green; Line '      Application started. Press Ctrl+C to shut down.' Gray
  $paths = @({ "/api/v1/orders/$(Rand 1000 9999)" }, { "/api/v1/orders?page=$(Rand 1 20)&size=25" }, { '/api/v1/auth/refresh' }, { "/api/v1/tenants/$(Rand 1 80)/users" }, { "/api/v1/invoices/$(Hex 8)" }, { '/api/v1/timesheets/week/current' }, { '/hubs/notifications/negotiate' }, { '/health/ready' }, { "/api/v1/reports/revenue?year=2026&month=$(Rand 1 12)" })
  $mc = @{ GET = 'Green'; POST = 'Yellow'; PUT = 'Cyan'; DELETE = 'Red'; PATCH = 'Magenta' }
  while (Alive) {
    $k = Rand 0 10
    if ($k -lt 7) {
      $m = Pick @('GET', 'GET', 'GET', 'POST', 'PUT', 'DELETE', 'PATCH')
      $st = Pick @(200, 200, 200, 200, 201, 204, 304, 200, 401, 404)
      if ((Rand 0 60) -eq 0) { $st = 500 }
      $sc = if ($st -ge 500) { 'Red' } elseif ($st -ge 400) { 'Yellow' } else { 'Green' }
      Say "[$(Stamp) " DarkGray; Say 'INF' Green; Say '] HTTP '; Say ('{0,-6} ' -f $m) $mc[$m]; Say (& (Pick $paths)) White; Say ' responded '; Say "$st" $sc; Line (' in {0:0.0000} ms' -f (Dbl 0.8 120)) DarkGray
    } elseif ($k -lt 9) {
      Say "[$(Stamp) " DarkGray; Say 'INF' Green; Line "] Executed DbCommand ($(Rand 1 25)ms) [Parameters=[@__tenant_0='?' (DbType = Int32)], CommandType='Text', CommandTimeout='30']" DarkGray
      Line "      SELECT [o].[Id], [o].[Number], [o].[Total], [o].[Status] FROM [Orders] AS [o] WHERE [o].[TenantId] = @__tenant_0 ORDER BY [o].[CreatedAt] DESC" DarkCyan
    } else {
      Say "[$(Stamp) " DarkGray; Say 'INF' Green; Line "] Hub connection $(Hex 12) joined group tenant:$(Rand 1 80)" Magenta
    }
    Nap (Rand 25 260)
  }
}

function Scene-Git {
  Type-Cmd 'git fetch --all --prune'
  Line 'Fetching origin'; Line "From github.com:forge/$Repo"
  foreach ($b in @('feature/realtime-sync', 'feature/payments-v2', 'release/3.4')) { Line ("   $(Hex 7)..$(Hex 7)  {0,-24} -> origin/{0}" -f $b) Gray; Nap 60 }
  Line (" * [new branch]      {0,-24} -> origin/{0}" -f "feature/$(Pick @('audit-log','bulk-import','sso-azure','dark-mode'))") Green
  Type-Cmd 'git pull --rebase'
  Line "Updating $(Hex 7)..$(Hex 7)"; Line 'Fast-forward'
  $files = @("src/$Ns.Api/Controllers/OrdersController.cs", "src/$Ns.Application/Invoices/CreateInvoiceHandler.cs", "src/$Ns.Infrastructure/Auth/TokenService.cs", 'web/src/app/features/dashboard/dashboard.component.ts', 'web/src/app/core/http/auth.interceptor.ts', "src/$Ns.Persistence/Migrations/20261215_AddAuditLog.cs", 'web/src/app/shared/ui/data-table.component.html', 'docker-compose.yml')
  $ins = 0; $del = 0
  foreach ($f in $files) {
    $a = Rand 1 30; $d = Rand 0 14; $ins += $a; $del += $d
    Say (' {0,-62} | {1,3} ' -f $f, ($a + $d)); Say ('+' * [Math]::Min($a, 30)) Green; Line ('-' * [Math]::Min($d, 14)) Red; Nap 35
  }
  Line " $($files.Count) files changed, $ins insertions(+), $del deletions(-)"
  Type-Cmd 'git log --oneline --graph --decorate -14'
  $msgs = @('feat(api): add bulk invoice export', 'fix(auth): refresh token race condition', 'perf(db): add covering index on orders', 'feat(web): realtime dashboard widgets', 'refactor: extract tenant resolver middleware', 'test: cover pricing edge cases', 'chore(deps): bump Angular to 19.2', 'fix(sync): retry on transient SQL errors', 'feat(signalr): push notifications per tenant', 'ci: cache nuget + npm in pipeline', 'feat(reports): revenue by month chart')
  $g = @('* ', '* ', '*   ', '|\  ', '| * ', '| * ', '|/  ', '* ', '* ', '*   ', '|\  ', '| * ', '|/  ', '* ')
  $first = $true
  foreach ($p in $g) {
    Say $p Red
    if ($p.Contains('*')) {
      Say (Hex 7) Yellow; Say ' '
      if ($first) { Say '(' Yellow; Say "HEAD -> $Branch" Cyan; Say ', ' Yellow; Say "origin/$Branch" Red; Say ') ' Yellow; $first = $false }
      if ($p -eq '*   ') { Line "Merge pull request #$(Rand 200 900) from forge/feature/$(Pick @('audit-log','sso-azure','bulk-import'))" } else { Line (Pick $msgs) }
    } else { Line }
    Nap 45
  }
  Line
}

function Scene-Hex {
  Type-Cmd "xxd -g 2 dist/$Ns.Core.dll | head -n 600"
  $off = 0
  while ((Alive) -and $off -lt 600 * 16) {
    Say ('{0:x8}: ' -f $off) DarkGray
    $bytes = New-Object byte[] 16; $rnd.NextBytes($bytes)
    if ((Rand 0 3) -eq 0) { for ($i = 0; $i -lt 16; $i++) { if ((Rand 0 2) -eq 0) { $bytes[$i] = 0 } } }
    for ($i = 0; $i -lt 16; $i += 2) {
      $grp = '{0:x2}{1:x2}' -f $bytes[$i], $bytes[$i + 1]
      $col = if ($grp -eq '0000') { 'DarkGray' } else { 'Cyan' }
      Say "$grp " $col
    }
    $asc = -join ($bytes | ForEach-Object { if ($_ -ge 32 -and $_ -lt 127) { [char]$_ } else { '.' } })
    Line " $asc" Green
    $off += 16; Nap (Rand 4 22)
  }
}

function Scene-Sql {
  Type-Cmd "dotnet ef database update --project src/$Ns.Persistence"
  Line 'Build started...' DarkGray; Nap 500; Line 'Build succeeded.' Green
  $tables = @('Invoices', 'AuditLogs', 'Timesheets', 'Notifications', 'ApiKeys')
  foreach ($t in $tables) {
    if (-not (Alive)) { break }
    Say 'info: ' Green; Line 'Microsoft.EntityFrameworkCore.Migrations[20402]'
    Line "      Applying migration '20261215$(Rand 100000 235959)_Add$t'." White; Nap (Rand 150 400)
    Say 'info: ' Green; Line 'Microsoft.EntityFrameworkCore.Database.Command[20101]'
    Line "      Executed DbCommand ($(Rand 3 60)ms) [Parameters=[], CommandType='Text', CommandTimeout='30']" DarkGray
    Line "      CREATE TABLE [$t] (" Cyan
    foreach ($c in @('[Id] uniqueidentifier NOT NULL', '[TenantId] int NOT NULL', '[Name] nvarchar(200) NOT NULL', '[Status] int NOT NULL', '[CreatedAt] datetime2 NOT NULL', '[RowVersion] rowversion NOT NULL')) { Line "          $c," DarkCyan; Nap 25 }
    Line "          CONSTRAINT [PK_$t] PRIMARY KEY ([Id])" DarkCyan; Line '      );' Cyan
    Line "      CREATE INDEX [IX_$($t)_TenantId] ON [$t] ([TenantId]);" Cyan; Nap (Rand 120 350)
  }
  Line 'Done.' Green; Line
}

function Scene-K8s {
  Type-Cmd "kubectl rollout restart deployment/$Repo -n prod"
  Line "deployment.apps/$Repo restarted"
  Type-Cmd 'kubectl get pods -n prod -w'
  $fmt = '{0,-40} {1,-6} {2,-18} {3,-9} {4}'
  Line ($fmt -f 'NAME', 'READY', 'STATUS', 'RESTARTS', 'AGE') White
  $rs = Hex 10
  $old = New-Object System.Collections.ArrayList
  foreach ($i in 1..4) { $p = "$Repo-$rs-$(Hex 5)"; [void]$old.Add($p); Line ($fmt -f $p, '1/1', 'Running', '0', "$(Rand 2 40)h") Green; Nap 30 }
  $new = Hex 10
  while (Alive) {
    $pod = "$Repo-$new-$(Hex 5)"
    Line ($fmt -f $pod, '0/1', 'Pending', '0', '0s') Yellow; Nap (Rand 120 400)
    Line ($fmt -f $pod, '0/1', 'ContainerCreating', '0', '1s') Yellow; Nap (Rand 250 700)
    Line ($fmt -f $pod, '1/1', 'Running', '0', "$(Rand 2 9)s") Green; Nap (Rand 150 450)
    if ($old.Count -gt 0) { $o = $old[0]; $old.RemoveAt(0); Line ($fmt -f $o, '1/1', 'Terminating', '0', "$(Rand 2 40)h") Red; Nap (Rand 100 300); Line ($fmt -f $o, '0/1', 'Terminating', '0', "$(Rand 2 40)h") DarkRed }
    else { foreach ($i in 1..4) { [void]$old.Add("$Repo-$new-$(Hex 5)") }; $new = Hex 10 }
    Nap (Rand 100 300)
  }
}

function Scene-Deploy {
  $tag = "v3.$(Rand 1 20).$(Rand 0 30)"
  Type-Cmd "./deploy.sh --env production --tag $tag"
  $steps = @('Linting', 'Running unit tests', 'Building API image', 'Building web bundle', 'Pushing to registry', 'Running DB migrations', 'Rolling out pods', 'Warming caches', 'Smoke tests')
  $bw = [Math]::Max(10, [Math]::Min(34, [Console]::WindowWidth - 44))
  $i = 0
  foreach ($s in $steps) {
    $i++; $p = 0
    while ($p -lt 100) {
      $p = [Math]::Min(100, $p + (Rand 3 17)); $f = [int]($p / 100 * $bw)
      Say ("`r [{0}/{1}] {2,-22} " -f $i, $steps.Count, $s) White; Say ($BAR * $f) Green; Say ($BAR0 * ($bw - $f)) DarkGray; Say (' {0,3}%' -f $p); Nap (Rand 15 60)
    }
    Line " $OK" Green
  }
  Line; Say " $OK " Green; Say "Deployed $Repo $tag to " White; Say 'production' Magenta; Line (' in {0:0.0}s' -f (Dbl 30 90)) White
  Line "   https://$Repo.forge.dev" Cyan; Line
}

function Scene-Curl {
  Type-Cmd 'curl -s https://localhost:7001/health | jq'
  $j = {
    param($ind, $k, $v, $kind, $comma)
    Say (' ' * $ind); Say "`"$k`"" Blue; Say ': '
    if ($kind -eq 's') { Say "`"$v`"" Green } elseif ($kind -eq 'n') { Say "$v" White } else { Say $v White }
    Line $comma
  }
  Line '{' White
  & $j 2 'status' 'Healthy' 's' ','
  & $j 2 'totalDuration' ('00:00:00.{0:0000000}' -f (Rand 100000 900000)) 's' ','
  Say '  '; Say '"entries"' Blue; Line ': {' White
  $parts = @('database', 'redis', 'rabbitmq', 'blob-storage', 'signalr')
  for ($i = 0; $i -lt $parts.Count; $i++) {
    Say '    '; Say "`"$($parts[$i])`"" Blue; Line ': {' White
    & $j 6 'status' 'Healthy' 's' ','
    & $j 6 'duration' ('00:00:00.{0:0000000}' -f (Rand 1000 90000)) 's' ','
    & $j 6 'latencyMs' (Rand 1 40) 'n' ''
    $c = if ($i -lt $parts.Count - 1) { '},' } else { '}' }; Line "    $c" White; Nap 50
  }
  Line '  }' White; Line '}' White
  Type-Cmd "curl -s -X POST https://localhost:7001/api/v1/auth/token -d @dev.json | jq -r .access_token"
  $b64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_'
  $tok = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.' + (-join (1..90 | ForEach-Object { $b64[$rnd.Next($b64.Length)] })) + '.' + (-join (1..43 | ForEach-Object { $b64[$rnd.Next($b64.Length)] }))
  Line $tok Green; Line
}

function Scene-Flash {
  $cmds = @(
    { Type-Cmd 'node -v'; Line "v22.$(Rand 1 12).$(Rand 0 9)" Green },
    { Type-Cmd 'dotnet --version'; Line '9.0.101' Green },
    { Type-Cmd 'git rev-parse --short HEAD'; Line (Hex 7) Yellow },
    { Type-Cmd 'docker ps --format "{{.Names}}  {{.Status}}"'; foreach ($s in @('api', 'web', 'db', 'redis')) { Line "$Repo-$s-1  Up $(Rand 2 59) minutes (healthy)" Green; Nap 40 } },
    { Type-Cmd 'npm run lint'; Line "> $Repo@3.4.0 lint" DarkGray; Line '> eslint . --max-warnings=0' DarkGray; Nap 300; Line "$OK No lint errors found." Green },
    { Type-Cmd 'ping -n 3 api.internal'; foreach ($i in 1..3) { Line "Reply from 10.0.$(Rand 0 9).$(Rand 2 250): bytes=32 time=$(Rand 1 20)ms TTL=64"; Nap 200 } },
    { Type-Cmd 'redis-cli ping'; Line 'PONG' Green },
    { Type-Cmd 'npx prettier --check src'; Line 'Checking formatting...'; Nap 250; Line 'All matched files use Prettier code style!' Green },
    { Type-Cmd 'git status -sb'; Line "## $Branch...origin/$Branch" Green; Line " M src/$Ns.Api/Program.cs" Red; Line '?? web/src/app/features/reports/' Red }
  )
  & (Pick $cmds); Nap 250; & (Pick $cmds)
}

$BigFont = @{
    '0' = ' ### |#  ##|# # #|##  #| ### '; '1' = '  #  | ##  |  #  |  #  | ### '; '2' = ' ### |#   #|  ## | #   |#####'
    '3' = '#### |    #| ### |    #|#### '; '4' = '#   #|#   #|#####|    #|    #'; '5' = '#####|#    |#### |    #|#### '
    '6' = ' ### |#    |#### |#   #| ### '; '7' = '#####|   # |  #  | #   | #   '; '8' = ' ### |#   #| ### |#   #| ### '
    '9' = ' ### |#   #| ####|    #| ### '; ':' = '     |  #  |     |  #  |     '; '/' = '    #|   # |  #  | #   |#    '
    'A' = ' ### |#   #|#####|#   #|#   #'; 'B' = '#### |#   #|#### |#   #|#### '; 'C' = ' ####|#    |#    |#    | ####'
    'D' = '#### |#   #|#   #|#   #|#### '; 'E' = '#####|#    |#### |#    |#####'; 'F' = '#####|#    |#### |#    |#    '
    'G' = ' ####|#    |#  ##|#   #| ####'; 'H' = '#   #|#   #|#####|#   #|#   #'; 'I' = '#####|  #  |  #  |  #  |#####'
    'J' = '#####|   # |   # |#  # | ##  '; 'K' = '#   #|#  # |###  |#  # |#   #'; 'L' = '#    |#    |#    |#    |#####'
    'M' = '#   #|## ##|# # #|#   #|#   #'; 'N' = '#   #|##  #|# # #|#  ##|#   #'; 'O' = ' ### |#   #|#   #|#   #| ### '
    'P' = '#### |#   #|#### |#    |#    '; 'Q' = ' ### |#   #|# # #|#  # | ## #'; 'R' = '#### |#   #|#### |#  # |#   #'
    'S' = ' ####|#    | ### |    #|#### '; 'T' = '#####|  #  |  #  |  #  |  #  '; 'U' = '#   #|#   #|#   #|#   #| ### '
    'V' = '#   #|#   #|#   #| # # |  #  '; 'W' = '#   #|#   #|# # #|## ##|#   #'; 'X' = '#   #| # # |  #  | # # |#   #'
    'Y' = '#   #| # # |  #  |  #  |  #  '; 'Z' = '#####|   # |  #  | #   |#####'; ' ' = '     |     |     |     |     '
    '!' = '  #  |  #  |  #  |     |  #  '; '.' = '     |     |     |     |  #  '; '-' = '     |     |#####|     |     '
}
# 5 text rows of block letters; scale = how many cells per pixel (auto-fits the window width)
function Get-BigRows([string]$txt, [int]$maxScale = 3) {
  $txt = $txt.ToUpper(); $w = [Console]::WindowWidth
  $scale = $maxScale; while ($scale -gt 1 -and ($txt.Length * 6 * $scale) -gt ($w - 4)) { $scale-- }
  foreach ($r in 0..4) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $txt.ToCharArray()) {
      $g = $BigFont[[string]$ch]; if (-not $g) { $g = $BigFont[' '] }
      foreach ($px in $g.Split('|')[$r].ToCharArray()) { if ($px -eq '#') { [void]$sb.Append($FULL * $scale) } else { [void]$sb.Append(' ' * $scale) } }
      [void]$sb.Append(' ' * $scale)
    }
    $sb.ToString()
  }
}
# draw big rows centered; $rowH = console lines per text row (vertical scale)
function Show-Big($rows, [ConsoleColor]$c, [int]$top = -1, [int]$rowH = 1, [int]$dx = 0) {
  $w = [Console]::WindowWidth; $h = [Console]::WindowHeight
  if ($top -lt 0) { $top = [Math]::Max(0, [int](($h - 5 * $rowH) / 2)) }
  $left = [Math]::Max(0, [int](($w - $rows[0].Length) / 2) + $dx)
  [Console]::ForegroundColor = $c
  for ($r = 0; $r -lt 5; $r++) { for ($k = 0; $k -lt $rowH; $k++) { $y = $top + $r * $rowH + $k; if ($y -lt $h - 1) { [Console]::SetCursorPosition($left, $y); [Console]::Write($rows[$r]) } } }
}
# console cells are ~1:2, so a block pixel `scale` cells wide needs scale/2 lines to look square
function Get-RowH($rows, [string]$txt) {
  $sc = $rows[0].Length / ([Math]::Max(1, $txt.Length) * 6)
  [Math]::Min([Math]::Max(1, [int][Math]::Ceiling($sc / 2)), [Math]::Max(1, [int](([Console]::WindowHeight - 2) / 5)))
}
function Get-Stats {
  $f = Join-Path $PSScriptRoot 'bin\repos.txt'
  if (-not (Test-Path $f)) { return $null }
  $rows = @(Get-Content $f | Where-Object { $_ } | ForEach-Object { $a = $_.Split('|'); [pscustomobject]@{ Path = $a[0]; Commits = [int]$a[1]; Files = [int]$a[2] } })
  [pscustomobject]@{ Repos = $rows.Count; Commits = ($rows | Measure-Object Commits -Sum).Sum; Files = ($rows | Measure-Object Files -Sum).Sum; List = $rows }
}

function Scene-Banner {
  [Console]::CursorVisible = $false; Clear-Host

  # countdown
  foreach ($n in @(@('3', 'Red'), @('2', 'Yellow'), @('1', 'Green'))) {
    Clear-Host; $rows = @(Get-BigRows $n[0] 14); $vs = Get-RowH $rows $n[0]
    Show-Big $rows ([ConsoleColor]$n[1]) -1 $vs
    Nap 330; Show-Big $rows White -1 $vs; Nap 60; Show-Big $rows ([ConsoleColor]$n[1]) -1 $vs; Nap 260
  }
  Clear-Host
  $font = @{
    'A' = ' ### |#   #|#####|#   #|#   #'; 'B' = '#### |#   #|#### |#   #|#### '; 'C' = ' ####|#    |#    |#    | ####'
    'D' = '#### |#   #|#   #|#   #|#### '; 'E' = '#####|#    |#### |#    |#####'; 'F' = '#####|#    |#### |#    |#    '
    'G' = ' ####|#    |#  ##|#   #| ####'; 'H' = '#   #|#   #|#####|#   #|#   #'; 'I' = '#####|  #  |  #  |  #  |#####'
    'J' = '#####|   # |   # |#  # | ##  '; 'K' = '#   #|#  # |###  |#  # |#   #'; 'L' = '#    |#    |#    |#    |#####'
    'M' = '#   #|## ##|# # #|#   #|#   #'; 'N' = '#   #|##  #|# # #|#  ##|#   #'; 'O' = ' ### |#   #|#   #|#   #| ### '
    'P' = '#### |#   #|#### |#    |#    '; 'Q' = ' ### |#   #|# # #|#  # | ## #'; 'R' = '#### |#   #|#### |#  # |#   #'
    'S' = ' ####|#    | ### |    #|#### '; 'T' = '#####|  #  |  #  |  #  |  #  '; 'U' = '#   #|#   #|#   #|#   #| ### '
    'V' = '#   #|#   #|#   #| # # |  #  '; 'W' = '#   #|#   #|# # #|## ##|#   #'; 'X' = '#   #| # # |  #  | # # |#   #'
    'Y' = '#   #| # # |  #  |  #  |  #  '; 'Z' = '#####|   # |  #  | #   |#####'; ' ' = '     |     |     |     |     '
    '!' = '  #  |  #  |  #  |     |  #  '; '.' = '     |     |     |     |  #  '; '-' = '     |     |#####|     |     '
  }
  $w = [Console]::WindowWidth; $h = [Console]::WindowHeight
  $txt = $Text.ToUpper()
  $scale = 2
  if (($txt.Length * 12) -gt ($w - 4)) { $scale = 1 }
  $rows = foreach ($r in 0..4) {
    -join ($txt.ToCharArray() | ForEach-Object {
      $g = $font[[string]$_]; if (-not $g) { $g = $font[' '] }
      $seg = $g.Split('|')[$r]
      (($seg.ToCharArray() | ForEach-Object { if ($_ -eq '#') { $FULL * $scale } else { ' ' * $scale } }) -join '') + (' ' * $scale)
    })
  }
  $bwid = $rows[0].Length
  $left = [Math]::Max(0, [int](($w - $bwid) / 2)); $top = [Math]::Max(0, [int](($h - 9) / 2))
  $nchars = '01#%&@$*+=<>'
  $sbn = New-Object System.Text.StringBuilder
  for ($i = 0; $i -lt $bwid * 3; $i++) { [void]$sbn.Append($nchars[$rnd.Next($nchars.Length)]) }
  $noise = $sbn.ToString()
  # glitch reveal
  $stepw = [Math]::Max(2, [int]($bwid / 18))
  for ($cut = 0; $cut -le $bwid; $cut += $stepw) {
    for ($r = 0; $r -lt 5; $r++) {
      [Console]::SetCursorPosition($left, $top + $r)
      [Console]::ForegroundColor = 'Green'; [Console]::Write($rows[$r].Substring(0, $cut))
      [Console]::ForegroundColor = 'DarkGreen'
      if ($cut -lt $bwid) { [Console]::Write($noise.Substring($rnd.Next($bwid), $bwid - $cut)) }
    }
    Nap 30
  }
  for ($r = 0; $r -lt 5; $r++) { [Console]::SetCursorPosition($left, $top + $r); Say $rows[$r] Green }
  $st = Get-Stats
  $status = if ($st) { '{0} repos   {1:N0} commits   {2:N0} files   git {3}   dotnet {3}   node {3}   ng {3}' -f $st.Repos, $st.Commits, $st.Files, $OK }
            else { "build $OK   tests $OK   deploy $OK   $(Rand 900 4000) req/s   p99 $(Rand 18 60)ms   errors 0" }
  [Console]::SetCursorPosition([Math]::Max(0, [int](($w - $status.Length) / 2)), $top + 7)
  for ($i = 0; $i -lt $status.Length; $i += 3) { Say $status.Substring($i, [Math]::Min(3, $status.Length - $i)) White; Nap 15 }
  $colors = @('Green', 'Cyan', 'White', 'Magenta', 'Yellow', 'Green')
  $k = 0
  while (Alive) {
    $c = $colors[$k % $colors.Count]; $k++
    for ($r = 0; $r -lt 5; $r++) { [Console]::SetCursorPosition($left, $top + $r); Say $rows[$r] $c }
    Nap 220
  }
}

# =====================================================================
#  REAL scenes - real commands, real repos, real machine (read-only)
# =====================================================================
$env:GIT_PAGER = 'cat'; $env:PAGER = 'cat'; $env:NG_CLI_ANALYTICS = 'false'; $env:DOTNET_NOLOGO = '1'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'; $env:NO_UPDATE_NOTIFIER = '1'; $env:npm_config_update_notifier = 'false'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Cwd = if ($RepoPath -and (Test-Path $RepoPath)) { (Resolve-Path $RepoPath).Path } else { Split-Path $PSScriptRoot -Parent }
$RealBranch = ''
if ($Type -like 'r*' -or $Type -eq 'probe') {
  Set-Location $Cwd
  if (Test-Path (Join-Path $Cwd '.git')) { $RealBranch = (& git -C $Cwd rev-parse --abbrev-ref HEAD 2>$null) }
  $ui.WindowTitle = "$Cwd  [$Type]"
}

function Type-Real([string]$cmd) {
  Say 'PS ' DarkGray; Say $Cwd Cyan; if ($RealBranch) { Say " ($RealBranch)" Magenta }; Say '> ' White
  # 1-3 chars per tick: Sleep can't go below ~15 ms, so char-by-char made long commands crawl
  $i = 0; while ($i -lt $cmd.Length) { $n = [Math]::Min((Rand 1 4), $cmd.Length - $i); Say $cmd.Substring($i, $n) White; $i += $n; Nap (Rand 8 24) }
  Nap (Rand 60 160); Line
}
# run a real program attached to this console (real TTY: its own colors, progress, formatting)
function Native([string]$exe, [string]$argv) {
  try { Start-Process -FilePath $exe -ArgumentList $argv -NoNewWindow -Wait -WorkingDirectory $Cwd } catch { Line $_.Exception.Message Red }
  [Console]::ResetColor()
}
function Real([string]$shown, [scriptblock]$do) {
  if (-not (Alive)) { return }
  Type-Real $shown; & $do; Line; Nap (Rand 250 650)
}
function Run-Shuffled($eps) { foreach ($e in ($eps | Sort-Object { $rnd.Next() })) { if (-not (Alive)) { break }; & $e } }

function Git-Episodes {
  $n = [int](& git -C $Cwd rev-list --count HEAD 2>$null)
  $eps = @(
    { Real 'git status -sb' { Native git '-c color.status=always status -sb' } },
    { Real 'git log --oneline --graph --decorate --all -n 25' { Native git '--no-pager log --oneline --graph --decorate --all -n 25 --color=always' } },
    { Real 'git branch -a -vv' { Native git '--no-pager branch -a -vv --color=always' } },
    { Real 'git show --stat HEAD' { Native git '--no-pager show --stat --color=always --format="%C(yellow)%h%Creset %s %C(green)(%cr)%Creset" HEAD' } },
    { Real 'git log --since="3 months ago" --date=short --format="%h %ad %s"' { Native git '--no-pager log --since="3 months ago" -n 30 --date=short --color=always --format="%C(yellow)%h%Creset %C(cyan)%ad%Creset %s"' } },
    { Real '(git ls-files | Group-Object { [IO.Path]::GetExtension($_) } | Sort-Object Count -Descending | Select-Object -First 12 Count, Name)' {
        & git -C $Cwd ls-files | Group-Object { [IO.Path]::GetExtension($_) } | Sort-Object Count -Descending | Select-Object -First 12 Count, Name | Format-Table -AutoSize | Out-Host } },
    { Real "git ls-files '*.cs' '*.ts' '*.html' '*.scss' '*.dart' | % { (Get-Content `$_).Count } | Measure-Object -Sum -Average -Maximum" {
        & git -C $Cwd ls-files '*.cs' '*.ts' '*.html' '*.scss' '*.dart' | ForEach-Object { @(Get-Content -LiteralPath (Join-Path $Cwd $_)).Count } |
          Measure-Object -Sum -Average -Maximum | Format-List Count, Sum, Average, Maximum | Out-Host } }
  )
  if ($n -gt 5) { $eps += { Real 'git diff --stat HEAD~5' { Native git '--no-pager diff --stat --color=always HEAD~5' } } }
  $eps
}
function Scene-RGit { Run-Shuffled (Git-Episodes) }

function Scene-RDotnet {
  $sln = @(Get-ChildItem $Cwd -File -Filter *.sln) + @(Get-ChildItem $Cwd -File -Filter *.slnx) + @(Get-ChildItem $Cwd -Directory -Exclude node_modules | ForEach-Object { Get-ChildItem $_.FullName -File -Filter *.sln* }) |
         Where-Object { $_ } | Select-Object -First 1
  $eps = @(
    { Real 'dotnet --list-sdks' { Native dotnet '--list-sdks' } },
    { Real 'Get-ChildItem -Recurse -Filter *.csproj | Select-Object Name, Directory' {
        Get-ChildItem $Cwd -Recurse -Depth 4 -Filter *.csproj | Where-Object { $_.FullName -notmatch 'node_modules' } | Select-Object Name, @{ n = 'Directory'; e = { $_.DirectoryName.Replace($Cwd, '.') } } | Format-Table -AutoSize | Out-Host } },
    { Real 'git grep -n -E "\[Http(Get|Post|Put|Patch|Delete)"' { Native git '--no-pager grep -n --color=always -E "\[Http(Get|Post|Put|Patch|Delete)"' } },
    { Real 'git grep -n -E "class \w+ ?: ?(ControllerBase|Controller|DbContext)"' { Native git '--no-pager grep -n --color=always -E "class [A-Za-z0-9_]+ ?(\(.*\))? ?: ?(ControllerBase|Controller|DbContext|IdentityDbContext)"' } }
  )
  if ($sln) {
    $script:Sln = Resolve-Path -Relative $sln.FullName
    $eps += { Real "dotnet sln $script:Sln list" { Native dotnet "sln `"$script:Sln`" list" } }
    $eps += { Real "dotnet list $script:Sln package --no-restore" { Native dotnet "list `"$script:Sln`" package --no-restore" } }
    if ($Build) { $eps += { Real "dotnet build $script:Sln -v m" { Native dotnet "build `"$script:Sln`" -v m" } } }
  }
  Run-Shuffled $eps
  if (Alive) { Run-Shuffled (Git-Episodes | Select-Object -First 2) }
}

function Scene-RNode {
  $isNg = Test-Path (Join-Path $Cwd 'angular.json')
  $eps = @(
    { Real 'node -v; npm -v' { Native node '-v'; Native cmd.exe '/c npm -v' } },
    { Real 'npm ls --depth=0' { Native cmd.exe '/c npm ls --depth=0' } },
    { Real 'npm run' { Native cmd.exe '/c npm run' } },
    { Real '(Get-Content package.json | ConvertFrom-Json).dependencies' { (Get-Content (Join-Path $Cwd 'package.json') -Raw | ConvertFrom-Json).dependencies | Format-List | Out-Host } }
  )
  if ($isNg) {
    $eps += { Real 'ng version' { Native cmd.exe '/c ng version' } }
    $eps += { Real 'git grep -n "selector:" -- "*.ts"' { Native git '--no-pager grep -n --color=always "selector:" -- "*.ts"' } }
    if ($Build) { $eps += { Real 'ng build' { Native cmd.exe '/c ng build' } } }
  }
  Run-Shuffled $eps
}

function Scene-RFlutter {
  Real 'Get-Content pubspec.yaml' { Get-Content (Join-Path $Cwd 'pubspec.yaml') -Encoding UTF8 | Where-Object { $_ -notmatch '[؀-ۿ]' } | Select-Object -First 45 | Out-Host }
  Real 'git grep -n "class .* extends State" -- "*.dart"' { Native git '--no-pager grep -n --color=always -E "class [A-Za-z0-9_]+ extends (StatelessWidget|StatefulWidget|State)" -- "*.dart"' }
  Run-Shuffled (Git-Episodes | Select-Object -First 3)
}

function Scene-RSys {
  $eps = @(
    { Real 'Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 Name, Id, CPU, @{n="MemMB";e={[int]($_.WS/1MB)}}' {
        Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 Name, Id, @{ n = 'CPU(s)'; e = { [math]::Round($_.CPU, 1) } }, @{ n = 'MemMB'; e = { [int]($_.WS / 1MB) } } | Format-Table -AutoSize | Out-Host } },
    { Real 'Get-NetTCPConnection -State Listen | Sort-Object LocalPort | Select-Object -First 18 LocalAddress, LocalPort, OwningProcess' {
        Get-NetTCPConnection -State Listen | Sort-Object LocalPort | Select-Object -First 18 LocalAddress, LocalPort, OwningProcess, @{ n = 'Process'; e = { (Get-Process -Id $_.OwningProcess).ProcessName } } | Format-Table -AutoSize | Out-Host } },
    { Real 'ping -n 4 github.com' { Native ping '-n 4 github.com' } },
    { Real 'Test-NetConnection registry.npmjs.org -Port 443' { Test-NetConnection registry.npmjs.org -Port 443 -WarningAction SilentlyContinue | Format-List ComputerName, RemoteAddress, RemotePort, TcpTestSucceeded | Out-Host } },
    { Real 'Invoke-RestMethod https://api.github.com/repos/dotnet/aspnetcore | Select-Object full_name, stargazers_count, forks_count, open_issues_count, pushed_at' {
        Invoke-RestMethod https://api.github.com/repos/dotnet/aspnetcore -TimeoutSec 6 | Select-Object full_name, stargazers_count, forks_count, open_issues_count, pushed_at | Format-List | Out-Host } },
    { Real 'Invoke-RestMethod https://api.github.com/repos/angular/angular | Select-Object full_name, stargazers_count, forks_count, open_issues_count' {
        Invoke-RestMethod https://api.github.com/repos/angular/angular -TimeoutSec 6 | Select-Object full_name, stargazers_count, forks_count, open_issues_count, pushed_at | Format-List | Out-Host } },
    { Real 'git --version; dotnet --version; node -v; java -version' { Native git '--version'; Native dotnet '--version'; Native node '-v'; Native java '-version' } },
    { Real 'Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed' {
        Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed | Format-List | Out-Host } },
    { Real 'Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, VideoModeDescription' {
        Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, VideoModeDescription | Format-List | Out-Host } },
    { Real 'kubectl version --client' { Native kubectl 'version --client' } }
  )
  Run-Shuffled $eps
}

function Scene-RHex {
  $f = Get-ChildItem $Cwd -Recurse -Depth 6 -Filter *.dll -File -ErrorAction SilentlyContinue |
       Where-Object { $_.FullName -match '\\bin\\' -and $_.FullName -notmatch 'node_modules' } | Select-Object -First 1
  if (-not $f) { $f = Get-Item -Force (Join-Path $Cwd '.git\index') }
  if (-not $f) { return }
  $rel = Resolve-Path -Relative $f.FullName
  Type-Real "Format-Hex -Path $rel | Select-Object -First 400"
  $fs = [IO.File]::Open($f.FullName, 'Open', 'Read', 'ReadWrite')
  try {
    $buf = New-Object byte[] 16; $off = 0
    while ((Alive) -and $off -lt 400 * 16 -and ($n = $fs.Read($buf, 0, 16)) -gt 0) {
      Say ('{0:X8}   ' -f $off) DarkGray
      for ($i = 0; $i -lt 16; $i++) { if ($i -lt $n) { $col = if ($buf[$i] -eq 0) { 'DarkGray' } else { 'Cyan' }; Say ('{0:X2} ' -f $buf[$i]) $col } else { Say '   ' } }
      $asc = -join (0..($n - 1) | ForEach-Object { $b = $buf[$_]; if ($b -ge 32 -and $b -lt 127) { [char]$b } else { '.' } })
      Line "  $asc" Green
      $off += 16; Nap (Rand 3 18)
    }
  } finally { $fs.Close() }
}

function Scene-Probe {
  $urls = @('https://github.com', 'https://api.github.com', 'https://www.nuget.org', 'https://registry.npmjs.org', 'https://angular.dev', 'https://learn.microsoft.com', 'https://www.google.com', 'https://www.cloudflare.com', 'https://stackoverflow.com', 'https://dotnet.microsoft.com', 'https://pub.dev', 'https://hub.docker.com')
  Type-Real 'foreach ($u in $endpoints) { Measure-Endpoint $u }   # live HTTPS probe'
  while (Alive) {
    $u = Pick $urls; $hostName = ([Uri]$u).Host
    $ip = try { ([Net.Dns]::GetHostAddresses($hostName) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1).IPAddressToString } catch { '?' }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $code = 0
    try { $rq = [Net.HttpWebRequest]::Create($u); $rq.Method = 'HEAD'; $rq.Timeout = 4000; $rq.UserAgent = 'probe'; $rs = $rq.GetResponse(); $code = [int]$rs.StatusCode; $rs.Close() }
    catch [Net.WebException] { if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode; $_.Exception.Response.Close() } }
    $ms = $sw.ElapsedMilliseconds
    $sc = if ($code -eq 0) { 'Red' } elseif ($code -ge 400) { 'Yellow' } else { 'Green' }
    Say "[$(Stamp)] " DarkGray; Say 'HEAD ' Yellow; Say ('{0,-34}' -f $u) White; Say ('{0,-16}' -f $ip) DarkCyan
    Say ('{0,4} ' -f $(if ($code) { $code } else { 'ERR' })) $sc; Line ('{0,5} ms' -f $ms) $(if ($ms -gt 600) { 'Yellow' } else { 'Gray' })
    Nap (Rand 60 300)
  }
}

function Scene-RMonitor {
  [Console]::CursorVisible = $false; Clear-Host
  $ncpu = [Environment]::ProcessorCount
  $prev = @{}; $t0 = Get-Date
  foreach ($p in Get-Process) { if ($p.TotalProcessorTime) { $prev[$p.Id] = $p.TotalProcessorTime.TotalMilliseconds } }
  $os0 = Get-CimInstance Win32_OperatingSystem
  while (Alive) {
    $cores = @(Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor | Where-Object { $_.Name -ne '_Total' } | Sort-Object { [int]$_.Name })
    $os = Get-CimInstance Win32_OperatingSystem
    $now = Get-Date; $dt = ($now - $t0).TotalMilliseconds; $t0 = $now
    $rows = foreach ($p in Get-Process) {
      $cpu = 0; if ($p.TotalProcessorTime) { $ms = $p.TotalProcessorTime.TotalMilliseconds; if ($prev.ContainsKey($p.Id)) { $cpu = ($ms - $prev[$p.Id]) / $dt / $ncpu * 100 }; $prev[$p.Id] = $ms }
      [pscustomobject]@{ Id = $p.Id; Name = $p.ProcessName; Cpu = [math]::Max(0, $cpu); Ws = $p.WorkingSet64; Th = $p.Threads.Count }
    }
    $w = [Console]::WindowWidth - 1; $h = [Console]::WindowHeight - 1
    [Console]::SetCursorPosition(0, 0)
    $half = [int][Math]::Floor($w / 2); $bw = [Math]::Max(4, $half - 13)
    for ($i = 0; $i -lt $cores.Count; $i += 2) {
      for ($j = 0; $j -lt 2 -and $i + $j -lt $cores.Count; $j++) { Draw-Bar ('{0,3}' -f ($i + $j)) ([double]$cores[$i + $j].PercentProcessorTime) $bw; Say ' ' }
      Line
    }
    $memPct = ($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / $os.TotalVisibleMemorySize * 100
    $comPct = ($os.TotalVirtualMemorySize - $os.FreeVirtualMemory) / $os.TotalVirtualMemorySize * 100
    Draw-Bar 'Mem' $memPct ($w - 12); Line
    Draw-Bar 'Com' $comPct ($w - 12); Line; Line
    $up = (Get-Date) - $os.LastBootUpTime
    Line (Fit ("  Tasks: {0}, {1} thr   RAM {2:N1}/{3:N1} GB   Uptime: {4}d {5:hh\:mm\:ss}" -f @($rows).Count, ($rows | Measure-Object Th -Sum).Sum, (($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB), ($os.TotalVisibleMemorySize / 1MB), $up.Days, $up) $w) Cyan
    Line
    [Console]::BackgroundColor = 'DarkGreen'; Say (Fit '    PID  CPU%    MEM(MB)  THR  Command' $w) Black; [Console]::BackgroundColor = 'Black'; Line
    foreach ($r in ($rows | Sort-Object Cpu, Ws -Descending)) {
      if ([Console]::CursorTop -ge $h - 1) { break }
      $s = Fit ('{0,7} {1,5:0.0} {2,10:N0} {3,4}  {4}' -f $r.Id, $r.Cpu, ($r.Ws / 1MB), $r.Th, $r.Name) $w
      $col = if ($r.Cpu -gt 20) { 'Red' } elseif ($r.Cpu -gt 5) { 'Yellow' } else { 'Gray' }
      Line $s $col
    }
    Nap 600
  }
}

function Scene-RFlash {
  $cmds = @(
    { Real 'git --version' { Native git '--version' } }, { Real 'dotnet --version' { Native dotnet '--version' } },
    { Real 'node -v' { Native node '-v' } }, { Real 'npm -v' { Native cmd.exe '/c npm -v' } },
    { Real 'ng version --version' { Native cmd.exe '/c ng --version' } }, { Real 'gh --version' { Native gh '--version' } },
    { Real 'ping -n 2 1.1.1.1' { Native ping '-n 2 1.1.1.1' } }, { Real '[Environment]::ProcessorCount' { [Environment]::ProcessorCount | Out-Host } },
    { Real 'Get-Date -Format o' { Get-Date -Format o | Out-Host } }, { Real 'java -version' { Native java '-version' } }
  )
  & (Pick $cmds); & (Pick $cmds)
}

function Scene-RCode {
  $files = @(& git -C $Cwd ls-files '*.cs' '*.ts' '*.dart' '*.html' '*.scss' '*.razor' 2>$null | Where-Object { $_ -notmatch '(\.min\.|\.d\.ts$|Migrations[\\/]|\.Designer\.cs$|\.g\.cs$)' })
  if (-not $files) { Scene-RGit; return }
  $kw = '^(public|private|protected|internal|static|readonly|async|await|return|class|interface|record|enum|struct|new|var|const|let|import|export|from|if|else|for|foreach|while|switch|case|break|continue|try|catch|finally|throw|using|namespace|void|this|base|override|virtual|abstract|sealed|get|set|init|true|false|null|function|extends|implements|constructor|final|late|required|default|typeof|in|of|is|as|where|select|yield|partial|string|int|bool|decimal|double|long|Task|any|number|boolean)$'
  $w = [Console]::WindowWidth - 1
  while (Alive) {
    $f = Pick $files; $path = Join-Path $Cwd $f
    $lines = @(Get-Content -LiteralPath $path -TotalCount 400 -Encoding UTF8)
    if ($lines.Count -lt 8) { continue }
    $start = if ($lines.Count -gt 70) { Rand 0 ($lines.Count - 60) } else { 0 }
    # the console font can't shape Arabic (it shows as boxes), so skip chunks that have it
    if (($lines[$start..([Math]::Min($lines.Count, $start + 60) - 1)] -join "`n") -match '[؀-ۿ]') { $tries++; if ($tries -lt 8) { continue } }
    $tries = 0
    Type-Real "Get-Content $f | Select-Object -Skip $start -First 60"
    Line ("  -- $f " + ('-' * [Math]::Max(0, $w - $f.Length - 7))) DarkGray
    $end = [Math]::Min($lines.Count, $start + 60)
    for ($i = $start; $i -lt $end; $i++) {
      if (-not (Alive)) { break }
      $text = $lines[$i].Replace("`t", '    '); if ($text.Length -gt $w - 7) { $text = $text.Substring(0, $w - 7) }
      Say ('{0,5} ' -f ($i + 1)) DarkGray; Say ([string][char]0x2502) DarkGray
      foreach ($m in [regex]::Matches($text, '//.*$|"[^"]*"?|''[^'']*''?|`[^`]*`?|@\w+|\b\d+(\.\d+)?\b|\b[A-Za-z_]\w*\b|<\/?[\w-]+|\s+|.')) {
        $t = $m.Value
        $c = if ($t.StartsWith('//')) { 'DarkGreen' } elseif ($t -match '^["''`]') { 'DarkYellow' } elseif ($t -match '^@') { 'Yellow' }
             elseif ($t -match '^\d') { 'Green' } elseif ($t -match '^</?[\w-]') { 'Cyan' } elseif ($t -cmatch $kw) { 'Blue' }
             elseif ($t -cmatch '^[A-Z]\w*$') { 'Cyan' } elseif ($t -match '^\w') { 'Gray' } else { 'DarkGray' }
        Say $t $c
      }
      Line; Nap (Rand 6 26)
    }
    Line; Nap (Rand 150 400)
  }
}

function Scene-RCommits {
  $repos = @(); $rf = Join-Path $PSScriptRoot 'bin\repos.txt'
  if (Test-Path $rf) { $repos = @(Get-Content $rf | Where-Object { $_ } | ForEach-Object { $_.Split('|')[0] }) }
  if (-not $repos) { $repos = @($Cwd) }
  Type-Real 'Get-Repos | % { git -C $_ log --all --format="%ct|%h|%s" -n 40 } | Sort-Object -Descending   # all repos, one timeline'
  $palette = @('Cyan', 'Magenta', 'Yellow', 'Green', 'Blue', 'Red', 'DarkCyan', 'DarkYellow', 'DarkMagenta', 'White')
  $all = New-Object System.Collections.Generic.List[object]
  $k = 0
  foreach ($r in $repos) {
    $name = Split-Path $r -Leaf; $col = $palette[$k % $palette.Count]; $k++
    foreach ($l in @(& git -C $r --no-pager log --all --format='%ct|%h|%s' -n 40 2>$null)) {
      $a = $l.Split('|', 3); if ($a.Count -lt 3) { continue }
      $all.Add([pscustomobject]@{ T = [long]$a[0]; H = $a[1]; S = $a[2]; R = $name; C = $col })
    }
  }
  $sorted = @($all | Sort-Object T -Descending)
  $w = [Console]::WindowWidth - 1; $epoch = [DateTime]'1970-01-01'
  Line ("  {0} commits from {1} repos" -f $sorted.Count, $repos.Count) DarkGray
  $i = 0
  while ((Alive) -and $sorted.Count) {
    $c = $sorted[$i % $sorted.Count]; $i++
    $d = $epoch.AddSeconds($c.T).ToLocalTime().ToString('yyyy-MM-dd HH:mm')
    Say ([string][char]0x25CF + ' ') $c.C; Say "$d " DarkGray; Say ('{0} ' -f $c.H) Yellow; Say ('{0,-18} ' -f (Fit $c.R 18)) $c.C
    Line (Fit $c.S ([Math]::Max(0, $w - 46))) White
    Nap (Rand 25 110)
  }
}

function Scene-Boot {
  [Console]::CursorVisible = $false; Clear-Host
  $w = [Console]::WindowWidth - 1
  function Ok([string]$what, [string]$val = '') {
    Say '[ ' DarkGray; Say ' OK ' Green; Say ' ] ' DarkGray; Say (Fit $what 34) White; Line (Fit $val ([Math]::Max(0, $w - 41))) Cyan; Nap (Rand 40 140)
  }
  $hdr = @('DEVACTION OS  //  BOOT SEQUENCE', 'TOOLCHAIN  //  LINKING', 'WORKSPACE  //  INDEXING')[$Part % 3]
  Line ('=' * $w) DarkCyan; Line ("  $hdr   " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff')) Cyan; Line ('=' * $w) DarkCyan; Line
  switch ($Part % 3) {
    0 {
      # per-core load is a slow first WMI call (~2-4 s): start it in the background and draw it last
      $bg = [PowerShell]::Create().AddScript({ @(Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor | Where-Object { $_.Name -ne '_Total' } | Sort-Object { [int]$_.Name } | ForEach-Object { "$($_.Name)|$($_.PercentProcessorTime)" }) })
      $bgRun = $bg.BeginInvoke()
      $os = Get-CimInstance Win32_OperatingSystem; $cpu = @(Get-CimInstance Win32_Processor)[0]
      $gpu = @(Get-CimInstance Win32_VideoController | ForEach-Object Name) -join ' + '
      Ok 'kernel' "$($os.Caption) $($os.Version)"
      Ok 'cpu' "$($cpu.Name.Trim())  [$($cpu.NumberOfCores)C/$($cpu.NumberOfLogicalProcessors)T]"
      Ok 'memory' ('{0:N1} GB physical' -f ($os.TotalVisibleMemorySize / 1MB))
      Ok 'gpu' $gpu
      Add-Type -AssemblyName System.Windows.Forms
      foreach ($s in [Windows.Forms.Screen]::AllScreens) { Ok "display $($s.DeviceName.TrimStart('\.'))" "$($s.Bounds.Width)x$($s.Bounds.Height)" }
      foreach ($n in Get-NetAdapter -Physical | Where-Object Status -eq 'Up') { Ok "net $($n.Name)" "$($n.LinkSpeed)" }
      Line; Say '  sampling cores ' DarkGray
      while (-not $bgRun.IsCompleted -and (Alive)) { Say '.' DarkGray; Nap 120 }
      Line
      $load = if ($bgRun.IsCompleted) { @($bg.EndInvoke($bgRun)) } else { @() }
      $bw = [Math]::Max(10, [Math]::Min(60, $w - 24))
      foreach ($c in $load) {
        $a = ([string]$c).Split('|'); $pct = [double]$a[1]; $n = [Math]::Max(1, [int]($bw * $pct / 100))
        $col = if ($pct -gt 70) { 'Red' } elseif ($pct -gt 35) { 'Yellow' } else { 'Green' }
        Say ('  core {0,2} ' -f $a[0]) DarkGray; Say ($BAR * $n) $col; Say ($BAR0 * ($bw - $n)) DarkGray; Line (' {0,3}%' -f [int]$pct) White; Nap 25
      }
    }
    1 {
      # no Select-Object -First here: in PS 5.1 it can silently stop the whole script
      $tools = @(@('git', 'git --version'), @('dotnet', 'dotnet --version'), @('node', 'node -v'), @('npm', 'npm -v'),
                 @('java', 'java -version'), @('kubectl', 'kubectl version --client'), @('docker', 'docker --version'), @('gh', 'gh --version'))
      foreach ($t in $tools) {
        if (-not (Get-Command $t[0] -ErrorAction SilentlyContinue)) { continue }
        Say '  linking ' DarkGray; Say $t[0] Yellow; Say ' '; foreach ($q in 1..(Rand 6 14)) { Say $BAR Magenta; Nap 15 }; Line
        $out = @(& cmd.exe /c "$($t[1]) 2>&1")
        $v = if ($out.Count) { ([string]$out[0]).Trim() } else { '' }
        Ok $t[0] $v
      }
    }
    2 {
      $st = Get-Stats
      if ($st) {
        foreach ($r in $st.List) {
          Say '  scan ' DarkGray; Say (Fit (Split-Path $r.Path -Leaf) 26) Yellow
          $bw = [Math]::Max(6, [Math]::Min(30, $w - 60)); $third = [int]($bw / 3)
          foreach ($q in 1..3) { Say ($BAR * $(if ($q -eq 3) { $bw - 2 * $third } else { $third })) Cyan; Nap 16 }
          Line ('  {0,6:N0} commits {1,7:N0} files' -f $r.Commits, $r.Files) White
        }
        Line; Ok 'workspace' ('{0} repos  {1:N0} commits  {2:N0} files' -f $st.Repos, $st.Commits, $st.Files)
      } else { Ok 'workspace' $Cwd }
    }
  }
  Line; $rows = @(Get-BigRows 'READY' 2)
  if ([Console]::CursorTop + 6 -lt [Console]::WindowHeight) { Show-Big $rows Green ([Console]::CursorTop) }
  while (Alive) { Nap 100 }
}

function Scene-Glitch {
  [Console]::CursorVisible = $false; Clear-Host
  $w = [Console]::WindowWidth; $h = [Console]::WindowHeight - 1
  $chars = '#@%&$*+=-:;|/\<>{}[]01ABCDEFXYZ' + $FULL + $LITE
  $frames = foreach ($f in 1..4) { $sb = New-Object System.Text.StringBuilder; for ($i = 0; $i -lt $w * $h; $i++) { if ($rnd.Next(3) -eq 0) { [void]$sb.Append($chars[$rnd.Next($chars.Length)]) } else { [void]$sb.Append(' ') } }; $sb.ToString() }
  $cols = @('Red', 'Cyan', 'Magenta', 'White', 'Green', 'Yellow')
  foreach ($k in 1..10) { [Console]::SetCursorPosition(0, 0); [Console]::ForegroundColor = (Pick $cols); [Console]::Write($frames[$k % 4]); Nap 45 }
  $rows = @(Get-BigRows $Text 4); $vs = Get-RowH $rows $Text
  while (Alive) {
    Clear-Host
    Show-Big $rows Red -1 $vs (Rand -3 4); Nap 40
    Show-Big $rows Cyan -1 $vs (Rand -2 3); Nap 40
    Show-Big $rows White -1 $vs 0; Nap (Rand 120 320)
  }
}

# ---------- run ----------
$map = @{
  boot = 'Scene-Boot'; glitch = 'Scene-Glitch'; rcode = 'Scene-RCode'; rcommits = 'Scene-RCommits'
  rgit = 'Scene-RGit'; rdotnet = 'Scene-RDotnet'; rnode = 'Scene-RNode'; rflutter = 'Scene-RFlutter'; rsys = 'Scene-RSys'
  rhex = 'Scene-RHex'; probe = 'Scene-Probe'; rmonitor = 'Scene-RMonitor'; rflash = 'Scene-RFlash'
  build = 'Scene-Build'; ng = 'Scene-Ng'; docker = 'Scene-Docker'; tests = 'Scene-Tests'; matrix = 'Scene-Matrix'
  monitor = 'Scene-Monitor'; api = 'Scene-Api'; git = 'Scene-Git'; hex = 'Scene-Hex'; sql = 'Scene-Sql'
  k8s = 'Scene-K8s'; deploy = 'Scene-Deploy'; curl = 'Scene-Curl'; flash = 'Scene-Flash'; banner = 'Scene-Banner'
}
$fn = $map[$Type]; if (-not $fn) { $fn = 'Scene-Build' }
try {
  while (Alive) { & $fn; Nap (Rand 150 600) }
} finally { [Console]::ResetColor() }
