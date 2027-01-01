# LfsUI Studio

> **Describe your idea, and the assistant builds it, tests it in a simulated race and shows you the screen.**

LfsUI Studio makes in-game apps for [Live for Speed](https://www.lfs.net) (LFS): menus and HUDs made of LFS's own buttons. Let an AI assistant make them, or draw the screens and script them in JavaScript yourself, and try them in the game while you edit.

Three more programs come with it: LfsUI Runner and LfsUI Runner Console run the finished projects, in a window or in a console, and LfsUI Player plays back a recorded run.

- [Get started](#get-started)
- [Design a screen](#design-a-screen)
- [Write and debug its script](#write-and-debug-its-script)
- [Let an AI assistant do it](#let-an-ai-assistant-do-it)
- [Run your projects](#run-your-projects)
- [Look at a race again](#look-at-a-race-again)
- [Get projects from the LfsUI Hub, and share yours](#get-projects-from-the-lfsui-hub-and-share-yours)
- [Read more](#read-more)

## Get started

![The start page of LfsUI Studio with the recent projects and some examples](.screenshots/studio-start-v12.png)

1. Download the setup from the [releases](https://github.com/iznoguuud/lfs/releases) and install it. The studio offers later releases itself.
2. Add the line `/insim 29999` to `data\script\autoexec.lfs` in LFS's folder.
3. Start LfsUI Studio and choose *New project*: a small one that works, with two menus, a HUD, a script and a test.
4. Press F9 (*Run in LFS*).
5. Type `!menu` in LFS and try the buttons.

No LFS at hand? Ctrl+F9 runs the project's test without it.

A project is one file (`.lfsproj`). The [example projects](.projects/README.md), from a first menu to a cruise server, are installed with the studio: open one and press F9.

## Design a screen

![The screen designer, with the three screens of a project in its tree and the Main menu open](.screenshots/studio-designer-v10.png)

1. Press F12 for the designer, and again to go back to the script.
2. Click a screen in the tree, or add one with Ctrl+Shift+N.
3. Pick Panel, Button or Text on the tool bar and drag a rectangle.
4. Say in the inspector what a button does: `goto:Settings` opens a screen, `close` closes the menu, any other name calls that function of the script.

While the project runs in LFS, the game shows each change at once.

## Write and debug its script

![LfsUI Studio paused at a breakpoint, with the call stack, the watches, the breakpoints and the variables](.screenshots/studio-debugger-v9.png)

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

![Claude Code beside LfsUI Studio, answering a question about the open project](.screenshots/studio-assistant-v9.png)

1. Install Claude Code, Codex, Antigravity, GitHub Copilot or OpenCode, and sign in to it once.
2. Choose *Tools > AI assistant* for the open project, or *File > New project with AI*.
3. Say what you want: "add a menu that shows my best laps".

It changes, checks and tests the project in the studio while you watch, and tries it in LFS when you let it. More in [its guide](assistant.md): what asks you first, and how to use an assistant [without the studio](assistant.md#without-the-studio).

## Run your projects

![LfsUI Runner with three projects running, their log and the race map tilted](.screenshots/runner-v14.png)

1. Start LfsUI Runner and choose *Project > Add projects*.
2. Press F9 (*Run in LFS*). The first time it asks you to save them as a group, which is there again at the next start. The box before a project switches it on or off, also while the others run.
3. Drag the race map with the right mouse button to tilt and turn it.

### In a console
On a server, in a scheduled task or from a script, use the console program:

```
LfsUIRunnerCon.exe .projects\laptimes.lfsproj record=1
```

`record=1` records what happens, from the start on; without it the key S does, while it runs.

![LfsUI Runner Console running a project](.screenshots/runner-console-v6.png)

## Look at a race again

![LfsUI Player at a contact: what happened to one driver, the two cars on the map with the way they came, that driver's screen and the timeline](.screenshots/player-v5.png)

A penalty for nothing, a vote that failed, a driver who says that he was hit: LfsUI Player shows it again afterwards, without LFS. For that it must have been recorded, so **switch it on before the race**: *Run > Record* in LfsUI Runner, or its button on the tool bar, the camera with a red dot. It stays on for the next start too, and [the last 3 days](LfsUIRunner.md#recordings) are kept.

1. Choose *Run > Open recordings folder* and double click the file of that day: LfsUI Player opens it.
2. Type a driver's name, or click in the timeline: you see where the cars were, who passed or hit whom, which menus that driver had on the screen, what was said and what your projects did.
3. Click a contact: the map goes close to the two cars and shows slowly how it came to it. *Play > Copy link to contact* makes a [link](LfsUIPlayer.md#show-a-contact-to-somebody) that shows it to anybody in a browser.

More in the [player's guide](LfsUIPlayer.md); [what a recording holds, and who may see it](LfsUIRunner.md#recordings).

## Get projects from the LfsUI Hub, and share yours

![The LfsUI Hub's window: the list of projects, and what the one selected does and may do](.screenshots/studio-hub-v8.png)

The [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub) is where people share their projects. The examples are in it too.

1. Choose *File > LfsUI Hub* in LfsUI Studio, or *Project > LfsUI Hub* in LfsUI Runner.
2. Search, or choose a group, and click a project: below the list is what it does and what it may do.
3. Press *Install*, or *Update* when there is a newer version than yours. Your settings and data stay.

To share a project of yours:

1. Say what it is with *Project > Edit information*, and write a readme beside it, `<name>.md`.
2. Choose *File > Share in LfsUI Hub*. You need a GitHub account.

It is checked and its test is run there, and a new project is looked at before others get it. More on both in the [studio's manual](LfsUIStudio.md#lfsui-hub).

## Read more

| About | Document |
|---|---|
| The studio | [LfsUIStudio.md](LfsUIStudio.md) |
| The runner, and projects for all players of a server | [LfsUIRunner.md](LfsUIRunner.md) |
| Changing a project's settings, from inside LFS too | [LfsUIRunner.md](LfsUIRunner.md#settings-of-a-project) |
| The console runner | [LfsUIRunnerCon.md](LfsUIRunnerCon.md) |
| The player of recorded runs | [LfsUIPlayer.md](LfsUIPlayer.md) |
| The AI assistant: what it does, in LFS too, and what asks you first | [assistant.md](assistant.md) |
| The script's events and functions | [LfsJsApi.md](LfsJsApi.md) |
| The example projects | [.projects/README.md](.projects/README.md) |
| Sharing a project: the rules, and what happens with it | [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub#sharing-a-project) |
| Writing projects with an AI agent of your own | [AGENTS.md](AGENTS.md) |
| Converting a module of GIS Hub or Godot InSim | [assistant.md](assistant.md#converting-a-module-of-gis-hub), [FromGodot.md](FromGodot.md) |
| Coming from LFSLapper: import its servers, settings and lap records | [LfsUIRunner.md](LfsUIRunner.md#import-from-lfslapper) |
| Converting scripts of LFSLapper | [FromLapper.md](FromLapper.md) |
| LfsUI compared with Godot InSim and GIS Hub: making projects, testing, running, speed and memory | [godot-insim-comparison.md](godot-insim-comparison.md) |
| LfsUI compared with LFSLapper: what a server gets, scripts of one's own, running, speed and memory | [lfslapper-comparison.md](lfslapper-comparison.md) |

LfsUI Studio, LfsUI Runner and LfsUI Player are under the GNU General Public License, version 3 or later ([license](LICENSE.txt)).
