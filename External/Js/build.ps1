# Builds LfsJs.dll (LfsJs.c with quickjs-ng) for Win32 and Win64 with MinGW, into ..\bin, then
# copies it where the programs that use it run (Build-MinGWDll, ..\mingw.ps1).
# quickjs-ng's sources are in quickjs here, as released (VERSION.txt), without its libc module (no file or OS
# access for scripts). They are copied into %TEMP%\lfs-quickjs and two patches applied there, in this order
# (Update-Sources, ..\unpack.ps1): quickjs-debug.patch, the debugger's hooks, and quickjs-speed.patch, JSON, numbers,
# variables and sorting made faster. LfsJs.c includes the patched quickjs.c (to reach its frames); the other three library sources
# are compiled beside it.
# The DLL is optimised for what LfsJsTrain.c does with train.js. Its Win32 build calculates with SSE2, as Win64 does:
# the x87 is slower and rounds some results differently.
param(
  [hashtable]$MinGW = @{}, # MinGW32, MinGW64: the compilers' folders, when not Build-MinGWDll's
  [string]$Source = (Join-Path $PSScriptRoot 'quickjs'),
  [string]$Work = (Join-Path $env:TEMP 'lfs-quickjs')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\mingw.ps1')
. (Join-Path $PSScriptRoot '..\unpack.ps1')

# Each with a name it brings into quickjs.c
$Patches = [ordered]@{ 'quickjs-debug.patch' = 'lfs_debug_hook'; 'quickjs-speed.patch' = 'js_number_to_text' }
$Patched = Update-Sources $Source $Work @($Patches.Keys | ForEach-Object { Join-Path $PSScriptRoot $_ })
# Inside a git repository git apply skips the files of a subfolder, silently
foreach ($patch in $Patches.Keys) {
  if (-not (Select-String -Path (Join-Path $Patched 'quickjs.c') -Pattern $Patches[$patch] -Quiet)) {
    throw "$patch was not applied to $Patched"
  }
}

Build-MinGWDll -Name 'LfsJs.dll' @MinGW `
  -Sources (@('dtoa.c', 'libregexp.c', 'libunicode.c' | ForEach-Object { Join-Path $Patched $_ }) +
    (Join-Path $PSScriptRoot 'LfsJs.c')) `
  -Inputs @{ 'LfsJs.c' = @((Join-Path $Patched 'quickjs.c'), (Join-Path $PSScriptRoot '..\LfsCInterop.h')) } `
  -Flags '-DQUICKJS_NG_BUILD', "-I$Patched" -Win32Flags '-msse2', '-mfpmath=sse' `
  -Train (Join-Path $PSScriptRoot 'LfsJsTrain.c') -TrainArgs (Join-Path $PSScriptRoot 'train.js')
