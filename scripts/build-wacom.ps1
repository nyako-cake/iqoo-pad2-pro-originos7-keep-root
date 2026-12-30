param(
    [string]$Ndk = $env:ANDROID_NDK_HOME,
    [string]$SourceDir = '',
    [string]$OutFile = ''
)

# Build the DPD2329-adapted CVE-2026-99491 helper from the in-repo source
# on Windows with the Android NDK. This intentionally uses the native
# .cmd compiler wrapper.
# The resulting ELF is for the exact OS7 17.3.5.9 / 6.1.172 build only.

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path $root 'work'
$api = '35'

if (-not $OutFile) {
    $OutFile = Join-Path $work 'wacom-dpd2329'
}
if (-not $SourceDir) {
    $SourceDir = Join-Path $root 'src\wacom-dpd2329'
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

if (-not (Test-Path -LiteralPath (Join-Path $SourceDir 'main.c') -PathType Leaf)) {
    Stop-WithError "adapted source not found under $SourceDir"
}

New-Item -ItemType Directory -Force -Path $work | Out-Null
Write-Output "Source: $SourceDir"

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

$srcDir = $SourceDir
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
Write-Output 'Compare SHA-256 with tools/wacom-dpd2329; use only when SELinux is Enforcing and kernelsu is not loaded.'
