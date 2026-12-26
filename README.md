# LFS Interface System

Delphi components for [Live for Speed](https://www.lfs.net) (LFS): connect a program of yours to the game, follow a race, show it on a map or in 3D, and put your own buttons and menus on LFS's screen. For Delphi 7 and RAD Studio.

The repository also holds **LfsUI Studio**, an application made with these components, with a setup and a readme of its own: menus and HUDs for LFS, without Delphi. If that is what you are looking for, go to [LfsUI Studio](#lfsui-studio).

- [The components](#the-components)
- [Using them](#using-them)
- [Demos](#demos)
- [LfsUI Studio](#lfsui-studio)
- [What is where](#what-is-where)

## The components

| Component | What it does |
|---|---|
| **Connection** | |
| `TLfsInSim` | InSim over TCP: LFS's packets as events, and commands and messages to LFS |
| `TLfsOutSim`, `TLfsOutGauge` | The viewed car's motion and its dashboard, over UDP |
| **Race** | |
| `TLfsRace` | The race's state: players, connections, positions |
| `TLfsRaceMap` | A map of the race, drawn with GDI+, Direct2D or OpenGL |
| `TLfsRadar` | The cars around the viewed one |
| `TLfsRace3D` | The race in 3D, with Direct3D 9 or OpenGL |
| **In-game screens** | |
| `TLfsUI` | LFS's own buttons: shown, changed, and their clicks |
| `TLfsUIProject` | Menus and HUDs made of these buttons, for each connection on its own |
| `TLfsUIProjectRunner`, `TLfsUIMultiProjectRunner` | Run one or several projects with their JavaScript scripts |
| `TLfsUIDesigner`, `TLfsUIInspector`, `TLfsUITreeView` | Views to design the screens in a program of yours |
| `TLfsUIScriptEdit` | A JavaScript editor |
| **Data and tests** | |
| `TLfsDatabase` | SQLite databases, for the program and its scripts |
| `TLfsEmulator` | An LFS inside your program, with AI drivers, to try it without the game |
| `TLfsUIProjectTest` | Runs a project's test in that emulator |

How each of them works is in [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md).

## Using them

```
git clone https://github.com/iznoguuud/lfs.git
```

1. **Delphi 7**: install the package `Source\LfsComponents.dpk`; the components are on the palette's page *LiveForSpeed*. **RAD Studio** (XE2 or later, Win32 and Win64): add the folder `Source` to your project's search path and create them in code.
2. Have LFS open InSim on a port: put the line `/insim 29999` in its `data\script\autoexec.lfs`, or `/insim=29999` on its command line.
3. Copy the DLLs your program needs beside it, from `External\bin\Win32` or `External\bin\Win64`:

| Your program has | It needs |
|---|---|
| Scripts (`TLfsUIProjectRunner`) | `LfsJs.dll`, `LfsSqlite.dll` |
| A database (`TLfsDatabase`) | `LfsSqlite.dll` |
| The script editor (`TLfsUIScriptEdit`) | `LfsScriptEdit.dll` |
| None of these | No DLL |

A race map that follows LFS:

```pascal
uses
  LfsInSim, LfsRace, LfsRaceMap;

procedure TForm1.FormCreate(Sender: TObject);
var
  InSim: TLfsInSim;
  Race: TLfsRace;
  RaceMap: TLfsRaceMap;
begin
  InSim := TLfsInSim.Create(Self);
  InSim.Address := '127.0.0.1';
  InSim.Port := 29999;

  // The race follows the InSim's packets, the map shows the race
  Race := TLfsRace.Create(Self);
  Race.InSim := InSim;
  RaceMap := TLfsRaceMap.Create(Self);
  RaceMap.Parent := Self;
  RaceMap.Align := alClient;
  RaceMap.Race := Race;

  InSim.Active := True;
end;
```

## Demos

Each is in a folder of its own in `Demos`; build it there with `dcc32 <demo>.dpr`.

| Demo | Shows |
|---|---|
| Simple | An InSim connection with the race map and the radar |
| RaceMaps | The race map on its Direct2D and OpenGL canvases, with points drawn on the map |
| Dashboard | The player list, the log and the race map, with OutSim and OutGauge gauges |
| Steward | Contacts, hotlap violations and object hits judged as incidents, kept in a SQLite database |
| Race3D | Four 3D views of one race (chase, TV, helicopter, orbit) |
| LfsUIDemo | In-game buttons, their colours and alignments |

## LfsUI Studio

The largest program made with the components: it makes menus and HUDs for LFS, drawn in a designer and scripted in JavaScript, by you or by an AI assistant. LfsUI Runner, which comes with it, runs the finished projects.

<table>
  <tr>
    <td width="50%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-designer.png"><img src="Demos/LfsUIStudio/.screenshots/studio-designer.png" alt="The screen designer with a menu open"></a><br>Design the screens</td>
    <td width="50%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-debugger.png"><img src="Demos/LfsUIStudio/.screenshots/studio-debugger.png" alt="The script paused at a breakpoint"></a><br>Write and debug the script</td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-assistant.png"><img src="Demos/LfsUIStudio/.screenshots/studio-assistant.png" alt="Claude Code beside LfsUI Studio"></a><br>Let an AI assistant do it</td>
    <td width="50%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/runner.png"><img src="Demos/LfsUIStudio/.screenshots/runner.png" alt="LfsUI Runner with three projects and the race map"></a><br>Run the projects with LfsUI Runner</td>
  </tr>
</table>

- **Install it**: download the setup from the [releases](https://github.com/iznoguuud/lfs/releases/latest). It needs neither Delphi nor this repository.
- **Learn it**: [its readme](Demos/LfsUIStudio/README.md) has the first steps, and links to its manuals, the example projects and the guide for AI agents.

### Building it

With Delphi 7, in `Demos\LfsUIStudio`:

```
dcc32 LfsUIStudio.dpr
dcc32 LfsUIRunner.dpr
dcc32 LfsUIRunnerCon.dpr
```

Copy the three DLLs of `External\bin\Win32` beside the programs. The version resources and the help file are in [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md#building-lfsui-studio-and-lfsui-runner).

> **Note:** the Delphi 7 used here has the modernized RTL and VCL of [D7 Studio](https://github.com/iznoguuud/d7studio), whose setup updates an installed Delphi 7 in place. They give the programs UTF-8 as their code page, per-monitor DPI awareness, the current file dialogs and the current Windows look.
>
> The same code compiles with RAD Studio from XE2 on, Win32 and Win64. It is built and tested with RAD Studio 13 (37.0).

## What is where

| Folder | Holds |
|---|---|
| `Source` | The component units, their package `LfsComponents.dpk`, [their documentation](Source/DOCUMENTATION.md) and [the script's API](Source/LfsJsApi.md) |
| `Demos/<demo>` | A demo of the components; `Demos/DemoCommon.pas` is the code they share |
| `Demos/LfsUIStudio` | LfsUI Studio and LfsUI Runner, with [their readme](Demos/LfsUIStudio/README.md) and the [example projects](Demos/LfsUIStudio/.projects/README.md) |
| `External/Js`, `External/Sqlite`, `External/ScriptEdit` | The C sources of the three DLLs and their build scripts; `External/build.ps1` builds all three |
| `External/bin` | The built DLLs, in `Win32` and `Win64` |
| `Tests` | Tests of the components: the connection, several projects at once, the script's race events, host mode, a script's timers, the LFS Emulator's drivers, AI cars a script drives, requests to the web, the static checks, a test's own functions |

## Contributing

Pull requests are welcome. A change to an example project should keep its test passing (`LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1`); a new one comes with its test, its readme and a line in the index, as [AGENT.md](Demos/LfsUIStudio/AGENT.md) describes.

## License

The components and the demos are under the MIT License. LfsUI Studio and LfsUI Runner are under the GNU General Public License, version 3 or later ([license](Demos/LfsUIStudio/LfsUIStudio_License.txt)).

They use SQLite (public domain) and quickjs-ng, Scintilla, Lexilla and Prettier, each under its own license, kept in its folder.

## Contact

iznoguuud - iznoguuud@proton.me
