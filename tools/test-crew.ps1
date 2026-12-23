# Independent local clients. Only -Route -Internet uses the public relays.
param(
    [ValidateRange(2,4)][int]$Players = 2,
    [switch]$Quick,
    [switch]$GuestClimbs,
    [switch]$Pictures,
    [switch]$Film,
    [switch]$Rejoin,
    [switch]$Route,
    [switch]$Internet,
    [string]$Pack = ''
)
$ErrorActionPreference = 'Stop'
if ($Internet -and -not $Route) { throw 'Internet mode is available only for -Route.' }
$root = Split-Path $PSScriptRoot -Parent
$editor = Join-Path $env:LOCALAPPDATA 'Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe'
if ($env:GODOT_CONSOLE) { $editor = $env:GODOT_CONSOLE }
if (-not (Test-Path -LiteralPath $editor)) { throw 'Set GODOT_CONSOLE to a Godot 4.8 console editor executable.' }
$project = Join-Path $root 'game'
$logs = Join-Path $root 'playtests'
[void][System.IO.Directory]::CreateDirectory($logs)
# Ask Windows for a free local UDP pair, since reserved ports vary by PC.
$port = 0
for ($tryIndex = 0; $tryIndex -lt 16 -and $port -eq 0; $tryIndex++) {
    $first = $null
    $second = $null
    try {
        $first = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0))
        $candidate = $first.Client.LocalEndPoint.Port
        if ($candidate -gt 65534) { continue }
        $second = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,$candidate + 1))
        $port = $candidate
    } catch [Net.Sockets.SocketException] {
        continue
    } finally {
        if ($null -ne $second) { $second.Dispose() }
        if ($null -ne $first) { $first.Dispose() }
    }
}
if ($port -eq 0) { throw 'No available local UDP pair for tests.' }
$driverName = if ($Route) { 'route_sync.gd' } else { 'crew_run.gd' }
$driver = "res://tests/$driverName"
$launch = '--path "'+$project+'"'
$workingDirectory = $root
$runnerFiles = @()
if ($Pack) {
    $path = (Resolve-Path -LiteralPath $Pack).Path
    # Release templates ignore external script drivers. Run the editor
    # with the exported pack and its DLL in a private runner directory.
    $workingDirectory = Join-Path $logs ("runner-"+[guid]::NewGuid().ToString('N'))
    $runnerFiles = @($editor,(Join-Path (Split-Path -Parent $path) 'thenga_link.dll'))
    if ($editor -match '_console.exe$') { $runnerFiles += $editor -replace '_console.exe$','.exe' }
    $launch = '--main-pack "'+$path+'"'
    $driver = Join-Path $project "tests\$driverName"
}
$seats = @()
$report = 'crew-'+$port
$testArgs = "--playtest --size=$Players --port=$port"
if ($Internet) {
    $invite = Join-Path $logs "invite-$port.tmp"
    if (Test-Path -LiteralPath $invite) { throw 'Temporary invitation path in use. Retry for a different port.' }
    $testArgs += ' --internet'
}
if ($Quick) { $testArgs += ' --quick' }
if ($GuestClimbs) { $testArgs += ' --guest-climbs' }
if ($Rejoin) { $testArgs += ' --rejoin' }
if ($Film) { $testArgs += ' --film' }
$issues = 0
$oldTestDir = $env:THENGA_TEST_DIR
try {
    $env:THENGA_TEST_DIR = $logs
    if ($Pack) {
        New-Item -ItemType Directory -Path $workingDirectory | Out-Null
        Copy-Item -LiteralPath $runnerFiles -Destination $workingDirectory
        $editor = Join-Path $workingDirectory (Split-Path -Leaf $editor)
    }
    foreach ($n in 1..$Players) {
        $screen = '--headless'
        if ($Film -or $Pictures) {
            $screen = '--position 4600,2500 --resolution 1280x720 --disable-vsync'
            if ($Film) {
                $file = Join-Path $logs "camera$n.avi"
                $screen += ' --write-movie "'+$file+'" --fixed-fps 30'
            } else { $screen += ' --audio-driver Dummy' }
        }
        $options = "$launch $screen --quit-after 14500 --script ""$driver"" -- $testArgs --seat=$n"
        $file = Join-Path $logs "$report-$n"
        $seats += Start-Process -FilePath $editor -WindowStyle Hidden -ArgumentList $options -PassThru -WorkingDirectory $workingDirectory -RedirectStandardOutput "$file.log" -RedirectStandardError "$file.err"
        if ($Route -and -not $Internet -and $n -eq 1) {
            # A fresh copy of the editor can take longer to load the pack
            # than the guest. Wait for the actual game socket before joining.
            $deadline = [DateTime]::UtcNow.AddSeconds(20)
            while (-not (Select-String -LiteralPath "$file.log" -Pattern "^LAN ready $port$" -Quiet)) {
                if ($seats[0].HasExited -or [DateTime]::UtcNow -gt $deadline) {
                    throw "LAN host did not start. Check $file.log and $file.err"
                }
                Start-Sleep -Milliseconds 100
            }
        } else {
            Start-Sleep -Milliseconds 340
        }
    }
    foreach ($n in 1..$Players) {
        $proc = $seats[$n-1]
        if (-not $proc.WaitForExit(151000)) { throw "Seat $n took too long" }
        $file = Join-Path $logs "$report-$n"
        $lines = @(Get-Content -LiteralPath "$file.log", "$file.err")
        $lines | Select-String -Pattern 'THENGA network|^Seat |^ROUTE |delivery |^ERROR|^SCRIPT ERROR|WARNING|^Marker ' | Select-Object -First 30 | ForEach-Object { Write-Output $_.Line }
        $success = if ($Route) { 'ROUTE OK seat' } else { "THENGA network seat $n .+ 0 failed" }
        if ($proc.ExitCode -ne 0 -or $lines -match 'ERROR:|SCRIPT ERROR:' -or -not ($lines -match $success)) {
            Write-Output "Check $file.log and $file.err"
            $issues++
        }
    }
} finally {
    $env:THENGA_TEST_DIR = $oldTestDir
    foreach ($proc in $seats) {
        if (-not $proc.HasExited) { $proc.Kill() }
        $proc.Dispose()
    }
    if ($Internet -and (Test-Path -LiteralPath $invite)) { Remove-Item -LiteralPath $invite }
    if ($Pack -and (Test-Path -LiteralPath $workingDirectory)) {
        foreach ($src in $runnerFiles) {
            $local = Join-Path $workingDirectory (Split-Path -Leaf $src)
            if (Test-Path -LiteralPath $local) { Remove-Item -LiteralPath $local }
        }
        if (-not (Get-ChildItem -LiteralPath $workingDirectory -Force)) {
            Remove-Item -LiteralPath $workingDirectory
        }
    }
}
if ($issues) { throw "$issues co-op client checks failed." }
if ($Internet) { Write-Output "All $Players local seats passed on an Internet room." }
else { Write-Output "All $Players seats passed on loopback $port." }
