# Acts in LFS from a shell, for an AI assistant or a script: commands, clicks, keys, pictures, and an AI driver's car driven along the road.
# AGENTS.md, Acting in LFS yourself, tells when. Windows PowerShell, dot-sourced, its functions there from then on:
#   . .\lfs.ps1; Send-Lfs '/sp', '/track BL1', '/ai', '/ready'; Start-Sleep 7; Drive-Lfs -Lap 2 -Stop; Save-Lfs "$env:TEMP\now.png"; $LfsTcp.Close()
# LFS needs its InSim port open: run_in_lfs of LfsUI Studio starts it so, and so does -Start here, when none runs; else /insim=29999 on its command line
param([string]$Address = '127.0.0.1', [int]$Port = 29999, [string]$Admin = '', [switch]$Start)
Add-Type -AssemblyName System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public static class LfsWin {
  [StructLayout(LayoutKind.Sequential)] public struct Box { public int L, T, W, H; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string name, IntPtr title);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr wnd, int msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr wnd, out Box box);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr wnd, IntPtr dc, uint flags);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr wnd);
  [DllImport("user32.dll")] static extern IntPtr GetShellWindow();
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr wnd, IntPtr id);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool on);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  public static void Front(IntPtr wnd) { uint t = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero), me = GetCurrentThreadId(); IntPtr was = GetForegroundWindow(); AttachThreadInput(me, t, true); SetForegroundWindow(wnd); if (GetForegroundWindow() == was) SetForegroundWindow(GetShellWindow()); AttachThreadInput(me, t, false); } }'
# LFS comes to the front as it starts, and takes the mouse: the window that was there gets it back at once, else the desktop has it. Who
# brings LFS to the front again and again wants it there
if ($Start -and -not (Get-Process LFS -ErrorAction SilentlyContinue)) {
  $exe = (Get-ItemProperty 'Registry::HKEY_CLASSES_ROOT\lfs\shell\open\command').'(default)' -replace '"' -replace '(?i)(\\LFS\.exe).*$', '$1'; $front = [LfsWin]::GetForegroundWindow()
  Start-Process $exe "/insim=$Port" -WorkingDirectory (Split-Path $exe); $end = (Get-Date).AddSeconds(40); $quiet = (Get-Date).AddSeconds(6); $times = 0
  while ((Get-Date) -lt $end) { $w = [LfsWin]::FindWindow('LFS', [IntPtr]::Zero); $f = [LfsWin]::GetForegroundWindow(); if ($w -ne [IntPtr]::Zero -and $f -eq $w) { if (++$times -gt 3) { break }; [LfsWin]::Front($front); $quiet = (Get-Date).AddSeconds(4) } elseif ($f -ne [IntPtr]::Zero) { $front = $f }
    if ((Get-Date) -gt $quiet -and [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Where({ $_.Port -eq $Port }).Count) { break }; Start-Sleep -Milliseconds 40 } }
$LfsTcp = New-Object Net.Sockets.TcpClient $Address, $Port; $LfsNet = $LfsTcp.GetStream()
function Write-Lfs([byte[]]$Packet) { $LfsNet.Write($Packet, 0, $Packet.Length) }
function New-LfsPacket([int]$Size, [int]$Type, [hashtable]$Texts) { $p = New-Object byte[] $Size; $p[0] = $Size / 4; $p[1] = $Type
  foreach ($at in $Texts.Keys) { [Text.Encoding]::ASCII.GetBytes($Texts[$at]).CopyTo($p, $at) }; , $p }
# The next packet of one of these types within some seconds, else nothing. LFS's question whether we are there is answered
function Read-Lfs([int[]]$Types, [double]$Seconds = 3) { $end = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $end) { if (-not $LfsNet.DataAvailable) { Start-Sleep -Milliseconds 10; continue }
    $n = $LfsNet.ReadByte() * 4; $p = New-Object byte[] $n; $at = 1; while ($at -lt $n) { $at += $LfsNet.Read($p, $at, $n - $at) }
    if ($p[1] -eq 3 -and $p[3] -eq 0) { Write-Lfs 1, 3, 0, 0 }; if ($Types -contains $p[1]) { return , $p } } }
