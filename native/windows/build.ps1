# SPDX-License-Identifier: AGPL-3.0-only
#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Source,
    [string] $Output = "$PSScriptRoot/dist",
    [string] $MakeNsis,
    [switch] $Offline
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Source).Path
$out = [System.IO.Path]::GetFullPath($Output)
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:CI = 'true'
$env:VCPKG_DEFAULT_TRIPLET = 'x64-windows-static'
$env:VCPKG_DEFAULT_HOST_TRIPLET = 'x64-windows-static'
$env:VCPKG_INSTALLED_ROOT = Join-Path $env:VCPKG_ROOT 'installed'
$env:VCPKG_DISABLE_METRICS = '1'
function Invoke-Checked([string] $Tool, [string[]] $Arguments) {
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Tool failed ($LASTEXITCODE)" }
}
function Assert-Checksum([string] $File, [string] $Digest) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Digest) {
        throw "Expected pinned 1.5.3 input at $File. Use an unmodified source export with LF line endings."
    }
}
if (!(Test-Path -LiteralPath "$root/libs/hbb_common/src/config.rs")) { throw 'Missing hbb_common submodule' }
if (Test-Path -LiteralPath "$root/flutter/lib/chrowen_oss") { throw 'Pass a clean source export' }
if ((& rustc --version) -notmatch '^rustc 1\.88\.0 ') { throw 'Use Rust 1.88.0 (MSVC x64)' }
Assert-Checksum "$root/Cargo.lock" 'D5D283D30CCCC4E22E20FEAFED70EBCD1F2941833C9099FF5831F6224B331F8A'
Assert-Checksum "$root/flutter/pubspec.lock" 'EDF5A6F307AB21B757B158EE00A12CF735CBD053CC747FDE0F78C0A376188A2D'
Assert-Checksum "$root/src/flutter_ffi.rs" '39770D3B840EEFDE80E348D694227AB1D89A8366EBA6D47DB2B4581F5B68CD76'
$bridge = @{
    'src/bridge_generated.rs' = '78E826BCBE38FB0EDC346BCEFF76A4E3A1474956B5FEDFEFD12E37DAC7B01186'
    'src/bridge_generated.io.rs' = 'C4982B6AB59CEA3D29A3027CB06B4FDF4B57192AF2027C70D62E5A001904CF0D'
    'flutter/lib/generated_bridge.dart' = 'CA946ACB4D43242A982A0D6F87D77EE3C18699389B1E96EFA97F956433BC716A'
    'flutter/lib/generated_bridge.freezed.dart' = '5C41889F95D46EF4B57EBA34FC4C29B51E76EFAADA2ABF51E6C0CBBC112AE3D4'
}
foreach ($name in $bridge.Keys) {
    $file = Join-Path "$PSScriptRoot/bridge" (Split-Path $name -Leaf)
    Assert-Checksum $file $bridge[$name]
    Copy-Item -LiteralPath $file -Destination "$root/$name"
}
Invoke-Checked python @('-B', "$PSScriptRoot/apply.py", $root)
Invoke-Checked python @('-B', "$PSScriptRoot/../shared/apply.py", $root)
$lockFlag = if ($Offline) { '--frozen' } else { '--locked' }
$pathsScript = "$PSScriptRoot/portable_paths.py"
$cargoPaths = @('-B', $pathsScript, 'cargo', $root)
if ($Offline) { $cargoPaths += '--offline' }
$cargoHome = if ($env:CARGO_HOME) { (Resolve-Path -LiteralPath $env:CARGO_HOME).Path } else { "$HOME\.cargo" }
$sysroot = (& rustc --print sysroot).Trim()
if (!$sysroot -or $LASTEXITCODE) { throw 'Unable to locate rustc sysroot' }
# CARGO_ENCODED_RUSTFLAGS supersedes .cargo/config.toml, including the static CRT flag.
$env:CARGO_ENCODED_RUSTFLAGS = @(
    '-Ctarget-feature=+crt-static'
    "--remap-path-prefix=$root=client"
    "--remap-path-prefix=$cargoHome=cargo"
    "--remap-path-prefix=$sysroot=rust"
    "--remap-path-prefix=$HOME=user"
    '-Clink-arg=/PDBALTPATH:%_PDB%'
) -join [char]31
$env:CARGO_PROFILE_RELEASE_LTO = 'thin'
$env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = '8'
Push-Location -LiteralPath $root
try {
    Invoke-Checked python $cargoPaths
    Invoke-Checked cargo @('--config', 'paths=[".chrowen-kcp",".chrowen-opus"]', 'build', $lockFlag, '--release', '--lib', '--features', 'flutter')
    Set-Location -LiteralPath "$root/libs/virtual_display/dylib"
    Invoke-Checked cargo @('build', $lockFlag, '--release')
    Set-Location -LiteralPath "$root/flutter"
    $pubArgs = @('--no-version-check', 'pub', 'get', '--enforce-lockfile')
    if ($Offline) { $pubArgs += '--offline' }
    Invoke-Checked flutter $pubArgs
    Invoke-Checked python @('-B', $pathsScript, 'flutter', $root)
    Invoke-Checked flutter @('--no-version-check', 'build', 'windows', '--release', '--no-pub', '--build-name=2.0.1', '--build-number=2')
} finally {
    Pop-Location
}
$packageArgs = @('-B', "$PSScriptRoot/package.py", $root, $out)
if ($MakeNsis) { $packageArgs += @('--makensis', (Resolve-Path -LiteralPath $MakeNsis).Path) }
Invoke-Checked python $packageArgs
