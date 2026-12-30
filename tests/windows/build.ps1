# Run after exporting the engine in a fresh PowerShell 7 session.
param(
  [string]$Target = (Join-Path $PSScriptRoot '../../build/PWS42'),
  [ValidatePattern('^[^\\/:*?"<>|]+\.exe$')][string]$LauncherName = 'PixelWarSimulator.exe',
  [string]$IconPath = (Join-Path $PSScriptRoot 'crest.ico')
)
$ErrorActionPreference='Stop'
$src=$PSScriptRoot
$root=(Resolve-Path (Join-Path $src '../..')).Path
$target=(Resolve-Path -LiteralPath $Target).Path
$engine=Join-Path $target 'engine/PixelWar.exe'
if (!(Test-Path -LiteralPath $engine -PathType Leaf)) { throw "Missing export $engine" }
$out=Join-Path $target $LauncherName
$objects=Join-Path $root 'build/obj42'
New-Item $objects -ItemType Directory -Force|Out-Null
if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)) {
  $finder=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio/Installer/vswhere.exe'
  $vs=& $finder -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
  if(!$vs){throw 'Requires Visual Studio C++ build tools for x64'}
  & (Join-Path $vs 'Common7/Tools/Launch-VsDevShell.ps1') -Arch amd64 -HostArch amd64 -SkipAutomaticLocation
}
$ico=Join-Path $objects 'gate.ico'
if ($IconPath) {
  Copy-Item -LiteralPath $IconPath -Destination $ico
} else {
  Add-Type -AssemblyName System.Drawing
  $icon=[System.Drawing.Icon]::ExtractAssociatedIcon($engine)
  $stream=[IO.File]::Create($ico)
  try { $icon.Save($stream) } finally { $stream.Dispose();$icon.Dispose() }
}
Push-Location $objects
try {
  & rc.exe /nologo /c65001 /fo gate.res (Join-Path $src 'gate.rc')
  if($LASTEXITCODE){throw "resource error"}
  & cl.exe /nologo /std:c++17 /O2 /EHsc /W4 /WX /analyze /analyze:external- /MT /utf-8 /DUNICODE /D_UNICODE (Join-Path $src 'gate.cpp') gate.res user32.lib /link /SUBSYSTEM:WINDOWS /DYNAMICBASE /NXCOMPAT "/OUT:$out"
  if($LASTEXITCODE){throw 'compile error'}
} finally { Pop-Location }
Get-FileHash -LiteralPath $out