# Commands, or lines of the chat, up to 63 characters each, a second apart
function Send-Lfs([string[]]$Lines) { foreach ($l in $Lines) { Write-Lfs (New-LfsPacket 68 13 @{ 4 = $l }); Start-Sleep 1 } }
# LFS's state (IS_STA) as it is now, its track the one chosen last, also when none is loaded yet: it tells it by itself too, and one of those may still wait to be read
function Read-LfsState { Write-Lfs 1, 3, 7, 7; do { $p = Read-Lfs 5 } while ($p -and $p[2] -ne 7); , $p }
function Get-Lfs { $p = Read-LfsState; if ($p) { $f = [BitConverter]::ToUInt16($p, 8)
  [pscustomobject]@{ Track = [Text.Encoding]::ASCII.GetString($p, 20, 6).Trim([char]0); InGame = [bool]($f -band 1); Multiplayer = [bool]($f -band 512)
    Laps = $p[17]; Cars = $p[12]; Connections = $p[13]; Race = 'none', 'race', 'qualifying' | Select-Object -Index $p[15] } } }
# Where the cars are now: metres, km/h, the heading in degrees (0 north, to the left)
function Get-LfsCars { while ($LfsNet.DataAvailable) { [void](Read-Lfs 0 0.02) }; $p = Read-Lfs 38; if ($p) { for ($i = 0; $i -lt $p[3]; $i++) { $c = 4 + 28 * $i
  [pscustomobject]@{ Plid = $p[$c + 4]; Lap = [BitConverter]::ToUInt16($p, $c + 2); X = [BitConverter]::ToInt32($p, $c + 8) / 65536; Y = [BitConverter]::ToInt32($p, $c + 12) / 65536
    Speed = [BitConverter]::ToUInt16($p, $c + 20) / 32768 * 360; Heading = [BitConverter]::ToUInt16($p, $c + 24) * 180 / 32768 } } } }
function Get-LfsWindow { $w = [LfsWin]::FindWindow('LFS', [IntPtr]::Zero); if ($w -eq [IntPtr]::Zero) { throw 'No LFS on this computer' }; $w }
function Get-LfsPoint([double]$X, [double]$Y) { $b = New-Object LfsWin+Box; [void][LfsWin]::GetClientRect((Get-LfsWindow), [ref]$b)
  [IntPtr](([int]($Y * $b.H / 200) -shl 16) -bor [int]($X * $b.W / 200)) }
function Post-Lfs([int]$Msg, [int]$W, [IntPtr]$L) { [void][LfsWin]::PostMessage((Get-LfsWindow), $Msg, [IntPtr]$W, $L); Start-Sleep -Milliseconds 40 }
# A click at a place in LFS's units
function Click-Lfs([double]$X, [double]$Y) { $at = Get-LfsPoint $X $Y; 1..3 | ForEach-Object { Post-Lfs 0x200 0 $at }; Post-Lfs 0x201 1 $at; Post-Lfs 0x202 0 $at; Start-Sleep -Milliseconds 300 }
# A key by its Windows code: 27 Esc, 13 Enter, a letter its capital's (0x53 S)
function Press-Lfs([int]$Key) { Post-Lfs 0x100 $Key 1; if ($Key -ge 65 -and $Key -le 90) { Post-Lfs 0x102 ($Key + 32) 1 }; Post-Lfs 0x101 $Key 1; Start-Sleep -Milliseconds 200 }
function Save-Lfs([string]$File) { $b = New-Object LfsWin+Box; $w = Get-LfsWindow; [void][LfsWin]::GetClientRect($w, [ref]$b); $m = New-Object Drawing.Bitmap $b.W, $b.H
  $g = [Drawing.Graphics]::FromImage($m); $dc = $g.GetHdc(); [void][LfsWin]::PrintWindow($w, $dc, 3); $g.ReleaseHdc($dc); $g.Dispose(); $m.Save($File); $m.Dispose() }
