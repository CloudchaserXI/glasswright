# The answer to "Check for updates" on a real Windows: what it says each time, and a picture of it.
# Usage: powershell.exe test-update-window.ps1 HELPER.EXE PICTURE.PNG
param([string]$exe, [string]$picture)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
function Is($what, $ok) { if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; exit 1 } }
$all = [Reflection.Assembly]::LoadFrom((Resolve-Path $exe).Path); $any = [Reflection.BindingFlags]"Public,NonPublic,Static,Instance"; $window = $all.GetType("UpdateWindow")
function Look { 1..4 | ForEach-Object { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 } }
function Words($found, $ready, $playing, $coming) { ,$window.GetMethod("Words").Invoke($null, [object[]]@($found, $ready, $playing, $coming)) }
function Answer($words, $page) { $window.GetMethod("Answer").Invoke($null, [object[]]@([string[]]$words, $page)) }
Is "nobody asked: no window to answer in" (!(Answer (Words "" $false $false $false) $false))
$window.GetMethod("Open").Invoke($null, @()) | Out-Null; Look
$w = $window.GetField("up", $any).GetValue($null); $head = $window.GetField("head", $any).GetValue($w); $page = $window.GetField("page", $any).GetValue($w)
Is "it opens at once and says it is looking" ($w.Visible -and $w.TopMost -and $head.Text -match "^Looking" -and !$page.Visible)
$n = 0
foreach ($one in @(@("", $false, $false, $false, $false, "^You are up to date$"), @($null, $false, $false, $false, $false, "^GitHub did not answer$"), @("9.9.9", $true, $false, $false, $false, "9\.9\.9 is ready$"), @("9.9.9", $true, $true, $false, $false, "9\.9\.9 is ready$"), @("9.9.9", $false, $false, $true, $false, "9\.9\.9 is out$"), @("9.9.9", $false, $false, $false, $true, "9\.9\.9 is out$"))) {
  $said = Answer (Words $one[0] $one[1] $one[2] $one[3]) $one[4]; Look; $n++
  Is "answer ${n}: $($head.Text)" ($said -and $head.Text -match $one[5] -and $page.Visible -eq $one[4] -and $w.Width -le 620)
  $b = New-Object Drawing.Bitmap $w.Width, $w.Height; $w.DrawToBitmap($b, (New-Object Drawing.Rectangle 0, 0, $w.Width, $w.Height)); $b.Save(($picture -replace "\.png$", "-$n.png"))
}
$w.Close(); Look; Is "closed, it is out of the way" (!(Answer (Words "" $false $false $false) $false))
$window.GetMethod("Open").Invoke($null, @()) | Out-Null; Look; Is "and asking again opens it again" ($window.GetField("up", $any).GetValue($null).Visible)
Write-Host "all of it"
