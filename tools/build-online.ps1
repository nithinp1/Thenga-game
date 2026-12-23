# Rebuild the bundled extension only when changing native/crew_link.
# Ordinary play and GDScript editing use the prebuilt DLL.
param([int]$Jobs = 4)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$target = Join-Path $env:TEMP 'Thenga-Crew-Cargo-v4'
$manifest = Join-Path $root 'native\crew_link\Cargo.toml'
$folder = Join-Path $root 'game\crew\native'
[void][System.IO.Directory]::CreateDirectory($folder)
$oldFlags = $env:CARGO_ENCODED_RUSTFLAGS
try {
    # Keep local machine paths out of panic messages in the public DLL.
    $env:CARGO_ENCODED_RUSTFLAGS = @(
        '-C', 'target-feature=+crt-static',
        "--remap-path-prefix=$env:USERPROFILE=/builder",
        "--remap-path-prefix=$target=/target",
        "--remap-path-prefix=$root=/thenga"
    ) -join [char]31
    cargo build --release --locked --jobs $Jobs --manifest-path $manifest --target-dir $target --target x86_64-pc-windows-msvc
    if ($LASTEXITCODE -ne 0) { throw 'Unable to compile the online transport.' }
    Copy-Item -LiteralPath (Join-Path $target 'x86_64-pc-windows-msvc\release\thenga_link.dll') -Destination $folder -Force
} finally {
    $env:CARGO_ENCODED_RUSTFLAGS = $oldFlags
}