# The road round a track from LFS's own files on this computer, from the finish line on: the line to drive, in metres, and how fast each place can be taken
function Get-LfsPath([string]$Track, [double]$Grip) { $d = [IO.File]::ReadAllBytes((Split-Path (Get-Process LFS | Select-Object -First 1).Path) + "\data\smx\$Track.pth")
  $head, $size, $line = if ([Text.Encoding]::ASCII.GetString($d, 0, 6) -eq 'SRPATH') { 56, 44, 24 } else { 16, 40, 12 }; $n = [int](($d.Length - $head) / $size); $first = [BitConverter]::ToInt32($d, $line)
  $px = New-Object double[] $n; $py = New-Object double[] $n; $pz = New-Object double[] $n; $ax = New-Object double[] $n; $ay = New-Object double[] $n; $pit = New-Object bool[] $n; $pl = New-Object double[] $n; $pr = New-Object double[] $n
  for ($i = 0; $i -lt $n; $i++) { $o = $head + $i * $size; if ($size -eq 44) { $pit[$i] = [BitConverter]::ToInt32($d, $o) -eq 8; $o += 4 }
    $px[$i] = [BitConverter]::ToInt32($d, $o) / 65536; $py[$i] = [BitConverter]::ToInt32($d, $o + 4) / 65536; $pz[$i] = [BitConverter]::ToInt32($d, $o + 8) / 65536; $ax[$i] = [BitConverter]::ToSingle($d, $o + 12); $ay[$i] = [BitConverter]::ToSingle($d, $o + 16)
    # 3.5 m at least to the edges of the road, as the line touches them; in the middle where there is no room for that
    $l = [BitConverter]::ToSingle($d, $o + 32) + 3.5; $r = [BitConverter]::ToSingle($d, $o + 36) - 3.5; $m = if ($l -gt $r) { ($l + $r) / 2 } else { [Math]::Max($l, [Math]::Min($r, 0.0)) }; $px[$i] += $ay[$i] * $m; $py[$i] -= $ax[$i] * $m; $pl[$i] = $l - $m - 1.5; $pr[$i] = $r - $m + 1.5 }
  if ($first -lt 0 -or $first -ge $n) { throw "$Track has no road to follow" }
  # To the next node; where a piece of road ends, to the nearest one ahead that is not the pit lane
  $steps = for ($i = 0; $i -lt $n - 1; $i++) { [Math]::Sqrt(($px[$i + 1] - $px[$i]) * ($px[$i + 1] - $px[$i]) + ($py[$i + 1] - $py[$i]) * ($py[$i + 1] - $py[$i])) }; $gap = 3 * ($steps | Sort-Object)[[int]($n / 2)]
  $loop = New-Object Collections.ArrayList; $i = $first
  do { [void]$loop.Add($i); $j = $i + 1; if ($j -lt $n -and -not $pit[$j] -and $steps[$i] -le $gap -and $ax[$i] * $ax[$j] + $ay[$i] * $ay[$j] -gt 0.5 -and ($px[$j] - $px[$i]) * $ax[$i] + ($py[$j] - $py[$i]) * $ay[$i] -gt 0) { $i = $j; continue }
    $j = -1; $least = 60.0; for ($k = 0; $k -lt $n; $k++) { if ($k -eq $i -or $pit[$k]) { continue }; $dx = $px[$k] - $px[$i]; $dy = $py[$k] - $py[$i]; $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      if ($r -gt 0.5 -and $r -lt $least -and $dx * $ax[$i] + $dy * $ay[$i] -ge 0.5 * $r -and $ax[$i] * $ax[$k] + $ay[$i] * $ay[$k] -ge 0.5) { $least = $r; $j = $k } }; $i = $j } while ($i -ge 0 -and $i -ne $first -and $loop.Count -le $n)
  if ($i -ne $first) { throw "$Track is no circuit" }
  $n = $loop.Count; $x = New-Object double[] $n; $y = New-Object double[] $n; $z = New-Object double[] $n; $s = New-Object double[] $n; $v = New-Object double[] $n; $a = New-Object double[] $n; $l = New-Object double[] $n; $m = New-Object double[] $n
  for ($i = 0; $i -lt $n; $i++) { $k = $loop[$i]; $x[$i] = $px[$k]; $y[$i] = $py[$k]; $z[$i] = $pz[$k]; $l[$i] = $pl[$k]; $m[$i] = $pr[$k]; $a[$i] = [Math]::Atan2(-$ax[$k], $ay[$k]) }
  for ($i = 0; $i -lt $n; $i++) { $j = ($i + 1) % $n; $s[$i] = [Math]::Max(0.1, [Math]::Sqrt(($x[$j] - $x[$i]) * ($x[$j] - $x[$i]) + ($y[$j] - $y[$i]) * ($y[$j] - $y[$i]))) }
  for ($i = 0; $i -lt $n; $i++) { $b = ($i + $n - 2) % $n; $f = ($i + 2) % $n; $turn = [Math]::Abs([Math]::IEEERemainder($a[$f] - $a[$b], 2 * [Math]::PI)); $way = $s[$b] + $s[($b + 1) % $n] + $s[$i] + $s[($i + 1) % $n]
    # Over a crest the car gets light
    $b = ($i + $n - 3) % $n; $f = ($i + 3) % $n; $up = 0..2 | ForEach-Object -Begin { $q = 0.0 } -Process { $q += $s[($b + $_) % $n] } -End { $q }; $on = 0..2 | ForEach-Object -Begin { $q = 0.0 } -Process { $q += $s[($i + $_) % $n] } -End { $q }; $crest = (($z[$i] - $z[$b]) / $up - ($z[$f] - $z[$i]) / $on) * 2 / ($up + $on)
    $v[$i] = [Math]::Min([Math]::Sqrt($Grip / [Math]::Max(0.0005, $turn / $way)), [Math]::Sqrt(0.5 * $Grip / [Math]::Max(0.0003, $crest))) }
  # Slow enough in time for what comes: twice round, from the end
  for ($k = 2 * $n - 1; $k -ge 0; $k--) { $i = $k % $n; $j = ($i + 1) % $n; $v[$i] = [Math]::Min($v[$i], [Math]::Sqrt($v[$j] * $v[$j] + 1.2 * $Grip * $s[$i])) }
  @{ X = $x; Y = $y; Step = $s; Speed = $v; Angle = $a; Left = $l; Right = $m; Count = $n } }
