param(
    [string]$Ndk = $env:ANDROID_NDK_HOME,
    [string]$UpstreamDir = $env:UPSTREAM_DIR,
    [string]$OutFile = ''
)

# Build the DPD2329-adapted CVE-2026-99491 helper on Windows with the
# Android NDK. This intentionally uses the native .cmd compiler wrapper.
# The resulting ELF is for the exact OS7 17.3.5.9 / 6.1.172 build only.

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path $root 'work'
$upstreamUrl = 'https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot.git'
$upstreamCommit = '7aee642ef0c8d2ab540186f3085f9d280163603a'
$patch = Join-Path $root 'patches\x100s-dpd2329.patch'
$api = '35'

if (-not $OutFile) {
    $OutFile = Join-Path $work 'wacom-dpd2329'
}
if (-not $UpstreamDir) {
    $UpstreamDir = Join-Path $work 'upstream'
}

function Stop-WithError([string]$Message) {
    Write-Error $Message
    exit 1
}

function Invoke-Checked([string]$FilePath, [string[]]$Arguments) {
    & $FilePath @Arguments
    if ($LASTEXITCODE -ne 0) {
        Stop-WithError "$FilePath exited with $LASTEXITCODE"
    }
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Stop-WithError 'git is required'
}
if (-not (Test-Path -LiteralPath $patch -PathType Leaf)) {
    Stop-WithError "patch not found: $patch"
}

New-Item -ItemType Directory -Force -Path $work | Out-Null

if (-not (Test-Path -LiteralPath (Join-Path $UpstreamDir '.git'))) {
    if ($env:UPSTREAM_DIR) {
        Stop-WithError "UPSTREAM_DIR is not a git checkout: $UpstreamDir"
    }
    Write-Output "Cloning upstream into $UpstreamDir"
    Invoke-Checked 'git' @('clone', '--quiet', $upstreamUrl, $UpstreamDir)
}

Write-Output "Checking out upstream commit $upstreamCommit"
Invoke-Checked 'git' @('-C', $UpstreamDir, 'checkout', '--quiet', '--detach', $upstreamCommit)

& git -C $UpstreamDir apply --reverse --check $patch 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Output 'Patch is already applied'
} else {
    Write-Output "Checking and applying $patch"
    Invoke-Checked 'git' @('-C', $UpstreamDir, 'apply', '--check', $patch)
    Invoke-Checked 'git' @('-C', $UpstreamDir, 'apply', $patch)
}

if (-not $Ndk) {
    Stop-WithError 'pass -Ndk <path> or set ANDROID_NDK_HOME'
}

$clang = Join-Path $Ndk "toolchains\llvm\prebuilt\windows-x86_64\bin\aarch64-linux-android${api}-clang.cmd"
if (-not (Test-Path -LiteralPath $clang -PathType Leaf)) {
    Stop-WithError "compiler not found: $clang (this script is for Windows; use build-wacom.sh on Unix)"
}

$outDir = Split-Path -Parent $OutFile
if ($outDir) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

$tempBuildDir = Join-Path $work 'tmp'
New-Item -ItemType Directory -Force -Path $tempBuildDir | Out-Null
$env:TEMP = $tempBuildDir
$env:TMP = $tempBuildDir
$env:TMPDIR = $tempBuildDir

$srcDir = Join-Path $UpstreamDir 'src'
$sources = @('main.c', 'util.c', 'uaf.c', 'trace.c', 'cred.c', 'ksu.c', 'vr.c', 'selinux.c') |
    ForEach-Object { Join-Path $srcDir $_ }

$compilerArgs = @(
    '-O2', '-std=gnu11', '-static', '-fno-stack-protector', '-fno-pic',
    "-I$srcDir",
    '-Wall', '-Wextra', '-Werror',
    '-Wl,--gc-sections', '-Wl,-s', '-Wl,--build-id=none', '-Wl,-z,norelro'
) + $sources + @('-o', $OutFile)

Write-Output "Building $OutFile with $clang"
Invoke-Checked $clang $compilerArgs

$hash = (Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Output "$hash  $OutFile"
Write-Output 'Built helper for DPD2329 / DPD2350E_A_17.3.5.9.W10 / 6.1.172 only.'
Write-Output 'Do not commit the ELF; use it only when SELinux is Enforcing and kernelsu is not loaded.'
