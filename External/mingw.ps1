# Build-MinGWDll, dot-sourced by the scripts building a C DLL (Js\build.ps1, Sqlite\build.ps1): the DLL
# Name for Win32 and Win64 with MinGW, from Sources, into bin\Win32 and bin\Win64 (the objects of all in obj
# there), then copied beside the programs that use it, its Win32 build into the folders of Win32To too
# (output.ps1).
# A source is compiled again when it or a file of Inputs (by the source's name: what it includes) is
# newer than its object. Flags are the DLL's own, beside those every DLL has (Win32Flags: in its Win32 build only);
# this folder is an include folder (LfsCInterop.h). The sources' folders are not in the DLL (what an assert names): they
# are those of the computer it is built on. Everything is linked statically: no MinGW runtime beside the DLL.
# With Train, a C program, the DLL is optimised for what that program does (gcc's profile-guided optimisation): the
# sources are compiled with counters, linked with it and run with the files TrainArgs, then compiled again by what was
# counted. The counts are of all the sources together: a change to one, to Train or to a file of TrainArgs compiles
# them all.
. (Join-Path $PSScriptRoot 'output.ps1')

function Build-MinGWDll([string]$Name, [string[]]$Sources, [hashtable]$Inputs = @{}, [string[]]$Flags,
  [string[]]$Win32Flags = @(), [string]$Train, [string[]]$TrainArgs = @(), [string[]]$Win32To = @(),
  [string]$MinGW32 = 'C:\mingw32\bin', [string]$MinGW64 = 'C:\mingw64\bin') {
  $all = @('-O2', '-std=gnu11', '-funsigned-char', '-w', '-D_GNU_SOURCE', '-DWIN32_LEAN_AND_MEAN',
    '-D_WIN32_WINNT=0x0601', "-I$PSScriptRoot") + $Flags +
    @($Sources | ForEach-Object { Split-Path $_ } | Select-Object -Unique | ForEach-Object { "-fmacro-prefix-map=$_=." })
  $targets = @(
    @{ Name = 'Win32'; Bin = $MinGW32; Options = $all + $Win32Flags; CopyTo = $Win32To },
    @{ Name = 'Win64'; Bin = $MinGW64; Options = $all; CopyTo = @() }
  )
  # A source's object, for the target $t
  function Get-ObjectFile([string]$Source) {
    Join-Path $obj ([IO.Path]::GetFileNameWithoutExtension($Source) + '.o')
  }
  # Compiles Files for the target $t
  function Invoke-Compile([string[]]$Files, [string[]]$Options) {
    foreach ($file in $Files) {
      Write-Host "$($t.Name): $([IO.Path]::GetFileName($file))"
      & $gcc @Options -c $file -o (Get-ObjectFile $file)
      if ($LASTEXITCODE) { throw "$($t.Name): $file does not compile" }
    }
  }
  foreach ($t in $targets) {
    $out = Get-DllFolder $t.Name
    $obj = Join-Path $out 'obj'
    New-Item -ItemType Directory -Force $obj | Out-Null
    $gcc = Join-Path $t.Bin 'gcc.exe'
    # The compiler finds its own tools (as, ld) through PATH
    $env:PATH = $t.Bin + ';' + $env:PATH
    $options = $t.Options
    $objects = @($Sources | ForEach-Object { Get-ObjectFile $_ })
    $changed = @(foreach ($src in $Sources) {
        $o = Get-ObjectFile $src
        $from = @($src) + @($Inputs[[IO.Path]::GetFileName($src)]) + $Train + $TrainArgs | Where-Object { $_ }
        $newest = ($from | ForEach-Object { (Get-Item $_).LastWriteTime } | Measure-Object -Maximum).Maximum
        if (-not (Test-Path $o) -or $newest -gt (Get-Item $o).LastWriteTime) { $src }
      })
    if ($Train -and $changed) {
      $changed = $Sources
      # A run adds to the counts there are, which may be of other code
      Get-ChildItem $obj -Filter *.gcda | Remove-Item
      Write-Host "$($t.Name): training"
      $counting = $options + '-fprofile-generate'
      $exe = Join-Path $obj 'train.exe'
      # Under the names of the DLL's own objects: gcc knows a static function's counts by the object's path too, and
      # leaves out without a word what it does not find. They must not stay, as they are newer than the sources
      try {
        Invoke-Compile $Sources $counting
        & $gcc @counting -static -o $exe $Train @objects
        if ($LASTEXITCODE) { throw "$($t.Name): $Train does not build" }
      } finally {
        $objects | Where-Object { Test-Path $_ } | Remove-Item
      }
      & $exe @TrainArgs
      if ($LASTEXITCODE) { throw "$($t.Name): $Train failed" }
      # What the training did not reach is compiled as without it, not for size
      $options = $options + '-fprofile-use' + '-fprofile-partial-training'
    }
    if ($changed) { Invoke-Compile $changed $options }
    $dll = Join-Path $out $Name
    & $gcc -shared -s -static -static-libgcc -o $dll @objects
    if ($LASTEXITCODE) { throw "$($t.Name): $Name does not link" }
    Copy-DllToPrograms $dll $t.Name $t.CopyTo
    Write-Host ("{0}: {1} ({2:N0} bytes)" -f $t.Name, $dll, (Get-Item $dll).Length)
  }
}
