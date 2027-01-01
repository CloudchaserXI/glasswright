# Opens the new helper over the real older ones, on Windows, and stops at the first thing that is not as it should be.
# Usage: test-upgrade.ps1 DOWNLOADS VERSION     It uses port 47841 and the "Start with Windows" entry, so not on a PC where Glasswright is in use.
param([string]$out, [string]$version)
$ErrorActionPreference = "Stop"; $ProgressPreference = "SilentlyContinue"
$run = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"; $name = "Cloudchaser Addons"; $exe = "$name.exe"; $was = "Glasswright helper"; $setup = "Set up Glasswright.exe"; $names = $name, $was; $at = Join-Path $env:TEMP ("upgrade-" + [guid]::NewGuid())
$said = "touch buttons are on.txt"
function Ask { try { Invoke-RestMethod "http://127.0.0.1:47841/glasswright" -TimeoutSec 3 } catch { $null } }
function Until($what, [scriptblock]$is, $seconds = 20) { for ($i = 0; $i -lt $seconds * 4; $i++) { if (& $is) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 250 }; Write-Host "FAIL  $what"; Ask | Out-String | Write-Host; Get-Process $names -ErrorAction SilentlyContinue | Select-Object Id, Path | Out-String | Write-Host; exit 1 }
function Quill { try { Invoke-RestMethod "http://127.0.0.1:47841/quill" -TimeoutSec 3 } catch { $null } }
function Is($what, $ok) { if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; exit 1 } }
function Copies { @(Get-Process $names -ErrorAction SilentlyContinue).Count }
function Place { $r = Get-ItemProperty $run -ErrorAction SilentlyContinue; $all = @($r.$name, $r.$was | Where-Object { $_ }); if ($all) { $all -join " and " } }
if (!(Test-Path $run)) { New-Item $run -Force | Out-Null }
$home_ = Join-Path $env:LOCALAPPDATA $name; $mine = Join-Path $home_ $exe; $wow = "C:\World of Warcraft"; $game = Join-Path $wow "_forever_"; $addons = Join-Path $game "Interface\AddOns"
$menu = Join-Path ([Environment]::GetFolderPath("Programs")) "$name.lnk"; $three = "Glasswright", "Glasswright_Polestar", "Glasswright_Touch"; $live = "QuillCompass_Live"
if ((Test-Path $home_) -or (Test-Path $wow)) { throw "Glasswright or the game is on this PC: this test would write over it" }
$list = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$name"; $wtf = Join-Path $game "WTF\Account\1#1\SavedVariables"
function Listed { Get-ItemProperty $list -ErrorAction SilentlyContinue }
function Clear-All {
  Get-Process ($names + "Wow" + "msedge") -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 1; foreach ($n_ in $names) { Remove-ItemProperty $run $n_ -ErrorAction SilentlyContinue }
  Remove-Item $home_, $wow, $menu, $list -Recurse -Force -ErrorAction SilentlyContinue; New-Item $addons -ItemType Directory -Force | Out-Null }
