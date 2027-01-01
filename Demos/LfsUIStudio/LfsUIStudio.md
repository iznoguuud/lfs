# LfsUI Studio

LfsUI Studio designs in-game screens for Live for Speed: menus and HUDs made of LFS's own buttons. You draw them as LFS shows them, say what each button does, write a script (JavaScript) that brings them to life, and run it all in LFS while you edit.

A finished project runs without the studio in [LfsUI Runner](LfsUIRunner.md), which *Tools > LfsUI Runner* or its button on the tool bar starts.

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
- [Connection settings (server.ini)](#connection-settings-serverini)
- [The files](#the-files)
- [Keys](#keys)

## Quick start
1. Install [LFS](https://www.lfs.net). LfsUI Studio starts it when it is needed; to start it yourself, first add the line `/insim 29999` to `data\script\autoexec.lfs` in its folder.
2. Start LfsUI Studio and choose *New project*. You get a small working project: a Main menu, an About menu, a clock at the top of the screen (the Hud overlay), a script and a test.
3. Press F9 (*Run in LFS*) and let it start LFS.
4. Type `!menu` in LFS. The Main menu opens; try its buttons.
5. Press F12 for the screen designer and change something. LFS shows it at once.

No LFS at hand? A project's [test](#testing-a-project) runs without it (Ctrl+F9).

To see more, open the examples in the `.projects` folder: its [README.md](.projects/README.md) lists them and tells where to start. Projects of other people are in the [LfsUI Hub](#lfsui-hub).

This document, a short introduction with pictures, the other documents and the examples' readmes are also one help file, `Help.chm` in the program's folder, with contents, index and search. *Help > Overview* (F1) opens it at the introduction, *Help > Manual* at this document.

## The script
The main window edits the project's script. A new project's script has every event with a comment: keep what you need and delete the rest. [LfsJsApi.md](LfsJsApi.md) explains every event and function; *Help > JavaScript API* opens it in the help file.

What you type belongs to the project at once; Ctrl+S saves both.

### Writing
- The tool bar over the editor has what works on its text: *Test* (the test shown in place of the script), *Zoom in*, *Zoom out*, *Zoom 1:1*, *Format*, *Comment lines*, *Rename*, *Find references*, *Insert event*, *Find*, *Find next*, *Replace*, *Go to line*, *Expand all*, *Collapse all*. Most have a [key](#keys) too.
- The list at the end of that tool bar shows the function the caret is in. Open it for all functions, under the script's sections (comments such as `// ---- The race`), and choose one to go to it; Esc closes it and leaves you where you were. They are in the script's order, or, with *Tools > Options*, Editor, by name in each section. While the test is shown it has the test's.
- A right click in the editor has the editing commands and, for the line or the word clicked, *Find references*, *Rename*, *Comment lines*, *Go to line* and *Toggle breakpoint*, and what works on [lines and with several carets](#lines-carets-and-brackets).
- **Completion**: after three letters, or with Ctrl+Space, a list offers matching words. After a dot it offers the members. Beside the list you read what the chosen event or function is for, except while you type a call's parameters.
- **Parameters**: typing `(` after a function's name shows them, the current one in blue. Your own functions have them too, also one kept in a `const` inside another function.
- **Go to a definition**: Ctrl+click a name.
- **Find references** (Shift+F12) lists where the name at the caret is used, in a menu under it. Choose a line to go to it, with the name selected, or an element to see it in the designer; Esc leaves you where you were.
  - A variable or a function of your own: where it is declared and each line that means it, not another one of the same name, and the buttons that call it.
  - A screen or a value, in a call such as `show(ucid, "Shop")`: the script, the test and the screens.
  - A function of LfsUI such as `sendMessage`, or a member such as `.speed`: every line of the script and the test that has it. A member may be another object's.
  - The menu holds 40 places. With more, its last item lists all of them in the messages, where a double click goes to one.
- **Folding**: click the box beside a function. *Collapse all* and *Expand all* do every one. Rest the mouse on a folded line to see what it hides.
- **Finding your way**: the map at the right shows the whole script in small, with the lines that have an error, a warning or a match of a search in colour, the line you are on in grey and what you selected in blue. Click or drag in it to go there; the mouse over it shows the code at that place. The first lines of the function and the blocks you are in stay at the top as you scroll; click one to go to it. *Tools > Options*, Editor, turns either off. A narrow window has no map.
- **Changed lines** have an orange bar beside them, which turns green when you save and stays until you close the project. The scroll bar (at its left edge) and the map have them too, so you see where in the script you were at work. *Undo* goes back past a save.
- **Zoom**: Ctrl+wheel, Ctrl+Plus and Ctrl+Minus make the text larger or smaller, Ctrl+0 shows it at its own size again. The script and the test share the zoom; the studio starts without one. The font itself is in *Tools > Options*, Editor.
- **Find...** (Ctrl+F) and **Replace...** (Ctrl+H) mark everything they find as you type, in the script, beside the scroll bar and in the map, and tell which one of how many you are at. **Find next** (F3) and **Find previous** (Shift+F3) go on without the window; Esc in the script takes the marks away. *Regular expression* takes one as JavaScript writes it, matched within a line, and `$1` in *Replace with* is its first group.
- Select a word, with a double click for example, and its other places are marked too.
- **Go to line...** (Ctrl+G).
- **Comment lines** (Ctrl+/) makes the selected lines comments, or code again.
- **Rename...** (Shift+F6) renames what the caret is on wherever it is used: a variable or a function of the script, with the buttons that call it, or, in a call such as `show(ucid, "Shop")` or `setValue(ucid, "cash", ...)`, the screen or the value, in the screens, the script and the test. A name you put together in code (`"row" + r`) is not found.
- **Insert event...** lists the events the script does not have yet, each with what it is for, and adds the one you choose with its comment.
- **Format** (Ctrl+Alt+L) lays the script out neatly, with Prettier, the usual JavaScript formatter. Breakpoints stay with their code. Ctrl+Z takes it back, but the breakpoints are lost then.

### Lines, carets and brackets
The commands are in the editor's right click menu, under *Lines* and *Several carets*. Those on lines are for the selected lines, or for the one the caret is on.

- **Lines**: *Duplicate* (Ctrl+D), *Delete* (Ctrl+Shift+L), *Move up* and *Move down* (Ctrl+Shift+Alt+Up, Down), *Join* (Ctrl+Shift+J) makes one line of them, *Sort* sorts them, or turns them round when they are sorted. A breakpoint goes along with its line; Ctrl+Z does not bring it back to its old one.
- **Several carets**: what you type goes in at each. *Select the next place* (Alt+Shift+.) selects the word at the caret, then its next place too, and so on; *Select all places* (Alt+Shift+;) takes them all. *Caret above* and *Caret below* (Ctrl+Alt+Up, Down) add one on the next line, Ctrl+Alt+click where you click. Drag with Alt held to select a column. Esc leaves one caret.
- To rename a variable use *Rename*: it knows which places are meant.
- **Brackets and quotes** get their partner as you type them, and typing the partner goes over it. Backspace between the two takes both. With text selected they go around it. *Tools > Options*, Editor, turns this off.
- Enter behind an opening bracket indents the new line a level deeper.

### Checking and applying
- **Check** (*Project > Check*) looks at the whole project, saved or not. It is on when something changed since the last check, or since you opened the project. A syntax error in the script or the test is shown at once: its line is marked, the status bar tells what is wrong. It also finds buttons that call a function the script does not have or go to a screen there is not, `{names}` nothing gives, IDs that clash, texts too long for their button, and more. The messages list what it finds, errors in red; a double click on one goes to the line, or to the element in the designer. [All it looks at](AGENTS.md#static-checks).
- **While you type** the project is checked too, a second after you stop: lines with a problem are underlined, red for an error and orange for a warning, and the status bar counts them. The scroll bar has a mark in the same colour where each one is in the whole text. What is wrong is written at the end of the line (*Tools > Options*, Editor, turns that off), and shown when you rest the mouse on it. The messages stay as they are; press *Check* for the list. *Tools > Options*, Editor, turns this off.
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
Drag the lines between the panes, and the one over the messages, to size them. To close a pane, double click the line beside it, or drag it all the way, to either side: five dots stay at the edge, and a click there opens the pane again. The panes of the designer work the same way.

The panes at the right belong to what the editor shows: the code and the test have breakpoints and watches of their own.

- **Variables**: the function's variables, then the script's.
- **Call stack**: how the script got here. Click a function to see its line and variables.
- **Watches**: expressions worked out at each pause, such as `pings + 1`. Ins adds one, Enter changes it, Del removes it.
- **Breakpoints**: the box switches one off without losing it. F2 gives it a condition, such as `car.speed > 100`: the script stops there only when that is true.

While it is paused, the lines of the function you are in have the values of their variables at their ends, up to the line it stopped at. A line with a value that changed since the last stop has them in blue. *Tools > Options*, Debugger, turns this off.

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
- **Screen shape** (Auto, 4:3, 16:10, 16:9, 21:9): *Auto*, the shape at first, fills the designer whatever its size. To see the screen in the proportions it has in LFS choose your monitor's, as LFS stretches the screen to it. On one wider than 16:9 LFS keeps the buttons in the middle: two upright lines show how far left and right they can go.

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
- *Project > Edit values...* sets the values a project starts with. *Add the placeholders* gives every `{name}` in your screens a row. *Rename...* gives the selected value another name, in the screens, the script and the test too.
- *Project > Edit settings...* shows the settings the script marks (`// setting:`, see [LfsJsApi.md](LfsJsApi.md)) as LfsUI Runner's *Settings* does, for the script as it is in the editor. What you choose is kept beside the project, not in it, and *Run in LFS* and LfsUI Runner use it in place of the script's own value; *Defaults* takes it back. The project must have a file.
- *Project > Edit information...* says what the project is, for those you give it to: what it does, its author, version and licence, and whether it gives LFS commands or sends packets. A project that says something of itself is held to it: a command or packet it does not name there is refused, with a line in the log. One that says nothing may do all.
- The script changes them while the project runs.

## Running in LFS
1. With the script shown, press F9 (*Run > Run in LFS*). The studio connects to the LFS on this computer. When LFS is not running the studio asks, starts it with InSim open and connects as soon as it is ready.
2. An LFS you start yourself must have InSim open: the line `/insim 29999` in its `data\script\autoexec.lfs`, or `/insim=29999` on its command line. The studio finds the port there; one typed in LFS it does not find, unless you set address and port in *Tools > Edit server list*.
3. The screens shown at start appear. While the designer is shown, the screen you edit is shown in LFS too, with every change you make.
4. *Run in LFS* is off while the project runs. *Run > Stop* (Ctrl+F2) ends the run and disconnects from LFS; the next run starts the script fresh.
5. What the project draws over LFS you move and size with the mouse: type `/i run move` in LFS, as in [LfsUI Runner](LfsUIRunner.md#commands-in-lfs). `/i run units mph` has your speeds in miles. The runner's other `/i run` commands, its menu of the [settings](LfsUIRunner.md#settings-from-inside-lfs) too, are not there in the studio: it runs one project.
6. To look at a run again afterwards, run the project in LfsUI Runner with *Run > Record* on: [LfsUI Player](LfsUIPlayer.md) (*Tools > LfsUI Player*, or its button on the tool bar) shows any moment of it, with the screens a driver had and what the script logged. The studio itself [records](LfsUIRunner.md#recordings) nothing.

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
- [AGENTS.md](AGENTS.md), section 8, explains how to write one.

## AI assistant
*Tools > AI assistant* opens an AI coding assistant on your project: Claude Code, Codex, Antigravity, GitHub Copilot or OpenCode, which you install. Say what you want, and it changes the project, tests it, looks at the screens and tries it in LFS, while you watch in the studio. For a new project there is *File > New project with AI*.

While it is connected the project is read only for you. A click on the bar at the top takes it over.

[The AI assistant](assistant.md) tells how to begin, what it can do in LFS, what asks you first, and how to have a module of GIS Hub or a script of LFSLapper converted.

## Options
*Tools > Options...*

| Page | Sets |
|---|---|
| General | How many recent projects are kept, how the start page looks (a dark stripe at the left, a band across the top, or a light page), whether the last project opens at start, and whether the studio and LfsUI Runner look for updates |
| Editor | The font, when the completion list opens, the right margin (also the width *Format* wraps at), whether the project is checked while you edit, whether the list of functions over the editor is sorted by name, and what the editor shows or does by itself: a problem's message at the end of its line, the partners of brackets and quotes, the first lines of the blocks at the top, the map |
| Formatter | How *Format* lays out the script: indent, quotes, semicolons and more |
| Debugger | *Pause on errors*, and the values at the ends of the lines while paused |
| AI assistant | Which assistant the *Tools* menu starts, its *Auto mode* and its command line ([Choosing the assistant](assistant.md#choosing-the-assistant)) |

## Theme
*Theme* on the title bar has the themes of the windows, each with its colours, in LfsUI Studio, LfsUI Runner and LfsUI Player: one choice for all three. A new one comes with the next start. The program asks: *Restart* starts it again at once, the studio with the project that is open; *Later* keeps the choice for the next start. A click on the theme in use takes that back.

- **System** has Windows' own colours and square corners.
- **Light themes**: *Light*, *Cool Breeze*, *Icy Mint*, *Sunny Day*, *Mango Paradise*, *Silky Pink* and *Bubblegum*.
- **Dark themes**: *Dark*, *Cool Slate*, *Juicy Plum*, *Moonlight Glow*, *Mystical Forest* and *Spicy Red*.
- These are Visual Studio's, the script editor's colours too. With them, in Windows 11, the menus are in the title bar, the project's name beside them, and a dialog has its caption in large letters in the title bar's place.
- **Tinted panes**: the panes, dialogs and menus have a tint of the window's colour. Without it they are white, list headers and tabs too, in a dark theme as well, whose window alone is dark then. It is switched on when you choose a dark theme after a light one, and back to what it was with a light one. *System* and *Light* stay as they are. It comes with the next start too.
- **Themed message boxes**: message boxes in the theme's colours, else in Windows' own. It works at once, and each program has a choice of its own. *System* always has Windows'.

### Your own theme
A theme is a small text file of two colours in a folder `Themes` beside the program. The file's name is the theme's: `Themes\Deep Ocean.ini` is *Deep Ocean*.

```ini
; the window, and what is chosen or has the focus
Ground=#06363F
Accent=#5FD3C6
```

1. Make the folder `Themes` where `LfsUIStudio.exe` is, and the file in it with a text editor.
2. Start the studio again and choose the theme in *Theme* on its title bar. LfsUI Runner and LfsUI Player have it too.

- **Light or dark** goes by `Ground`: a dark one makes a dark theme, with light texts.
- **`Pane` and `Menu`** are two more colours you can give: that of the script, the lists and the fields, and that of the menus. Without them they are made from `Ground`. They have to be dark with a dark `Ground`, light with a light one.
- **A mistake in a file** leaves its theme out. The messages of the studio tell the line as it starts.
- **A file with the name of a theme there is**, such as `Dark.ini`, takes that one's place. *System* cannot be changed.

## LfsUI Hub
*File > LfsUI Hub* shows the projects people share, the examples too, from [its place on GitHub](https://github.com/iznoguuud/lfsui-hub). Search in their names, descriptions and authors, or choose a group. A click on a heading sorts by it, a second one the other way round. *Created* is the day a project came into the hub, *Updated* that of the version listed; *Needs LfsUI* is the version of LfsUI it needs at least: with an older one update LfsUI first (*Help > Check for updates*). Below the list is what the project selected does and may do.

- *Install* puts it into the folder new projects are saved in ([The files](#the-files)), with its readme. Before one that gives LFS commands, sends packets or asks for a web address you are asked.
- *Update* is there when the hub has a newer version than you. LfsUI Runner and its console [tell of it in their log](LfsUIRunnerCon.md#a-newer-version), for the projects in their list. Your settings and data stay. A project you changed is kept beside it as `<project> (changed).lfsproj`.
- *Open* opens the one you have. *Its page* shows its readme on GitHub.
- A project of your own with the same name is never replaced: rename it to install the other.

**Sharing your project**: *File > Share in LfsUI Hub* looks for errors, then opens the project's folder and a page of GitHub. Drag the `.lfsproj` and its readme, `<name>.md` beside it, onto the page and propose the change. You need a GitHub account, *Project > Edit information* filled in, and a test. A new project is looked at before others get it; [how to share a project](https://github.com/iznoguuud/lfsui-hub#sharing-a-project) tells the rest.

## Updates
Once a day, as it starts, LfsUI Studio asks GitHub for its latest release, and offers a newer one. LfsUI Runner does the same: one setup installs all of them. Whoever of them asks first does it for that day. LfsUI Runner Console only [tells a newer one in its log](LfsUIRunnerCon.md#a-newer-version). The box in Options is for all three, and for the runners' look for newer versions of their projects. *Help > Check for updates* looks at any time.

- *Update* downloads its setup, and starts it only when it is, bit for bit, the file GitHub has. The studio then closes, asking about changes not saved, and the setup starts. When you keep the studio open instead, the setup starts as you close it.
- *What's new* shows the release's page. *Later* leaves it for another day.
- LfsUI Runner has to be closed for the setup too.
- *Tools > Options*, General, turns the daily look off.

## Connection settings (server.ini)
Without changes, LfsUI Studio and LfsUI Runner connect to the LFS running on this computer. `server.ini` beside the programs names the servers they can connect to, a section `[Server <name>]` for each, with all its settings. [Its keys](LfsUIRunner.md#connection-settings-serverini).

- *Server* on the tool bar, beside *Save*, chooses the server: a click opens the list of them, and the mouse over it tells which one it is. It is off while a project or a test runs.
- *Edit server list*, at the end of that list and in the *Tools* menu, adds, renames, moves and removes servers and changes their settings: where LFS is, its admin password, how often car positions come, and *Host mode*, with which every player of a server that LFS hosts sees the project's screens, not only you. With [*Watch only*](LfsUIRunner.md#watch-only) nothing a project does reaches LFS, in *Run in LFS* too: the messages tell what was not sent. It is [the same window as LfsUI Runner's](LfsUIRunner.md#the-window-of-the-servers). A server with another name starts with an empty list of projects in LfsUI Runner and new data for each project: those of the old name stay on the disk. LfsUI Studio and LfsUI Runner each keep their own choice.
- A project keeps its data for each server apart, [in both programs the same](LfsUIRunner.md#several-servers).
- `LfsUIStudio.exe [project] [insim=<file>]` opens the project, and uses [another file](LfsUIRunner.md#another-file) in the place of `server.ini`; so does LfsUI Runner when you start it from the *Tools* menu.
- An upgrade keeps your file.

## The files
| File | Holds |
|---|---|
| `.lfsproj` | A project: its screens, values, script and test, and the breakpoints and watches of both |
| `.lfsui` | One screen's layout, to share between projects: *Import screens...* and *Save as layout...* |
| `<project>.data` | A folder with one for each [server](#connection-settings-serverini), in it what the script saves (accounts, records, its database), in `settings.ini` the project's settings that were changed, and in `drawings.ini` where you moved its drawings (`/i run move` in LFS). Keep it with the project |
| `lfsui.ini` beside the program | What LfsUI Studio, LfsUI Runner, its console and LfsUI Player share: the theme (`Theme`, its name) and the tinted panes of the light themes and of the dark ones (`TintedPanes`, `TintedPanesDark`), chosen in *Theme* on the title bar, whether newer versions are looked for (`CheckForUpdates`), chosen in *Tools > Options*, and the folder of the recordings (`Recordings`), chosen in LfsUI Runner's *Tools > Options* |
| `Themes\` beside the program | [Your own themes](#your-own-theme), a file for each |
| `players.ini` beside the program | Your LFS user name, for single player, and which players have [speeds in miles](LfsUIRunner.md#commands-in-lfs) |

- **Backup**: each save keeps the file there was as `<project>.lfsproj.bak`, the last one only.
- **Recovery**: changes you have not saved are kept aside every few seconds. If LfsUI Studio or the computer stops without warning, the next start offers them: *Recover* opens the project with them, not saved yet; *Later* asks again next time.
- **Changed by another program**: when the open project's file was changed elsewhere, by another editor or an AI agent, the studio asks when you come back to it: read it again, or keep the one here. What an assistant changes that you started from the studio is shown without asking, unless you have changes that are not saved. Saving asks too before it writes over such a file.
- *Open* and *Save* begin in the folder `.projects` beside LfsUI Studio, where the example projects are, or, with a project open that has a file, in its folder. Where you cannot write in `.projects` it is `LfsUI Projects` in your Documents.
- An upgrade brings the example projects as they are in the new version, also in place of one the [hub](#lfsui-hub) updated. One you changed is kept beside it as `<project> (changed).lfsproj`; removing LfsUI Studio keeps it too, and your own projects.
- *File > Reopen*, the arrow beside *Open* on the tool bar and the start page list your recent projects. The start page, shown while no project is open, tells when each was changed. It has some of the example projects too, and a link to [all of them](.projects/README.md).
- A project dropped on the window, or double clicked in the Explorer, opens; a layout becomes a new project with that screen.
- Layouts made when LfsUI Studio was still called UI Builder can be imported as they are.

To have an AI assistant write a project, see [The AI assistant](assistant.md); to write one by hand, [AGENTS.md](AGENTS.md).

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
| Ctrl+F, F3, Shift+F3, Ctrl+H | Find, find next, find previous, replace |
| Ctrl+G | Go to a line |
| Ctrl+/ | Comment lines, or code again |
| Ctrl+D, Ctrl+Shift+L | Duplicate, delete the lines |
| Ctrl+Shift+Alt+Up, Ctrl+Shift+Alt+Down | Move the lines up, down |
| Ctrl+Shift+J | Join the lines |
| Alt+Shift+., Alt+Shift+; | Select the next place of the word too, all places |
| Ctrl+Alt+Up, Ctrl+Alt+Down, Ctrl+Alt+click | One more caret above, below, where you click |
| Shift+F6 | Rename |
| Shift+F12 | Find references |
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
