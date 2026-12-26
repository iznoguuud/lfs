# Prettier for the script editor's Format (LfsJsFormat.pas): its standalone build and the two plugins JavaScript
# needs (babel, estree), from prettier_src.7z here, as released (VERSION in it), compiled into LfsJsFormat.res
# (LfsJsFormat.rc, in the repository's Source: RCDATA resources, linked by the unit, so programs carry Prettier
# inside them). They are unpacked into a scratch folder (%TEMP%\lfs-prettier); the license and the third-party
# notices go here (Prettier-License.txt, Prettier-Third-Party-Notices.md). The .res is committed, so a build of
# the programs needs none of this.
#   .\prettier.ps1                   makes the .res from the archive
#   .\prettier.ps1 -Version 3.10.3   makes the archive from that version on npm first
param(
  [string]$Version,
  [string]$Archive = (Join-Path $PSScriptRoot 'prettier_src.7z'),
  [string]$Work = (Join-Path $env:TEMP 'lfs-prettier'),
  [string]$Brcc32 = 'C:\Program Files (x86)\Borland\Delphi7\Bin\brcc32.exe'
)
$ErrorActionPreference = 'Stop'
$Units = (Resolve-Path (Join-Path $PSScriptRoot '..\..\Source')).Path
. (Join-Path $PSScriptRoot '..\unpack.ps1')
$Name = 'prettier_src'

if ($Version) {
  # The package, unpacked in a folder of its own (npm pack: no install scripts run)
  $npm = Join-Path $Work 'npm'
  if (Test-Path $npm) { Remove-Item $npm -Recurse -Force }
  $new = Join-Path $npm $Name
  New-Item -ItemType Directory -Force $new | Out-Null
  Push-Location $npm
  try {
    $tgz = (npm pack "prettier@$Version" --silent | Select-Object -Last 1).Trim()
    if ($LASTEXITCODE -or -not (Test-Path $tgz)) { throw "npm pack prettier@$Version failed" }
    tar -xzf $tgz
    if ($LASTEXITCODE) { throw "$tgz does not unpack" }
    $got = (Get-Content 'package\package.json' -Raw | ConvertFrom-Json).version
    if ($got -ne $Version) { throw "npm gave prettier $got, not $Version" }

    foreach ($f in 'standalone.js', 'plugins\babel.js', 'plugins\estree.js', 'LICENSE', 'THIRD-PARTY-NOTICES.md') {
      Copy-Item (Join-Path 'package' $f) $new
    }
    Set-Content (Join-Path $new 'VERSION') $Version -NoNewline
    & (Get-SevenZip) a -mx=9 "$Name.7z" $Name | Out-Null
    if ($LASTEXITCODE) { throw "$Name.7z could not be made" }
    Move-Item "$Name.7z" $Archive -Force
  } finally { Pop-Location }
  Remove-Item $npm -Recurse -Force
}

$Archive = (Resolve-Path $Archive).Path
Expand-Sources $Archive $Work
$Sources = Join-Path $Work $Name
Copy-Item (Join-Path $Sources 'LICENSE') (Join-Path $PSScriptRoot 'Prettier-License.txt') -Force
Copy-Item (Join-Path $Sources 'THIRD-PARTY-NOTICES.md') (Join-Path $PSScriptRoot 'Prettier-Third-Party-Notices.md') -Force

# The resource, its files found through the include path (brcc32 writes the extension in capitals: renamed)
Push-Location $Units
try {
  & $Brcc32 "-i$Sources" '-foLfsJsFormat.res' 'LfsJsFormat.rc' | Out-Null
  if ($LASTEXITCODE) { throw 'LfsJsFormat.rc does not compile' }
  Rename-Item 'LfsJsFormat.RES' 'LfsJsFormat.tmp' -ErrorAction SilentlyContinue
  Rename-Item 'LfsJsFormat.tmp' 'LfsJsFormat.res' -ErrorAction SilentlyContinue
} finally { Pop-Location }
Write-Host ("prettier {0}: {1:N0} bytes of resources" -f (Get-Content (Join-Path $Sources 'VERSION')),
  (Get-Item (Join-Path $Units 'LfsJsFormat.res')).Length)
