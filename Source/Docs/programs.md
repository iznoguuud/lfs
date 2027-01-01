# The programs

LfsUI Studio, LfsUI Runner, its console and LfsUI Player. How their windows get their looks is in [Themes](themes.md). Part of the [documentation](../DOCUMENTATION.md).

- [LfsUI Studio](#lfsui-studio)
  - [Main window](#main-window)
  - [The project's file](#the-projects-file)
  - [The screen designer](#the-screen-designer)
  - [Side windows](#side-windows-tfrmside)
  - [AI assistant](#ai-assistant-lfsuistudio_assistant)
  - [The assistant's tools](#the-assistants-tools-lfsuistudio_tools)
  - [Without LFS](#without-lfs)
  - [Debugging](#debugging)
  - [Settings](#settings)
  - [The hub](#the-hub-lfsuihub)
  - [The boxes](#the-boxes-lfsui_common)
- [LfsUI Runner](#lfsui-runner)
  - [The servers' button and window](#the-servers-button-and-window)
  - [The window](#the-window)
  - [The console program](#the-console-program)
  - [LfsUI Player](#lfsui-player)

## LfsUI Studio

In `Demos\LfsUIStudio`. Its form files link the components of this repository; the studio adds windows, files and settings.

| Unit | Holds |
|---|---|
| `LfsUIStudio_frmMain` | The main window: script editor, debug panes, messages, files, the run; `TfrmPart`, the base of the designer and the side windows, and `TfrmSide`, of the side windows |
| `LfsUIStudio_frmDesigner` | The screen designer, a form inside the main window |
| `LfsUIStudio_frmRaceMap` | The race map, on the race the script asks |
| `LfsUIStudio_frmFind` | *Find* and *Replace*, one side window for both, on the editor shown |
| `LfsUIStudio_frmValues`, `LfsUIStudio_frmOptions`, `LfsUIStudio_frmAlign`, `LfsUIStudio_frmAbout` | The Values, Options, Align and About dialogs. About is LfsUI Runner's and LfsUI Player's too: each `.dpr` creates it. `FormCreate` fills the places `{program}`, `{version}` and `{copyright}` in its captions (the last two from the version resource) |
| `LfsUIStudio_StartPage` | The page shown without a project, in three looks; their logos are `LfsUIStudioStripe.bmp`, `LfsUIStudioBand.bmp` and `LfsUIStudioLight.bmp`, resources (`LfsUIStudioStart.rc`, by `build.ps1`) |
| `LfsUIStudio_Events` | `ChooseEvent`: the dialog of *Insert event* |
| `LfsUIStudio_Assistant` | *AI assistant*: the assistants known, those installed, the one chosen started on the project |
| `LfsUIStudio_Tools` | The studio's functions as tools of an AI assistant: an MCP server on a named pipe, and the bridge to it |
| `LfsUIStudio_Recovery` | `TRecovery`: the changes not saved, kept for a studio that ends without a word |
| `LfsUIStudio_Update` | `TUpdater`, of the studio and LfsUI Runner's window: a newer release (`TLfsUIRelease`) is offered, once a day or by the menu, its setup downloaded into `%TEMP%` (its size and SHA-256 checked, `SetupHash`), and started as the main window is freed |
| `LfsUIHub` | `TLfsUIHub`, without a window: the list of the LfsUI Hub (`list.json` of its repository) read and compared with the projects of a folder, a project's files taken, checked and written ([below](#the-hub-lfsuihub)) |
| `LfsUIStudio_frmHub` | The hub's window, one form for the studio and LfsUI Runner (`ShowHub`), and a project handed in (`HandInProject`), which opens GitHub's page for it |
| `LfsUIRelease` | `TLfsUIRelease`: GitHub's latest release and the program's version (`OwnVersion`). `SettingsFile`: a program's `.ini` beside it. `SharedSetting`: one all programs use, in `lfsui.ini` (`RecordingsFolder`). `GroupFileOf`: a runner's first group on a server. `NewProjectFolder`: for new projects and the hub's. `NewerVersion`, `GitHubProblem`, `Sha256`: for the hub and the updates |
| `LfsUIAlert` | `TLfsUIAlerts`: a run's errors told at the server's `AlertAddress`, a Discord webhook or an address that takes a text (`LfsUIAlertBody`). The first 5 s after it happened, then one message a minute at most, a text again after an hour or `Forget`; without an answer it is tried again. `TdmMain.RunLog` gives it the lines, for the window and the console; the servers' window has *Try* |
| `LfsUIStudio_frmInsimEdit` | The servers of `server.ini`, for the studio and LfsUI Runner: `TServerMenu`, the tool bar's button that chooses one, and the window that edits them (`EditServers`) |
| `LfsUI_Common` | What the windows of the studio, the runner and the player share: captions, `OpenLink`, `StartProgram`, questions (`Ask`, `MayDrop`), a list view's rows (`SetRow`, `MakeRowsMovable`), a menu of names (`FillMenu`), the recent files and their menus (`TRecentFiles`), a window's kept layout (`TWindowLayout`), the help file at a page or section (`OpenHelp`) |
| `LfsUIStudio_Navigator` | The list of sections and functions on the script's tool bar: a `TComboBox` of its own class, by the unit's place after `StdCtrls` in the form's `uses` |
| `ThemeUi` | The themes of the windows: *System*, those of Visual Studio 2026, light and dark, and the user's own; named in the `.dpr` of the studio, LfsUI Runner and LfsUI Player ([The themes](themes.md#the-themes-themeui)) |

### Main window
- Every command is an action; `ActionList1Update` decides them all.
- *Tools > LfsUI Runner* and *LfsUI Player*, on the tool bar too (`actProgramExecute`), start the program beside the studio, the runner with the studio's `insim=`.
- Without a project the start page replaces the editor: the logo, the actions, the recent projects with the date of their files, examples (`MakeStartPage` names them; only those that are there) and links to the help.
- It has three looks (`TStartPage.Look`, chosen in Options): `slStripe`, a dark stripe at the left with the actions as buttons, the rest centred beside it; `slBand`, a dark band across the top with the actions as cards over its edge; `slLight`, the same without a dark part.
- `ArrangeStripe` and `ArrangeCards` place the items, the latter by the measures of the look (`CardLooks`); the rest is shared.
- Its sizes are for 96 dpi and go through `Px`, by the DPI of the page's window (`ThemeUi_DpiOf`), not the form's: with Delphi 7's own VCL the form and its image list stay as they are on another monitor. `WM_DPICHANGED_AFTERPARENT` arranges it anew.
- `DrawScaled` (GDI+) makes the logos, bitmaps of twice the size (`LogoScale`), and the actions' images as large as that DPI wants; an image list that has the size already is drawn as it is.
- `PaintGround` calculates the dark part's shades for its size at 96 dpi (`Grounds`) and stretches them; the logo is blended over them. A low window has fewer examples or none, the stripe then no title; a narrow one has no images on the cards. A file on another computer has no date: one that is off would hold the page up.
- The project's test has an editor of its own, `edTest`, in the script editor's place. `actViewTest` switches by `ShowTest`, `FTestShown` holds which it is. `Editor` is the one shown: Find, Format, the zoom, the breakpoints and the watches go to it (`ShowTest` takes the zoom along).
- `ToolBar2` over the two editors has the commands on their text, which are not in the main menu: their keys are the actions'. `pmEditor`, the editors' popup menu, has those for the caret's line or word; Scintilla moves the caret to a right click outside the selection.
- `cbNavigator` lists the `// ---- Name` comments and `GetDeclarations`' functions of its `Editor` (`ListNow`, `ListSoon` after a change), follows `OnCaretChange` and goes by `GotoLine(Line, true)`. `ToolBar2` has `Wrapable` off: as it wraps, the VCL puts a control before the buttons.
- A `TCode` holds what belongs to the script or to the test: its editor, text, breakpoints and watches, debugger. `FCodes` has the two, `Shown` is the one shown, `CodeOf` an editor's. While one is debugged the other cannot be shown (`MayShow`), so the editor shown is always the one that can be paused. *Run test* leaves what is shown, also when something does not compile (`Show` of `Compiles`).
- A script message's line brings its editor; an error that ended a test (`TestError`) brings the test.
- Before a project is closed the script is checked. With errors: discard the changes, ignore, or continue editing. Then comes the question to save.
- The messages (`lbMessages`) are a [`TLfsLogView`](running.md#a-log-shown-tlfslogview) without a limit.
- Its popup menu copies a message and clears the list; LfsUI Runner's log has the same. In LfsUI Studio a double click on an error goes to the line it names (`lbMessagesDblClick`): in the test for its own code (`LfsUITestEndsCheck`, or it does not compile), else in the script.

- *Check* (`actCheck`) compiles the script and the test (`CheckText`) and logs each finding of the linter with its number as the line's `Tag` (`LineTags`); `GotoFinding` goes to its line, or to its screen and element. It is on when the project's content (`CheckedContent`) is another than at the last check or as it was opened.

- After a change `FCheckTimer` (1 s without another) has the linter look too (`CheckTimer`, `Lint`): marks in both editors and `FProblems` for the status bar, nothing in the messages and no change to *Check*. It costs 15 to 60 ms. Not in a test nor in a drag.
- Renaming goes through `RenameUses`: the elements, and the strings of `ScreenCalls` and `ValueCalls` in the script and the test. A screen's in the inspector is asked about by a posted message (`WMRenamed`), a value's comes from the Values dialog.
- *Find references* (`actReferencesExecute`) takes what *Rename* would (`RenameTarget`), else the word at the caret, and fills `pmPlaces`, a menu under the caret, with `FPlaces` (`TPlace`, a `TLfsUIFinding` with the name's range). `GotoPlace` goes there by `GotoFinding`. Past `PlacesInMenu` the menu has an item that hands them to the messages (`actListPlaces`).
- *Find* and *Replace* are one window (`frmFind`), a `TfrmSide`; it searches the editor shown (`Editor`), and F3 goes on without it.

### The project's file
- `Save` keeps the file before it as `.bak`. `NoteDisk` keeps the bytes read or written, `ChangedOnDisk` compares them: at the program's activation (`WMCheckDisk`, posted, not over a dialog or in a test) and before a save.
- A change starts `FRecoveryTimer` (10 s), which has `TRecovery` keep a copy of the project and its file's name in `%LOCALAPPDATA%\LfsUI Studio\Recovery`. Saving, closing or giving up the changes removes it.
- Each studio holds a mutex named after its copy, so a copy without one is lost: `RecoverLost` offers those at start, once the window is there.

### The screen designer
- A handler's drop-down has the script's functions first (`GetHandlers`: no events, those ending in `Click` or `Typed` ahead). Its double click goes to the function, or makes it (`InspectorHandler`, `OpenHandler`).
- `TfrmDesigner` is a borderless form whose parent is the main form's `pnlViews`. `ShowDesigner` shows it or `pnlScript` (the editors and the debug panes); F12, `actDesigner`, switches. The messages stay.
- It has a tool bar of its own and two popup menus, nothing in the main menu. `UpdateMessage` puts its `Status` into the main status bar, in the script message's place.
- Its keys go through `TfrmMain.IsShortCut`: a control's keys go to the top form, not to a form inside it. They count only with the focus in the designer, so Del in the messages deletes no element. For the same reason it has no `ActiveControl`.
- An action on the script or the test (`OfScript`) brings the editor back before it is executed (`ActionList1Execute`). So do a pause (`DebuggerPause`) and `GotoCodeLine`. *Run in LFS*, *Run test* and *Stop* do not. The main editing actions (`IsEditCommand`: *Undo* to *Select all*) execute the designer's while it is shown (`DesignersOwn`).
- While the project runs in LFS, the edited screen is shown there only while the designer is (`ShowEdited`); an `AutoShow` screen always is.

### Side windows (`TfrmSide`)
- Owned by the main form, hidden by their close box and without a project.
- The race map comes back with a project when it was open.

### AI assistant (`LfsUIStudio_Assistant`)
- `Assistants` is the table of those known: name, program, and the command line, which gives it the studio's tools. `{start}` in it is a new session with the instruction (`Start`) or the last one (`Continue`). A new one is an entry there.
- `{mode}` in it is one of the entry's `Modes`: asking its user first, or not (*Auto mode* in Options, `AssistantAuto`, off by default). An entry without them has no choice of modes: `HasAutoMode` is false and the box is off.
- Codex has none, as it never asks. Nor has Copilot: its *assisted* mode is no option of an interactive start.
- Claude Code and Antigravity have a review of their own in auto mode. OpenCode has none: its `--auto` approves all that `OPENCODE_PERMISSION` would ask about.
- Every assistant works with the studio's tools: its command line gives them (`{tools}`, `{pipe}`), and its rules allow them. How it is to use them is in `AGENTS.md` and in their own descriptions.
- When it may use the console runner is in `AGENTS.md` alone. There is no mode with that one.
- An assistant started by hand in the program's folder has no tools of the studio. It finds `AGENTS.md` by its name. Codex loads only its first 32 KB: what matters most is at its top.
- `FindAssistants` looks for their programs (`.exe`, `.cmd`, `.bat`) beside the studio, in `PATH` and in the folders of the usual installers. VS Code's `copilot-shim` folder is left out: its `copilot` is there without Copilot.
- `ChosenAssistant` gives the one chosen in Options, else the first one installed; `AssistantCommand` its command line. Another one than the one chosen is started only after a question, and is the choice from then on.
- `MissingProgram` looks for an own command's program in the same folders: not found, the studio asks before it closes a project or starts it. A line of several commands is not looked at.
- *AI assistant* continues the folder's last session when that is on this project (`IsLastSession`): `FSessions` has the project of each session, which `NoteSession` writes as the assistant starts and as it opens another.
- *New project with AI* (`actNewWithAssistant`, which closes the project first) never does. Without a session to continue some end with an error, others begin without the instruction.
- A session continued, or begun in the assistant's window (`/new`), gets no instruction. So the server tells every session the rules (`TStudioTools.Rules`, `GuidePrompt` of the instruction): where the guide is, to be read whole. At its top is that the API is too. They come as it connects (`initialize`) and with each answer to `project`.
- `StartAssistant` fills in the placeholders and starts `cmd.exe /s /k` in the project's folder, in a new console. `cmd.exe` runs npm's `.cmd` files too, and stays open so that an error can be read.
- For *New project with AI* it starts in `NewProjectFolder`, with an instruction to make one. *AI assistant* is off without a project. The dialogs *Open* and *Save* begin there too when the project has no file (`DialogFile`): `.projects`, or `Documents\LfsUI Projects` where that cannot be written to.
- The new process has the program's folder first in its `PATH`, where the bridge `LfsUIStudio.exe` is found. `NoDefaultCurrentDirectoryInExePath` keeps `cmd.exe` from running a program out of the project's folder.
- `EndWithStudio` puts the process into a job that Windows closes with the studio, a crash of it too (`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`): the assistant and all it started end then. It is made suspended, so that it starts nothing before.
- One at a time: `StartAssistant` ends the one before (`EndAssistant` closes its job). `AssistantRuns` looks for a program in its console besides `conhost.exe`, as the window stays when the assistant has ended. *AI assistant* then shows it (`ShowAssistant`) when it is on the project open; else, and for *New project with AI*, it asks.
- In Claude Code's command line the instruction, or `--continue`, comes first: `--add-dir` and `--allowedTools` take any number of values and would take it too.
- Codex is started with `--ask-for-approval never`: with `on-request` it ran a command outside its sandbox. OpenCode takes a whole git repository for the project's folder, so `OPENCODE_PERMISSION` makes it ask.
- Antigravity has no option for an MCP server. So its command line enters it with `mcp add` when the user's settings have none (`findstr`), its pipe the variable `LFSUI_PIPE`, which `ToolsBridge` reads itself when it comes unfilled.
- Antigravity gets its rules by `--settings`, for the session only: its sandbox, *request review*, `mcp(lfsui/*)` allowed. An empty `agentMode` is the mode that asks (`default` is refused); without the key it would be auto. `--no-server`, or a server it shares would outlive the studio.
- Codex refuses `--add-dir` for a session continued: it gets the program's folder as the setting `sandbox_workspace_write.writable_roots`.
- What the assistant changes without telling the studio is noticed as any other program's change (`WMCheckDisk`), but read without a question while the project here is not modified.

### The assistant's tools (`LfsUIStudio_Tools`)
- `TStudioTools` is made for a project when an assistant is started on it, one for all of the project's. `Open`, for an assistant with the studio's tools, makes a named pipe that refuses other computers, and a settings file in `%TEMP%` (`ConfigFile`), deleted as the studio closes (a killed one leaves it).
- The assistant starts `LfsUIStudio.exe mcp=<pipe>`. `ToolsBridge`, first in the `.dpr`, then passes lines between standard input / output and the pipe, without a window. Every line has a line for answer, empty for a notification.
- `Protocol`, a script in an engine of its own, answers JSON-RPC and has the list of the tools with their descriptions.
- The pipe's threads post each request to the main thread. `TfrmMain.AssistantTool` does the work with the commands' own code; an exception is the tool's error. It is called in the message loop of a dialog or a test too, so it looks what goes on first.
- `ProjectFile` is the project the tools are for. Started without one it is the first that is open, by `open_project` or by the user; `open_project` changes it.
- `show_screen` (`TfrmMain.ToolScreen`) draws the buttons of a screen, the project's values in their texts, and what the script draws while it runs, with `LfsUIScreenPicture`. With `picture` it is the file of the test's `savePicture`. `TStudioTools.GivePicture` puts it into the answer.
- `reload_project` and `open_project` read the file apart first: one that cannot be read would leave the studio without a project. `reload_project` answers with the error of a script or test that does not compile.
- While an assistant is connected (`OnConnection`) the project is read only for the user (`TfrmMain.SetHolder`: the editors' `ReadOnly`, the project's `ReadOnly` for its views, the bar `pnlAssistant`, `ChangesProject` for the commands). `TakeOver` asks the user and makes it theirs: for a click on the bar, and before they open, make or close a project (`MayLeave`).
- Without a project the bar is there too, for an assistant that makes one. The first project opened is the assistant's, unless the user has taken over.
- `GiveToAssistant` makes it so when it connects, its project is opened or it calls, unless the user has taken it over (`TakenOver`, until `resume_work` or a new connection). `Notice` tells the assistant with its next answer. Taken over it opens no project until `resume_work`, which works with another project open too.
- `run_in_lfs` (`ToolRunInLfs`) chooses its `server` for the run alone: `FUsersServer` keeps the user's, which `AfterRun` sets again once the run has ended, also when that failed.
- Without `keep_data` its run is on a copy of the data (`TLfsUIProjectRun.CopyDataTo`, in a folder of `%TEMP%`: `FRunData`), which `AfterRun` deletes.
- `AskForLfs` asks the user for it and for `type_in_lfs`, once for each project and server, and for the data itself, while the assistant is connected (`TStudioTools.Allowed`). What is kept is the project's file and the server as the user was told of it (`ServerText`: name, address, host mode): one changed in `server.ini` is asked about again. Starting LFS is asked about each time.
- An LFS started for the assistant comes to the front and catches the mouse. `KeepLfsBehind` gives the front back to the window that had it, for 20 s, three times at most, or until the user goes to LFS (Alt+Tab, a click into it or on the task bar).
- `close_lfs` closes only an LFS that `run_in_lfs` started: its window is in `Allowed` (`MayCloseLfs`), which is emptied as the user takes over or the assistant is gone.
- `ToolUse` has the tools for the run, each behind `AskForLfs`. `type_in_lfs` is `TypeLine` of the runner with `ProjectsOnly`: no command of LFS's own, no chat.
- `click_button` and `type_in_button` are the runner's `Click` and `TypeIn`: the project gets the `IS_BTC` or `IS_BTT` LFS would send (`LfsButtonClick`, `LfsButtonTyped`, the emulator's too), LFS nothing.
- `show_screen` with `running` draws the buttons of the run's session 0. `screenshot_lfs` is `LfsUIWindowPicture`: the window as `LfsCopyWindow` copies it (for the letters too), the script's drawings over it, as those are a window of their own.
- A new tool: a line in `Protocol`, a branch in `AssistantTool`, the list in `AGENTS.md`.

### Without LFS
- *Run test* is `TLfsUIProjectTester.Run` (`LfsUIProjectTester1`, on `LfsGameEmulator1`). `LfsUIProjectRunner1` runs `LfsUIProject1` alone, in LFS and in a test. Its run is there from the start (`ReadProjects`, `ProjectRun`), so the script's debugger stays the same. Its `OnChange` updates the actions: the program is not idle in a test.
- While a test runs what would change the project is off, saving too (`settings` may have changed the script), and what asks to save the project stops the test instead. Closing the window stops it too, then closes (`FCloseAsked`), with the question to save.

### Debugging
LfsUI Studio debugs a project's script in LFS, or its test, one at a time. *Run test* and LfsUI Runner run without the debugger.

- The panes: Variables, Call stack, Watches and Breakpoints, of the editor shown. `UpdateStatus` disables them in *Run test*. Keys: F9 continue or run, F8 over, F7 into, Shift+F8 out, Ctrl+F2 stop, F5 a breakpoint.
- *Run in LFS*, *Debug test*, *Run test* and *Apply* compile the script first (`Compiles`, the test's code too): with an error nothing starts and its line is shown, but for *Run test*, which only marks it. An error in a run marks its line (`ErrorLine`), with *Pause on errors* or without, until the next run or an edit.
- `Connect` starts LFS first when it does not run (`StartLfs`): the user is asked, for an assistant in the question of `run_in_lfs`. A box with *Cancel* (`WaitUntil`) stays until LFS has its port open.
- F9 is one action, `actRun`: *Run in LFS* or *Debug test* by the editor shown, off while that runs, and *Continue* (caption and image too) while it is paused. Delphi gives a key to the first action that has it, enabled or not.
- *Stop* (`actStop`) disconnects the run in LFS, its script paused or not. In a test it ends the test (`TLfsUIProjectTester.Stop`); *Run test* and *Check* are off, *Pause* is on when it is debugged.
- The lists are a `TListView` declared in the form's unit whose `CN_KEYDOWN` gives a key to `OnKeyDown` first. Otherwise Del, Ins and Enter would be the main form's shortcuts.
- Breakpoints are the editor's markers. `KeepBreakpoints` puts them into the project's marks at each change of them or of the text, `SendBreakpoints` gives those that are on to the debugger, `LoadBreakpoints` sets them from the marks. While the project is read only a click in the margin is taken back by it.

### Settings
| File and section | Holds |
|---|---|
| `LfsUIStudio.ini` `[frmMain]` | The window, the panes, the editor's font, `CompletionChars`, `RightMargin`, `NavigatorByName`, `PauseOnErrors`, `OpenLastProject`, `StartPage` (0 the stripe, 1 the band, 2 the light page), `RecentProjects`, `Assistant`, `AssistantCommand`, `AssistantAuto` |
| `LfsUIStudio.ini` `[Assistants]` | Where an assistant has a session: its name and the folder, the latest first (`FSessions`) |
| `LfsUIStudio.ini` `[Format]` | The formatter's options, by Prettier's names |
| `LfsUIStudio.ini` `[frmDesigner]` | The designer's panes, view options and screen shape |
| `LfsUIRunner.ini`, `LfsUIRunnerCon.ini` `[Log]` | `Debug`, `Console`: what the log has; `Record`: the window's *Record*, never written by the console |
| The three programs' `.ini`, the section of the window | `ThemedMessageBoxes`: without a choice 0 in the studio, 1 in LfsUI Runner and LfsUI Player |
| `LfsUIPlayer.ini` `[frmPlayer]`, `[Rows]`, `[Moments]`, `[MRU]` | The player's window and panes, the timeline's rows, which kinds of moments are shown (both by `LfsMomentNames`; one that is missing as in the form), the recent recordings |
| `lfsui.ini` `[LfsUI]` | What all the programs share (`SharedSetting`): `Theme` (its name), `TintedPanes`, `TintedPanesDark`, `CheckForUpdates`, `UpdatesChecked` (the day GitHub answered last), `Recordings` (the folder of the recordings, empty: `.recordings`), set in LfsUI Runner, read by the runners and the player as they start |
| `server.ini` | The servers and their connection. Their window writes only the keys that changed; the server chosen is in `LfsUIStudio.ini`, for each file of `insim=` its own (`KeptServerKey`) |

Every window's bounds, state and panes go through `TWindowLayout` (`LfsUI_Common`), in the section of the form's name: read while the form is hidden, written as it closes. A pane is a [`TLfsSplitPanel`](panes.md), kept by its `PaneSize` (the size its user gave it, also when the window is too small for it now). `Closed` names the closed panes, those without a key too.

- `Dpi` is the form's DPI as it was closed: sizes are read for the one it has now (`KeptSize`), so a VCL that scales the form for its monitor does not make it larger at each start.
- `Monitor` is the monitor's own ID (`ReadMonitor`), `MonitorArea` where it was. The window opens on that monitor, maximized too: at its new place when the monitors were moved, on the nearest one when it is gone. Where that or the DPI differs, all of it is brought into view (`FitIn`).
- A window put to an edge of another monitor, or maximized there, has its normal bounds where it was before: they are kept as on the monitor it is on (`WritePlacement`).

### The hub (`LfsUIHub`)
- A project's files are taken at the commit the list names, only from the author's repositories on `raw.githubusercontent.com`, and written only when their hash is the list's. A hash is of the text with LF: git gives LF, the project is written with CRLF.
- The list has the hashes of the earlier versions too (`was`). A file here that is none of them was changed by its user: it is renamed to `<name> (changed)`, and no record is kept beside the projects.
- A project here is the hub's when its author is, or, when it says nothing of itself, when the hub had it so. Any other of that name stays (`hsOther`).
- A file is given the program's own date, as the setup takes one written after it for one its user changed.
- `Look` and `Take` end by `Done`, which `WaitUntil` asks, and `OnAnswer`; `Problem` tells what went wrong.
- A project here is compared when its `State` is asked for first: only its `<about>` is read (`TLfsUIProject.ReadAbout`).

### The boxes (`LfsUI_Common`)
- `Ask` shows Windows' message box, by `MessageDlg`. That names no buttons: with `Captions` the same box comes by `TaskDialogIndirect` (`ShowBox`), centred over its owner (`LfsCenterWindow`) as the VCL does it.
- The file dialogs open there too, by `LfsExecute`, the folder dialog by `LfsCenterDialog`: a hook moves the dialog as it is about to be shown (`WM_SHOWWINDOW`), as Windows gives it its size only just before.
- `BoxCallback` opens the link of a button (`mbHelp`) without closing the box, and asks the condition of `WaitUntil` every 200 ms, not again while it is being asked.
- An exception nothing handles is told by `Ask` too (`TBoxes.ShowError`); the studio has it in its messages instead.
- They are Windows' own in every theme. In one with colours those of LfsUI Runner and LfsUI Player have its colours, those of LfsUI Studio Windows' (*The task dialogs*).

## LfsUI Runner

Two programs on one data module, `LfsUIRunner_dmMain`. It holds the game, the race, the projects (`LfsUIProjectGroup1`) and the `LfsUIProjectRunner1` that runs them. It reads the command line, holds the group, and gives each log line to `OnLine`, else to the console.

`LookForNewer`, at the start and each day, logs the projects of the list that the hub has a newer version of. For the console it logs a newer release too, which the window offers itself.

The LFS Emulator and the tester are on it too (`RunTest`): the console runs the tests of the projects named with `test=1`, or a tool (a `.js`) on `LfsUIProject1`. `LfsUIProjectRunner1` runs them, in the place of its projects meanwhile.

| | `LfsUIRunner.exe` | `LfsUIRunnerCon.exe` |
|---|---|---|
| What it is | A window (`LfsUIRunner_frmMain`) | A console program |
| Parameters | `[project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0\|1] [debug=0\|1] [console=0\|1] [ids=120-239] [autoconnect=1]` | The same without `autoconnect`; `<project> test=1 [debug=1]` for its test, `<tool>.js [project=...] [debug=1]` for a tool, `/?` for help |
| Connects | With *Run in LFS*, or `autoconnect=1` | At once |
| Log | A list, 5000 lines at most | The console, or its redirected output in UTF-8 |
| Projects of a server | The group (`.lfsgroup`) it had last, `[Server <name>]` `Group` of `LfsUIRunner.ini`, else `LfsUIRunner.<server>.lfsgroup`; written by *Save group* alone | `LfsUIRunnerCon.<server>.lfsgroup`, those of the command line too |
| Server | `server=`, else the one chosen last (`LfsUIRunner.ini`), but the first for projects on the command line | `server=`, else the first |
| Typing | In LFS | In the console too: `TConsoleEntry` (`LfsUIRunnerCon_Entry`), below the log, whose lines make room for it (`OnBeforeLine`, `OnAfterLine`) |
| Settings | `LfsUIRunner.ini`, the window and its panes (`[frmMain]`) and the recent groups (`[MRU]`) too | `LfsUIRunnerCon.ini` |

A project on the command line can be a list (`.lfsgroup`); without one both take what they had last.

The group of the window is `TdmMain`'s: `OpenGroup`, `SaveGroup`, `GroupFile` (empty: in none), `GroupChanged` (the list's text is another one than when it was read or saved). The questions are the form's: `MayLeave` before the list goes, and `actRunExecute`, which runs only what is `InGroup`. `autoconnect=1` asks nothing.

`ServerAdmin` (*Server admin* of the window, `admin=0|1` of both) is `.projects\admin.lfsproj` in the list and on: the rules of a server are that project's script, none are in the programs.

`TdmMain.ChooseServer` (*Server* of the window) ends the run and reads the other server's group. One program runs one server: a fault stops that one alone, and every ucid and plid is of one LFS. A `server=` or an `insim=` that is not there runs nothing, rather than another server.

The window keeps the server chosen in `LfsUIRunner.ini` (`Name`), for each file of servers its own (`TLfsGame.KeptServerKey`).

### The servers' button and window
- `TServerMenu` is made in code for a button whose menu and actions are in the form: it fills the menu from the file each time it opens, above the separator, and gives the button's action the server's name.
- `TfrmInsimEdit` holds each server's keys as text, now and as the file has them (`TServer`), and writes only the differences: a value it cannot show stays as it is. An edit is named by its key (`edtPort`).
- A server on this computer has no `Address` and no `Port`: they go at *OK*, so that an address typed before is there again until then.
- *Open in Notepad* is `mrYes`: written as by *OK*, then opened. The button is hidden in the form.

### The window
- `lvProjects` shows the projects of `LfsUIProjectGroup1` with their runs, brought up to date by the `OnChange` of `LfsUIProjectRunner1` (`ShowProjects`). A box sets `Enabled`. A double click beside the box is *Settings* (`lvProjectsMouseDown`); a row dragged sets its project's `Index` at each row it passes, with the cursor `crDrag` (`MakeRowsMovable`, `MoveProject`).
- The column *Settings* has how many a project has and how many were changed (`SettingsCell`); without any `actSettings` is off.
- *Open in LfsUI Studio* (`actStudio`) starts a studio with the selected project's file and the runner's `insim=`. It does not look for a studio that has the project open already.
- Every command is in `MainMenu1`, which the look puts into the title bar, as the studio's. The captions and their letters are in the actions: the tool bar shows none.
- The caption (`ShowProjects`) has the group and the server, the server alone for a group without a name of its own (`GroupName`) or with the server's, and a `*` for `GroupChanged`.
- The log (`LfsLogView1`) is a [`TLfsLogView`](running.md#a-log-shown-tlfslogview) as it is made. Its last line is in the status bar too.
- *Log console* is `TdmMain.LogConsole`, the runner's `LogMessages`; *Debug log* is `DebugLog`, *Record* `RecordRuns`. They are kept in `[Log]` of the `.ini`.
- *File > Import from LFSLapper* is `LfsUIRunner_frmLapper` (`ImportLapper`): the rules of each server, looked at before `LfsUILapper` writes them. `TdmMain.AddExamples` makes its group.
- The list of the servers cannot be edited while projects run: `ReadConfigFile` afterwards would take *Watch only* away from a run.
- *Tools > Options* is `LfsUIRunner_frmOptions` (`EditOptions`), with the folder of the recordings. `TdmMain.RecordIn` keeps it for all the programs; a recording that runs goes on in a file there.
- It runs no tests: the studio and the console do.

### The console program
- Keys: R reloads the projects, L lists them, 1 to 9 switch one, D switches the debug log, C LFS's messages in it (`LogConsole`), S the recording (`RecordRuns`), Q quits. They are read from `CONIN$` by virtual key code, whatever the standard input and the keyboard layout are.
- The main thread waits for keys, Ctrl+C and messages at once, so packets, timers and keys all run there.
- Ctrl+C, closing the console, logging off and shutting down disconnect first (a console control handler).
- With no project to run it writes its help and ends with exit code 1.
- It calls `CoInitialize` for the project's XML, as it has no `Application.Initialize`.
- A test keeps nothing in its settings and prints only the run's errors besides its checks, without `debug=1`.
- `LfsGameRecorder1` has `AutoRecord` from `TdmMain.Connect` on, so tests are not recorded, while `RecordRuns` is on (`record=1`, the key S, *Record* of the window, which alone keeps it).
- `flush=` sets `FlushMinutes`, `days=` `KeepDays` (3 without it). Each connection goes into `.recordings\<server>\<date>.lfsrec` ([Recordings](recordings.md)), or into the folder chosen in the window's Options (`RecordingsFolder`).

### LfsUI Player
`LfsUIPlayer.dpr`, a window on the components of [Recordings](recordings.md).

| Unit | What it is |
|---|---|
| `LfsUIPlayer_frmMain` | The window: a `TLfsGamePlayer`, a race that follows it, the map, the moments with a field to find some, the timeline and the screen of the driver looked at, linked to it. The box of the drivers draws its rows (`cbWatchedDrawItem`). While that field has the focus the keys of the category *Play* are off (`SwitchKeys`). *Copy link to contact* copies `ContactLink` |
| `LfsUIPlayer_frmOptions` | *Tools > Options* (`EditOptions`): the timeline's `Rows`. The `Kinds` of a row taken out go with it, as nobody could switch them any more, those of a new one are shown |
