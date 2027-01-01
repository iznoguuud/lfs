# Builds LfsUI Studio, LfsUI Runner, LfsUI Runner Console and LfsUI Player here, with Delphi 7, and gives back their
# product version:
#   1. LfsUIVersion.rc compiled with brcc32 into LfsUIStudioVersion.res, LfsUIRunnerVersion.res (-dRUNNER),
#      LfsUIRunnerConVersion.res (-dRUNNERCON) and LfsUIPlayerVersion.res (-dPLAYER), each linked by its program;
#      and the checks of a project, the files a test makes and what reads LFSLapper, Source\LfsUILint.js, LfsUITestFiles.js
#      and LfsUILapper.js, the timers of a script, LfsUITimers.js, and the screens of the settings' menu, LfsUISettingsMenu.lfsproj, into a .res each beside them;
#      and the logos of the studio's start page (LfsUIStudioStart.rc) into LfsUIStudioStart.res;
#   2. LfsUIStudio.exe, LfsUIRunner.exe, LfsUIRunnerCon.exe and LfsUIPlayer.exe built in full (-B; their .cfg: unit path ..\..\Source).
#   3. LfsJsApi.md copied beside them, as in an installed copy: AGENTS.md and the AI
#      assistant look for it there. With -ApiOnly nothing but this, for build-help.ps1.
# With -VersionOnly it only gives back the version, nothing is built or copied.
# The version is the product version of LfsUIVersion.rc (LFSUI_MAJOR ... LFSUI_BUILD), the one all
# programs carry. The DLLs the
# programs need beside them are not built here (External\build.ps1). Run it before the
# projects' tests too: the console runner built here runs them.
param(
  [string]$Dcc32 = 'C:\Program Files (x86)\Borland\Delphi7\Bin\dcc32.exe',
  [switch]$ApiOnly,
  [switch]$VersionOnly
)
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot

if (-not $VersionOnly) { Copy-Item (Join-Path (Split-Path (Split-Path $Here)) 'Source\LfsJsApi.md') $Here -Force }
if ($ApiOnly) { return }

# The product version: LFSUI_MAJOR, LFSUI_MINOR, LFSUI_RELEASE and LFSUI_BUILD of LfsUIVersion.rc
$rc = [IO.File]::ReadAllText((Join-Path $Here 'LfsUIVersion.rc'))
$parts = foreach ($name in 'MAJOR', 'MINOR', 'RELEASE', 'BUILD') {
  $m = [regex]::Match($rc, "(?m)^#define\s+LFSUI_$name\s+(\d+)")
  if (-not $m.Success) { throw "LfsUIVersion.rc has no LFSUI_$name" }
  $m.Groups[1].Value
}
$productVersion = $parts -join '.'
if ($VersionOnly) { return $productVersion }

if (-not (Test-Path $Dcc32)) { throw "Delphi 7's compiler is not at $Dcc32 (-Dcc32)" }
$Brcc32 = Join-Path (Split-Path $Dcc32) 'brcc32.exe'
if (-not (Test-Path $Brcc32)) { throw "Delphi 7's resource compiler is not at $Brcc32" }

# A resource script compiled with brcc32, which writes the extension in capitals: renamed to .res
function Build-Resource($Rc, $Res, [string[]]$Options) {
  Write-Host "Compiling $Res"
  $out = & $Brcc32 (@("-fo$Res") + $Options) $Rc 2>&1
  if ($LASTEXITCODE) { $out | Write-Host; throw "$Rc does not compile" }
  $made = Get-Item $Res
  if ($made.Name -cne $Res) { Rename-Item $made.FullName "$Res.tmp"; Rename-Item "$Res.tmp" $Res }
}

Push-Location (Join-Path (Split-Path (Split-Path $Here)) 'Source')
try { foreach ($name in 'LfsUILint', 'LfsUITestFiles', 'LfsUILapper', 'LfsUITimers', 'LfsUISettingsMenu') { Build-Resource "$name.rc" "$name.res" } } finally { Pop-Location }

Push-Location $Here
try {
  Build-Resource 'LfsUIStudioStart.rc' 'LfsUIStudioStart.res'
  # Each program with the define giving LfsUIVersion.rc its names
  $programs = [ordered]@{ LfsUIStudio = ''; LfsUIRunner = '-dRUNNER'; LfsUIRunnerCon = '-dRUNNERCON'; LfsUIPlayer = '-dPLAYER' }
  foreach ($program in $programs.Keys) {
    # The version as a text for the .rc, its quotes escaped for the command line: brcc32 cannot make it of the numbers
    [string[]]$options = @("-dLFSUI_VERSION_TEXT=\`"$productVersion\0\`"")
    if ($programs[$program]) { $options += $programs[$program] }
    Build-Resource 'LfsUIVersion.rc' "${program}Version.res" $options

    # The program
    Write-Host "Building $program.dpr"
    $out = & $Dcc32 -Q -B "$program.dpr" 2>&1
    if ($LASTEXITCODE) { $out | Write-Host; throw "$program.dpr does not compile" }
  }
} finally {
  Pop-Location
}
$productVersion
