# Installs the package on this Windows, uses it the way a person would, and stops at the first thing that is not as it should be.
# Not for a PC where the helper is in use. Usage: store/test.ps1 OUTDIR
param([string]$out)
$ErrorActionPreference = "Stop"; $ProgressPreference = "SilentlyContinue"
$text = Get-Content (Join-Path $PSScriptRoot "..\tools\test-upgrade.ps1") -Raw       # its window tools, and not its test
$i = $text.IndexOf("Add-Type -Namespace Glass"); $j = $text.IndexOf('"@', $i) + 2; Invoke-Expression $text.Substring($i, $j - $i)
$i = $text.IndexOf("function Picture("); $j = $text.IndexOf("`n# Someone new", $i); Invoke-Expression $text.Substring($i, $j - $i)
$version = (Get-Content (Join-Path $PSScriptRoot "..\panel\manifest.json") -Raw | ConvertFrom-Json).version; $id = Get-Content (Join-Path $PSScriptRoot "identity.json") -Raw | ConvertFrom-Json
$name = "CloudchaserAddons"; $wow = "C:\World of Warcraft"; $game = "$wow\_forever_"; $addons = "$game\Interface\AddOns"; $wtf = "$game\WTF\Account\1#1\SavedVariables"; $web = "$env:LOCALAPPDATA\Cloudchaser Addons"
$all = "Glasswright", "Glasswright_Polestar", "Glasswright_Touch", "QuillCompass_Live"
function Ask { try { Invoke-RestMethod "http://127.0.0.1:47841/glasswright" -TimeoutSec 3 } catch { $null } }
function Quill { try { Invoke-RestMethod "http://127.0.0.1:47841/quill" -TimeoutSec 3 } catch { $null } }
function Mine { @(Get-Process $name -ErrorAction SilentlyContinue) }
function Words { ((Mine) | ForEach-Object { [Glass.Tray]::Said($_.Id) }) -join " " }
function Is($what, $ok) { if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; Write-Host (Words); Get-WinEvent -LogName Application -MaxEvents 6 | Where-Object LevelDisplayName -eq Error | Format-List Message | Out-String | Write-Host; exit 1 } }
function Until($what, [scriptblock]$is, $seconds = 30) { for ($i = 0; $i -lt $seconds * 4; $i++) { if (& $is) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 250 }; Is $what $false }
function In($f) { Test-Path "$addons\$f\$f.toc" }
function Press($button) { Mine | ForEach-Object { [Glass.Tray]::Press($_.Id, $button) } }
if ((Test-Path $wow) -or (Test-Path $web)) { throw "the game or the helper is on this PC" }

# A signature of our own, only so that this Windows takes the package. The Store puts its own on.
$kit = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\signtool.exe" | Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1
$cert = New-SelfSignedCertificate -Type Custom -Subject $id.publisher -KeyUsage DigitalSignature -CertStoreLocation "Cert:\CurrentUser\My" -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}")
Export-Certificate -Cert $cert -FilePath "$env:TEMP\t.cer" | Out-Null; Import-Certificate -FilePath "$env:TEMP\t.cer" -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
$msix = "$env:TEMP\test.msix"; Copy-Item (Join-Path $out "Cloudchaser-Addons-$version.msix") $msix -Force; & $kit sign /fd SHA256 /sha1 $cert.Thumbprint $msix; if ($LASTEXITCODE) { throw "sign" }
$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
function Install { & $ps -NoProfile -Command "Add-AppxPackage '$msix'"; $script:pkg = & $ps -NoProfile -Command "Get-AppxPackage '$($id.name)' | ForEach-Object { `$_.PackageFamilyName + '|' + `$_.InstallLocation }"; $script:pfn, $script:place = "$pkg".Trim().Split("|") }
function Uninstall { & $ps -NoProfile -Command "Get-AppxPackage '$($id.name)' | Remove-AppxPackage" }
function Open { Start-Process explorer.exe "shell:AppsFolder\$pfn!App" }
New-Item $addons, $wtf, "$addons\Someone Else" -ItemType Directory -Force | Out-Null; foreach ($f in "Glasswright.lua", "QuillCompass_Live.lua", "Other.lua") { Set-Content "$wtf\$f" "x" }
Install; Is "it installs, under the name the Store gave it" ($pfn -eq "CloudchaserXI.CloudchaserAddons_kk18ams8k92xm"); $data = "$env:LOCALAPPDATA\Packages\$pfn\LocalState"

