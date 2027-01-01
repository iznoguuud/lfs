# Builds LfsSqlite.dll (LfsSqlite.c with SQLite) for Win32 and Win64 with MinGW, into ..\bin,
# then copies it where the programs that use it run (Build-MinGWDll, ..\mingw.ps1), its Win32 build into
# Demos\Steward too (the demo with a database).
# SQLite is its amalgamation (sqlite3.c and sqlite3.h in sqlite_src.7z here, as released: VERSION.txt in it),
# unpacked into %TEMP%\lfs-sqlite (Update-Sources, ..\unpack.ps1), compiled without loading extensions, with its
# math functions, double quotes for names only.
param(
  [hashtable]$MinGW = @{}, # MinGW32, MinGW64: the compilers' folders, when not Build-MinGWDll's
  [string]$Archive = (Join-Path $PSScriptRoot 'sqlite_src.7z'),
  [string]$Work = (Join-Path $env:TEMP 'lfs-sqlite')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\mingw.ps1')
. (Join-Path $PSScriptRoot '..\unpack.ps1')

$Sqlite = Update-Sources $Archive $Work
Build-MinGWDll -Name 'LfsSqlite.dll' -Win32To 'Demos\Steward' @MinGW `
  -Sources (Join-Path $Sqlite 'sqlite3.c'), (Join-Path $PSScriptRoot 'LfsSqlite.c') `
  -Inputs @{ 'LfsSqlite.c' = @((Join-Path $Sqlite 'sqlite3.h'), (Join-Path $PSScriptRoot '..\LfsCInterop.h')) } `
  -Flags "-I$Sqlite", '-DSQLITE_OMIT_LOAD_EXTENSION', '-DSQLITE_DQS=0', '-DSQLITE_ENABLE_MATH_FUNCTIONS',
    '-DSQLITE_DEFAULT_MEMSTATUS=0'
