# LfsUI Studio

> **Describe your idea, and the assistant builds it, tests it in a simulated race and shows you the screen.**

LfsUI Studio makes in-game apps for [Live for Speed](https://www.lfs.net) (LFS): menus and HUDs made of LFS's own buttons. Let an AI assistant make them, or draw the screens and script them in JavaScript yourself, and try them in the game while you edit.

It comes with two programs that run the finished projects: LfsUI Runner, a window, and LfsUI Runner Console.

- [Get started](#get-started)
- [Design a screen](#design-a-screen)
- [Write and debug its script](#write-and-debug-its-script)
- [Let an AI assistant do it](#let-an-ai-assistant-do-it)
- [Run your projects](#run-your-projects)
- [Read more](#read-more)

## Get started

1. Download the setup from the [releases](https://github.com/iznoguuud/lfs/releases) and install it. The studio offers later releases itself.
2. Add the line `/insim 29999` to `data\script\autoexec.lfs` in LFS's folder.
3. Start LfsUI Studio and choose *New project*: a small one that works, with two menus, a HUD, a script and a test.
4. Press F9 (*Run in LFS*).
5. Type `!menu` in LFS and try the buttons.

No LFS at hand? Ctrl+F9 runs the project's test without it.

A project is one file (`.lfsproj`). The [example projects](.projects/README.md), from a first menu to a cruise server, are installed with the studio: open one and press F9.

## Design a screen

![The screen designer, with the three screens of a project in its tree and the Main menu open](.screenshots/studio-designer.png)

1. Press F12 for the designer, and again to go back to the script.
2. Click a screen in the tree, or add one with Ctrl+Shift+N.
3. Pick Panel, Button or Text on the tool bar and drag a rectangle.
4. Say in the inspector what a button does: `goto:Settings` opens a screen, `close` closes the menu, any other name calls that function of the script.

While the project runs in LFS, the game shows each change at once.

## Write and debug its script

![LfsUI Studio paused at a breakpoint, with the call stack, the watches, the breakpoints and the variables](.screenshots/studio-debugger.png)

The script reacts to what happens in LFS and changes what the screens show:

```js
function onLap(plid, lapTime) {
  // Every {last} on the screens shows it
  setGlobal("last", driverName(plid) + ": " + (lapTime / 1000).toFixed(2) + " s");
}
```

1. Click left of a line, or press F5, for a breakpoint.
2. Press F9 and do in LFS what calls that line.
3. When it pauses, look at the variables and the call stack, and step with F7 and F8.

## Let an AI assistant do it

![Claude Code beside LfsUI Studio, answering a question about the open project](.screenshots/studio-assistant.png)

1. Install Claude Code, Codex, Antigravity, GitHub Copilot or OpenCode, and sign in to it once.
2. Choose *Tools > AI assistant* for the open project, or *File > New project with AI*.
3. Say what you want: "add a menu that shows my best laps".

It changes, checks and tests the project in the studio while you watch.

An agent you start yourself can do it too: start it in LfsUI Studio's folder and have it read the guide for agents, for example:

> Read `AGENT.md` and `LfsJsApi.md`. Then write a project called `pitboard`: a HUD with my last lap, my best lap and the laps since my last pit stop, and a menu to reset them. Write its test and run it.

## Run your projects

![LfsUI Runner with three projects running, their log and the race map tilted](.screenshots/runner.png)

1. Start LfsUI Runner and *Add* your projects.
2. Press *Run in LFS*. The box before a project switches it on or off, also while the others run.
3. Drag the race map with the right mouse button to tilt and turn it.

On a server, in a scheduled task or from a script, use the console program:

```
LfsUIRunnerCon.exe .projects\laptimes.lfsproj
```

![LfsUI Runner Console running a project](.screenshots/runner-console.png)

## Read more

| About | Document |
|---|---|
| The studio | [LfsUIStudio.md](LfsUIStudio.md) |
| The runner, and projects for all players of a server | [LfsUIRunner.md](LfsUIRunner.md) |
| The console runner | [LfsUIRunnerCon.md](LfsUIRunnerCon.md) |
| The script's events and functions | [LfsJsApi.md](LfsJsApi.md) |
| The example projects | [.projects/README.md](.projects/README.md) |
| Writing projects with an AI agent of your own | [AGENT.md](AGENT.md) |
| Converting a module of GIS Hub or Godot InSim | [FromGodot.md](FromGodot.md) |
| Coming from LFSLapper: its settings, records and scripts | [FromLapper.md](FromLapper.md) |
| LfsUI compared with Godot InSim and GIS Hub: making projects, testing, running, speed and memory | [godot-insim-comparison.md](godot-insim-comparison.md) |
| LfsUI compared with LFSLapper: what a server gets, scripts of one's own, running, speed and memory | [lfslapper-comparison.md](lfslapper-comparison.md) |

LfsUI Studio and LfsUI Runner are under the GNU General Public License, version 3 or later ([license](LfsUIStudio_License.txt)).
