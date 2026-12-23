# Export the game, portable ZIP and per-user installer from the checked-in assets.
param(
    [string]$Godot = $env:GODOT_CONSOLE,
    [string]$MakeNSIS = $env:MAKENSIS
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'game'
$build = Join-Path $root 'build'
if (-not $Godot) {
    $Godot = Join-Path $env:LOCALAPPDATA 'Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe'
}
if (-not $MakeNSIS) {
    $MakeNSIS = Join-Path ${env:ProgramFiles(x86)} 'NSIS\makensis.exe'
}
$line = Get-Content -LiteralPath (Join-Path $project 'project.godot') | Where-Object { $_ -match '^config/version=' }
$version = $line.Split('"')[1]
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Missing game version.' }
if (-not (Test-Path -LiteralPath $Godot)) { throw 'Supply -Godot with your Godot 4.8 console path.' }
[void][System.IO.Directory]::CreateDirectory($build)
function Invoke-ThengaExportStep {
    param([string[]]$Options)
    $output = & $Godot --path $project @Options 2>&1
    if ($LASTEXITCODE -ne 0 -or $output -match 'ERROR:|SCRIPT ERROR:') {
        $output | Select-String 'ERROR:|SCRIPT ERROR:|at: '
        throw "Godot step failed $Options"
    }
}
$binary = Join-Path $build 'THENGA.exe'
Invoke-ThengaExportStep @('--headless','--import','--quiet')
Invoke-ThengaExportStep @('--headless','--editor','--quit','res://main.tscn')
Invoke-ThengaExportStep @('--headless','--export-release','Windows',$binary)
if ((Get-Item -LiteralPath $binary).VersionInfo.ProductVersion -ne "$version.0") {
    throw 'Check the Windows version in game/export_presets.cfg.'
}
Copy-Item -LiteralPath (Join-Path $project 'crew\native\thenga_link.dll') -Destination $build -Force
Copy-Item -LiteralPath (Join-Path $root 'HOW-TO-PLAY.txt') -Destination (Join-Path $build 'How to play.txt') -Force
Copy-Item -LiteralPath (Join-Path $root 'PLAY-WITH-A-FRIEND.txt') -Destination (Join-Path $build 'Play with a friend.txt') -Force
$art = 'THENGA-Crew.png','THENGA-Field-Guide.png','THENGA-Route.png'
foreach ($item in $art) {
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $build -Force
}
$notices = Join-Path $build 'credits'
[void][System.IO.Directory]::CreateDirectory($notices)
$credits = Get-ChildItem -LiteralPath (Join-Path $root 'credits') -File | Where-Object { $_.Extension -in '.txt','.md' }
$credits | Copy-Item -Destination $notices -Force
# Use an explicit list so local exports and debug logs never enter the archive.
$files = @('THENGA.exe','thenga_link.dll','How to play.txt','Play with a friend.txt') + $art
foreach ($credit in $credits) { $files += 'credits/'+$credit.Name }
$portable = Join-Path $root "THENGA-$version-Windows.zip"
$tmp = "$portable.$PID.tmp"
$zip = [IO.Compression.ZipFile]::Open($tmp,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($item in $files) {
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $build $item),$item)
    }
} finally {
    $zip.Dispose()
}
[IO.File]::Move($tmp,$portable,$true)
Write-Output "Portable release $portable"
if (-not (Test-Path -LiteralPath $MakeNSIS)) {
    Write-Warning 'Supply -MakeNSIS for an additional Windows installer.'
    return
}
& $MakeNSIS /V2 "/DVERSION=$version" (Join-Path $PSScriptRoot 'windows\THENGA.nsi')
if ($LASTEXITCODE -ne 0) { throw 'NSIS packaging failed.' }
Write-Output "Installer THENGA-$version-Setup.exe"
