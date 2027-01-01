# Where the scripts building a DLL put it, dot-sourced by them (mingw.ps1, ScriptEdit\build.ps1): bin\Win32 and
# bin\Win64 here, then beside the programs that use it.
# The repository's root
$Root = Split-Path $PSScriptRoot

# The folder of a platform's DLLs, made when missing
function Get-DllFolder([string]$Platform) {
  (New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot "bin\$Platform")).FullName
}

# Copies Dll where the programs run: Win32 into Demos\LfsUIStudio (Delphi 7) and Demos\.rad\Win32\Debug, Win64
# into Demos\.rad\Win64\Debug (the RAD copies), and into the folders of To; those there are. A copy in use (its
# program running) is left as it is.
function Copy-DllToPrograms([string]$Dll, [string]$Platform, [string[]]$To = @()) {
  $folders = @("Demos\.rad\$Platform\Debug") + $To
  if ($Platform -eq 'Win32') { $folders += 'Demos\LfsUIStudio' }
  foreach ($dir in $folders) {
    $target = Join-Path $Root $dir
    if (Test-Path $target) {
      try { Copy-Item $Dll $target -Force } catch {
        Write-Warning "$([IO.Path]::GetFileName($Dll)) not copied to ${dir}: $($_.Exception.Message)"
      }
    }
  }
}
