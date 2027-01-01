# Scripts and databases

The JavaScript engine, its debugger and the checks, the script editor, and the databases of scripts. Part of the [documentation](../DOCUMENTATION.md).

- [JavaScript scripts](#javascript-scripts-lfsjs)
  - [TLfsJs](#tlfsjs-lfsjspas)
  - [The debugger](#the-debugger-tlfsjsdebugger-lfsjsdebuggerpas)
  - [The shim](#the-shim-externaljslfsjsc)
  - [The debugger's patch](#the-debuggers-patch)
  - [The engine's speed](#the-engines-speed)
  - [Formatting](#formatting-lfsjsformat)
  - [LFSLapper taken over](#lfslapper-taken-over-lfsuilapper)
  - [Static checks](#static-checks-lfsuilint)
  - [Calling DLLs](#calling-dlls-lfscinterop)
- [Script editor](#script-editor-tlfsuiscriptedit)
  - [Breakpoints](#breakpoints)
  - [Completion and tips](#completion-and-tips)
  - [Go to a definition](#go-to-a-definition)
  - [The DLL](#the-dll)
- [Databases](#databases-lfssqlite)
  - [TLfsDatabase](#tlfsdatabase-lfssqlitepas)
  - [Several statements in one text](#several-statements-in-one-text)
  - [Speed](#speed)
  - [Safety of scripts' SQL](#safety-of-scripts-sql)
  - [SQL's time](#sqls-time)
  - [The C API](#the-c-api-externalsqlitelfssqlitec)

## JavaScript scripts (LfsJs)

Scripts run in [quickjs-ng](https://github.com/quickjs-ng/quickjs) (ES2023) through `LfsJs.dll`. They have no files and no network: quickjs-ng's libc module is not built in.

### `TLfsJs` (`LfsJs.pas`)
- `Run`, `Compile`, `Has`, `Call(Name, Args, Value)`, `AddFunction(Name, Id, ArgCount)` with `OnHost`; `Error` after a false result, as `message (line N)`; after a true one too when a promise was rejected and nothing handles it.
- The DLL is loaded when the first engine is made, so the package works in the IDE without it.
- Values are Variants: Null, Boolean, Integer or Double, string. An array or a plain object comes as its JSON text, and `LfsJsJson(Utf8)` gives the script a value from JSON (`LfsJsQuoted`, `LfsJsQuotedList` write texts as JSON).
- Strings are LFS text, decoded for the script and encoded back. In LFS text `^S` and the like switch the code page, so a text that is not for LFS goes exactly in UTF-16: to a script as a `WideString`, from it as `HostText` (an argument) or `CallText` (a result).
- The source, names and messages are in the process code page.
- Floating point exceptions are masked while a script runs (Delphi 7 unmasks them) and set back during `OnHost`. An exception in `OnHost` becomes an error in the script; none goes through the DLL.
- `Run(Source, HostCode)`: `HostCode` is JavaScript of the program's own, given to the script. The debugger goes past it, and an error in it has the line of the script that called it.
- `Load(Source, What)` runs code of the program's own, with an exception when it cannot.
- `Load(Source, What)` and `Invoke(Name, Args, What)` are `Run` and `Call` for the program's own JavaScript: an exception that names `What` when it fails.
- `RunFile(Source, FileName)` runs a file's code so. An error in one of its functions names the file too: `message (kit.js line 42) (line 3)`, the last line the script's.
- `UseClock(Seed)` gives the script the time of `LfsClock` where that is not Windows' own (`LfsClockOwn`), and a `Math.random()` that begins from the time and `Seed`: the same numbers at the same time.
- Debugging: `StartDebugging`, `SetBreakpoints`, `OnPause`, and while paused `FrameCount`, `FrameName`, `FrameLine`, `GetVariables`, `GetGlobals`, `Evaluate`, `GetMembers`. A call while paused fails.

### The debugger (`TLfsJsDebugger`, `LfsJsDebugger.pas`)
What a program with windows debugs a script with. It keeps its settings while the engines (`Engine`) come and go. The runner has one for the project's script, `TLfsUIProjectTester` one for the test.

- `Enabled` runs the script under the debugger. `SetBreakpoints(Lines, Conditions)`, `PauseOnErrors`, `RequestPause`.
- A pause calls `OnPause(Sender, Reason, Line, Text)`; `Paused` tells of it; `Engine` gives the call stack, variables and evaluations.
- `Resume(Command)`: `jcContinue`, `jcStepInto`, `jcStepOver`, `jcStepOut`, `jcStop`.
- A condition is evaluated in the frame stopped in. Not true, the script goes on without a log line; failing, it stops with the error.
- A pause holds the main thread in a nested message loop, so the program stays usable.

### The shim (`External\Js\LfsJs.c`)
QuickJS passes its values by value and keeps much of its API inline in its header, which Delphi 7 cannot call. The shim has a cdecl API with UTF-8 text.

| Functions | Do |
|---|---|
| `ljs_create`, `ljs_destroy` | An engine, with a memory limit and a time limit per call |
| `ljs_run`, `ljs_run_file`, `ljs_has`, `ljs_call`, `ljs_error` | Run code (the script's or the host's own) or only compile it, call a function |
| `ljs_add_function` | A global function that calls the host's one callback |
| `ljs_debug_...` | The debugger |

- The time limit stops an endless loop. It does not count host functions and pauses.
- Promise jobs run before a run or a call returns to the host. The first promise rejected by then without a handler gives `ljs_error`, though the call returns 1 (`ljs_take_rejection`); not one of an expression the debugger evaluates.
- Values are `LfsCValue` (`External\LfsCInterop.h`), shared with the database DLL.

### The debugger's patch
quickjs-ng has no debugger API. `External\Js\build.ps1` applies `External\Js\quickjs-debug.patch` to a copy of the sources in `%TEMP%\lfs-quickjs`; `External\Js\quickjs` stays as released.

- The patch adds a hook called before each instruction, at `debugger;` and where an exception is thrown.
- A function called while a debugger is attached goes by a second table of instructions, which calls the hook; without a debugger nothing is asked before an instruction. A function already running as one is attached is not stopped in.
- The shim finds the line by the bytecode's line table and pauses at a breakpoint, `debugger;`, the end of a step, an error or on request.
- It gives every statement, and each name of a `const`, `let` or `var` list, a line of its own in that table; quickjs-ng has one only for what can fail (calls, reads).
- A `for of` or `for in` loop takes its next value at the line of the `for`, so its body is not stopped in before the variable is set.
- A function's head, where it makes its variables and inner functions, stops only for a breakpoint on that line: a step into it goes on to its first statement.
- Stop throws an error no `catch` of the script takes. Pause on errors stops at errors the script catches too.
- Values are shown as short text, cut at 300 bytes; `ljs_debug_members` lists names without that limit.

### The engine's speed
Every event's object, and every object a script gives a function, passes as JSON, so JSON counts most. `External\Js\quickjs-speed.patch` is applied after the debugger's patch; what a script sees is the same.

- **JSON read**: a number of up to 18 digits without an exponent is made directly, a whole one as an integer (quickjs-ng: `strtod`, always a float). Objects and arrays get their values without the checks `Object.defineProperty` needs.
- **JSON written**: names, texts and numbers go straight into the result. No strings for an indent nobody asked for, no array of the objects around.
- **Numbers as text**: up to 6 decimals and 15 digits directly, others by quickjs-ng's `js_dtoa`.
- **Variables**: quickjs-ng asks at every access to a `let` or `const` whether it is set yet, and has its short and joined instructions for `var` only. `remove_loc_checks` follows every way through a function as it is compiled and drops the question where all of them have set the variable.
- **Decimals**: `+=`, `%` and the comparisons calculate them at once, as whole numbers. In Win32 a value is put together and taken apart in SSE2 registers: through memory the processor waits each time.
- **`Math`**: a function of one or two numbers (`sqrt`, `floor`, `sin`, `atan2`) is called without a frame when it gets numbers.
- **Sorting**: merges (`js_merge_slots`), which needs fewer comparisons than quicksort and few in a list nearly in order; a comparison that answers true or false sorts right too. A function that is no more than `a - b` or `a.name - b.name` (or turned round) is not called: `js_array_sort_by_key` sorts by the numbers, unless a debugger is attached.
- **Training**: `build.ps1` compiles the DLL twice (`Train` of `Build-MinGWDll`). The first has counters and runs `train.js` in `LfsJsTrain.c`; gcc compiles the second by what was counted. Work a script does often and `train.js` does not is worth adding to it.
- The Win32 build calculates with SSE2, so a script's results are those of Win64. The x87 rounded some in their last digit differently.

### Formatting (`LfsJsFormat`)
`LfsFormatJs(Source, Options, Formatted, Error)` formats JavaScript with Prettier itself, linked in as a resource and run in an engine of its own.

- `TLfsJsFormatOptions` are Prettier's options by their names; `LfsJsFormatDefaults` are its defaults. Line ends are kept.
- The first format loads Prettier (about 0.4 s); a 1000 line script then takes about 0.6 s.
- It is a unit of its own so that LfsUI Runner, which never formats, does not carry its 630 KB.
- `External\Js\prettier.ps1` makes `LfsJsFormat.res` from Prettier as released, in `External\Js\prettier_src.7z`. With `-Version` it makes that archive from npm first.

### LFSLapper taken over (`LfsUILapper`)
`LfsUIReadLapper(Folder, Servers)` reads the servers of an LFSLapper, `LfsUIImportLapper` writes one into `ConfigFile` and the data folders of `admin` and `laptimes`.

- What stands for what is `lapperServers` in `LfsUILapper.js`, there only (`RULES`), a resource as the static checks are. It has a small reader of LFSLapper's language: comments, includes, events and subs with the commands they give LFS.
- Files are read as LFSLapper does: an `include` stands for the text of its file, inside an event too (`lapperSource`).
- A rule names the settings and the events it goes by. It counts only when its event gives LFS a command that does something (`lapperCommands`, `hardest`).
- What is only known as LFSLapper runs, a setting inside an `IF` or a command put together from variables, makes nothing of its rule (`applyRule`). It is told, as is each file that is not LFSLapper's own (`SHIPPED`) and each event with a command no rule looks at (`LOOKED`).
- A rule decides on the settings of its `sets`. One it does not make is `null`, the project's own value again, so that taking a server over anew follows what was removed there.
- The JavaScript reads files by a function of the unit's (`lapperFile`) and writes nothing. Each value goes through `TLfsUISetting.Value`: one the project does not take is a problem that is told.
- A server is known again by its address and port (`LfsUILapperName`). The file is written by a `TLfsGame` of the import's own: the program's stays on its server until `TdmMain.ChooseServer`.

### Static checks (`LfsUILint`)
`LfsUILintProject(Source, Findings)` checks a project's text without running it, for *Check* of LfsUI Studio and `check=1` of LfsUI Runner Console. [AGENTS.md](../../Demos/LfsUIStudio/AGENTS.md#static-checks) lists what it looks at.

- The checks are `lintProject` in `LfsUILint.js`, there only. `LfsUILint.rc` makes the resource `LfsUILint.res` of it, linked by the unit; an engine of its own runs it, made at the first check.
- After a change to `LfsUILint.js` run `Demos\LfsUIStudio\build.ps1`: it compiles the resource first. The `.res` is in git.
- What a project can say of itself is there too (`ABOUT`), written as a script's settings, with the groups and licences to choose from. The checks go by it, the studio's dialog is made of it (`LfsUIAboutFacts`), and the hub's own tool reads it.
- It gets the names of a script's events from the runner (`LfsUIScriptEvents`), so a new event needs nothing here.
- A `TLfsUIFinding` has the line in the file, and the place to go to: a line of the script or the test, or a screen and its element.
- A check of one project costs 15 to 60 ms.

### Calling DLLs (`LfsCInterop`)
What `LfsJs` and `LfsSqlite` share: `LfsDllBind` loads a DLL beside the program and binds its functions by name, `LfsMaskFloats` handles the floating point setting, and `TLfsCValue` with `LfsToCValue` and `LfsFromCValue` the values.

## Script editor (TLfsUIScriptEdit)

A JavaScript editor on Scintilla, from `LfsScriptEdit.dll`. Without the DLL, and at design time, it is an empty box (`Available`, `LoadError`).

- **Text**: `Text`, `Lines`, `Modified`, `SelStart`, `SelLength`, `SelText`, `ReadOnly`, `OnChange`. `ReplaceText` changes it all as one undo step, `AppendText` adds at its end. `GetDeclarations` lists what the script's top level declares, with the lines.
- **DPI**: Scintilla draws its text for the DPI of its window by itself. The rest goes by it too (`Px`, `LfsWindowDpi`), with any VCL: the margins and the breakpoints' marks (`ApplyMarginSizes`, at `WM_DPICHANGED_AFTERPARENT`), the minimap, the fixed lines and the tips. `ChangeScale` keeps the font's points: read back from scaled pixels 10 became 11.
- `LfsVerticalBar` (`LfsTypes`) is the scroll bar as Windows has it: `GetScrollBarInfo` tells its width and its buttons for the system's DPI.
- **Editing**: `ReplaceAll`, `ToggleComment`, each one undo step.
- **Features**: `Features` (`TLfsUIEditFeatures`) has what can be switched off: `efAutoClose`, `efProblemTexts`, `efLineValues`, `efStickyLines`, `efMinimap`. `TakeSettings` copies them, the font, the indent, the margin and the completion from another editor.
- **Search**: `TLfsUISearch` (`What`, `MatchCase`, `WholeWord`, `RegExp`) for `FindText`, `ReplaceFound`, `ReplaceAll`. `MarkMatches` marks all matches, kept as the text changes, until `ClearMatches` or Esc; `MatchIndex` tells which is selected, `ValidSearch` whether an expression is one.
- **Expressions**: Scintilla's C++ ones (ECMAScript), matched in one line; `$1` in the replacement is a group. `ReplaceAll` collects the matches first and replaces from the last one: an anchor counts once a line.
- **Selected word**: its other places are marked (`FindPlaces`), not while a search has its marks.
- **Lines and carets**: `EditCommand` with `ecMoveLinesUp`, `ecSortLines`, `ecSelectNext`, `ecCaretBelow`... `ReorderLines` does what changes the lines' order and takes their breakpoints along.
- **Typing**: `WMChar` looks before Scintilla does: over a partner put in (a hidden indicator marks it), around a selection, or the partner to put in (`PartnerFor`), which `CharAdded` does. `IndentNewLine` and `AlignCloser` indent.
- **Changed lines**: Scintilla's change history in a margin of its own, begun anew by `ClearUndo`; `Modified` set to false (a save) gives them the colour of saved ones. `ReplaceText` changes only the lines that differ (`ReplaceLines`), so that a format marks no others.
- **Renaming**: `NameAtCaret`, `RenameName` (by the scopes *Go to a definition* knows, in `${...}` too; `{ lap }` becomes `{ lap: newName }`); `LiteralAtCaret`, `RenameLiterals` for strings that are arguments of given calls (`show/1`).
- **References**, as `TSciRanges`: `NamePlaces` (the name at the caret that the script declares, where it is meant), `WrittenPlaces(Name, Member)` (one it does not declare, wherever it is written), `LiteralPlaces`. `WordAtCaret` tells such a name. `SelectRange`, `LineOf` and `CaretPoint` show a place, tell its line and where a menu goes.
- **Problems**: `AddProblem`, `ClearProblems` underline lines (two indicators, which move with the text); their texts are the mouse's tip when there is no value.
- **Notes**: texts kept with a line by an invisible marker (`AddNote`, `FNotes`): a problem's, and the values of `ShowValues(Line)`. `UpdateLineNotes` shows them as Scintilla's end of line annotations, of a line's the first: a value ahead of a problem.
- **Values at the ends of lines**: `ShowValues` asks `OnEvaluate` for what the lines of the function around `Line` name, up to it: names and dots, five a line, no functions and no constants in capitals. One that changed since the last call has another colour.
- **Marks**: `GatherMarks` lists the lines changed or with a match, a place of the selected word, a problem or the error. The scroll bar's pane and the map draw them (`TLfsUIMarkRows`, `MarkRows`), the changed ones in a strip at the left. `MarkColors` has the colours, the text's too.
- **Panes** (`TLfsUIEditPane`): windows of their own beside the editor's, over a part of it, placed by the editor alone. `TLfsUIScrollMarks` over the scroll bar is cut to its marks: Windows draws the bar around it, and the mouse goes through.
- **Sticky lines** (`TLfsUIStickyLines`): the first lines of the blocks around the first line they leave in view, by the lexer's folds, at most five.
- **Map** (`TLfsUIScriptMap`): over Scintilla's right margin, made as wide as it. Its pixels are written directly, as it is painted at every key: the grounds first (lines in view, the caret's, marks, the selections), the characters over them. A text too long for it scrolls in proportion. None in an editor less than four times as wide.
- **Code in a tip**: `TLfsUIScriptTip.ShowCode` draws lines as the editor does (`DrawCode`): a fold's, and those under the mouse in the map. It stays between the gutter and the editor's right side, a longer line is cut off.
- **Help**: `Help` (`name=text`) is shown beside the completion list (`WMListTip`, posted: Scintilla tells the choice before the list is on the screen). Not while a call tip is shown, which has the signature only. It goes when the list is no longer there, which Scintilla does not always tell.
- **Commands**: `EditCommand` and `CanEditCommand` (undo, redo, clipboard, delete, select all, lines, carets), `ClearUndo`, `GotoLine`, `FoldAll(Expand)`. The usual editing keys stay the editor's, not the form's shortcuts.
- **Colours**: `SyntaxHighlight` per kind (`Keyword`, `Strings`, `Comment`, `Number`, `Name`); `Names` are the words of the host. All others are set in `ApplyColors`. On a dark ground (`OnDark`: `clWindow` is dark) each kind's default has a dark counterpart (`Shown`), as have the marks. `WM_SYSCOLORCHANGE` sets them again and is answered with 1.
- **Layout**: `TabWidth`, `UseTabs`, `RightMargin` (a line after that many columns, 0 for none).
- **Zoom**: `Zoom` is points added to the font's size (0: none, -10 to 60), `CanZoomIn`, `CanZoomOut`; Ctrl+wheel changes it too. The numbers' margin and the scroll width follow (`ZoomChanged`). The wheel goes straight to Scintilla (`WMMouseWheel`).
- **Marks**: `ExecLine` (a pause), `ErrorLine`. A marked line is unfolded.

### Breakpoints
- A click in the margin sets or removes one: a red dot, a ring when it is off.
- `ToggleBreakpoint`, `HasBreakpoint`, `BreakpointEnabled`, `BreakpointCondition`, `SetBreakpoint(Line, Enabled, Condition)`, `GetBreakpoints(Lines)`, `ClearBreakpoints`; `OnBreakpointsChange`. Lines count from 1.
- `ReplaceText` (a format) puts them back on the lines their code went to; undoing it does not.
- They are Scintilla markers, so they move with the text. A condition hangs on an invisible marker of its own.

### Completion and tips
- **Words**: Ctrl+Space, or after `CompletionChars` letters (default 3, 0 for only Ctrl+Space): JavaScript's keywords and built-ins, `Names`, `Signatures` and the script's own words.
- **Signatures that come and go**: `OnSignatures` comes before a list or a call tip looks in `Signatures` and `Help`. `LfsUIScriptFunctions` reads a source's top-level functions for them. The studio adds those of the files a test includes (`TfrmMain.TestSignatures`), read afresh each time.
- **Members** after a dot: from `OnMembers` (the real ones while paused), else the built-ins'.
- **Parameters**: `(` shows the function's signatures, the argument the caret is in in blue. They come from `Signatures`, the script (`ScriptSignature`: the declaration *Go to a definition* finds, a `function`, a method, or a function or arrow function given to a name or a key) or JavaScript. For a method name several kinds of value share, each kind's is shown.
- **Values**: the mouse resting on a name asks `OnEvaluate`. Only names and dots are asked, never a call or an index, which could run code.
- JavaScript's built-ins are one table, `JsBuiltins`.

### Go to a definition
Ctrl+click goes to a name's declaration; with Ctrl held it shows as a link. Elsewhere it is a click: Ctrl+Alt+click adds a caret. `ScriptTokens` splits the text and `JsDefinition` resolves the name by the blocks around it. In a pattern such as `{ key: name }` the name is declared, not its key. After a dot it is the first key, method or property set of that name.

### The DLL
`External\ScriptEdit\build.ps1` builds Scintilla and Lexilla into one DLL, with the JavaScript lexer only (`LfsScriptEdit.cxx`, `LfsScriptEdit.mak`). Another lexer needs its module added there.

## Databases (LfsSqlite)

SQLite databases for programs and for the scripts they run, through `LfsSqlite.dll`.

### `TLfsDatabase` (`LfsSqlite.pas`)
| Member | What it does |
|---|---|
| `FileName` | Made when there is none; its folder must exist. Beside the program without a folder; `:memory:` for one in memory |
| `Active`, `Open`, `Close` | Every call opens a closed database first. Closing rolls back an open transaction |
| `Exec(SQL, Values, Options)` | The rows changed |
| `Query` | A `TLfsRows`, which the caller frees |
| `QueryValue` | The first row's first value, Null for none |
| `QueryJson` | The rows as UTF-8 JSON |
| `BeginTransaction`, `Commit`, `Rollback`, `InTransaction`, `LastInsertId` | Transactions and the last id |

- **Values** are Variants: Null, booleans (0 or 1), whole numbers and `Int64` (exact), reals, byte arrays (blobs), anything else as text.
- **Rows**: `Fields`, `Count`, `Values[Row, Field]`, `Items[Row, Name]` (default; Null for a name not there), `FieldIndex`.
- **Options**: `doLfsText`, the texts are LFS text (a `WideString`, SQL or value, always goes exactly); `doRestricted`, the SQL cannot attach a file.
- Errors are `ELfsDatabase`.

### Several statements in one text
They run one after the other, the values bound across them in order. Values left over fail before the last statement runs; statements before a failing one stay done.

### Speed
- The database runs in WAL mode with `synchronous=NORMAL`: an insert takes about 0.03 ms. A power cut may lose the last commits, not the file's consistency.
- The last 32 single statements stay prepared.
- A busy database is waited for 2 s.

### Safety of scripts' SQL
Restricted, an authorizer lets `ATTACH` take only a temporary database, which refuses `VACUUM INTO` too. Extensions are not built in, and defensive mode is always on.

### SQL's time
`datetime('now')` and `CURRENT_TIMESTAMP` go by `LfsClock` (`lfs_db_clock`, a copy of SQLite's VFS with another clock): a test's `fastClock` holds for them. `random()` is SQLite's own.

### The C API (`External\Sqlite\LfsSqlite.c`)
`lfs_db_open`, `lfs_db_close`, `lfs_db_run`, `lfs_db_rows` (JSON), `lfs_db_each` (a callback per row), `lfs_db_changes`, `lfs_db_last_id`, `lfs_db_in_transaction`, `lfs_db_restrict`, `lfs_db_error`, `lfs_db_clock`. It uses nothing of the JavaScript engine, so a program with databases and no scripts ships `LfsSqlite.dll` alone.
