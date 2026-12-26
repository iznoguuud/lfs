# LfsUI Studio

LfsUI Studio designs in-game screens for Live for Speed: menus and HUDs made of LFS's own buttons. You draw them as LFS shows them, say what each button does, write a script (JavaScript) that brings them to life, and run it all in LFS while you edit.

A finished project runs without the studio in [LfsUI Runner](LfsUIRunner.md).

- [Quick start](#quick-start)
- [The script](#the-script)
- [Debugging](#debugging)
- [Screens](#screens)
- [Designing a screen](#designing-a-screen)
- [What buttons do](#what-buttons-do)
- [Running in LFS](#running-in-lfs)
- [Testing a project](#testing-a-project)
- [AI assistant](#ai-assistant)
- [Options](#options)
- [Updates](#updates)
- [Connection settings (insim.ini)](#connection-settings-insimini)
- [The files](#the-files)
- [Keys](#keys)

## Quick start
1. Install [LFS](https://www.lfs.net). LfsUI Studio starts it when it is needed; to start it yourself, first add the line `/insim 29999` to `data\script\autoexec.lfs` in its folder.
2. Start LfsUI Studio and choose *New project*. You get a small working project: a Main menu, an About menu, a clock at the top of the screen (the Hud overlay), a script and a test.
3. Press F9 (*Run in LFS*) and let it start LFS.
4. Type `!menu` in LFS. The Main menu opens; try its buttons.
5. Press F12 for the screen designer and change something. LFS shows it at once.

No LFS at hand? A project's [test](#testing-a-project) runs without it (Ctrl+F9).

To see more, open the examples in the `.projects` folder: its [README.md](.projects/README.md) lists them and tells where to start.

This document, a short introduction with pictures, the other documents and the examples' readmes are also one help file, `Help.chm` in the program's folder, with contents, index and search. *Help > Overview* (F1) opens it at the introduction, *Help > Manual* at this document.

## The script
The main window edits the project's script. A new project's script has every event with a comment: keep what you need and delete the rest. [LfsJsApi.md](LfsJsApi.md) explains every event and function; *Help > LfsUI Script API* opens it in the help file.

What you type belongs to the project at once; Ctrl+S saves both.

### Writing
- The tool bar over the editor has what works on its text: *Test* (the test shown in place of the script), *Zoom in*, *Zoom out*, *Zoom 1:1*, *Format*, *Comment lines*, *Rename*, *Insert event*, *Find*, *Find next*, *Replace*, *Go to line*, *Expand all*, *Collapse all*. Most have a [key](#keys) too.
- The list at the end of that tool bar shows the function the caret is in. Open it for all functions, under the script's sections (comments such as `// ---- The race`), and choose one to go to it; Esc closes it and leaves you where you were. They are in the script's order, or, with *Tools > Options*, Editor, by name in each section. While the test is shown it has the test's.
- A right click in the editor has the editing commands and, for the line or the word clicked, *Rename*, *Comment lines*, *Go to line* and *Toggle breakpoint*.
- **Completion**: after three letters, or with Ctrl+Space, a list offers matching words. After a dot it offers the members. Beside the list you read what the chosen event or function is for, except while you type a call's parameters.
- **Parameters**: typing `(` after a function's name shows them, the current one in blue. Your own functions have them too, also one kept in a `const` inside another function.
- **Go to a definition**: Ctrl+click a name.
- **Folding**: click the box beside a function. *Collapse all* and *Expand all* do every one.
- **Zoom**: Ctrl+wheel, Ctrl+Plus and Ctrl+Minus make the text larger or smaller, Ctrl+0 shows it at its own size again. The script and the test share the zoom; the studio starts without one. The font itself is in *Tools > Options*, Editor.
- **Find...** (Ctrl+F), **Find next** (F3), **Replace...** (Ctrl+H) and **Go to line...** (Ctrl+G).
- **Comment lines** (Ctrl+/) makes the selected lines comments, or code again.
- **Rename...** (Shift+F6) renames what the caret is on wherever it is used: a variable or a function of the script, with the buttons that call it, or, in a call such as `show(ucid, "Shop")` or `setValue(ucid, "cash", ...)`, the screen or the value, in the screens, the script and the test. A name you put together in code (`"row" + r`) is not found.
- **Insert event...** lists the events the script does not have yet, each with what it is for, and adds the one you choose with its comment.
- **Format** (Ctrl+Alt+L) lays the script out neatly, with Prettier, the usual JavaScript formatter. Breakpoints stay with their code. Ctrl+Z takes it back, but the breakpoints are lost then.

### Checking and applying
- **Check** (*Project > Check*) looks at the whole project, saved or not. It is on when something changed since the last check, or since you opened the project. A syntax error in the script or the test is shown at once: its line is marked, the status bar tells what is wrong. It also finds buttons that call a function the script does not have or go to a screen there is not, `{names}` nothing gives, IDs that clash, texts too long for their button, and more. The messages list what it finds, errors in red; a double click on one goes to the line, or to the element in the designer. [All it looks at](AGENT.md#static-checks).
- **While you type** the project is checked too, a second after you stop: lines with a problem are underlined, red for an error and orange for a warning, and the status bar counts them. The scroll bar has a mark in the same colour where each one is in the whole text. Rest the mouse on the line to read what is wrong. The messages stay as they are; press *Check* for the list. *Tools > Options*, Editor, turns this off.
- **Apply** (*Project > Apply Script changes*) loads the changed script into the project running in LFS.
- Before a project closes its script is checked. With errors you can discard the changes, ignore the errors or go on editing.

### Messages
The list under the script shows what happens while the project runs: clicks, commands, screens, what the script logs, and errors in red. Double click an error to go to its line, in the script or in the test. Right click a message to copy it, or to clear the list. The status bar shows the script's last message.

## Debugging
Stop the script, or the project's [test](#testing-a-project), where you want and look at its values.

1. *Test* on the tool bar over the editor chooses what you debug: the test while it is down, else the script.
2. Click in the margin left of a line to set a breakpoint, a red dot (or press F5, or right click the line).
3. Press F9. The script runs in LFS: do there what calls that line. The test runs by itself, without LFS.
4. It pauses, and the studio comes to the front with the line marked.
5. Go on with the keys below.

| Key | Does |
|---|---|
| F9 | Continue |
| F8 | Step over: the next line |
| F7 | Step into the function called |
| Shift+F8 | Step out of the function |
| Ctrl+F2 | Stop: end the run and disconnect from LFS, or end the test |

Only one runs at a time, and the editor stays on the one you debug: *Test* is off meanwhile. *Run test* debugs nothing: you start it wherever you are, in the script, the test or the designer, stay there, and can choose either.

### The panes at the right
They belong to what the editor shows: the code and the test have breakpoints and watches of their own.

- **Variables**: the function's variables, then the script's.
- **Call stack**: how the script got here. Click a function to see its line and variables.
- **Watches**: expressions worked out at each pause, such as `pings + 1`. Ins adds one, Enter changes it, Del removes it.
- **Breakpoints**: the box switches one off without losing it. F2 gives it a condition, such as `car.speed > 100`: the script stops there only when that is true.

Rest the mouse on a name in the script to see its value.

### Good to know
- A `debugger;` line in the script pauses it too, and *Run > Pause* at its next line.
- The line of an error is marked in red. *Pause on errors* (*Tools > Options*, Debugger) stops there too, so you can look at the values.
- A script that does not compile is not run: *Run in LFS*, *Debug test* and *Apply* show the line instead. *Run test* stays where you are: the messages tell the error, and a double click on it goes to the line.
- While the script is paused LFS goes on. Clicks, events and what `setTimeout` started wait and run afterwards; the ticks of `onTimer` are skipped.
- While the test is paused the project's code runs on, and so does the clock: a check that depends on time can fail afterwards.
- In a debugged test the code's own breakpoints are ignored. A step goes past the test's built-in functions and the files it includes.
- Breakpoints and watches are part of the project: setting one changes it, and Ctrl+S saves them.

## Screens
A project has any number of screens. The designer's tree lists them, each with its elements.

- **New screen** (Ctrl+Shift+N) adds one. A right click on a screen has the other commands: duplicate, delete, move, import, save as layout.
- **Click a screen** to edit it. With none of its elements selected, the inspector shows the screen's own settings:

| Setting | Meaning |
|---|---|
| Name | What buttons and the script call it. No two screens share a name. When you change it, the studio offers to change it in the buttons, the script and the test too |
| Kind | *Menu*: one at a time; opened over another, it goes back to it. *Overlay*: stays on with the menus, as a HUD does |
| Command | `menu` opens it with `!menu` or `/i menu` in LFS |
| Shown at start | Shown as soon as the project runs in LFS |

### Screens shown together
Every button has an ID from 0 to 239. An overlay and the menus shown with it must not share IDs.

- New and pasted elements get free IDs by themselves.
- A clash is outlined in red and counted in the status bar.
- **Give free IDs** (right click in the designer) gives the elements of the edited screen that clash other IDs. *Undo* takes it back. Numbers in the script and the test stay as they are, as they may mean the other screen's button: the messages list the lines that name an old one, and a double click goes there.
- The overlays shown with the edited screen are drawn faintly under it.

## Designing a screen
F12 (*View > Screen designer*, or its button on the tool bar) shows the designer in the place of the script and the debug panes: the LFS screen on the left, the tree and the inspector on the right. F12 again brings the script back.

- The designer has a tool bar of its own. *Undo*, *Redo*, *Cut*, *Copy*, *Paste*, *Delete* and *Select all* of the *Edit* menu are for what you see: the elements here, the text in the editor. A right click on the LFS screen or on the tree has the other commands.
- The status bar shows what is selected and the unit under the mouse.
- The messages stay below. What is about the script brings it back by itself: *Find*, *Format*, *Apply*, a syntax error *Check* finds, a breakpoint, a step, a pause, an error's line you go to. *Run in LFS* and *Run test* leave the designer shown.

### Adding and changing elements
- **Add**: pick Panel, Button or Text on the tool bar, then drag a rectangle or click. Hold Shift to add several.
- **Select**: click. Shift+click adds or removes one. Drag over the empty screen for several.
- **Move**: drag. An element dropped inside a panel belongs to it and moves with it.
- **Resize**: drag a handle.
- **Arrow keys** move by one unit, Shift+arrows resize.
- **Edit the text**: double click the element.
- **Align...** lines elements up or spaces them evenly.

Positions and sizes are in LFS units: the screen is 200 by 200, whatever its shape.

### The inspector
It shows the properties of what is selected.

- Type a value and press Enter. Esc takes it back.
- With several elements selected, `(mixed)` means they differ; a value you set goes to all of them.
- The `...` button opens a larger editor for a text.

### Anchors
Anchors say what an element does when its panel is resized (inspector, Position):

- left and top (the start setting): it stays in place;
- right or bottom: it moves with that edge;
- both edges: it stretches;
- none: it keeps its place in proportion.

They only help while designing; LFS gets the buttons where they are.

### Groups
Ctrl+G groups the selected elements: a click on one selects them all. Double click a group to reach a single element. Ctrl+Shift+G takes it apart.

### Seeing it better
- **Snapping**: to the grid, and to other elements' edges, centres and text lines (Ctrl+L). Hold Alt to place freely.
- **Zoom**: Ctrl+wheel, Ctrl+Plus, Ctrl+Minus; Ctrl+0 shows the whole screen. Drag with the middle button to pan, or hold Shift, which shows a cursor of four arrows, and drag.
- **Local preview** (F5) shows the screen as LFS does, without grid and outlines. Esc ends it.
- **Show IDs** (Ctrl+I) shows each element's ID.
- **Screen shape** (4:3, 16:10, 16:9, 21:9): choose your monitor's, as LFS stretches the screen to it.

## What buttons do
Select a button and set its **OnClick** in the inspector (Events). For a button you can type in, set **OnType**. The button beside them offers what is possible, the script's functions first; separate several with `;`.

**Double click** the handler to write what the button does. An empty one gets a new function at the end of the script, named after the button's text (*Buy now* gives `buyNowClick`). One that calls a function already goes to it, and makes it when the script does not have it.

| Handler | Does |
|---|---|
| `goto:Settings` | Shows a screen |
| `back` | Goes back to the menu before |
| `close` | Closes the menus |
| `overlay:Hud` | Switches an overlay on or off |
| `set:units=metric` | Sets a value |
| `set:nick` | Sets a value to the text typed |
| any other name | Calls that function of the script (upper and lower case count) |

### Values
A text may hold `{clock}`: it shows the value named `clock`, and changes as the value does.

- `{user}` and `{player}` are always there.
- *View > Project values...* sets the values a project starts with. *Add the placeholders* gives every `{name}` in your screens a row. *Rename...* gives the selected value another name, in the screens, the script and the test too.
- *View > Project settings...* shows the settings the script marks (`// setting:`, see [LfsJsApi.md](LfsJsApi.md)) as LfsUI Runner's *Settings* does, for the script as it is in the editor. What you choose is kept beside the project, not in it, and *Run in LFS* and LfsUI Runner use it in place of the script's own value; *Defaults* takes it back. The project must have a file.
- The script changes them while the project runs.

## Running in LFS
1. With the script shown, press F9 (*Run > Run in LFS*). The studio connects to the LFS on this computer. When LFS is not running the studio asks, starts it with InSim open and connects as soon as it is ready.
2. An LFS you start yourself must have InSim open: the line `/insim 29999` in its `data\script\autoexec.lfs`, or `/insim=29999` on its command line. The studio finds the port there; one typed in LFS it does not find, unless you set address and port in *Tools > Options...*.
3. The screens shown at start appear. While the designer is shown, the screen you edit is shown in LFS too, with every change you make.
4. *Run in LFS* is off while the project runs. *Run > Stop* (Ctrl+F2) ends the run and disconnects from LFS; the next run starts the script fresh.
5. What the project draws over LFS you move and size with the mouse: type `/i run move` in LFS, as in [LfsUI Runner](LfsUIRunner.md#commands-in-lfs). The runner's other `/i run` commands are not there in the studio: it runs one project.

SHIFT+B hides and shows the buttons in LFS.

**Race map** (*View > Race map*) shows the track and the cars while the project runs. Click a car to view it in LFS; the wheel zooms, a double click shows the whole track.

## Testing a project
A test is a script that plays what happens in LFS and checks what the project does. It needs no LFS. It is saved in the project, and the example projects have one each.

*Test* on the tool bar over the editor shows it to write it; pressed again it goes back to the script. Completion, *Find*, *Format* and the editing keys work on the one you see; *Check* checks both.

Press Ctrl+F9 (*Run > Run test*) to run it on the project as it is now, saved or not, without stopping at breakpoints. With the test shown, F9 (*Run > Debug test*) runs it too and does stop at them ([Debugging](#debugging)). The messages show each check, PASS or FAIL (in red), and the total, green when all passed. *Run > Stop* (Ctrl+F2) ends it before its end, and closing the window does too.

- *Run test* is on when the project has a test, and off while it or the project runs. Saving waits until the test has ended.
- An error in the test's own code is marked at its line; a double click on it in the messages goes there.
- A test can use the functions of another file, with `include("file.js")` on a line of its own. Completion and the parameter tips know them, as the file was saved last. An error in one names the file and its line; the test's line that called it is marked. The file itself is edited in another program.
- [LfsUI Runner Console](LfsUIRunnerCon.md#tests-and-tools) runs tests as well, for use in scripts.
- [AGENT.md](AGENT.md), section 8, explains how to write one.

## AI assistant
*Tools > AI assistant* opens an AI coding assistant on your project in a console window of its own; for a new project there is *File > New project with AI*. Without a project open only that one is on. The first time it is told where the guide to LfsUI projects is ([AGENT.md](AGENT.md)) and how to check and test the project, then asks you what to do: "add a menu that shows my best laps", for example. After that it goes on with its last session, so it knows what you did together.

1. Install one of these, the version for the command line, and sign in to it once: [Claude Code](https://code.claude.com/docs/en/setup), [Codex](https://developers.openai.com/codex/cli), [Antigravity](https://antigravity.google/docs/cli/install) (Google's, `agy`), [GitHub Copilot](https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/install-copilot-cli) or [OpenCode](https://opencode.ai/docs). The studio finds those installed by itself; while there is none it says so, with a button that opens this page.
2. Open the project; the studio saves it before the assistant starts. For a new project choose *File > New project with AI*, also on the start page. It closes the project that is open, after asking to save it; the assistant writes the new one under a name of its own in the folder new projects are saved in ([The files](#the-files)), opens it in the studio and goes on with it there, where you watch it grow.
3. Say what you want. The assistant works with the studio while you watch.

It can also make a project of a module written in Godot: [Converting a module of GIS Hub](#converting-a-module-of-gis-hub).

**Sessions**

- The assistant's window can be closed at any time, and closes with LfsUI Studio, also while it works: it keeps its sessions.
- *Tools > AI assistant* goes on with the assistant's last session on this project. While the assistant is open for it, its window comes to the front; one open for another project is closed first, after a question.
- To start afresh on the same project type the assistant's own command in its window, `/new` in most: it still knows the project and the guide, and *AI assistant* goes on with that session from then on.
- One assistant runs at a time. *New project with AI* asks before it closes the one that is open, and begins a new session.
- It begins a new session, which is told about the project, when there is none on this project, and when the last one in its folder was on another project: the assistants go on with a folder's last session only. To go back to an older one use the assistant's own list of sessions (`/resume` in Claude Code and Codex). OpenCode takes the last one of the whole git repository when the folder is in one.
- If the assistant has deleted the session since, it may say that there is none, or begin a new one by itself.
- *Own command* is always started as it is written.

**What it does in the studio** (it has the studio's functions as tools):

- It sees the project as you have it open, changes you have not saved too, and what you are looking at: the line and text selected in the script, or the elements selected in the designer. So "make this button wider" works.
- The studio shows its changes at once, without a question. Only when you have changes of your own that would be lost are you asked first. A run in LFS goes on with the new script.
- While it is connected you can look at everything, but not change the project: a bar at the top says so. What you had not saved is saved first. A click on the bar takes the project over, after a question, and so does going to another project (*New*, *Open*, *Reopen*, the start page, a file dropped on the window) or closing this one: you can edit again at once, and the assistant is told to change nothing until you say so; tell it to go on and the project is read only again. When you close its window the project is yours. While it makes a new project and none is open yet, the bar is there too, and the same holds.
- It can look at your screens as a picture, as LFS shows them. So it can judge and improve how a menu looks, not only what is in it. Its model must be able to see pictures: OpenCode's free one cannot.
- It checks the project and runs its test; the messages show the results to you too. It can read the messages, the log of a run in LFS among them.
- It can open another project, such as a new one it wrote. You are asked first when yours has changes that are not saved.
- It can run the project in LFS, and stop it. You are asked before each run; when LFS is not running, the studio starts it if you agree.

It waits while the studio shows a dialog, runs a test or is paused in the debugger, and works for one project: the one it was started on, or opened itself.

*Tools > Options...*, page *AI assistant*, lists those installed; the first one is used until you choose. When the one you chose is not installed any more, the studio asks before it starts another, which is then the one chosen. It always works with the studio, as above.

*Own command* takes a command line of yours, for another assistant or other settings. It must give the assistant the studio's tools, with `{tools}` or `{pipe}`, as it is told to work with them. When its program is not found the studio asks before it starts it, or closes a project for it; a line of several commands (`&`) is not looked at. It can use:

| Placeholder | Stands for |
|---|---|
| `{prompt}` | The first instruction. Put it in double quotes |
| `{project}` | The project's file, without its folder |
| `{folder}` | The project's folder, where the assistant starts |
| `{app}` | LfsUI Studio's folder, with the guide and the examples |
| `{tools}` | A file with the settings of the studio's tools (an MCP server), as Claude Code and Copilot read them |
| `{pipe}` | For other assistants: the tools' MCP server is the command `LfsUIStudio.exe mcp={pipe}` |

**What it can reach** depends on the assistant and its command line, not on LfsUI Studio:

- Claude Code is started in its restricted mode: its file tools read and write only in the project's folder and in LfsUI Studio's. It checks and tests with the studio's tools without asking, and asks you before it changes a file or runs a command that could change something (Shift+Tab in its window switches that). Your own Claude Code settings and MCP servers are not used.
- Codex is started in its sandbox: it changes files and runs commands in the same two folders without asking, and Windows refuses it changes elsewhere. It can read other files.
- GitHub Copilot asks before it changes a file or runs a command.
- OpenCode does the same, and asks before it reads the guide in LfsUI Studio's folder. Until you connect a provider of yours it uses its own free service, which gets your project's text.
- Antigravity runs commands in its sandbox, which reaches the same two folders and no network, and asks you before anything outside it. Where Windows has no such sandbox it asks before every command. Its rules for this session come from the studio, your own settings stay as they are.
- The studio's tools are entered in the settings of Antigravity (in `.gemini` of your user folder) at its first start and stay there as the server `lfsui`; without LfsUI Studio it shows as not connected. `agy mcp remove lfsui` takes it out.
- Some ask at first whether you trust the project's folder. Trust that folder, not the one above it: LfsUI Studio's tools work all the same.
- Keep projects in a folder of their own: everything else in it is open to the assistant too.

### Converting a module of GIS Hub
[GIS Hub](https://gitlab.com/godot-insim/gis-hub) runs modules written in Godot. The assistant makes an LfsUI project of one: it reads what the module does and writes that anew, with screens you can change in the designer and a test. It has a guide for it ([FromGodot.md](FromGodot.md)), which also helps when you convert one by hand.

1. **Get the module's source**: its folder with the `.gd` and `.tscn` files, such as `modules\teleporter` of GIS Hub's own source. A module you have only as a `.pck` file is packed: ask its author for the source.
2. **Copy that folder** into the one new projects are saved in ([The files](#the-files)): `.projects` beside LfsUI Studio, or `LfsUI Projects` in your Documents. Not every assistant may read elsewhere.
3. **Choose *File > New project with AI*.**
4. **Ask for it**, with the folder's name: "Convert the module in the folder `mymodule`, by the guide FromGodot.md."
5. **Answer its questions.** It tells you what cannot come along: the module's page in GIS Hub's window, graphics the engine moves, sounds, and files other than the project's own. It may ask for `InSim.txt`, LFS's description of its packets: copy it from the folder `docs` of LFS into the module's folder.
6. **Look at the result** as it appears in the studio: the screens (F12), the settings (*View > Project settings...*), and the test (*Run > Run test*).
7. **Try it in LFS** (F9). Only LFS shows whether places on a track are right, or whether it does what the module had it do.
8. **Take the copied folder away again.** The project does not need it.

A converted module is still its author's work: keep the licence the assistant puts into the project's readme when you pass it on. When a module has no licence, ask its author first.

### Coming from LFSLapper
LFSLapper looks after a server by scripts of its own (`.lpr`). [What each does better](lfslapper-comparison.md) is worth a look before you change. Much of what the scripts do is ready here, so look at that first:

1. **What `LFSLapper.lpr` sets** (idle drivers, bad words, votes, tracks in turn, handicaps, entry by lap time) are settings of the projects [admin](.projects/admin.md), [laptimes](.projects/laptimes.md) and [drift](.projects/drift.md). [FromLapper.md](FromLapper.md#what-lfslapper-does-by-itself) has a table of them.
2. **The lap records** are taken over by [laptimes](.projects/laptimes.md#coming-from-lfslapper).
3. **Your own scripts** the assistant converts, in the steps above: copy the `.lpr` files, with those they include, in the place of the module, and ask "Convert the script `myscript.lpr`, by the guide FromLapper.md."

The scripts that come with LFSLapper are under the GNU GPL, version 3, and so is a project made from one.

The example project [teleporter](.projects/teleporter.md) was made from a module of GIS Hub; its readme lists what changed.

## Options
*Tools > Options...*

| Page | Sets |
|---|---|
| General | Whether the last project opens at start, how many recent projects are kept, how the start page looks: a dark stripe at the left, a band across the top, or a light page, and whether the studio looks for updates |
| LFS connection | Which server to connect to, and for each where it is, its admin password, how often car positions come, and *Host mode*: when that LFS hosts a server, every player on it sees the project's screens and can use them, not only you. Written to `insim.ini`, below |
| Editor | The font, when the completion list opens, the right margin (also the width *Format* wraps at), whether the project is checked while you edit, and whether the list of functions over the editor is sorted by name |
| Formatter | How *Format* lays out the script: indent, quotes, semicolons and more |
| Debugger | *Pause on errors* |
| AI assistant | Which assistant the *Tools* menu starts, and its command line ([AI assistant](#ai-assistant)) |

## Updates
Once a day, as it starts, LfsUI Studio asks GitHub for its latest release, and offers a newer one. *Help > Check for updates* looks at any time.

- *Update* downloads its setup. The studio then closes, asking about changes not saved, and the setup starts. When you keep the studio open instead, the setup starts as you close it.
- *What's new* shows the release's page. *Later* leaves it for another day.
- LfsUI Runner has to be closed for the setup too.
- *Tools > Options*, General, turns the daily look off.

## Connection settings (insim.ini)
Without changes, LfsUI Studio and LfsUI Runner connect to the LFS running on this computer. `insim.ini` beside the programs names the servers they can connect to, a section `[Server <name>]` for each, with all its settings. [Its keys](LfsUIRunner.md#connection-settings-insimini).

- *Tools > Options* chooses the server and changes its keys. **+** beside the list makes a new server: type its name, then its address. **-** takes the one shown out, and typing over a name in the list changes it. The file is written with *OK*, not with *Cancel*. A server with another name starts with an empty list of projects in LfsUI Runner and new data for each project: those of the old name stay on the disk. LfsUI Studio and LfsUI Runner each keep their own choice.
- A project keeps its data for each server apart, [in both programs the same](LfsUIRunner.md#several-servers).
- `LfsUIStudio.exe [project] [insim=<file>]` opens the project, and uses [another file](LfsUIRunner.md#another-file) in the place of `insim.ini`.
- An upgrade keeps your file.

## The files
| File | Holds |
|---|---|
| `.lfsproj` | A project: its screens, values, script and test, and the breakpoints and watches of both |
| `.lfsui` | One screen's layout, to share between projects: *Import screens...* and *Save as layout...* |
| `<project>.data` | A folder with one for each [server](#connection-settings-insimini), in it what the script saves (accounts, records, its database), in `settings.ini` the project's settings that were changed, and in `drawings.ini` where you moved its drawings (`/i run move` in LFS). Keep it with the project |

- **Backup**: each save keeps the file there was as `<project>.lfsproj.bak`, the last one only.
- **Recovery**: changes you have not saved are kept aside every few seconds. If LfsUI Studio or the computer stops without warning, the next start offers them: *Recover* opens the project with them, not saved yet; *Later* asks again next time.
- **Changed by another program**: when the open project's file was changed elsewhere, by another editor or an AI agent, the studio asks when you come back to it: read it again, or keep the one here. What an assistant changes that you started from the studio is shown without asking, unless you have changes that are not saved. Saving asks too before it writes over such a file.
- *Open* and *Save* begin in the folder `.projects` beside LfsUI Studio, where the example projects are, or, with a project open that has a file, in its folder. Where you cannot write in `.projects` it is `LfsUI Projects` in your Documents.
- An upgrade brings the example projects as they are in the new version. One you changed is kept beside it as `<project> (changed).lfsproj`; removing LfsUI Studio keeps it too, and your own projects.
- *File > Reopen*, the arrow beside *Open* on the tool bar and the start page list your recent projects. The start page, shown while no project is open, tells when each was changed. It has some of the example projects too, and a link to [all of them](.projects/README.md).
- A project dropped on the window, or double clicked in the Explorer, opens; a layout becomes a new project with that screen.
- Layouts made when LfsUI Studio was still called UI Builder can be imported as they are.

To have an AI agent write a project, see [AI assistant](#ai-assistant); to write one by hand, [AGENT.md](AGENT.md).

## Keys

**Main window**

| Key | Does |
|---|---|
| Ctrl+N, Ctrl+O, Ctrl+S, Ctrl+F4 | New, open, save, close a project |
| F9 | Run and debug what is shown: the script in LFS, or the test; continue while paused |
| Ctrl+F2 | Stop the run or the test |
| Ctrl+F9 | Run test, without the debugger |
| F12 | Screen designer, or back to the script |
| Ctrl+Space | Completion |
| Ctrl+F, F3, Ctrl+H | Find, find next, replace |
| Ctrl+G | Go to a line |
| Ctrl+/ | Comment lines, or code again |
| Shift+F6 | Rename |
| Ctrl+Alt+L | Format |
| Ctrl+Shift+Minus, Ctrl+Shift+Plus | Collapse all, expand all |
| Ctrl+Plus, Ctrl+Minus, Ctrl+0 | Zoom the text in, out, 1:1 |
| F5 | Set or remove a breakpoint |
| F1 | Overview: the help file, at the introduction |

**Screen designer** (after a click in it)

| Key | Does |
|---|---|
| Ctrl+Shift+N | New screen |
| Ctrl+Z, Ctrl+Y | Undo, redo |
| Ctrl+X, Ctrl+C, Ctrl+V, Del | Cut, copy, paste, delete |
| Ctrl+A | Select all |
| Ctrl+G, Ctrl+Shift+G | Group, ungroup |
| Ctrl+I, Ctrl+L | Show IDs, snap lines |
| Ctrl+Enter | On a handler in the inspector: its function in the script |
| Ctrl+Plus, Ctrl+Minus, Ctrl+0 | Zoom in, zoom out, fit |
| F5 | Local preview |

## License
Copyright (c) 2026 iznoguuud <iznoguuud@proton.me>

GPLv3: see the included `license.txt`, or visit gnu.org.

LfsUI Studio uses quickjs-ng (the scripts), SQLite (their databases, public domain), Scintilla and Lexilla (the script editor) and Prettier (*Format*). The others' licenses are installed beside it.

LFS's letters, which the designer draws the texts with, are used with the permission of the LFS developers.
