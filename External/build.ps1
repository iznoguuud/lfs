# Builds every DLL into bin\Win32 and bin\Win64, each by its own script, which copies it beside the programs too:
# LfsJs.dll (Js\build.ps1), LfsSqlite.dll (Sqlite\build.ps1) and LfsScriptEdit.dll (ScriptEdit\build.ps1). It stops
# at the first one that fails.
$ErrorActionPreference = 'Stop'
foreach ($folder in 'Js', 'Sqlite', 'ScriptEdit') {
  Write-Host "$folder\build.ps1"
  & (Join-Path $PSScriptRoot "$folder\build.ps1")
}
