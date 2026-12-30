#requires -Version 7.0
# Full standalone headless suite. Run from a checkout with the matching Godot console binary.
# licenses.gd and minis.gd regenerate notices and thumbnails. They are not test cases.
# stage4 runs its current checks; optional -- compare needs the archived 3.0 source.
# Supports parallel execution (-Workers) and deterministic full-coverage sharding (-Part / -Parts).
[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT,
    [int]$Workers = [Math]::Min(8, [Math]::Max(2, [Environment]::ProcessorCount)),
    [ValidateRange(1, 16)][int]$Part = 1,
    [ValidateRange(1, 16)][int]$Parts = 1,
    [string]$WorkRoot = ''
)

$ErrorActionPreference = 'Stop'
if ($Part -gt $Parts) { throw "Part ($Part) cannot exceed Parts ($Parts)." }
if (-not $Godot) { throw 'Provide -Godot or set GODOT to the Godot console executable.' }
$engine = (Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$root = Split-Path -Parent $PSScriptRoot
$id = 'run_' + [guid]::NewGuid().ToString('N')
$baseWork = if ($WorkRoot) { $WorkRoot } else { Join-Path ([IO.Path]::GetTempPath()) 'pws_regression' }
$run = Join-Path $baseWork "regression_$id"
$suiteClock = [Diagnostics.Stopwatch]::StartNew()
Write-Host "Isolated test outputs and logs in $run (part $Part/$Parts, workers=$Workers)"
# Several V4 scripts write fixed res://qa/v4 paths. Keep archived QA evidence intact.
New-Item -ItemType Directory -Path "$run/qa/v4/field", "$run/tests" -Force | Out-Null
foreach ($name in 'game','lands','roles','sim','assets','main.tscn','project.godot') {
    Copy-Item -LiteralPath (Join-Path $root $name) -Destination $run -Recurse
}
Copy-Item -LiteralPath "$root/qa/.gdignore" -Destination "$run/qa"
Copy-Item -Path "$PSScriptRoot/*.gd" -Destination "$run/tests"
Copy-Item -LiteralPath "$PSScriptRoot/.gdignore" -Destination "$run/tests"

function Invoke-BattleCheck([string]$Name, [string[]]$Arguments) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $log = Join-Path $run "$Name.log"
    & $engine --headless --path $run @Arguments *> $log
    $code = $LASTEXITCODE
    $sw.Stop()
    $errors = Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|ERROR:|^FAIL\b|^REOPEN FAIL'
    $missing = $Name.StartsWith('reopen_') -and -not (Select-String -LiteralPath $log -SimpleMatch 'REOPEN PASS' -Quiet)
    if ($code -ne 0 -or $errors -or $missing) {
        Get-Content -LiteralPath $log -Tail 25 | Out-Host
        throw "$Name failed (exit $code). See $log"
    }
    Add-Content -LiteralPath "$run/results.txt" -Value ("PASS {0} ({1:F2}s)" -f $Name, $sw.Elapsed.TotalSeconds)
    Write-Host ("PASS {0} ({1:F2}s)" -f $Name, $sw.Elapsed.TotalSeconds)
}

Invoke-BattleCheck 'import' @('--import')

# Measured CI runtime weights (seconds) for LPT scheduling and balanced sharding.
$weights = @{
    'field_perf' = 80
    'mixed_armies' = 68
    'tide4' = 65
    'routes' = 65
    'field_stability_s0' = 64
    'field_stability_s1' = 63
    'field_stability_s2' = 63
    'campaign_s0' = 68
    'campaign_s1' = 58
    'campaign_s2' = 58
    'campaign_s3' = 56
    'field_trials' = 46
    'audit4_wave' = 43
    'field_matchups' = 43
    'audit4_queue' = 35
    'replay' = 27
    'reopen' = 22
    'experiments' = 21
    'stage4' = 9
    'poses4' = 5
    'field_grip' = 5
    'guard_fixes' = 4
}

$suite = Get-ChildItem -LiteralPath "$run/tests" -Filter '*.gd' -File |
    Where-Object BaseName -NotIn @('licenses', 'minis', 'reopen') |
    Sort-Object BaseName

