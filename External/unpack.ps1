# The sources kept as released, in a .7z or a folder, dot-sourced by the scripts using them (Js\build.ps1, Js\prettier.ps1,
# Sqlite\build.ps1, ScriptEdit\build.ps1).

# 7-Zip's program
function Get-SevenZip {
  $found = @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe") +
    @(Get-Command 7z.exe -All -ErrorAction SilentlyContinue | ForEach-Object { $_.Source }) |
    Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
  if (-not $found) { throw '7-Zip (7z.exe) was not found' }
  $found
}

# Unpacks Parts of Archive (all of it without them) into Folder, over what is there
function Expand-Sources([string]$Archive, [string]$Folder, [string[]]$Parts = @()) {
  & (Get-SevenZip) x $Archive "-o$Folder" @Parts -r -y | Out-Null
  if ($LASTEXITCODE) { throw "$Archive could not be unpacked" }
}

# Copies the text file File into Folder with LF line ends, as released: a checkout may have CRLF. Byte by byte otherwise
function Copy-WithLf([string]$File, [string]$Folder) {
  $latin1 = [Text.Encoding]::GetEncoding(28591)
  $to = Join-Path $Folder ([IO.Path]::GetFileName($File))
  [IO.File]::WriteAllText($to, [IO.File]::ReadAllText($File, $latin1).Replace("`r`n", "`n"), $latin1)
}

# Puts the sources of Source, a .7z or a folder of text files, into the scratch folder Folder, kept between builds,
# when they or Patches are not the ones it was made with (a stamp there keeps their times), and applies Patches in turn.
# Gives the sources' folder: of Source's name, which the only folder in a .7z has too.
function Update-Sources([string]$Source, [string]$Folder, [string[]]$Patches = @()) {
  $tree = Join-Path $Folder ([IO.Path]::GetFileNameWithoutExtension($Source))
  $stamp = Join-Path $Folder 'unpacked.stamp'
  $loose = Test-Path $Source -PathType Container
  $files = @(if ($loose) { Get-ChildItem $Source -File } else { Get-Item $Source }) + @($Patches | ForEach-Object { Get-Item $_ })
  $from = ($files | ForEach-Object { $_.LastWriteTimeUtc.Ticks }) -join ' '
  if (-not (Test-Path $stamp) -or (Get-Content $stamp) -ne $from) {
    # No stamp until it is done: a build that fails here does it again the next time
    if (Test-Path $stamp) { Remove-Item $stamp }
    if ($loose) {
      Write-Host "Copying $Source"
      New-Item -ItemType Directory -Force $tree | Out-Null
      Get-ChildItem $Source -File | ForEach-Object { Copy-WithLf $_.FullName $tree }
    } else {
      Write-Host "Unpacking $Source"
      Expand-Sources $Source $Folder
    }
    foreach ($patch in $Patches) {
      Write-Host "Applying $patch"
      Copy-WithLf $patch $Folder
      Push-Location $tree
      try {
        git apply (Join-Path $Folder ([IO.Path]::GetFileName($patch))) | Out-Null
        if ($LASTEXITCODE) { throw "$patch does not apply to the sources of $Source" }
      } finally {
        Pop-Location
      }
    }
    # Unpacked files have the archive's times: new ones have every object compiled again
    Get-ChildItem $tree -Recurse -File | ForEach-Object { $_.LastWriteTime = Get-Date }
    Set-Content $stamp $from
  }
  $tree
}