# Drives an AI driver's car (-Plid; else the last one that came) along the road, for some seconds or until it begins the lap -Lap, at -Top km/h at most,
# by InSim alone: no mouse, no key, LFS need not be in front. -Stop brings it to a halt then; else it rolls on, until it is driven again. Grip (m/s2) is
# what it asks of the tyres in a bend: 5 is careful. Gives how it went: FarthestOff metres from the line, Spun when it turned round, Contacts as LFS
# counts them. It follows a slower car ahead, or passes it where there is room;
# Trace takes a line for each step
function Drive-Lfs([double]$Seconds = 60, [int]$Lap = 0, [double]$Top = 120, [double]$Grip = 5, [int]$Plid = 0, [switch]$Stop, [Collections.ArrayList]$Trace) {
  while ($LfsNet.DataAvailable) { [void](Read-Lfs 0 0.02) }; $st = Read-LfsState; $path = Get-LfsPath ([Text.Encoding]::ASCII.GetString($st, 20, 6).Trim([char]0)) $Grip
  if (-not $Plid) { Write-Lfs 1, 3, 8, 14; while ($p = Read-Lfs 21 0.7) { if ($p[5] -band 2) { $Plid = $p[3] } } }; if (-not $Plid) { throw 'No AI driver in the race: Send-Lfs /ai first, and /track before it when LFS has just started' }
  $set = { param([hashtable]$Inputs) $a = New-Object byte[] (4 + 4 * $Inputs.Count); $a[0] = $a.Length / 4; $a[1] = 68; $a[3] = $Plid; $i = 4; foreach ($k in $Inputs.Keys) { $a[$i] = $k; [BitConverter]::GetBytes([uint16]$Inputs[$k]).CopyTo($a, $i + 2); $i += 4 }; Write-Lfs $a }
  & $set @{ 253 = 8 + 512 } # its gears and clutch are automatic
  $end = (Get-Date).AddSeconds($Seconds); $at = -1; $far = 0.0; $fast = 0.0; $spun = $false; $moved = Get-Date; $halt = $false; $lapNow = 0; $place = 0; $back = [DateTime]::MinValue; $aside = 0.0; $pass = 0; $side = 1; $chosen = $null; $hits = 0; $foot = 0.0; $up = 0.0; $was = 0.0; $last = Get-Date
  while ($true) { $c = $null; $cars = @{}; do { $p = Read-Lfs 38, 50 1; if (-not $p) { continue }; if ($p[1] -eq 50) { if ($p[$p.Length - 32] -eq $Plid -or $p[$p.Length - 16] -eq $Plid) { $hits++ }; continue }
      for ($i = 0; $i -lt $p[3]; $i++) { $k = 4 + 28 * $i; if ($p[$k + 4] -eq $Plid) { $c = $k; $q = $p } else { $cars[$p[$k + 4]] = ([BitConverter]::ToInt32($p, $k + 8) / 65536), ([BitConverter]::ToInt32($p, $k + 12) / 65536), ([BitConverter]::ToUInt16($p, $k + 20) / 327.68) } } } while ($LfsNet.DataAvailable -or ($p -and $null -eq $c)); if ($null -eq $c) { break }
    $x = [BitConverter]::ToInt32($q, $c + 8) / 65536; $y = [BitConverter]::ToInt32($q, $c + 12) / 65536; $v = [BitConverter]::ToUInt16($q, $c + 20) / 327.68; $h = [BitConverter]::ToUInt16($q, $c + 24) * [Math]::PI / 32768; $now = Get-Date
    $lapNow = [BitConverter]::ToUInt16($q, $c + 2); $place = $q[$c + 5]; if ($now -gt $end -or ($Lap -and $lapNow -ge $Lap)) { if ($Stop -and $v -gt 0.3 -and $now -lt $end.AddSeconds(15)) { $halt = $true } else { break } }
    # The node nearest to the car: of all at first, then of those around the last one
    $from, $to = if ($at -lt 0) { 0, ($path.Count - 1) } else { ($at - 5), ($at + 30) }; $near = 1e9
    for ($k = $from; $k -le $to; $k++) { $i = ($k + $path.Count) % $path.Count; $r = ($path.X[$i] - $x) * ($path.X[$i] - $x) + ($path.Y[$i] - $y) * ($path.Y[$i] - $y); if ($r -lt $near) { $near = $r; $at = $i } }
    # The other cars: how far ahead along the road ($ahead), and how far to the right of the line ($beside) each is. One that could be caught within some seconds,
    # as fast as the road allows there, is passed: on the side with more room all the way until then, which is kept until it is well behind, for the last metre of the road too, as far from it as a car is wide. Where there is no room its speed is ours
    $cos = [Math]::Cos($path.Angle[$at]); $sin = [Math]::Sin($path.Angle[$at]); $mine = ($x - $path.X[$at]) * $cos + ($y - $path.Y[$at]) * $sin; $on = ($y - $path.Y[$at]) * $cos - ($x - $path.X[$at]) * $sin
    $limit = 1000.0; $goal = 0.0; $first = 1e9; $next = @(); $there = $false
    foreach ($id in @($cars.Keys)) { $o = $cars[$id]; if (($o[0] - $x) * ($o[0] - $x) + ($o[1] - $y) * ($o[1] - $y) -gt 22500) { continue }; $i = ($at + $path.Count - 2) % $path.Count; $way = -$path.Step[$i] - $path.Step[($i + 1) % $path.Count]; $r = 1e9
      for ($k = 0; $k -lt 30; $k++) { $j = ($o[0] - $path.X[$i]) * ($o[0] - $path.X[$i]) + ($o[1] - $path.Y[$i]) * ($o[1] - $path.Y[$i]); if ($j -lt $r) { $r = $j; $n = $i; $ahead = $way }; $way += $path.Step[$i]; $i = ($i + 1) % $path.Count }; if ($r -gt 400) { continue }
      $cos = [Math]::Cos($path.Angle[$n]); $sin = [Math]::Sin($path.Angle[$n]); $beside = ($o[0] - $path.X[$n]) * $cos + ($o[1] - $path.Y[$n]) * $sin; $ahead += ($o[1] - $path.Y[$n]) * $cos - ($o[0] - $path.X[$n]) * $sin - $on
      if ($ahead -lt -8 -or $ahead -gt 15 + 3.5 * $v) { continue }; if ([Math]::Abs($ahead) -lt 7) { $next += $beside }
      $then = $mine + ($aside - $mine) * [Math]::Min(1.0, $ahead / (6 + $v)); if ($ahead -gt 3 -and ([Math]::Abs($beside - $then) -lt 2.4 -or ($id -ne $pass -and [Math]::Abs($beside - $(if ($pass) { $aside } else { 0.0 })) -lt 2.4))) { $limit = [Math]::Min($limit, [Math]::Sqrt([Math]::Max(0.0, $o[2] * $o[2] + $Grip * ($ahead - 9 - 0.3 * $o[2])))) }
      if ($id -ne $pass -and ($pass -or $ahead -gt $first -or [Math]::Abs($beside) -ge 3.4 -or ($ahead -gt 7 -and 4 * ([Math]::Min($Top / 3.6, $path.Speed[$n]) - $o[2]) -lt $ahead - 7))) { continue }
      # Not into a tight bend
      if ($path.Speed[$n] -lt 20 -and $o[2] -gt 5 -and $ahead -gt $(if ($id -eq $pass) { 12 } else { 0 })) { continue }; $wide = if ($path.Speed[$n] -lt 27) { 3.9 } else { 3.4 }
      $left = -1e9; $right = 1e9; $i = $n; $way = [Math]::Min(120.0, $o[2] * ($ahead + 8) / [Math]::Max(3.0, [Math]::Min($Top / 3.6, $path.Speed[$n]) - $o[2]))
      do { $left = [Math]::Max($left, $path.Left[$i]); $right = [Math]::Min($right, $path.Right[$i]); $way -= $path.Step[$i]; $i = ($i + 1) % $path.Count } while ($way -gt 0)
      $left = $beside - $wide - $left; $right = $right - $beside - $wide; $new = if ($id -eq $pass) { $side } elseif ($mine -lt $beside - 1.5 -and $left -ge 0) { -1 } elseif ($mine -gt $beside + 1.5 -and $right -ge 0) { 1 } elseif ($left -gt $right) { -1 } else { 1 }
      if ($(if ($new -lt 0) { $left } else { $right }) -lt $(if ($id -eq $pass) { -1 } else { 0 })) { if ($ahead -lt 7 -or ($id -eq $pass -and $ahead -lt 20)) { $goal = $aside; $first = $ahead; $there = $id -eq $pass }; continue }
      $first = $ahead; $chosen = $id; $side = $new; $there = $true; $goal = $beside + $wide * $side; if ($goal * $side -lt 0) { $goal = 0.0 } }
    $pass = if ($there) { if ($null -ne $chosen) { $chosen } else { $pass } } else { 0 }; $chosen = $null
    # Not into one that is beside it
    foreach ($o in $next) { if ([Math]::Abs($goal - $o) -lt 2.8 -or ($o - $mine) * ($o - $goal) -lt 0) { $goal = $aside } }
    $shift = $goal - $aside; $aside += [Math]::Max(-0.1, [Math]::Min(0.1, $shift))
    # Towards a point ahead, farther the faster it goes, as an arc of a circle leads there
    $look = 5 + 0.42 * $v; $i = $at; $way = 0.0; while ($way + $path.Step[$i] -lt $look + $on) { $way += $path.Step[$i]; $i = ($i + 1) % $path.Count }; $part = [Math]::Max(0.0, $look + $on - $way) / $path.Step[$i]; $j = ($i + 1) % $path.Count
    $dx = $path.X[$i] + $part * ($path.X[$j] - $path.X[$i]) + $aside * [Math]::Cos($path.Angle[$i]) - $x; $dy = $path.Y[$i] + $part * ($path.Y[$j] - $path.Y[$i]) + $aside * [Math]::Sin($path.Angle[$i]) - $y; $dist = [Math]::Sqrt($dx * $dx + $dy * $dy)
    $off = [Math]::IEEERemainder([Math]::Atan2(-$dx, $dy) - $h, 2 * [Math]::PI); $wheel = [Math]::Max(-1.0, [Math]::Min(1.0, [Math]::Atan(5.4 * [Math]::Sin($off) / $dist) / 0.4)); if ([Math]::Abs($off) -gt 1.6) { $spun = $true; $wheel = [double][Math]::Sign($off) }
    $want = [Math]::Min([Math]::Min($Top / 3.6, $path.Speed[$at]), $limit); if ([Math]::Abs($shift) -gt 0.3) { $want = [Math]::Min($want, 0.93 * $path.Speed[$at]) }; if ($halt) { $want = 0.0 }; if ([Math]::Abs($off) -gt 0.8) { $want = [Math]::Min($want, 6.0) }
    # As much throttle as brings the speed up at a rate the tyres can take, whatever the engine; less when the car slides, pointing elsewhere than it moves
    $sec = [Math]::Max(0.02, ($now - $last).TotalSeconds); $up = 0.7 * $up + 0.3 * [Math]::Max(-1.0, ($v - $was) / $sec); $was = $v; $last = $now; $rate = [Math]::Min($want - $v, 0.7 * $Grip * (1 - [Math]::Min(0.7, 2 * [Math]::Abs($wheel))))
    $foot = [Math]::Max(0.0, [Math]::Min(1.0, $foot + 0.5 * $sec * ($rate - $up))); $slide = [Math]::Abs([Math]::IEEERemainder($h - [BitConverter]::ToUInt16($q, $c + 22) * [Math]::PI / 32768, 2 * [Math]::PI)); if ($v -gt 6 -and $slide -gt 0.05) { $foot *= 0.8 }; $gas = $foot; $brake = [Math]::Max(0.0, [Math]::Min(0.7, ($v - $want - 0.5) / 6)); if ($halt) { $brake = 0.5 }; if ($brake -gt 0) { $gas = 0.0; $foot *= 0.7 }
    # Standing against something: back for two seconds, the wheel the other way, then the first gear, as the automatic one stays in reverse
    if (-not $halt -and ($now - $moved).TotalSeconds -gt 2 -and $now -gt $back.AddSeconds(4)) { $back = $now; & $set @{ 14 = 0 } } elseif ($back -ne [DateTime]::MinValue -and $now -gt $back.AddSeconds(2)) { if ($now -lt $back.AddSeconds(2.5)) { & $set @{ 14 = 2 } } else { & $set @{ 14 = 255 }; $back = [DateTime]::MinValue } }
    if ($now -lt $back.AddSeconds(2)) { $gas = 0.35; $brake = 0.0; $wheel = -$wheel }
    & $set @{ 0 = 32768 - 32767 * $wheel; 1 = 65535 * $gas; 2 = 65535 * $brake }
    $far = [Math]::Max($far, [Math]::Sqrt($near)); $fast = [Math]::Max($fast, $v)
    if ($null -ne $Trace) { [void]$Trace.Add(('{0:0.00} v {1:0} want {2:0} off {3:0.0} head {4:0} wheel {5:0.00} gas {6:0.00} brake {7:0.00} lap {8} node {9} aside {10:0.0} mine {11:0.0} next {12:0} hits {13} place {14}' -f ((Get-Date) - $end.AddSeconds(-$Seconds)).TotalSeconds, ($v * 3.6), ($want * 3.6), [Math]::Sqrt($near), ($off * 57.3), $wheel, $gas, $brake, $lapNow, $at, $aside, $mine, [Math]::Min($first, 999), $hits, $place)) }
    if ($v -gt 1) { $moved = $now } elseif (($now - $moved).TotalSeconds -gt 15) { break } }
  & $set @{ 1 = 0; 2 = $(if ($Stop) { 40000 } else { 0 }) }
  [pscustomobject]@{ Plid = $Plid; Lap = $lapNow; Position = $place; Fastest = [int]($fast * 3.6); FarthestOff = [Math]::Round($far, 1); Spun = $spun; Contacts = $hits; Stuck = -not $halt -and ((Get-Date) - $moved).TotalSeconds -gt 14 } }
# Hello, with the cars' places every 50 ms and their contacts (ISF_MCI, ISF_CON); LFS answers with its version
$hello = New-LfsPacket 44 1 @{ 12 = $Admin; 28 = 'Assistant' }; $hello[2] = 1; $hello[6] = 96; $hello[8] = 9; $hello[10] = 50; Write-Lfs $hello
if (-not (Read-Lfs 2)) { throw 'LFS does not answer: is its InSim port open, the password right?' }