$tasks = [System.Collections.Generic.List[hashtable]]::new()
foreach ($test in $suite) {
    if ($test.BaseName -eq 'campaign') {
        for ($s = 0; $s -lt 4; $s++) {
            $name = "campaign_s$s"
            $tasks.Add(@{
                Name = $name
                Weight = $weights[$name]
                Steps = @(@{ Name = $name; Args = @('--script', 'res://tests/campaign.gd', '--', "--shard=$s/4") })
            })
        }
    } elseif ($test.BaseName -eq 'field_stability') {
        for ($s = 0; $s -lt 3; $s++) {
            $name = "field_stability_s$s"
            $tasks.Add(@{
                Name = $name
                Weight = $weights[$name]
                Steps = @(@{ Name = $name; Args = @('--script', 'res://tests/field_stability.gd', '--', 'soak', "--shard=$s/3") })
            })
        }
    } else {
        $name = $test.BaseName
        $w = if ($weights.ContainsKey($name)) { $weights[$name] } else { 5 }
        $tasks.Add(@{
            Name = $name
            Weight = $w
            Steps = @(@{ Name = $name; Args = @('--script', "res://tests/$($test.Name)") })
        })
    }
}
$tasks.Add(@{
    Name = 'reopen'
    Weight = $weights['reopen']
    Steps = @(
        @{ Name = 'reopen_write'; Args = @('--script', 'res://tests/reopen.gd', '--', 'reopen_write', $id) },
        @{ Name = 'reopen_read'; Args = @('--script', 'res://tests/reopen.gd', '--', 'reopen_read', $id) }
    )
})

# Deterministic LPT sort + greedy bin-pack across $Parts so every test executes in exactly one part.
$ordered = @($tasks | Sort-Object @{ Expression = { $_.Weight }; Descending = $true }, @{ Expression = { $_.Name }; Ascending = $true })
if ($Parts -eq 1) {
    $selected = $ordered
} else {
    $bins = [object[]]::new($Parts)
    $loads = [int[]]::new($Parts)
    for ($p = 0; $p -lt $Parts; $p++) {
        $bins[$p] = [System.Collections.Generic.List[hashtable]]::new()
    }
    foreach ($task in $ordered) {
        $best = 0
        for ($p = 1; $p -lt $Parts; $p++) {
            if ($loads[$p] -lt $loads[$best]) { $best = $p }
        }
        $bins[$best].Add($task)
        $loads[$best] += $task.Weight
    }
    $selected = @($bins[$Part - 1])
}
Write-Host ("Executing {0} test tasks ({1} total processes) for part {2}/{3}..." -f $selected.Count, (($selected | ForEach-Object { $_.Steps.Count } | Measure-Object -Sum).Sum), $Part, $Parts)

$results = $selected | ForEach-Object -Parallel {
    $task = $_
    $eng = $using:engine
    $work = $using:run
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $stepLogs = [System.Collections.Generic.List[string]]::new()
    foreach ($step in $task.Steps) {
        $stepName = $step.Name
        $stepArgs = $step.Args
        $log = Join-Path $work "$stepName.log"
        & $eng --headless --path $work @stepArgs *> $log
        $code = $LASTEXITCODE
        $errors = Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|ERROR:|^FAIL\b|^REOPEN FAIL'
        $missing = $stepName.StartsWith('reopen_') -and -not (Select-String -LiteralPath $log -SimpleMatch 'REOPEN PASS' -Quiet)
        if ($code -ne 0 -or $errors -or $missing) {
            $tail = (Get-Content -LiteralPath $log -Tail 25) -join "`n"
            return [pscustomobject]@{
                Name = $stepName
                Seconds = $sw.Elapsed.TotalSeconds
                Passed = $false
                Code = $code
                Log = $log
                Tail = $tail
            }
        }
        $stepLogs.Add($stepName)
    }
    $sw.Stop()
    [pscustomobject]@{
        Name = ($stepLogs -join '+')
        Seconds = $sw.Elapsed.TotalSeconds
        Passed = $true
        Code = 0
        Log = ''
        Tail = ''
    }
} -ThrottleLimit $Workers

$failed = @()
foreach ($r in ($results | Sort-Object Seconds -Descending)) {
    if ($r.Passed) {
        Add-Content -LiteralPath "$run/results.txt" -Value ("PASS {0} ({1:F2}s)" -f $r.Name, $r.Seconds)
        Write-Host ("PASS {0} ({1:F2}s)" -f $r.Name, $r.Seconds)
    } else {
        Write-Host ("FAIL {0} (exit {1}, {2:F2}s) -> {3}" -f $r.Name, $r.Code, $r.Seconds, $r.Log)
        if ($r.Tail) { Write-Host $r.Tail }
        $failed += $r
    }
}
if ($failed.Count -gt 0) {
    throw ("{0} test task(s) failed: {1}" -f $failed.Count, (($failed | ForEach-Object Name) -join ', '))
}

$suiteClock.Stop()
$procCount = ($selected | ForEach-Object { $_.Steps.Count } | Measure-Object -Sum).Sum
Write-Host ("PASS import and {0} headless test processes (part {1}/{2}) in {3:F1}s" -f $procCount, $Part, $Parts, $suiteClock.Elapsed.TotalSeconds)
