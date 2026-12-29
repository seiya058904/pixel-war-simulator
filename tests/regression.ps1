#requires -Version 7.0
# Full standalone headless suite. Run from a checkout with the matching Godot console binary.
# licenses.gd and minis.gd regenerate notices and thumbnails. They are not test cases.
# stage4 runs its current checks; optional -- compare needs the archived 3.0 source.
[CmdletBinding()]
param([string]$Godot = $env:GODOT)

$ErrorActionPreference = 'Stop'
if (-not $Godot) { throw 'Provide -Godot or set GODOT to the Godot console executable.' }
$engine = (Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$root = Split-Path -Parent $PSScriptRoot
$id = 'run_' + [guid]::NewGuid().ToString('N')
$run = Join-Path $root "qa/v41/temp/regression_$id"
Write-Host "Isolated test outputs and logs in $run"
# Several V4 scripts write fixed res://qa/v4 paths. Keep archived QA evidence intact.
New-Item -ItemType Directory -Path "$run/qa/v4/field", "$run/tests" -Force | Out-Null
foreach ($name in 'game','lands','roles','sim','assets','main.tscn','project.godot') {
    Copy-Item -LiteralPath (Join-Path $root $name) -Destination $run -Recurse
}
Copy-Item -LiteralPath "$root/qa/.gdignore" -Destination "$run/qa"
Copy-Item -Path "$PSScriptRoot/*.gd" -Destination "$run/tests"
Copy-Item -LiteralPath "$PSScriptRoot/.gdignore" -Destination "$run/tests"

function Invoke-BattleCheck([string]$Name, [string[]]$Arguments) {
    Write-Host "Running $Name"
    $log = Join-Path $run "$Name.log"
    & $engine --headless --path $run @Arguments *> $log
    $code = $LASTEXITCODE
    $errors = Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|ERROR:|^FAIL\b|^REOPEN FAIL'
    $missing = $Name.StartsWith('reopen_') -and -not (Select-String -LiteralPath $log -SimpleMatch 'REOPEN PASS' -Quiet)
    if ($code -ne 0 -or $errors -or $missing) {
        Get-Content -LiteralPath $log -Tail 25 | Out-Host
        throw "$Name failed (exit $code). See $log"
    }
    Add-Content -LiteralPath "$run/results.txt" -Value "PASS $Name"
}

Invoke-BattleCheck 'import' @('--import')
$suite = Get-ChildItem -LiteralPath "$run/tests" -Filter '*.gd' -File |
    Where-Object BaseName -NotIn @('licenses', 'minis', 'reopen') |
    Sort-Object BaseName
foreach ($test in $suite) {
    $options = @('--script', "res://tests/$($test.Name)")
    if ($test.BaseName -eq 'field_stability') { $options += @('--', 'soak') }
    Invoke-BattleCheck $test.BaseName $options
}
foreach ($phase in 'reopen_write','reopen_read') {
    Invoke-BattleCheck $phase @('--script', 'res://tests/reopen.gd', '--', $phase, $id)
}
Write-Host "PASS import and $($suite.Count + 2) headless test processes"
