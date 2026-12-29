# PowerShell 7. Run in a quiet Windows session, one graphical instance at a time.
param(
    [string]$Launcher = (Join-Path $PSScriptRoot '../../build/PixelWarSimulator4/像素战争模拟器.exe'),
    [ValidateSet('trial4','v4','verify','v2','v3','tour','study','bench','paths','soak')]
    [string[]]$Suites = @('trial4','v4','verify','v2','v3')
)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path -LiteralPath $Launcher).Path
$folder = Join-Path $PSScriptRoot ('../../qa/v4/run_' + [guid]::NewGuid().ToString('N'))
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
    if ($suite -eq 'soak') {
        $mode = '--resolution 1600x900 --max-fps 60'
        $timeout = 1200000
    }
    $options = '--log-file "' + $log + '" --disable-vsync ' + $mode + ' -- --' + $suite
    $process = Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe -Parent) -ArgumentList $options -WindowStyle Hidden -PassThru
    if (-not $process.WaitForExit($timeout)) { throw "Timeout. Check PID $($process.Id) before starting another check" }
    if ($process.ExitCode -ne 0) { throw "Suite $suite exit $($process.ExitCode)" }
    $s = Get-Content -LiteralPath $log -Raw -Encoding utf8
    if ($s -notmatch '(?m)^QA_END PASS\s*$' -or $s -match '(?m)FAIL|SCRIPT ERROR|ERROR:|WARNING:|device lost') {
        throw "Incomplete or failed suite $suite. Inspect $log"
    }
    Write-Output "$suite passed"
}