function In($folder) { $t = Join-Path $addons "$folder\$folder.toc"; if (Test-Path $t) { [regex]::Match((Get-Content $t -Raw), "## Version: (\S+)").Groups[1].Value } }
function All-In { !($three | Where-Object { (In $_) -ne $version }) }
function Unpack($piece, $v, $to, $for = "glasswright") {
  $zip = "$for-$piece-$v.zip"
  if ($v -eq $version) { Expand-Archive (Join-Path $out $zip) $to -Force }
  else { New-Item $at -ItemType Directory -Force | Out-Null; $kept = Join-Path $at $zip; if (!(Test-Path $kept)) { Invoke-WebRequest "https://github.com/CloudchaserXI/glasswright/releases/download/v$v/$zip" -OutFile $kept }; Expand-Archive $kept $to -Force }
}
Add-Type -Namespace Glass -Name Tray -MemberDefinition @"
[StructLayout(LayoutKind.Sequential)] public struct Id { public int size; public IntPtr window; public uint number; public Guid guid; }
[DllImport("shell32.dll")] static extern int Shell_NotifyIconGetRect(ref Id id, [Out] int[] place);
delegate bool Each(IntPtr w, IntPtr l);
[DllImport("user32.dll")] static extern bool EnumWindows(Each e, IntPtr l);
[DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint process);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr w, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, Each e, IntPtr l);
[DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessage(IntPtr w, uint m, IntPtr a, IntPtr b);
[StructLayout(LayoutKind.Sequential)] struct Box { public int l, t, r, b; }
[DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Box b);
public static int[] Where(int process) { int[] at = null; EnumWindows((w, l) => { uint p; Box b; GetWindowThreadProcessId(w, out p); if (p == process && IsWindowVisible(w) && GetWindowRect(w, out b) && b.r - b.l > 200) at = new[] { b.l, b.t, b.r - b.l, b.b - b.t }; return true; }, IntPtr.Zero); return at; }
public static bool Click(int process, string button) { IntPtr found = IntPtr.Zero; EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process && IsWindowVisible(w)) EnumChildWindows(w, (c, m) => { var t = new System.Text.StringBuilder(200); GetWindowText(c, t, 200); if (t.ToString() == button) found = c; return true; }, IntPtr.Zero); return true; }, IntPtr.Zero); if (found == IntPtr.Zero) return false; SendMessage(found, 0xF5, IntPtr.Zero, IntPtr.Zero); return true; }
public static bool Icon(int process) { bool found = false; EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process) for (uint n = 0; n < 6; n++) { var id = new Id { window = w, number = n }; id.size = Marshal.SizeOf(id); if (Shell_NotifyIconGetRect(ref id, new int[4]) == 0) found = true; } return true; }, IntPtr.Zero); return found; }
[DllImport("user32.dll")] static extern bool PostMessage(IntPtr w, uint m, IntPtr a, IntPtr b);
public static void Menu(int process) { EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process) for (uint n = 0; n < 6; n++) { var id = new Id { window = w, number = n }; id.size = Marshal.SizeOf(id); if (Shell_NotifyIconGetRect(ref id, new int[4]) == 0) PostMessage(w, 0x800, new IntPtr((int)n), new IntPtr(0x205)); } return true; }, IntPtr.Zero); }
// A message box waits for its button in its own time, so the press is left with it.
public static void Press(int process, string button) { EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process && IsWindowVisible(w)) EnumChildWindows(w, (c, m) => { var t = new System.Text.StringBuilder(200); GetWindowText(c, t, 200); if (t.ToString() == button) PostMessage(c, 0xF5, IntPtr.Zero, IntPtr.Zero); return true; }, IntPtr.Zero); return true; }, IntPtr.Zero); }
public static string Said(int process) { var s = new System.Text.StringBuilder(); EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process && IsWindowVisible(w)) EnumChildWindows(w, (c, m) => { var t = new System.Text.StringBuilder(2000); GetWindowText(c, t, 2000); s.Append(t).Append(" | "); return true; }, IntPtr.Zero); return true; }, IntPtr.Zero); return s.ToString(); }
"@
function Icon { $p = @(Get-Process $name -ErrorAction SilentlyContinue); $p.Count -eq 1 -and [Glass.Tray]::Icon($p[0].Id) }
function Page { try { (Invoke-WebRequest "http://127.0.0.1:47841/" -TimeoutSec 3 -UseBasicParsing).Content -match "Glasswright" } catch { $false } }
function Same($a, $b) { $a = (Get-Item $a).FullName; foreach ($f in Get-ChildItem $a -Recurse -File) { $g = Join-Path $b $f.FullName.Substring($a.Length + 1); if (!(Test-Path $g) -or (Get-FileHash $f.FullName).Hash -ne (Get-FileHash $g).Hash) { return $false } }; $true }

