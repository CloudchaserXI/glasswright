# Opens the new helper over the real older ones, on Windows, and stops at the first thing that is not as it should be.
# Usage: test-upgrade.ps1 DOWNLOADS VERSION     It uses port 47841 and the "Start with Windows" entry, so not on a PC where Glasswright is in use.
param([string]$out, [string]$version)
$ErrorActionPreference = "Stop"; $ProgressPreference = "SilentlyContinue"
$run = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"; $name = "Glasswright helper"; $exe = "Glasswright helper.exe"; $at = Join-Path $env:TEMP ("upgrade-" + [guid]::NewGuid())
$said = "touch buttons are on.txt"
function Ask { try { Invoke-RestMethod "http://127.0.0.1:47841/glasswright" -TimeoutSec 3 } catch { $null } }
function Until($what, [scriptblock]$is, $seconds = 20) { for ($i = 0; $i -lt $seconds * 4; $i++) { if (& $is) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 250 }; Write-Host "FAIL  $what"; Ask | Out-String | Write-Host; Get-Process $name -ErrorAction SilentlyContinue | Select-Object Id, Path | Out-String | Write-Host; exit 1 }
function Is($what, $ok) { if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; exit 1 } }
function Copies { @(Get-Process $name -ErrorAction SilentlyContinue).Count }
function Place { (Get-ItemProperty $run -ErrorAction SilentlyContinue).$name }
if (!(Test-Path $run)) { New-Item $run -Force | Out-Null }
function Clear-All { Get-Process $name -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1; Remove-ItemProperty $run $name -ErrorAction SilentlyContinue }
function Unpack($piece, $v, $to) {
  $zip = "glasswright-$piece-$v.zip"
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
public static bool Icon(int process) { bool found = false; EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process) for (uint n = 0; n < 6; n++) { var id = new Id { window = w, number = n }; id.size = Marshal.SizeOf(id); if (Shell_NotifyIconGetRect(ref id, new int[4]) == 0) found = true; } return true; }, IntPtr.Zero); return found; }
public static string Said(int process) { var s = new System.Text.StringBuilder(); EnumWindows((w, l) => { uint p; GetWindowThreadProcessId(w, out p); if (p == process && IsWindowVisible(w)) EnumChildWindows(w, (c, m) => { var t = new System.Text.StringBuilder(2000); GetWindowText(c, t, 2000); s.Append(t).Append(" | "); return true; }, IntPtr.Zero); return true; }, IntPtr.Zero); return s.ToString(); }
"@
function Icon { $p = @(Get-Process $name -ErrorAction SilentlyContinue); $p.Count -eq 1 -and [Glass.Tray]::Icon($p[0].Id) }
function Page { try { (Invoke-WebRequest "http://127.0.0.1:47841/" -TimeoutSec 3 -UseBasicParsing).Content -match "Glasswright" } catch { $false } }
function Same($a, $b) { $a = (Get-Item $a).FullName; foreach ($f in Get-ChildItem $a -Recurse -File) { $g = Join-Path $b $f.FullName.Substring($a.Length + 1); if (!(Test-Path $g) -or (Get-FileHash $f.FullName).Hash -ne (Get-FileHash $g).Hash) { return $false } }; $true }

# Someone new: nothing of Glasswright on the PC.
$n = Join-Path $at "new"; Clear-All; Unpack helper $version $n; Start-Process (Join-Path $n $exe)
Until "someone new: it starts" { (Ask).helper -eq $version }; Until "with its icon by the clock" { Icon }; Is "and its page" (Page)
Until "a window opens by itself" { @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -match "--app=http://127.0.0.1:47841" }).Count -gt 0 }
Is "Touch is off, and it does not start with Windows" ((Ask).touch -eq $false -and (Place) -eq $null)
Start-Sleep 10; Is "ten seconds on it still runs, once" ((Ask).helper -eq $version -and (Copies) -eq 1)

# Opened from inside the zip.
$z = Join-Path $at "Temp1_glasswright-helper.zip"; New-Item $z -ItemType Directory | Out-Null; Copy-Item (Join-Path $n $exe) $z; Clear-All
$p = Start-Process (Join-Path $z $exe) -PassThru; Until "opened inside the zip, it says to extract it" { [Glass.Tray]::Said($p.Id) -match "Extract All" }; Clear-All

