# PowerShell 7. Run in a quiet Windows session, one graphical instance at a time.
param(
    [string]$Launcher = (Join-Path $PSScriptRoot '../../build/PWS42/PixelWarSimulator.exe'),
    [ValidateSet('trial4','v4','verify','v2','v3','tour','study','bench','paths','soak','endurance','rush','lens','orders','focus','duet')]
    [string[]]$Suites = @('trial4','v4','verify','v2','v3'),
    [string]$OutputRoot = (Join-Path $PSScriptRoot '../../qa/v42')
)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path -LiteralPath $Launcher).Path
$folder = Join-Path $OutputRoot ('run_' + [guid]::NewGuid().ToString('N'))
$out = (New-Item -ItemType Directory -Path $folder).FullName
Write-Output "Logs $out"
$i = 0
foreach ($suite in $Suites) {
    $i++
    $log = Join-Path $out "$i-$suite.log"
    $timeout = 400000
    $mode = '--resolution 1280x720 --fixed-fps 30 --max-fps 100 --quit-after 14000'
    if ($suite -in 'study','tour') { $mode = $mode.Replace('1280x720','1600x900') }
    if ($suite -in 'paths','bench') { $mode = '--resolution 1600x900 --audio-driver Dummy' }
    if ($suite -in 'soak','endurance') {
        $mode = '--resolution 1600x900 --max-fps 60'
        $timeout = 1200000
    }
    $test = $suite
    if ($suite -eq 'endurance') {
        $test = 'soak --endurance'
        $timeout = 7500000
    }
    $options = '--log-file "' + $log + '" --disable-vsync ' + $mode + ' -- --' + $test
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe -Parent) -ArgumentList $options -WindowStyle Hidden -PassThru
    if ($suite -in 'soak','endurance') {
        $path = Join-Path (Split-Path $exe -Parent) 'engine/PixelWar.exe'
        while ($clock.ElapsedMilliseconds -lt $timeout -and !$process.WaitForExit(15000)) {
            $child = Get-Process -Name PixelWar -ErrorAction SilentlyContinue |
                Where-Object { $_.Path -eq $path -and $_.Parent.Id -eq $process.Id }
            if (!$child) { continue }
            [pscustomobject]@{
                seconds = [int]$clock.Elapsed.TotalSeconds
                privateBytes = $child.PrivateMemorySize64
                workingSet = $child.WorkingSet64
                threads = $child.Threads.Count
                handles = $child.HandleCount
                cpuSeconds = [int]$child.CPU
            } | Export-Csv -Path "$log.csv" -NoTypeInformation -Append
        }
    }
    if (-not $process.WaitForExit([Math]::Max(0, [int]($timeout - $clock.ElapsedMilliseconds)))) {
        throw "Timeout. Check PID $($process.Id) before starting another check"
    }
    if ($process.ExitCode -ne 0) { throw "Suite $suite exit $($process.ExitCode)" }
    $s = Get-Content -LiteralPath $log -Raw -Encoding utf8
    if ($s -notmatch '(?m)^QA_END PASS\s*\z' -or $s -match '(?m)FAIL|SCRIPT ERROR|ERROR:|WARNING:|device (was )?lost|VK_ERROR_DEVICE_LOST|on_device_lost') {
        throw "Incomplete or failed suite $suite. Inspect $log"
    }
    if ($suite -eq 'endurance' -and ($clock.Elapsed.TotalSeconds -lt 7200 -or
        $s -notmatch 'PASS endurance replay identical' -or !(Test-Path -LiteralPath "$log.csv"))) {
        throw "Incomplete endurance run or missing process samples. Inspect $log"
    }
    Write-Output "$suite passed"
}
