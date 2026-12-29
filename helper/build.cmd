@echo off
rem Builds "Glasswright helper.exe" beside this file with the C# compiler that comes with Windows.
"%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize+ /debug- /win32icon:"%~dp0icon.ico" /out:"%~dp0Glasswright helper.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "%~dp0Program.cs" "%~dp0Server.cs" "%~dp0Strip.cs" "%~dp0Art.cs" "%~dp0GameFiles.cs" "%~dp0Blp.cs" "%~dp0Touch.cs" "%~dp0Update.cs" "%~dp0Takeover.cs"
if errorlevel 1 (echo Build failed.) else (echo Built.)
pause
