@echo off
rem Builds "Cloudchaser Addons.exe" beside this file with the C# compiler that comes with Windows.
rem With the parts made by "tools\pack.py parts" beside it, the pages, the Edge Panel and the add-ons go inside the program.
set parts=
if exist "%~dp0parts\edge.zip" set parts=/resource:"%~dp0parts\edge.zip",edge.zip /resource:"%~dp0parts\tall.zip",tall.zip /resource:"%~dp0parts\addons.zip",addons.zip
"%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize+ /debug- /win32manifest:"%~dp0app.manifest" /win32icon:"%~dp0icon.ico" /resource:"%~dp0icon.ico",icon.ico /resource:"%~dp0glasswright.png",glasswright.png /resource:"%~dp0quill.png",quill.png /out:"%~dp0Cloudchaser Addons.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.IO.Compression.dll %parts% "%~dp0Program.cs" "%~dp0Server.cs" "%~dp0Strip.cs" "%~dp0Art.cs" "%~dp0GameFiles.cs" "%~dp0Blp.cs" "%~dp0Touch.cs" "%~dp0Phone.cs" "%~dp0PhoneWindow.cs" "%~dp0UpdateWindow.cs" "%~dp0Qr.cs" "%~dp0Update.cs" "%~dp0Takeover.cs" "%~dp0Parts.cs" "%~dp0AddOns.cs" "%~dp0Home.cs" "%~dp0Products.cs" "%~dp0Setup.cs" "%~dp0Uninstall.cs" "%~dp0Album.cs"
if errorlevel 1 (echo Build failed.) else (echo Built.)
pause
