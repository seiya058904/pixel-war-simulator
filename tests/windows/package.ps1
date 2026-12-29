param([string]$Godot=$env:GODOT)
$ErrorActionPreference='Stop'
Set-Location (Join-Path $PSScriptRoot '../..')
if (!$Godot) {throw 'Set GODOT to the 4.7.2 console executable'}
$target='build/PWS41'
New-Item -Type Directory -Force "$target/engine" | Out-Null
function Invoke-EngineCheck {
    $lines = & $Godot --headless --path . @args 2>&1
    $lines | Write-Output
    if ($LASTEXITCODE -or $lines -match 'SCRIPT ERROR|ERROR:') {throw "Godot failed $args"}
}
Invoke-EngineCheck --import
Invoke-EngineCheck --export-release 'Windows Desktop' "$target/engine/PixelWar.exe"
& ./tests/windows/build.ps1
Copy-Item docs/v41/操作指南.txt,docs/v41/素材与许可.md,docs/Godot-LICENSE.txt,docs/Godot-THIRDPARTY.txt,LICENSE -Destination $target
$zip='build/PixelWarSimulator-4.1.0-Windows-x64.zip'
Compress-Archive "$target/*" $zip -Force
Get-FileHash $zip