# Another version of the helper, built from the same code, that takes its updates from the stand-in for GitHub (test-hub.py).
function Build($v, [bool]$breaks, [bool]$local) {
  $to = Join-Path $at "build-$v-$breaks-$local"; Copy-Item (Join-Path $PSScriptRoot "..\helper") $to -Recurse; Remove-Item (Join-Path $to $exe) -ErrorAction SilentlyContinue
  foreach ($f in "Program.cs", "Strip.cs", "Update.cs") {
    $p = Join-Path $to $f; $t = [IO.File]::ReadAllText($p).Replace("AssemblyVersion(""$version.0"")", "AssemblyVersion(""$v.0"")").Replace("Version = ""$version""", "Version = ""$v""")
    if ($local) { $t = $t.Replace("https://github.com/CloudchaserXI/glasswright/releases/download/", "http://127.0.0.1:47999/").Replace("https://github.com/CloudchaserXI/glasswright/releases/", "http://127.0.0.1:47999/").Replace("https://github\.com/CloudchaserXI/glasswright/releases/", "http://127\.0\.0\.1:47999/") }
    if ($breaks -and $f -eq "Program.cs") { $spot = "            Update.Start();"; if (!$t.Contains($spot)) { throw "nothing to break" }; $t = $t.Replace($spot, $spot + ' throw new InvalidOperationException("broken on purpose");') }
    [IO.File]::WriteAllText($p, $t) }
  cmd /c "`"$(Join-Path $to 'build.cmd')`" < nul" | Out-Null
  if (!(Test-Path (Join-Path $to $exe))) { throw "the $v helper did not build" }; $to }
function Picture($process, $as) {      # a small picture of a window, as text in the log
  $w = [Glass.Tray]::Where($process); if (!$w) { return }; Add-Type -AssemblyName System.Drawing; $b = New-Object Drawing.Bitmap $w[2], $w[3]; $g = [Drawing.Graphics]::FromImage($b)
  $g.CopyFromScreen($w[0], $w[1], 0, 0, $b.Size); $m = New-Object IO.MemoryStream; $b.Save($m, [Drawing.Imaging.ImageFormat]::Png); $t = [Convert]::ToBase64String($m.ToArray())
  for ($i = 0; $i -lt $t.Length; $i += 1000) { Write-Host "PNG $as $($t.Substring($i, [Math]::Min(1000, $t.Length - $i)))" } }

# Someone new: the zip, one window, one button.
Clear-All; $n = Join-Path $at "new"; Unpack helper $version $n; $new = Join-Path $n $setup
$p = Start-Process $new -PassThru; Until "someone new: the set-up window finds the game" { [Glass.Tray]::Said($p.Id).Contains($game) }; Start-Sleep 1; Picture $p.Id "setup"
Is "nothing is written before the button is pressed" (!(Test-Path $home_) -and !(In "Glasswright") -and (Place) -eq $null)
Is "Set up is there to press" ([Glass.Tray]::Click($p.Id, "Set up")); Until "it runs, from its own folder" { (Ask).helper -eq $version -and (Get-Process $name | Select-Object -First 1).Path -eq $mine }
Until "the three add-ons are in the game" { All-In }; Until "and a note of which helper this is" { (In "Glasswright_Helper") -eq $version }; Until "it starts with Windows" { (Place) -eq ('"' + $mine + '"') }; Until "and is in the Start menu" { Test-Path $menu }; Until "and in Windows' list of installed apps" { (Listed).DisplayVersion -eq $version }
Until "one copy is left, with its icon by the clock" { (Copies) -eq 1 -and (Icon) }; Is "its page opens" (Page); Is "Touch is off" ((Ask).touch -eq $false); Is "and so is Quill & Compass" ((Quill).on -eq $false -and !(In $live))
Until "a window opens by itself" { @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -match "--app=http://127.0.0.1:47841" }).Count -gt 0 }
Is "Windows will not ask about it again" (!(Get-Item $mine -Stream Zone.Identifier -ErrorAction SilentlyContinue))
Invoke-RestMethod "http://127.0.0.1:47841/glasswright/edge" -Method Post -Headers @{ "X-Glasswright" = "1" } | Out-Null; $panel = "glasswright-edge-panel-$version.icuewidget"
Until "asked for, the Edge Panel is in Downloads, the same as the one on the release" { $d = Join-Path $env:USERPROFILE "Downloads\$panel"; (Test-Path $d) -and (Get-FileHash $d).Hash -eq (Get-FileHash (Join-Path $out $panel)).Hash }
Remove-Item (Join-Path $addons "Glasswright_Touch") -Recurse; Start-Process $new; Start-Sleep 6; Is "opened again it is still one, and an add-on you took out stays out" ((Copies) -eq 1 -and (Ask).helper -eq $version -and !(In "Glasswright_Touch"))

# Windows is told what this program is made for, or it can ask after a removal whether it ran correctly.
Is "it names the Windows it is made for" ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($mine)).Contains("{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"))
# Another build with the same number takes the place of the one that is there.
$core = Join-Path $addons "Glasswright\Core.lua"; $asIs = (Get-FileHash $core).Hash; Add-Content $core "-- an older build"
$other = Join-Path $n "Set up Glasswright again.exe"; [IO.File]::WriteAllBytes($other, [IO.File]::ReadAllBytes($new) + [byte[]](1, 2, 3)); $p = Start-Process $other "/quiet" -PassThru; $p.WaitForExit(40000) | Out-Null
Until "another build of the same version goes in over it" { (Get-FileHash $mine).Hash -eq (Get-FileHash $other).Hash -and (Copies) -eq 1 -and (Icon) -and (Ask).helper -eq $version }
Until "and so do its add-ons, one you took out still out" { (Get-FileHash $core).Hash -eq $asIs -and !(In "Glasswright_Touch") }
Is "with its place in Windows as before" ((Place) -eq ('"' + $mine + '"') -and (Listed).DisplayVersion -eq $version)

# For a Xeneon Edge: no window, the panel's file is shown instead.
Clear-All; Get-Process msedge -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1; Remove-Item (Join-Path $env:USERPROFILE "Downloads\$panel") -ErrorAction SilentlyContinue
$p = Start-Process $new -PassThru; Until "for an Edge: the set-up window is up" { [Glass.Tray]::Said($p.Id).Contains($game) }; Is "it asks where you will see it" ([Glass.Tray]::Click($p.Id, "On a Corsair Xeneon Edge, as a widget in iCUE")); Start-Sleep 1; Picture $p.Id "setup-edge"
[Glass.Tray]::Click($p.Id, "Set up") | Out-Null; Until "the panel's file is in Downloads" { Test-Path (Join-Path $env:USERPROFILE "Downloads\$panel") }; Until "and it says what to do with it" { [Glass.Tray]::Said($p.Id) -match "Drag the selected file" }; Picture $p.Id "edge-next"
Is "no window opens" (@(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -match "--app=http://127.0.0.1:47841" }).Count -eq 0); Until "OK closes it" { [Glass.Tray]::Press($p.Id, "OK"); $p.WaitForExit(500) }

# Cancelled, and opened from inside the zip.
Clear-All; $p = Start-Process $new -PassThru; Until "the window is up" { [Glass.Tray]::Said($p.Id).Contains($game) }; [Glass.Tray]::Click($p.Id, "Cancel") | Out-Null; $p.WaitForExit(5000) | Out-Null
Is "cancelled, nothing is left behind" ($p.HasExited -and !(Test-Path $home_) -and !(In "Glasswright") -and (Place) -eq $null -and !(Listed))
$z = Join-Path $at "Temp1_glasswright-helper.zip"; New-Item $z -ItemType Directory | Out-Null; Copy-Item $new $z; Set-Content (Join-Path $z $setup) -Stream Zone.Identifier "[ZoneTransfer]`r`nZoneId=3"
Start-Process (Join-Path $z $setup) "/quiet" -NoNewWindow; Until "opened inside the zip, it sets up just the same" { (Ask).helper -eq $version -and (All-In) }; Until "from its own folder" { (Copies) -eq 1 -and (Get-Process $name).Path -eq $mine }
Is "without the mark of a download" (!(Get-Item $mine -Stream Zone.Identifier -ErrorAction SilentlyContinue))

# Someone who came for Quill & Compass gets that and nothing else.
Clear-All; $q = Join-Path $at "quill"; Unpack helper $version $q "quill-and-compass"; $only = Join-Path $q "Set up Quill and Compass.exe"
Is "both downloads hold the same program" ((Get-FileHash $only).Hash -eq (Get-FileHash $new).Hash)
$p = Start-Process $only -PassThru; Until "Quill & Compass: the set-up window finds the game" { [Glass.Tray]::Said($p.Id).Contains($game) }; Start-Sleep 1; Picture $p.Id "setup-quill"
Is "it is about Quill & Compass, and does not mention Glasswright" ([Glass.Tray]::Said($p.Id).Contains("Set up Quill & Compass") -and [Glass.Tray]::Said($p.Id) -notmatch "Glasswright")
[Glass.Tray]::Click($p.Id, "Set up") | Out-Null; Until "it runs, with the guide on and Glasswright off" { (Quill).on -eq $true -and (Ask).status -match "Switched off" -and (Get-Process $name | Select-Object -First 1).Path -eq $mine }
Until "only its own small add-on is in the game" { (In $live) -eq $version -and @(Get-ChildItem $addons).Count -eq 1 }
Until "the guide opens by itself, on its own page" { @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -match "--app=https://cloudchaserxi.com/quill-and-compass/#live" }).Count -gt 0 }
Is "only the guide's own site may ask for it" ((Invoke-WebRequest "http://127.0.0.1:47841/quill" -Headers @{ Origin = "https://cloudchaserxi.com" } -UseBasicParsing).StatusCode -eq 200 -and $(try { Invoke-WebRequest "http://127.0.0.1:47841/quill" -Headers @{ Origin = "https://example.com" } -UseBasicParsing | Out-Null; $false } catch { $true }))
Start-Process $new "/quiet"; Until "then they set up Glasswright too: both are on" { (Quill).on -eq $true -and (Ask).status -notmatch "Switched off" -and (All-In) -and (In $live) }; Until "still one copy" { (Copies) -eq 1 -and (Icon) }
# Both are on and it has just updated itself from 1.1.1: every add-on has to follow, Glasswright's own included.
foreach ($f in $three + $live) { $t = Join-Path $addons "$f\$f.toc"; (Get-Content $t -Raw) -replace "## Version: \S+", "## Version: 1.1.1" | Set-Content $t -NoNewline }
Is "both on, with the add-ons of 1.1.1" ((In "Glasswright") -eq "1.1.1" -and (In $live) -eq "1.1.1"); Get-Process $name | Stop-Process -Force; Start-Sleep 1; Start-Process $mine; Until "all of them are brought up to date" { (All-In) -and (In $live) -eq $version }
Start-Sleep 4; Until "and it stays one" { (Copies) -eq 1 -and (Icon) }   # a second one opened by the set-up only shows the window, and closes
$t = (Get-Process $name).Id; [Glass.Tray]::Menu($t); Start-Sleep 2; Picture $t "menu"; [Glass.Tray]::Menu($t)
Remove-Item (Join-Path $home_ "Quill and Compass is on.txt"); Set-Content (Join-Path $home_ "Quill and Compass leaves the game.txt") "x"; Until "the guide switched off, its add-on leaves the game" { !(In $live) -and (All-In) -and (Quill).on -eq $false }

# Taken off again. First what Windows' Installed apps does, with both switched on and their windows still open.
function Both { Clear-All; New-Item $wtf, (Join-Path $addons "Someone Else") -ItemType Directory -Force | Out-Null; foreach ($f in "Glasswright.lua", "Glasswright.lua.bak", "QuillCompass_Live.lua", "QuillCompass.lua", "Other.lua") { Set-Content (Join-Path $wtf $f) "x" }
  Start-Process $new "/quiet"; Until "set up again" { (Ask).helper -eq $version -and (All-In) -and (Listed) }; Start-Process $only "/quiet"; Until "with the guide" { (Quill).on -eq $true -and (In $live) }; Start-Sleep 4 }
function Pressed { $all = (Listed).UninstallString; $cut = $all.IndexOf('" ') + 2; Start-Process $all.Substring(0, $cut).Trim().Trim('"') $all.Substring($cut) -WindowStyle Hidden }
function Left { $l = @(); if (Test-Path $home_) { $l += @($home_) + @(Get-ChildItem $home_ -Recurse -ErrorAction SilentlyContinue | ForEach-Object FullName) }; if (Place) { $l += "start: $(Place)" }; if (Test-Path $menu) { $l += $menu }; if (Listed) { $l += "list" }; if (Copies) { $l += "running" }
  $l += @(Get-ChildItem $addons | Where-Object Name -ne "Someone Else" | ForEach-Object FullName); $l += @(Get-ChildItem $wtf | Where-Object Name -notin "Other.lua", "QuillCompass.lua" | ForEach-Object FullName); if (Test-Path (Join-Path $env:USERPROFILE "Downloads\$panel")) { $l += $panel }; $l }
function Gone($what) { for ($i = 0; $i -lt 100 -and (Left); $i++) { Start-Sleep -Milliseconds 250 }; $l = Left; $l | ForEach-Object { Write-Host "      left: $_" }; Is $what (!$l) }
Remove-Item (Join-Path $env:USERPROFILE "Downloads\$panel") -ErrorAction SilentlyContinue; Both; Invoke-RestMethod "http://127.0.0.1:47841/glasswright/edge" -Method Post -Headers @{ "X-Glasswright" = "1" } | Out-Null
Is "the browser windows are still open" (@(Get-Process msedge -ErrorAction SilentlyContinue).Count -gt 0)
$tray = (Get-Process $name).Id; Pressed; $box = $null; Until "Uninstall asks first" { $script:box = Get-Process $name -ErrorAction SilentlyContinue | Where-Object { [Glass.Tray]::Said($_.Id) -match "off this PC" } | Select-Object -First 1; $script:box }; Start-Sleep 1; Picture $box.Id "uninstall"
Is "and nothing has gone yet" ((Ask).helper -eq $version -and (All-In)); [Glass.Tray]::Press($box.Id, "Cancel"); Until "cancelled, all is as it was" { (Copies) -eq 1 -and (Get-Process $name).Id -eq $tray -and (All-In) -and (Listed) }
Pressed; Until "asked again" { $script:box = Get-Process $name -ErrorAction SilentlyContinue | Where-Object { [Glass.Tray]::Said($_.Id) -match "off this PC" } | Select-Object -First 1; $script:box }; [Glass.Tray]::Press($box.Id, "OK")
Until "it says that it is done" { [Glass.Tray]::Said($box.Id) -match "is off this PC" }; [Glass.Tray]::Press($box.Id, "OK"); Gone "uninstalled, nothing is left behind"
Is "other add-ons and their settings are untouched" ((Test-Path (Join-Path $addons "Someone Else")) -and (Test-Path (Join-Path $wtf "Other.lua")) -and (Test-Path (Join-Path $wtf "QuillCompass.lua")))
# Somebody deletes the folder by hand instead.
Both; Get-Process $name | Stop-Process -Force; Start-Sleep 1; Remove-Item $home_ -Recurse -Force; Is "the folder deleted by hand, the rest is still listed" ((Listed) -and (Place) -and (All-In))
Pressed; Gone "Uninstall in Windows' list clears what was left"
Both; Get-Process $name | Stop-Process -Force; Start-Sleep 1; Remove-Item $home_ -Recurse -Force; Start-Process $new "/quiet"; Until "or it is simply set up again" { (Ask).helper -eq $version -and (Place) -eq ('"' + $mine + '"') -and (Listed) }
Start-Process $mine "/uninstall /quiet"; Gone "and without a question, nothing is left either"
foreach ($i in 1..4) { Start-Process $new "/quiet"; Until "set up, round $i" { (Listed) -and (Ask).helper -eq $version }; Start-Process $mine "/uninstall /quiet"; Gone "and taken off at once, round $i" }

# Over every version there has been.
$w = Build "9.9.8" $true $false
foreach ($old in "1.0.0", "1.0.1", "1.0.2", "1.0.3") {
  $a = Join-Path $at "$old\old"; Clear-All; Unpack helper $old $a; Unpack addon $old $addons; if ($old -in "1.0.0", "1.0.1", "1.0.2") { Unpack touch-addon $old $addons }
  Set-Content (Join-Path $a $said) "on"; Set-ItemProperty $run $was ('"' + (Join-Path $a "$was.exe") + '"')
  Start-Process (Join-Path $a "$was.exe"); Until "$old runs" { (Ask).helper -eq $old }
  $p = Start-Process (Join-Path $w $exe) "/quiet" -PassThru; Until "over $old, a version that breaks says so" { [Glass.Tray]::Said($p.Id) -match "could not run" } 60
  Until "and $old is back" { (Ask).helper -eq $old }; Is "with its Start with Windows entry and its add-ons" ((Place) -eq ('"' + (Join-Path $a "$was.exe") + '"') -and (In "Glasswright") -eq $old -and !(Test-Path $mine) -and !(Listed)); $p | Stop-Process -Force
  Start-Process $new "/quiet"; Until "$version takes over from $old" { (Ask).helper -eq $version }; Until "one copy is left" { (Copies) -eq 1 -and (Icon) }
  Is "Touch is still on" ((Ask).touch -eq $true); Is "Quill & Compass is not switched on for them" ((Quill).on -eq $false -and !(In $live)); Until "the one Start with Windows entry is the new one" { (Place) -eq ('"' + $mine + '"') }
  Until "its add-ons are the new ones" { (In "Glasswright") -eq $version }
  Start-Process (Join-Path $a "$was.exe"); Start-Sleep 5; Is "$old opened again does not take it back" ((Ask).helper -eq $version -and (Copies) -eq 1)
}

# Glasswright 1.0.3 is there, and its owner sets up Quill & Compass: Glasswright stays, and its strip learns to carry the guide's facts.
$a = Join-Path $at "1.0.3\old"; Clear-All; Unpack addon "1.0.3" $addons; Start-Process (Join-Path $a "$was.exe"); Until "1.0.3 runs" { (Ask).helper -eq "1.0.3" }
Start-Process $only "/quiet"; Until "both are on, in one program" { (Ask).helper -eq $version -and (Quill).on -eq $true -and (Ask).status -notmatch "Switched off" -and (Copies) -eq 1 }; Until "with the add-ons that they need together" { (In "Glasswright") -eq $version -and (In $live) -eq $version }

# By itself. The first of these takes its updates from the stand-in.
$hub = Join-Path $at "hub"; New-Item $hub -ItemType Directory | Out-Null; $first = Build $version $false $true
foreach ($v in "9.9.1", "9.9.2") { $b = Build $v ($v -eq "9.9.2") $true; $f = "glasswright-helper-$v.zip"; Compress-Archive (Join-Path $b $exe) (Join-Path $hub $f)
  "``````", ((Get-FileHash (Join-Path $hub $f)).Hash.ToLower() + "  $f"), "``````" -join "`n" | Set-Content (Join-Path $hub "checksums-$v.txt") -NoNewline }
Set-Content (Join-Path $hub "latest.txt") "9.9.1"; $server = Start-Process python "`"$(Join-Path $PSScriptRoot 'test-hub.py')`" `"$hub`"" -PassThru -NoNewWindow
Clear-All; Copy-Item "$env:WINDIR\System32\PING.EXE" (Join-Path $game "Wow.exe"); $play = Start-Process (Join-Path $game "Wow.exe") "-n 900 127.0.0.1" -PassThru -WindowStyle Hidden
Start-Process (Join-Path $first $exe) "/quiet"; Until "$version is set up while the game runs" { (Ask).helper -eq $version -and (All-In) }
Set-Content (Join-Path $home_ $said) "on"; foreach ($f in $three) { $t = Join-Path $addons "$f\$f.toc"; (Get-Content $t -Raw) -replace "## Version: \S+", "## Version: 1.0.2" | Set-Content $t -NoNewline }
Until "a newer version is fetched, and waits" { (Ask).waiting -eq "9.9.1" } 60; Start-Sleep 12; Is "nothing changes while the game runs" ((Ask).helper -eq $version -and (In "Glasswright") -eq "1.0.2")
Invoke-RestMethod "http://127.0.0.1:47841/glasswright/update" -Method Post -Headers @{ "X-Glasswright" = "1" } | Out-Null; Start-Sleep 5; Is "not even at a press" ((Ask).helper -eq $version)
$play | Stop-Process -Force; $clock = [Diagnostics.Stopwatch]::StartNew(); Until "the game closed, the new version takes over" { (Ask).helper -eq "9.9.1" } 45; Write-Host "      after $([int]$clock.Elapsed.TotalSeconds) seconds"
Until "the add-ons are new too" { All-In }; Until "one copy is left, with its icon" { (Copies) -eq 1 -and (Icon) }
Is "in the same place, with its switches and entry" ((Get-Process $name).Path -eq $mine -and (Ask).touch -eq $true -and (Place) -eq ('"' + $mine + '"')); Until "Windows' list has the new number" { (Listed).DisplayVersion -eq "9.9.1" }
Set-Content (Join-Path $hub "latest.txt") "9.9.2"; Get-Process $name | Stop-Process -Force; Start-Sleep 1; Start-Process $mine; Until "the next one breaks, and is refused" { (Get-Content (Join-Path $home_ "would not start.txt") -ErrorAction SilentlyContinue) -eq "9.9.2" } 90
Until "so the one that worked is back" { (Ask).helper -eq "9.9.1" -and (Copies) -eq 1 -and (Icon) }; Start-Sleep 25; Is "and it does not try that one again" ((Ask).helper -eq "9.9.1" -and (Copies) -eq 1); Is "but says it is out" ((Ask).newer -eq "9.9.2")
Get-Process $name | Stop-Process -Force; Start-Sleep 1; Set-Content (Join-Path $home_ "update checks are off.txt") "off"; Remove-Item (Join-Path $hub "asked.txt"); Start-Process $mine; Until "switched off" { (Ask).helper -eq "9.9.1" }; Start-Sleep 25; Is "it asks for nothing" (!(Test-Path (Join-Path $hub "asked.txt")))
$server | Stop-Process -Force

# What Windows' own virus scanner makes of it, where there is one.
$scan = "$env:ProgramFiles\Windows Defender\MpCmdRun.exe"
if (Test-Path $scan) { & $scan -Scan -ScanType 3 -File $new -DisableRemediation | Select-Object -Last 3 | ForEach-Object { Write-Host "SCAN  $_" } }
Clear-All; Remove-Item $wow, $at -Recurse -Force -ErrorAction SilentlyContinue; Write-Host "all of it"; exit 0      # the scanner is only asked for its view, and is not always running
