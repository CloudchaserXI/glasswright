# Windows can draw a border over the outermost row of the game. This puts a stand-in for the game on a real screen with such a line over the
# strip, and asks first the 1.1.0 helper, which cannot read it, and then the new one, which has to.
# Usage: test-border.ps1 DOWNLOADS VERSION     It sets the helper up and takes it off again, so not on a PC where Glasswright is in use.
param([string]$out, [string]$version)
$ErrorActionPreference = "Stop"; $ProgressPreference = "SilentlyContinue"
$name = "Cloudchaser Addons"; $wow = "C:\World of Warcraft"; $game = Join-Path $wow "_forever_"; $addons = Join-Path $game "Interface\AddOns"; $at = Join-Path $env:TEMP ("border-" + [guid]::NewGuid())
$mine = Join-Path $env:LOCALAPPDATA "$name\$name.exe"
if ((Test-Path $mine) -or (Test-Path $wow)) { throw "Glasswright or the game is on this PC: this test would write over it" }
function Ask { try { Invoke-RestMethod "http://127.0.0.1:47841/glasswright" -TimeoutSec 3 } catch { $null } }
function Within([scriptblock]$is, $seconds) { for ($i = 0; $i -lt $seconds * 4; $i++) { if (& $is) { return $true }; Start-Sleep -Milliseconds 250 }; $false }
function Is($what, $ok) { if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; Ask | Out-String | Write-Host; exit 1 } }
function In($folder) { [regex]::Match((Get-Content (Join-Path $addons "$folder\$folder.toc") -Raw), "## Version: (\S+)").Groups[1].Value }
New-Item $addons, $at -ItemType Directory -Force | Out-Null
$fake = Join-Path $game "Wow.exe"
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /out:$fake /r:System.Windows.Forms.dll /r:System.Drawing.dll (Join-Path $PSScriptRoot "test-border.cs"); Is "the stand-in for the game builds" ($LASTEXITCODE -eq 0)
# corner, height, dim, rows covered, whether this helper should read it
function Case($corner, $height, $dim, $covered, [bool]$reads, $who) {
  $p = Start-Process $fake "$corner $height $dim $covered" -PassThru
  try { if ($reads) { $ok = Within { (Ask).live -eq $true } 20 } else { Start-Sleep 8; $a = Ask; $ok = $a -and $a.live -ne $true -and $a.status -match "Waiting for the add-on" }
    Is ("$who, $corner, $height high, dim $dim, $covered covered: " + $(if ($reads) { "read" } else { "waiting" })) $ok }
  finally { $p | Stop-Process -Force; $p.WaitForExit(); if (!(Within { !((Ask).live) } 10)) { Is "it notices that the game has gone" $false } } }

$zip = Join-Path $at "old.zip"; Invoke-WebRequest "https://github.com/CloudchaserXI/glasswright/releases/download/v1.1.0/glasswright-helper-1.1.0.zip" -OutFile $zip; Expand-Archive $zip (Join-Path $at "old")
Start-Process (Join-Path $at "old\Set up Glasswright.exe") "/quiet"; Is "1.1.0 is set up" (Within { (Ask).helper -eq "1.1.0" -and (Test-Path (Join-Path $addons "Glasswright\Glasswright.toc")) } 30)
Case "tr" 1 25 0 $true "1.1.0"
Case "tl" 4 60 1 $false "1.1.0"
Case "tr" 1 25 1 $false "1.1.0"
Expand-Archive (Join-Path $out "glasswright-helper-$version.zip") (Join-Path $at "new"); Start-Process (Join-Path $at "new\Set up Glasswright.exe") "/quiet"
Is "$version takes over from 1.1.0" (Within { (Ask).helper -eq $version } 40); Is "and brings its add-ons" (Within { (In "Glasswright") -eq $version } 20)
Case "tl" 4 60 1 $true $version
Case "tr" 2 25 1 $true $version
Case "bl" 2 25 1 $true $version
Case "br" 3 25 2 $true $version
Case "tr" 1 25 0 $true $version
Case "tr" 2 25 0 $true $version
Case "tr" 1 25 1 $false $version
Start-Process $mine "/uninstall /quiet"; Is "taken off again" (Within { !(Test-Path (Split-Path $mine)) -and !(Get-Process $name -ErrorAction SilentlyContinue) } 30)
Remove-Item $wow, $at -Recurse -Force -ErrorAction SilentlyContinue; Write-Host "all of it"
