# Builds the Microsoft Store's copy and its package. First: python tools/pack.py VERSION parts. Usage: store/build.ps1 OUTDIR
# The name and publisher in identity.json are the ones on the app's Product identity page in Partner Center.
param([string]$out)
$ErrorActionPreference = "Stop"; $here = $PSScriptRoot; $helper = Join-Path $here "..\helper"; $layout = Join-Path $env:TEMP "store-layout"
$version = (Get-Content (Join-Path $here "..\panel\manifest.json") -Raw | ConvertFrom-Json).version; $id = Get-Content (Join-Path $here "identity.json") -Raw | ConvertFrom-Json
$kit = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\makeappx.exe" | Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1 -ExpandProperty DirectoryName
$winmd = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\UnionMetadata\10.*\Windows.winmd" | Sort-Object { [version]$_.Directory.Name } | Select-Object -Last 1 -ExpandProperty FullName
Remove-Item $layout -Recurse -Force -ErrorAction SilentlyContinue; New-Item $layout, $out -ItemType Directory -Force | Out-Null
$net = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$resources = @("icon.ico", "glasswright.png", "quill.png" | ForEach-Object { "/resource:$helper\$_,$_" }) + @("edge.zip", "tall.zip", "addons.zip" | ForEach-Object { "/resource:$helper\parts\$_,$_" })
& "$net\csc.exe" /nologo /define:STORE /target:winexe /platform:x64 /optimize+ /debug- "/win32manifest:$helper\app.manifest" "/win32icon:$helper\icon.ico" "/out:$layout\CloudchaserAddons.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.IO.Compression.dll "/r:$net\System.Runtime.dll" "/r:$winmd" $resources (Get-ChildItem "$helper\*.cs" | ForEach-Object FullName)
if ($LASTEXITCODE) { throw "the helper did not build" }
Copy-Item (Join-Path $here "Assets") $layout -Recurse; Copy-Item (Join-Path $here "..\LICENSE") "$layout\LICENSE.txt"
$xml = [IO.File]::ReadAllText((Join-Path $here "AppxManifest.xml")).Replace("@NAME@", $id.name).Replace("@PUBLISHER@", $id.publisher).Replace("@VERSION@", $version)
[IO.File]::WriteAllText("$layout\AppxManifest.xml", $xml)
& "$kit\makepri.exe" createconfig /cf "$env:TEMP\priconfig.xml" /dq en-GB /o | Out-Null; & "$kit\makepri.exe" new /pr $layout /cf "$env:TEMP\priconfig.xml" /of "$layout\resources.pri" /mn "$layout\AppxManifest.xml" /o | Out-Null
if ($LASTEXITCODE) { throw "makepri" }
$package = Join-Path $out "Cloudchaser-Addons-$version.msix"
& "$kit\makeappx.exe" pack /d $layout /p $package /o | Select-Object -Last 3; if ($LASTEXITCODE) { throw "makeappx" }
Get-FileHash $package | Format-List
