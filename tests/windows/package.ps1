param([string]$Godot=$env:GODOT)
$ErrorActionPreference='Stop'
Set-Location (Join-Path $PSScriptRoot '../..')
if (!$Godot) {throw 'Set GODOT to the 4.7.2 console executable'}
$target='build/PWS42'
New-Item -Type Directory -Force "$target/engine" | Out-Null
function Invoke-EngineCheck {
    $lines = & $Godot --headless --path . @args 2>&1
    $lines | Write-Output
    if ($LASTEXITCODE -or $lines -match 'SCRIPT ERROR|ERROR:') {throw "Godot failed $args"}
}
Invoke-EngineCheck --import
Invoke-EngineCheck --export-release 'Windows Desktop' "$target/engine/PixelWar.exe"
& ./tests/windows/build.ps1
Copy-Item docs/v42/操作指南.txt,docs/v42/素材与许可.md,docs/Godot-LICENSE.txt,docs/Godot-THIRDPARTY.txt,LICENSE -Destination $target
$zip='build/PixelWarSimulator-4.2.0-Windows-x64.zip'
$expected=@('PixelWarSimulator.exe','engine/PixelWar.exe','操作指南.txt','素材与许可.md','Godot-LICENSE.txt','Godot-THIRDPARTY.txt','LICENSE')
$root=(Resolve-Path $target).Path
$files=Get-ChildItem -LiteralPath $root -Recurse -Force
if ($files | Where-Object LinkType) { throw 'Unexpected link in package directory' }
$actual=$files | Where-Object { !$_.PSIsContainer } | ForEach-Object {
    [IO.Path]::GetRelativePath($root,$_.FullName).Replace('\','/')
}
if (Compare-Object $expected $actual -CaseSensitive) { throw 'Unexpected package contents. Build from a clean checkout.' }
Compress-Archive "$target/*" $zip -Force
Get-FileHash $zip