# The first time.
Open; Until "opened from Start, the set-up window finds the game" { (Words).Contains($game) }; Start-Sleep 1; Picture (Mine)[0].Id "store-setup"
Is "nothing is chosen and nothing is written yet" (!(In "Glasswright") -and !(Test-Path "$data\set up.txt"))
[Glass.Tray]::Click((Mine)[0].Id, "Set up") | Out-Null; Start-Sleep 1; Is "with nothing chosen, Set up does nothing" (!(Test-Path "$data\set up.txt"))
Press "Glasswright"; Press "Quill & Compass"; Press "Start with Windows"; Start-Sleep 1; Picture (Mine)[0].Id "store-setup-chosen"; Press "Set up"
Until "it runs" { (Ask).helper -eq $version }; Is "from the package" ((Mine)[0].Path -like "$place\*"); Until "both are on, with their add-ons in the game" { (Quill).on -eq $true -and !($all | Where-Object { !(In $_) }) }
Is "Touch buttons are off, and a touch presses nothing" ((Ask).touch -eq $false -and (Invoke-RestMethod "http://127.0.0.1:47841/glasswright/press/1" -Method Post -Headers @{ "X-Glasswright" = "1" }).said -eq "Switched off")
Until "its icon is by the clock" { (Mine).Count -eq 1 -and [Glass.Tray]::Icon((Mine)[0].Id) }; Until "a window opens" { @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -match "--app=http://127.0.0.1:47841" }).Count -gt 0 }
Is "its page is served" ((Invoke-WebRequest "http://127.0.0.1:47841/" -UseBasicParsing).Content -match "Glasswright")
Is "its files are where Windows removes them with the app" ((Test-Path "$data\set up.txt") -and !(Test-Path $web))
$run = Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue; Is "nothing is in the registry" (!$run."Cloudchaser Addons" -and !(Test-Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Cloudchaser Addons"))
Until "the game is told which helper this is, and that it is the Store's" { $w = Get-Content "$addons\Glasswright_Helper\Glasswright_Helper.toc" -Raw -ErrorAction SilentlyContinue; $w -match "## Version: $([regex]::Escape($version))" -and $w -match "## X-From: Microsoft Store" }
$state = { (Get-ItemProperty "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\$pfn\CloudchaserAddons" -ErrorAction SilentlyContinue).State }
Until "Windows will start it" { (& $state) -eq 2 }
Open; Start-Sleep 5; Is "opened again it is still one" ((Mine).Count -eq 1); $t = (Mine)[0].Id; [Glass.Tray]::Menu($t); Start-Sleep 2; Picture $t "store-menu"; [Glass.Tray]::Menu($t)
Set-Content "$addons\Glasswright\Glasswright.toc" ((Get-Content "$addons\Glasswright\Glasswright.toc" -Raw) -replace "## Version: \S+", "## Version: 1.0.2") -NoNewline
Mine | Stop-Process -Force; Start-Sleep 2; Open; Until "an old add-on is brought up to date" { (Get-Content "$addons\Glasswright\Glasswright.toc" -Raw) -match "## Version: $([regex]::Escape($version))" }; Until "and it runs without asking again" { (Ask).helper -eq $version }

# Taken off by its own menu, then by Windows.
$rule = "Cloudchaser Addons (phone or tablet)"; $me = (Mine)[0].Path; Set-Content "$data\phones and tablets.txt" "x"
netsh advfirewall firewall add rule name="$rule" dir=in action=allow protocol=TCP localport=47842 remoteip=localsubnet profile=any | Out-Null; netsh advfirewall firewall add rule name="asked by Windows" dir=in action=allow program="$me" protocol=TCP | Out-Null
function Rules { @(Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -in $rule, "asked by Windows" }).Count }; Is "there are two firewall rules to take away" ((Rules) -eq 2)
$t = (Mine)[0].Id; & $ps -NoProfile -Command "Invoke-CommandInDesktopPackage -PackageFamilyName '$pfn' -AppId App -Command '$place\$name.exe' -Args '/uninstall'"
Until "Remove asks first" { (Words) -match "off this PC" }; Picture ((Mine) | Where-Object Id -ne $t)[0].Id "store-remove"; Is "and nothing has gone yet" (In "Glasswright"); Press "OK"; Until "it says what is left to do" { (Words) -match "the program goes too" }; Press "OK"
Until "nothing of ours is left in the game" { !($all | Where-Object { Test-Path "$addons\$_" }) -and !(Test-Path "$wtf\Glasswright.lua") -and !(Test-Path "$wtf\QuillCompass_Live.lua") }
Until "the firewall rules for a phone are gone" { (Rules) -eq 0 }; Is "and so is the folder that says which helper this was" (!(Test-Path "$addons\Glasswright_Helper")); Is "what is not ours is untouched" ((Test-Path "$addons\Someone Else") -and (Test-Path "$wtf\Other.lua")); Until "it is closed" { (Mine).Count -eq 0 }; Until "and Windows has taken the program and all its files, with no second step" { !(Test-Path "$env:LOCALAPPDATA\Packages\$pfn") -and !(Test-Path $place) -and !(& $state) }

# Taken off by Windows alone: what stays.
Install; Open; Until "set up again" { (Words).Contains($game) }; Press "Glasswright"; Start-Sleep 1; Press "On a Corsair Xeneon Edge, as a widget in iCUE"; Start-Sleep 1; Picture (Mine)[0].Id "store-edge"; Press "Set up"; Until "it runs" { (Ask).helper -eq $version }; Until "for an Edge, the panel file is shown with its last step" { (Words) -match "Drag the selected file" -and (Test-Path "$env:USERPROFILE\Downloads\glasswright-edge-panel-$version.icuewidget") }; Press "OK"; Is "the guide's add-on is not put there unasked" (!(In "QuillCompass_Live")); Start-Sleep 3; Uninstall; Start-Sleep 3
Is "uninstalled while it runs, the program and its files are gone" ((Mine).Count -eq 0 -and !(Test-Path "$env:LOCALAPPDATA\Packages\$pfn")); Write-Host "      left in the game: $((Get-ChildItem $addons).Name -join ', ')"

# The copy from the website is there already.
New-Item $web -ItemType Directory | Out-Null; Copy-Item "$env:WINDIR\System32\PING.EXE" "$web\Cloudchaser Addons.exe"; Install; Open
Until "beside the website's copy, it says so" { (Words) -match "already on this PC" }; Picture (Mine)[0].Id "store-another"; Press "OK"; Until "and closes" { (Mine).Count -eq 0 }; Is "without touching it" (Test-Path "$web\Cloudchaser Addons.exe")
Uninstall; Remove-Item $web, $wow -Recurse -Force; Write-Host "all of it passed"
