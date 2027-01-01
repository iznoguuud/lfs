# Builds LfsScriptEdit.dll for TLfsUIScriptEdit, x86 and x64: Scintilla with Lexilla's cpp lexer (JavaScript)
# in one DLL (LfsScriptEdit.cxx, .rc and .mak here), from the sources in scite_src.7z here (Scintilla, Lexilla
# and SciTE), with Visual Studio's C++ tools (nmake; Scintilla's and Lexilla's own makefiles, included by
# LfsScriptEdit.mak). Each platform builds in its own scratch tree (%TEMP%\lfs-scintilla\<platform>), kept
# between builds: nmake builds again only what changed. The DLL goes to ..\bin\Win32 and ..\bin\Win64,
# then beside the programs (..\output.ps1), the licenses here (Scintilla-License.txt, Lexilla-License.txt).
param(
  [string]$Archive = (Join-Path $PSScriptRoot 'scite_src.7z'),
  [string]$Work = (Join-Path $env:TEMP 'lfs-scintilla')
)
$ErrorActionPreference = 'Stop'
$Archive = (Resolve-Path $Archive).Path
$Name = 'LfsScriptEdit.dll'
. (Join-Path $PSScriptRoot '..\output.ps1')
. (Join-Path $PSScriptRoot '..\unpack.ps1')

# Visual Studio's C++ tools
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) { throw 'Visual Studio was not found (vswhere.exe)' }
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw "Visual Studio's C++ tools were not found" }
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvarsall.bat'

# The digits of a version.txt (569: 5.6.9)
function Get-Digits([string]$File) { (Get-Content $File -TotalCount 1).Trim().ToCharArray() }

$Targets = @(
  @{ Name = 'Win32'; Arch = 'x86' },
  @{ Name = 'Win64'; Arch = 'x64' }
)
foreach ($t in $Targets) {
  $tree = Join-Path $Work $t.Name
  $src = Join-Path $tree 'scite_src'
  if (-not (Test-Path (Join-Path $src 'lexilla\src\lexilla.mak'))) {
    Write-Host "$($t.Name): unpacking $Archive"
    Expand-Sources $Archive $tree 'scite_src\scintilla\*', 'scite_src\lexilla\*'
  }
  $obj = Join-Path $src 'scintilla\win32\obj'
  New-Item -ItemType Directory -Force $obj, (Join-Path $src 'scintilla\bin'), (Join-Path $src 'lexilla\src\obj'),
    (Join-Path $src 'lexilla\bin') | Out-Null

  # The versions for LfsScriptEdit.rc, written when they change (a new file would link the DLL again)
  $scintilla = Get-Digits (Join-Path $src 'scintilla\version.txt')
  $lexilla = Get-Digits (Join-Path $src 'lexilla\version.txt')
  $header = "#define SCINTILLA_NUMBERS $($scintilla -join ','),0`r`n#define SCINTILLA_TEXT `"$($scintilla -join '.')`"`r`n" +
    "#define LEXILLA_TEXT `"$($lexilla -join '.')`"`r`n"
  $file = Join-Path $obj 'LfsScriptEditVersion.h'
  if (-not (Test-Path $file) -or [IO.File]::ReadAllText($file) -cne $header) { [IO.File]::WriteAllText($file, $header) }

  $make = "nmake -nologo -f `"$PSScriptRoot\LfsScriptEdit.mak`" QUIET=1"
  $bat = Join-Path $tree 'build.bat'
  @(
    "@call `"$vcvars`" $($t.Arch) >nul 2>nul",
    "@cd /d `"$src\lexilla\src`"",
    "@$make LEXER=1 ..\bin\LfsLexer.lib || exit /b 1",
    "@cd /d `"$src\scintilla\win32`"",
    "@$make `"HERE=$PSScriptRoot`" ..\bin\$Name || exit /b 2"
  ) -join "`r`n" | Set-Content $bat -Encoding ascii
  Write-Host "$($t.Name): building ($($t.Arch))"
  cmd /c $bat
  if ($LASTEXITCODE -eq 1) { throw "$($t.Name): the build of Lexilla's lexer failed" }
  if ($LASTEXITCODE) { throw "$($t.Name): the build of $Name failed" }

  $dll = Join-Path (Get-DllFolder $t.Name) $Name
  Copy-Item (Join-Path $src "scintilla\bin\$Name") $dll -Force
  Copy-DllToPrograms $dll $t.Name
  Copy-Item (Join-Path $src 'scintilla\License.txt') (Join-Path $PSScriptRoot 'Scintilla-License.txt') -Force
  Copy-Item (Join-Path $src 'lexilla\License.txt') (Join-Path $PSScriptRoot 'Lexilla-License.txt') -Force
  Write-Host ("{0}: {1} ({2:N0} bytes, {3})" -f $t.Name, $dll, (Get-Item $dll).Length, (Get-Item $dll).VersionInfo.FileDescription)
}
