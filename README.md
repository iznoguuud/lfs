# LFS Interface System

Menus, HUDs, race maps and telemetry for [Live for Speed](https://www.lfs.net) (LFS). The repository holds two things:

- **LfsUI Studio and LfsUI Runner**: draw in-game screens, script them in JavaScript and run them next to LFS. No Delphi needed to use them.
- **LfsComponents**: the Delphi components they are made of (Delphi 7 and RAD Studio), for programs of your own.

| You want to | Start with |
|---|---|
| Design menus and HUDs and run them in LFS | [LfsUI Studio](Demos/LfsUIStudio/LfsUIStudio.md) and [LfsUI Runner](Demos/LfsUIStudio/LfsUIRunner.md) |
| Have an AI agent write a project for you | [AGENT.md](Demos/LfsUIStudio/AGENT.md) ([why](#writing-projects-with-an-ai-agent)) |
| Write the script yourself | [LfsJsApi.md](Source/LfsJsApi.md), the JavaScript API |
| Write a Delphi program that talks to LFS | [Using the components](#using-the-components) and [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md) |

## What it does

**The programs**
- LfsUI Studio: a designer that draws the screens as LFS shows them, in LFS's own letters; a script editor with completion, breakpoints and stepping; the project running in LFS while you edit it, and its test run and debugged without the game.
- LfsUI Runner: runs finished projects without the studio, several at once, in a window (`LfsUIRunner.exe`) or as a console program ([`LfsUIRunnerCon.exe`](Demos/LfsUIStudio/LfsUIRunnerCon.md)).
- Projects are one file each (`.lfsproj`): the screens, their values, the script and its test. A script can react to laps, pit stops, contacts, penalties, results and commands, and keep its data in files or a SQLite database.

**The components**
- InSim over TCP, OutSim and OutGauge over UDP
- The race's state, with a race map (GDI+, Direct2D or OpenGL), a radar and a 3D view (Direct3D 9 or OpenGL)
- In-game buttons, and whole projects of screens with their scripts, inside your own program
- SQLite databases, shared with the scripts a program runs
- The LFS Emulator inside your program, to try or test it without the game, with AI drivers who race round LFS's own tracks

## Example projects

[`Demos/LfsUIStudio/.projects`](Demos/LfsUIStudio/.projects/README.md) holds them, from a first menu to a cruise server, each with its readme, and its test inside. Its README.md is their index.

## Writing projects with an AI agent

[AGENT.md](Demos/LfsUIStudio/AGENT.md) is a guide written for AI coding agents. Give it to yours before it writes an LfsUI project.

**Why use it**
- **An agent cannot guess the format.** The `.lfsproj` file, its half-unit coordinates, the button style bits and the rules for button IDs belong to this project. AGENT.md states them, so the agent does not invent its own or dig them out of the Delphi sources.
- **It knows LFS's limits.** How many buttons there are, what a program on your computer can reach, when events come, what a script never gets: mistakes that otherwise show up only in the game.
- **The agent can test its work without LFS.** LfsUI Runner Console carries the LFS Emulator: a test, in JavaScript like the project, plays laps, contacts, clicks and commands and checks the screens. The agent runs it, sees what fails and fixes it before you open the project.
- **The result is complete.** It asks for the project with a passing test in it, and a readme.
- **It has been tried.** Two of the example projects were written by agents from this guide alone, and what they found missing was added to it.

**From LfsUI Studio**, *Tools > AI assistant* starts Claude Code, Codex, Antigravity, GitHub Copilot or OpenCode on the open project, *File > New project with AI* to make a new one, already told about the guide. It checks, tests and runs the project in the studio while you watch ([how](Demos/LfsUIStudio/LfsUIStudio.md#ai-assistant)).

**By hand.** Tell the agent to read the file; do not count on it being picked up by itself. For example:

> Read `Demos/LfsUIStudio/AGENT.md` and `Source/LfsJsApi.md`. Then write a project called `pitboard`: a HUD with my last lap, my best lap and the laps since my last pit stop, and a menu to reset them. Write its test and run it.

[FromGodot.md](Demos/LfsUIStudio/FromGodot.md) is a second guide, for converting a module of GIS Hub or another program made with Godot InSim into an LfsUI project. [FromLapper.md](Demos/LfsUIStudio/FromLapper.md) is one for the scripts and settings of LFSLapper.

In an installed LfsUI Studio, AGENT.md, FromGodot.md, FromLapper.md, `LfsJsApi.md` and the examples are in the program's folder, so an agent can work there without this repository.

AGENT.md is about LfsUI projects. For work on the Delphi code, point the agent at [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md).

## Getting started

```
git clone https://github.com/iznoguuud/lfs.git
```

LFS must have InSim open on a port: put the line `/insim 29999` in its `data\script\autoexec.lfs`, or `/insim=29999` on its command line.

### Building the programs
With Delphi 7, in `Demos\LfsUIStudio`:

```
dcc32 LfsUIStudio.dpr
dcc32 LfsUIRunner.dpr
dcc32 LfsUIRunnerCon.dpr
```

> **Note:** the Delphi 7 used here has the modernized RTL and VCL of [D7 Studio](https://github.com/iznoguuud/d7studio), whose setup updates an installed Delphi 7 in place. They give the programs modern features: UTF-8 as their code page, per-monitor DPI awareness, the current file dialogs and the current Windows look.
>
> The same code compiles with RAD Studio too, any version from XE2 on, Win32 and Win64. It is built and tested with RAD Studio 13 (37.0).

Copy `LfsJs.dll`, `LfsSqlite.dll` and `LfsScriptEdit.dll` beside them, from `External\bin\Win32`. The project tests need the console runner built and the DLLs in place too: `LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1`. The version resources and the help file are in [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md#building-lfsui-studio-and-lfsui-runner).

### Using the components
Install the package `Source\LfsComponents.dpk` (Delphi 7) to have the components on the palette, or add the folder `Source` to your project's search path; they compile with RAD Studio too, Win32 and Win64. A program that runs scripts needs `LfsJs.dll` and `LfsSqlite.dll` beside it, one with a `TLfsDatabase` only `LfsSqlite.dll`, and one with the script editor `LfsScriptEdit.dll`.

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

The demos show the rest, each in a folder of its own in `Demos`:

- **Simple**: an InSim connection with the race map and the radar
- **RaceMaps**: the race map on its Direct2D and OpenGL canvases, with points drawn on the map
- **Dashboard**: the player list, the log and the race map, with OutSim and OutGauge gauges
- **Steward**: contacts, hotlap violations and object hits judged as incidents, kept in a SQLite database
- **Race3D**: four 3D views of one race (chase, TV, helicopter, orbit)
- **LfsUIDemo**: in-game buttons, their colours and alignments

## What is where

| Folder | Holds |
|---|---|
| the root | This readme |
| `Source` | The component units, their package `LfsComponents.dpk`, the documentation: [Source/DOCUMENTATION.md](Source/DOCUMENTATION.md), and the script's API |
| `Demos/<demo>` | A component demo; `Demos/DemoCommon.pas` is the code they share |
| `Demos/LfsUIStudio` | LfsUI Studio, LfsUI Runner, AGENT.md |
| `Demos/LfsUIStudio/.projects` | The example projects, with [their index](Demos/LfsUIStudio/.projects/README.md) |
| `External/Js`, `External/Sqlite`, `External/ScriptEdit` | The C sources of the three DLLs and their build scripts |
| `External/bin` | The built DLLs, in `Win32` and `Win64`; `External/build.ps1` builds all three |
| `Tests` | Tests of the components: the connection, several projects at once, the script's race events, host mode, the LFS Emulator's drivers, AI cars a script drives, a test's own functions |

## Contributing

Pull requests are welcome. A change to a project should keep its test passing (`LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1`); a new one comes with its test, its readme and a line in the index, as AGENT.md describes.

## License

The components and the demos are under the MIT License. LfsUI Studio and LfsUI Runner are under the GNU General Public License, version 3 or later ([license](Demos/LfsUIStudio/LfsUIStudio_License.txt)).

They use SQLite (public domain) and quickjs-ng, Scintilla, Lexilla and Prettier, each under its own license, kept in its folder.

## Contact

iznoguuud - iznoguuud@proton.me
