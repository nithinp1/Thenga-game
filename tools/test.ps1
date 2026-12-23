# Run from the workspace with pwsh -File .\tools\test.ps1
param([switch]$Pictures,[switch]$PalmOrders)
$ErrorActionPreference = 'Stop'
$editor = Join-Path $env:LOCALAPPDATA 'Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe'
if ($env:GODOT_CONSOLE) { $editor = $env:GODOT_CONSOLE }
$project = Join-Path (Split-Path $PSScriptRoot -Parent) 'game'
function Invoke-ThengaCheck {
    param([string[]]$Options)
    $lines = & $editor --path $project @Options 2>&1
    $status = $LASTEXITCODE
    $lines | ForEach-Object { Write-Output $_ }
    if ($status -ne 0 -or ($lines -match 'ERROR:|SCRIPT ERROR:')) {
        throw "Godot check failed with status $status"
    }
    if (($Options -contains '--script') -and -not ($lines -match 'THENGA (tests|input|harvest|aim|voice|room|team).*\s0 failed')) {
        throw 'Test did not run to completion'
    }
}
if (-not (Test-Path -LiteralPath $editor)) { throw "Set the path to your Godot 4.8 console editor near the top of this script." }
Invoke-ThengaCheck @('--headless','--import','--quiet')
Invoke-ThengaCheck @('--headless','--quit-after','350','--script','res://tests/palm_orders.gd','--','--playtest')
if ($PalmOrders) {
    & (Join-Path $PSScriptRoot 'test-crew.ps1') -Players 2 -Route
    return
}
Invoke-ThengaCheck @('--headless','--quit-after','350','--script','res://tests/aim_test.gd','--','--playtest')
foreach ($case in @('room_test','voice_test','team_rules')) {
    Invoke-ThengaCheck @('--headless','--quit-after','3400','--script',"res://tests/$case.gd",'--','--playtest')
}
$screen = @('--headless')
if ($Pictures) { $screen = @('--audio-driver','Dummy','--resolution','1280x720','--position','4600,2500') }
Invoke-ThengaCheck ($screen + @('--fixed-fps','60','--quit-after','1100','--script','res://tests/playtest.gd','--','--playtest'))
Invoke-ThengaCheck ($screen + @('--fixed-fps','60','--quit-after','1200','--script','res://tests/harvest_test.gd','--','--playtest'))
foreach ($fps in @(24,30,60,90,120,144)) {
    Write-Output "Testing controls at $fps fps"
    Invoke-ThengaCheck @('--headless','--fixed-fps',"$fps",'--quit-after','13500','--script','res://tests/input_run.gd','--','--playtest',"--hz=$fps")
}
& (Join-Path $PSScriptRoot 'test-crew.ps1') -Players 4 -Quick
