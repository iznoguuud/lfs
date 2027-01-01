# LFS Interface System

Delphi components for [Live for Speed](https://www.lfs.net) (LFS): connect a program of yours to the game, follow a race, show it on a map or in 3D, put your own buttons and menus on LFS's screen, and record what happened. They are parts to link: a new program is mostly a form with some of them on it. For Delphi 7 and RAD Studio.

The repository also holds **LfsUI Studio**, an application made with these components, with a setup and a readme of its own: menus and HUDs for LFS, without Delphi. If that is what you are looking for, go to [LfsUI Studio](#lfsui-studio).

- [The components](#the-components)
- [How they fit together](#how-they-fit-together)
- [Using them](#using-them)
- [Demos](#demos)
- [LfsUI Studio](#lfsui-studio)
- [What is where](#what-is-where)

## The components

<table>
  <tr><th colspan="2" align="left">Component</th><th align="left">What it does</th></tr>
  <tr><td colspan="3"><b>Connection</b></td></tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsGame-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsGame</code></td>
    <td>Live for Speed itself: InSim's packets as events, commands and messages to it, and the viewed car's dashboard (OutGauge) and physics (OutSim)</td>
  </tr>
  <tr><td colspan="3"><b>Race</b></td></tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsRace-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsRace</code></td>
    <td>The race's state: players, connections, positions</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsRaceMap-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsRaceMap</code></td>
    <td>A map of the race, drawn with GDI+, Direct2D or OpenGL</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsRadar-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsRadar</code></td>
    <td>The cars around the viewed one: each at its place on a round face, or as bands that light up in its direction the nearer it is (<code>Style</code>)</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsRace3D-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsRace3D</code></td>
    <td>The race in 3D, with Direct3D 9 or OpenGL</td>
  </tr>
  <tr><td colspan="3"><b>In-game screens</b></td></tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUI-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUI</code></td>
    <td>LFS's own buttons: shown, changed, and their clicks</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIProject-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIProject</code></td>
    <td>A project of LfsUI Studio: menus and HUDs made of these buttons, and the JavaScript script that drives them</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIProjectGroup-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIProjectGroup</code></td>
    <td>A list of projects that belong together, on the form or in a file</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIProjectRunner-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIProjectRunner</code></td>
    <td>Runs projects, one or a group at once: shows the screens to each connection on its own, with their scripts or your program's events</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIDesigner-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIDesigner</code></td>
    <td rowspan="3">Views to design the screens in a program of yours</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIInspector-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIInspector</code></td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUITreeView-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUITreeView</code></td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIScriptEdit-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIScriptEdit</code></td>
    <td>A JavaScript editor</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsLogView-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsLogView</code></td>
    <td>A list for the log of a run: errors in red, LFS's messages in LFS's colours</td>
  </tr>
  <tr><td colspan="3"><b>Recordings</b></td></tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsGameRecorder-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsGameRecorder</code></td>
    <td>Records what LFS sends, and what the projects do: from <code>Start</code> to <code>Stop</code>, or each connection by itself (<code>AutoRecord</code>)</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsGamePlayer-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsGamePlayer</code></td>
    <td>Gives the packets of a recording as <code>TLfsGame</code> gives LFS's: the race and its map follow any moment of it</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsTimeline-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsTimeline</code></td>
    <td rowspan="2">The recording as a timeline to click in, with a row for each kind of moment you want (<code>Rows</code>): laps, passes, pit stops, flags, contacts, penalties ...; and what happened as a list</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsMomentList-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsMomentList</code></td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsScreenView-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsScreenView</code></td>
    <td>The menus and HUDs a player had on the screen at that moment</td>
  </tr>
  <tr><td colspan="3"><b>Windows</b></td></tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsSplitPanel-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsSplitPanel</code></td>
    <td>A panel split into panes with bars to drag, each pane again if you like: by its right click menu in the IDE, or in code</td>
  </tr>
  <tr><td colspan="3"><b>Data and tests</b></td></tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsDatabase-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsDatabase</code></td>
    <td>SQLite databases, for the program and its scripts</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsGameEmulator-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsGameEmulator</code></td>
    <td>An LFS inside your program, with AI drivers, to try it without the game</td>
  </tr>
  <tr>
    <td width="50" align="center"><img src="Source/.palette/TLfsUIProjectTester-v2.svg" width="24" height="24" align="top" alt=""></td>
    <td width="200" nowrap><code>TLfsUIProjectTester</code></td>
    <td>Runs the test of a project, or those of a group, in that emulator</td>
  </tr>
</table>

How each of them works is in [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md).

## How they fit together

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Source/.diagrams/components-dark-v1.svg">
  <img src="Source/.diagrams/components-light-v1.svg" alt="Three games, TLfsGame which is LFS, TLfsGameEmulator and TLfsGamePlayer with a recording, feed the race and the buttons; the first two feed the runner and the recorder too; the race feeds the runner too, and the test and the recorder work on these">
</picture>

An arrow goes from what gives to what uses it. One to or from a group stands for each component in it. `TLfsDatabase`, `TLfsUIScriptEdit`, `TLfsLogView` and `TLfsSplitPanel` are used on their own.

- **A component knows only what it is linked to**, by a property of the Object Inspector: a map its `Race`, a race its `Game`, a timeline its `Player`. Some take more than one kind of component: a race's `Game` is a `TLfsGame`, a `TLfsGameEmulator` or a `TLfsGamePlayer`, a runner's `Runnable` is a `TLfsUIProjectGroup` or a `TLfsUIProject`, and so is a tester's `Testable`. No code is needed between them.
- **LFS can be exchanged.** `TLfsGameEmulator` plays one for tests, projects and all. `TLfsGamePlayer` gives what a recording has of it, the dashboard too. Both are games as `TLfsGame` is, on the same `TLfsBaseGame`: set one as the `Game` of a race, and neither the race nor the map notices.
- **What belongs together is separate.** Take `TLfsGame`, `TLfsRace` and `TLfsRaceMap` for a map alone; add a runner for scripts, a recorder to keep what happens, a second map for another view.

LfsUI Runner and LfsUI Player are examples of it: a list, a log and a map on one race, and the same map with a timeline beside it.

## Using them

```
git clone https://github.com/iznoguuud/lfs.git
```

1. In **Delphi 7** or **RAD Studio** (XE2 or later), open the package `Source\LfsComponents.dpk`, compile and install it: the components are on the palette's page *LiveForSpeed*. Add the folder `Source` to the IDE's library path, or to your project's search path, so that your programs find the units. With RAD Studio they can be Win32 or Win64. You can also leave the package out and create the components in code, as below.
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
  LfsGame, LfsRace, LfsRaceMap;

procedure TForm1.FormCreate(Sender: TObject);
var
  Game: TLfsGame;
  Race: TLfsRace;
  RaceMap: TLfsRaceMap;
begin
  Game := TLfsGame.Create(Self);
  Game.Address := '127.0.0.1';
  Game.InSimPort := 29999;

  // The race follows the game's packets, the map shows the race
  Race := TLfsRace.Create(Self);
  Race.Game := Game;
  RaceMap := TLfsRaceMap.Create(Self);
  RaceMap.Parent := Self;
  RaceMap.Align := alClient;
  RaceMap.Race := Race;

  Game.Active := True;
end;
```

The same map with a recorded run, without LFS: the race's `Game` is a `TLfsGamePlayer` then. In Delphi 7 all of it is linked in the Object Inspector.

```pascal
  Player := TLfsGamePlayer.Create(Self);
  Race.Game := Player;
  Timeline := TLfsTimeline.Create(Self);
  Timeline.Parent := Self;
  Timeline.Align := alBottom;
  Timeline.Player := Player;
  Player.Open('C:\recordings\evening.lfsrec');
  Player.Playing := True;
```

## Demos

Each is in a folder of its own in `Demos`; build it there with `dcc32 <demo>.dpr`.

| Demo | Shows |
|---|---|
| Simple | An InSim connection with the race map and the radar |
| RaceMaps | The race map on its Direct2D and OpenGL canvases, with points drawn on the map |
| Dashboard | The player list, the log and the race map, with gauges from OutSim and OutGauge |
| Steward | Contacts, hotlap violations and object hits judged as incidents, kept in a SQLite database |
| Race3D | Four 3D views of one race (chase, TV, helicopter, orbit) |
| LfsUIDemo | In-game buttons, their colours and alignments |

## LfsUI Studio

The largest program made with the components: it makes menus and HUDs for LFS, drawn in a designer and scripted in JavaScript, by you or by an AI assistant. LfsUI Runner, which comes with it, runs the finished projects and records what happens when you want it, and LfsUI Player shows a recorded run again. The studio and the runner install the projects people share in the [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub).

<table>
  <tr>
    <td width="33%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-start-v12.png"><img src="Demos/LfsUIStudio/.screenshots/studio-start-v12.png" alt="The start page with recent projects and examples"></a><br>Start a project, or open one</td>
    <td width="33%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-designer-v10.png"><img src="Demos/LfsUIStudio/.screenshots/studio-designer-v10.png" alt="The screen designer with a menu open"></a><br>Design the screens</td>
    <td width="33%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-debugger-v9.png"><img src="Demos/LfsUIStudio/.screenshots/studio-debugger-v9.png" alt="The script paused at a breakpoint"></a><br>Write and debug the script</td>
  </tr>
  <tr>
    <td width="33%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-assistant-v9.png"><img src="Demos/LfsUIStudio/.screenshots/studio-assistant-v9.png" alt="Claude Code beside LfsUI Studio"></a><br>Let an AI assistant do it</td>
    <td width="33%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/runner-v14.png"><img src="Demos/LfsUIStudio/.screenshots/runner-v14.png" alt="LfsUI Runner with three projects and the race map"></a><br>Run the projects with LfsUI Runner</td>
    <td width="33%" align="center" valign="top"><a href="Demos/LfsUIStudio/.screenshots/studio-hub-v8.png"><img src="Demos/LfsUIStudio/.screenshots/studio-hub-v8.png" alt="The LfsUI Hub's window with its list of projects"></a><br>Install projects of others from the LfsUI Hub, and share yours</td>
  </tr>
</table>

- **See what it does**: its web site, [lfsui.io](https://lfsui.io).
- **Install it**: download the setup from the [releases](https://github.com/iznoguuud/lfs/releases/latest). It needs neither Delphi nor this repository.
- **Learn it**: [its readme](Demos/LfsUIStudio/README.md) has the first steps, and links to its manuals, the example projects and the guide for AI agents.
- **Get and share projects**: the [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub), from the studio (*File > LfsUI Hub*) and the runner (*Project > LfsUI Hub*).

### Building it

With Delphi 7, in `Demos\LfsUIStudio`:

```
dcc32 LfsUIStudio.dpr
dcc32 LfsUIRunner.dpr
dcc32 LfsUIRunnerCon.dpr
dcc32 LfsUIPlayer.dpr
```

Copy the three DLLs of `External\bin\Win32` beside the programs. The version resources and the help file are in [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md#building-lfsui-studio-and-lfsui-runner).

> **Note:** Delphi 7 builds the programs as it is, or with the modernized RTL and VCL of [D7 Studio](https://github.com/iznoguuud/d7studio), whose setup updates an installed Delphi 7 in place: the code finds out by itself which it has. With the modernized ones the programs also follow the scale of each monitor and have Windows' current file dialogs and message boxes.
>
> The same code compiles with RAD Studio from XE2 on, Win32 and Win64. It is built and tested with RAD Studio 13 (37.0).

## What is where

| Folder | Holds |
|---|---|
| `Source` | The component units, their package `LfsComponents.dpk`, [their documentation](Source/DOCUMENTATION.md) and [the JavaScript API](Source/LfsJsApi.md) |
| `Demos/<demo>` | A demo of the components; `Demos/DemoCommon.pas` is the code they share |
| `Demos/LfsUIStudio` | LfsUI Studio, LfsUI Runner and LfsUI Player, with [their readme](Demos/LfsUIStudio/README.md) and the [example projects](Demos/LfsUIStudio/.projects/README.md) |
| `External/Js`, `External/Sqlite`, `External/ScriptEdit` | The C sources of the three DLLs and their build scripts; `External/build.ps1` builds all three |
| `External/bin` | The built DLLs, in `Win32` and `Win64` |
| `Tests` | Tests of the components: the connection, several projects at once, a run recorded and shown again, the script's race events, host mode, who the players are and their languages and units, a script's timers, the LFS Emulator's drivers and what it does by itself, AI cars a script drives, requests to the web, packets by their fields, places on the track, the static checks, a test's own functions |

## Contributing

Pull requests are welcome. A change to an example project should keep its test passing (`LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1`); a new one comes with its test, its readme and a line in the index, as [AGENTS.md](Demos/LfsUIStudio/AGENTS.md) describes.

## License

The components, the demos and the tests are under the MIT License ([license](LICENSE.txt)). LfsUI Studio, LfsUI Runner and LfsUI Player, all in `Demos/LfsUIStudio`, are under the GNU General Public License, version 3 or later ([license](Demos/LfsUIStudio/LICENSE.txt)).

They use SQLite (public domain) and quickjs-ng, Scintilla, Lexilla and Prettier, each under its own license, kept in its folder.

## Contact

iznoguuud - iznoguuud@proton.me
