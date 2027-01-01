# Demos and building

The demos of the components, and how the programs, the help and the DLLs are built. Part of the [documentation](../DOCUMENTATION.md).

- [Demos](#demos)
  - [Steward](#steward)
  - [Dashboard's *Gauges* window](#dashboards-gauges-window)
- [Building](#building)
  - [Building LfsUI Studio and LfsUI Runner](#building-lfsui-studio-and-lfsui-runner)
  - [Building the DLLs](#building-the-dlls)

## Demos

Each demo is in a folder of its own in `Demos`. They share the roads they learn (their race's `RoadsFolder`).

Every demo connects to the LFS running on the same computer; another one is set on its form (`Address`, `InSimPort`). Their headers have *Connect*, *Disconnect* and, with a map, *Fit to window* and the car style. `Demos\DemoCommon.pas` holds the code they share.

Build one with `dcc32 <demo>.dpr` in its folder; Steward needs `LfsSqlite.dll` beside it.

| Demo | Shows |
|---|---|
| Simple | A connection, the race map and the radar |
| RaceMaps | The race map on Direct2D and OpenGL, points of its own, a custom car style |
| Dashboard | The player list, the log, the map, and a window of gauges |
| Steward | Incidents judged, in a database |
| Race3D | Four 3D views of one race |
| LfsUIDemo | In-game buttons |

### Steward
The rules are in `Steward_Model.pas` (`TSteward`, no user interface), the window in `Steward_frmMain`.

- **Contacts** by closing speed: under 2 m/s logged only, 2 to 5 m/s 1 point, 5 to 10 m/s 2, more 4. The car that made 70 % or more of the closing speed gets them; otherwise both get half.
- **Others**: a wall 2 points; off track, out of bounds, pit speeding and objects 1. The same incident within 3 s counts once.
- **Licence** by points per 10 km: A under 1, B under 2.5, C under 5, else D; Rookie under 2 km. A warning at 8 points, a final one at 15.
- **Hotspots**: 3 or more scored incidents within 30 m. Drivers heading toward one are warned.
- **Records** stay in `Steward.db` across runs (`TLfsDatabase`). *Reset* empties them. Without the database the status bar says so and they last for the run.
- **Host or guest**: it asks with `TINY_ISM`. A host reaches every driver, a guest only this computer's.
- The map shows incidents and hotspots through `OnPaintWorld`, `OnBuildWorld` and `OnObjectAt`.

### Dashboard's *Gauges* window
- OutGauge and OutSim are the main form's game's (`OnGauges`, `OnPhysics`); the form hands them to the window.
- The window is owned by the Dashboard's (`CreateParams`), so it stays above it and not above other programs. `fsStayOnTop` would put it above all.
- Windows minimizes only windows owned by the application's, so the main form passes that on with `ShowOwnedPopups`.

## Building

### Building LfsUI Studio and LfsUI Runner
Delphi 7, as it is or with the modernized RTL and VCL of [D7 Studio](https://github.com/iznoguuud/d7studio), or RAD Studio from XE2 on (`UITypes`, `StyleServices`), in `Demos\LfsUIStudio`; the unit path of the `.cfg` files is the repository's `Source`.

What Delphi 7's own units lack is there for them alone, by `{$IF Declared(TTaskDialogConfig)}`, without a define of the project:

- `LfsUI_Common` declares Windows' task dialog itself.
- `LfsDialogFolder` gives a file dialog the name without its folder: the older dialog refuses a folder alone.
- The older file dialogs and the VCL's message boxes (`MessageDlg`) are shown, and no window follows the scale of a monitor, but for its menus, its title row and the start page.

```
dcc32 LfsUIStudio.dpr
dcc32 LfsUIRunner.dpr
dcc32 LfsUIRunnerCon.dpr
dcc32 LfsUIPlayer.dpr
```

**Version.** The programs share the product version in `LfsUIVersion.rc`: four numbers, `LFSUI_MAJOR` to `LFSUI_BUILD`. After changing them run `build.ps1`:

- It makes the version's text of the numbers and gives it to `brcc32` (`-dLFSUI_VERSION_TEXT`), so the `.rc` does not compile without it.
- It compiles their version resources (`-dRUNNER`, `-dRUNNERCON` and `-dPLAYER` for the runner's, its console's and the player's) and builds the programs.
- The version `.res` files are in git and are committed with the version. `build.ps1 -VersionOnly` only gives the version back.

**Help file.** `Help.chm`, beside the programs. Its first page is the `README.md` of `Demos\LfsUIStudio`, with its pictures; every document its links lead to follows, the example projects' readmes too. `build-help.ps1` makes it with md2chm, whose program and styles are in `.md2chm`:

- It first copies `Source\LfsJsApi.md` into the folder, where the documents link to it.
- The readme is *Overview* in the contents, by a copy with that heading, `Overview.md`, there only meanwhile: its own is the manual's too.
- A document outside the folder gets into the help when one of its documents links to it: none does.
- `Help.chm` is not in git: a new clone has none until `build-help.ps1` has run, and *Help* says that it is not there. md2chm writes the time into it: one that differs by nothing else is not replaced.

The programs' *Help* opens it with Windows' `hh.exe` at a page (`OpenHelp`): `Overview.htm`, `LfsUIStudio.htm` and `LfsJsApi.htm` the studio, `LfsUIRunner.htm` the runner, `LfsUIPlayer.htm` the player. Without an AI assistant installed the studio offers `assistant.htm`, its section `#quick-start`.

### Building the DLLs
The built DLLs are in the repository, in `External\bin\Win32` and `External\bin\Win64`; copy the ones a program needs beside it.

| DLL | Script | Needs | Sources |
|---|---|---|---|
| `LfsJs.dll` | `External\Js\build.ps1` | MinGW | quickjs-ng 0.18.0 in `External\Js\quickjs`, two patches |
| `LfsSqlite.dll` | `External\Sqlite\build.ps1` | MinGW, 7-Zip | SQLite 3.55.0 in `External\Sqlite\sqlite_src.7z` |
| `LfsScriptEdit.dll` | `External\ScriptEdit\build.ps1` | Visual Studio's C++ tools, 7-Zip | Scintilla 5.6.9 and Lexilla 5.5.5 in `External\ScriptEdit\scite_src.7z` |

`External\build.ps1` builds all three.

MinGW is expected in `C:\mingw32` and `C:\mingw64`. Each script puts its DLL into `External\bin\Win32` and `External\bin\Win64`, and copies it beside the programs (`External\output.ps1`); a copy in use is skipped with a warning.

The sources are as released: quickjs-ng's loose, so that git shows what an update changes in what is patched, the others' in a `.7z`. `External\unpack.ps1` puts them into `lfs-quickjs`, `lfs-sqlite`, `lfs-scintilla` and `lfs-prettier` in `%TEMP%`, kept between builds; quickjs-ng's and SQLite's again when they or the patches change (`Update-Sources`).
