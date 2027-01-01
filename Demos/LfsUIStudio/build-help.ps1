# Makes the help file of LfsUI Studio and LfsUI Runner, Help.chm, beside this script and prints its path. md2chm (.md2chm)
# converts README.md, its first page, with its pictures and every document its links lead to: the programs' readmes, the
# guides, the JavaScript API and the example projects. A broken link is a warning of md2chm's, not an error.
# README.md and LfsUIStudio.md have the same title: in the help the first is Overview, the heading of a copy, Overview.md,
# there only meanwhile.
# LfsJsApi.md is copied here from the repository's Source first (build.ps1 -ApiOnly).
# Help opens the help file in the studio at Overview and in the runner at its document
# (OpenHelp of LfsUI_Common). Help.chm is not in git: a new clone has none until this script has run. One that would
# differ only by the time md2chm writes into it stays as it is.
param(
  [string]$Md2chm = (Join-Path $PSScriptRoot '.md2chm\md2chm.exe')
)
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot

if (-not (Test-Path $Md2chm)) { throw "md2chm is not at $Md2chm (-Md2chm)" }
& (Join-Path $Here 'build.ps1') -ApiOnly

# A help file without its time, a FILETIME 20 bytes into the entry 4 (of 36 bytes) of its #SYSTEM, as a text of one
# character a byte
function Get-HelpContent([string]$File) {
  [regex]::Replace([Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($File)), '(?s)(\x04\x00\x24\x00.{20}).{8}', '$1')
}

$chm = Join-Path $Here 'Help.chm'
# Made in a folder of its own, under the same name: a help file has its name in it
$folder = Join-Path $env:TEMP "LfsUI-Help-$PID"
$new = Join-Path $folder 'Help.chm'
$page = Join-Path $Here 'Overview.md'
New-Item -ItemType Directory -Force $folder | Out-Null
Push-Location $Here
try {
  [IO.File]::WriteAllText($page, ([IO.File]::ReadAllText((Join-Path $Here 'README.md')) -replace '^# .*', '# Overview'))
  Write-Host 'Making Help.chm'
  & $Md2chm Overview.md --title 'LfsUI Studio' --style msdn --output $new | Write-Host
  if ($LASTEXITCODE) { throw 'Help.chm was not made' }
  if (-not (Test-Path $chm) -or (Get-HelpContent $new) -cne (Get-HelpContent $chm)) { Copy-Item $new $chm -Force }
} finally {
  Pop-Location
  foreach ($item in $page, $new, $folder) { if (Test-Path $item) { Remove-Item $item } }
}
$chm