# A new version that breaks as it starts.
$w = Join-Path $at "broken"; Copy-Item (Join-Path $PSScriptRoot "..\helper") $w -Recurse; $main = Join-Path $w "Program.cs"
$text = [IO.File]::ReadAllText($main); $spot = "            Update.Start();"; if (!$text.Contains($spot)) { throw "nothing to break" }
[IO.File]::WriteAllText($main, $text.Replace($spot, $spot + ' if (closed != "") throw new InvalidOperationException("broken on purpose");')); Remove-Item (Join-Path $w $exe) -ErrorAction SilentlyContinue
cmd /c "`"$(Join-Path $w 'build.cmd')`" < nul" | Out-Null

foreach ($old in "1.0.0", "1.0.1", "1.0.2") {
  $a = Join-Path $at "$old\old"; $b = Join-Path $at "$old\new"; Clear-All
  Unpack helper $old $a; Unpack helper $version $b
  Set-Content (Join-Path $a $said) "on"; Set-ItemProperty $run $name ('"' + (Join-Path $a $exe) + '"')
  Start-Process (Join-Path $a $exe); Until "$old runs" { (Ask).helper -eq $old }
  Start-Process (Join-Path $b $exe); Until "$version opened from another folder takes over from $old" { (Ask).helper -eq $version }
  Start-Sleep 2; Is "one copy runs" ((Copies) -eq 1)
  Until "its icon is by the clock" { Icon }; Is "its page opens" (Page)
  Is "Touch is still on" ((Ask).touch -eq $true)
  Is "the one Start with Windows entry is the new one" ((Place) -eq ('"' + (Join-Path $b $exe) + '"'))
  Start-Process (Join-Path $a $exe); Start-Sleep 5; Is "$old opened again does not take it back" ((Ask).helper -eq $version -and (Copies) -eq 1)
  Start-Process (Join-Path $b $exe); Start-Sleep 5; Is "opened twice, it is still one" ((Ask).helper -eq $version -and (Copies) -eq 1)

  Clear-All; Set-ItemProperty $run $name ('"' + (Join-Path $a $exe) + '"'); Start-Process (Join-Path $a $exe); Until "$old runs again" { (Ask).helper -eq $old }
  $p = Start-Process (Join-Path $w $exe) -PassThru; Until "a new version that breaks says so" { [Glass.Tray]::Said($p.Id) -match "broken on purpose" }
  Until "and $old is back" { (Ask).helper -eq $old }; Is "with its Start with Windows entry" ((Place) -eq ('"' + (Join-Path $a $exe) + '"'))

  Clear-All; Set-ItemProperty $run $name ('"' + (Join-Path $a $exe) + '"'); Remove-Item (Join-Path $b $said)
  Start-Process (Join-Path $b $exe); Until "with $old closed, the new one starts" { (Ask).helper -eq $version }
  Is "and still has the switches and the entry" ((Ask).touch -eq $true -and (Place) -eq ('"' + (Join-Path $b $exe) + '"'))

  Clear-All; Unpack helper $version $a; Start-Process (Join-Path $a $exe); Until "unpacked over $old, the new one starts" { (Ask).helper -eq $version }
  Is "with its switches, and no entry nobody asked for" ((Ask).touch -eq $true -and (Place) -eq $null)

  $c = Join-Path $at "$old\addons"; $d = Join-Path $at "$old\fresh"
  foreach ($piece in "addon", "touch-addon") { Unpack $piece $old $c }; foreach ($to in $c, $d) { Unpack "addon" $version $to }
  Is "one download holds all three add-ons" (((Get-ChildItem $d -Directory).Name -join " ") -eq "Glasswright Glasswright_Polestar Glasswright_Touch")
  Is "the add-ons over $old are the new ones" (Same $d $c); Is "with nothing left over" (Same $c $d)
}
Clear-All; Set-Content (Join-Path $b "pretend version.txt") "1.0.0"; Start-Process (Join-Path $b $exe)
Until "an older version hears from GitHub that there is a newer one" { [string](Ask).newer -match '^\d+\.\d+\.\d+$' } 60
Clear-All; Write-Host "all of it"
