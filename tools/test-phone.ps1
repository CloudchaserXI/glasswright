# The window for phones and tablets on a real Windows: the switch, the code, a device that comes in, the door from this PC's own address, and
# that Windows' firewall is left as it was. It uses the built program's own parts, not a copy of them, and keeps a picture of the window.
# Usage: powershell.exe test-phone.ps1 HELPER.EXE PICTURE.PNG
param([string]$exe, [string]$picture)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
function Is($what, $ok) { if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; exit 1 } }
$exe = (Resolve-Path $exe).Path; $all = [Reflection.Assembly]::LoadFrom($exe); $any = [Reflection.BindingFlags]"Public,NonPublic,Static,Instance"
$phone = $all.GetType("Phone"); $window = $all.GetType("PhoneWindow")
[string]$folder = Join-Path $env:TEMP ("phone-" + [guid]::NewGuid()); New-Item $folder -ItemType Directory | Out-Null
Add-Type -TypeDefinition 'using System; public static class Feed { public static Func<string> Json = () => "{\"live\":true}"; public static Func<string, byte[]> Art = n => null; }'
$phone.GetMethod("Start").Invoke($null, [object[]]@($folder.ToString(), [Feed]::Json, [Feed]::Art)) | Out-Null
$port = 47842; $home4 = $phone.GetMethod("Address").Invoke($null, @())
Is "it finds this PC's address at home ($home4)" ($home4 -match "^(10|172|192)\.")
$w = [Activator]::CreateInstance($window, $any, $null, @(), $null); $tick = $window.GetField("allow", $any).GetValue($w); $said = $window.GetField("address", $any).GetValue($w)
function Look { 1..12 | ForEach-Object { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 } }
function Keep($name) { $b = New-Object Drawing.Bitmap $w.Width, $w.Height; $w.DrawToBitmap($b, (New-Object Drawing.Rectangle 0, 0, $w.Width, $w.Height)); $b.Save($name) }
$w.Show(); Look
Is "off until ticked" (!$tick.Checked -and !(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue)); Keep ($picture -replace "\.png$", "-off.png")
$tick.Checked = $true; Look
Is "ticked, it listens" ([bool](Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue))
$link = [regex]::Match($said.Text, "http://\S+").Value; Is "and shows a code for that address" ($link -match "^http://$([regex]::Escape($home4)):$port/join/[0-9a-f]{10}$")
$key = (Invoke-WebRequest $link -Method Post -UseBasicParsing -UserAgent "Mozilla/5.0 (Linux; Android 15) Mobile").Content; Is "a device comes in" ($key -match "^[0-9a-f]{32}$")
Is "and reads the game" ((Invoke-RestMethod "http://${home4}:$port/$key/glasswright").live)
Look; $list = $window.GetField("list", $any).GetValue($w); Is "the window lists it" ($list.Controls.Count -eq 1 -and $list.Controls[0].Controls[1].Text -match "^Android phone"); Keep $picture
$list.Controls[0].Controls[0].PerformClick(); Look
$code = try { (Invoke-WebRequest "http://${home4}:$port/$key/glasswright" -UseBasicParsing).StatusCode } catch { [int]$_.Exception.Response.StatusCode }
Is "Remove puts it out" ($code -eq 403 -and $list.Controls.Count -eq 0)
$w.Close(); $code = try { (Invoke-WebRequest $link -UseBasicParsing).StatusCode } catch { [int]$_.Exception.Response.StatusCode }; Is "the code is spent once the window closes" ($code -eq 403)
$phone.GetMethod("Switch").Invoke($null, @($false)) | Out-Null; Is "unticked, it stops" (!(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue))
$rules = { @(Get-NetFirewallApplicationFilter -Program $exe -ErrorAction SilentlyContinue).Count }
New-NetFirewallRule -DisplayName "phone test" -Direction Inbound -Action Allow -Program $exe | Out-Null; Is "a firewall rule is there" ((& $rules) -ge 1)
$window.GetMethod("Forget").Invoke($null, @($exe, $true)) | Out-Null; Is "and the uninstaller takes it away" ((& $rules) -eq 0)
Remove-Item $folder -Recurse -Force; Write-Host "all of it"
