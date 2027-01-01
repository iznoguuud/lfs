# Writing LfsUI projects: a guide for AI agents

**Read this file whole**, and [LfsJsApi.md](LfsJsApi.md), the JavaScript API, before you write or change a project: some assistants load only the first part of it by themselves. Project ideas in this folder are LfsUI projects unless the user says otherwise.

An LfsUI project (`.lfsproj`) is one XML file that holds in-game screens for Live for Speed (LFS) and a JavaScript script that drives them. [LfsUI Runner](LfsUIRunner.md) runs it next to LFS; [LfsUI Studio](LfsUIStudio.md) edits it, runs it and debugs its script and its test. This guide holds what you need to write a correct project by hand, test it without LFS and document it.

Working examples are in the `.projects` folder LfsUI Studio installs beside this guide, each a `<name>.lfsproj`, its test in it (section 8), with its `<name>.md`. [README.md](.projects/README.md) there is their index: what each one does, what its script shows, and where to find a pattern. This guide holds all a project needs without them.

**To convert a module of GIS Hub**, or another program made with Godot InSim, read [FromGodot.md](FromGodot.md) too, beside this guide: what stands for what. **For a script of LFSLapper** (`.lpr`), or a server that ran it, that is [FromLapper.md](FromLapper.md).

**Check, test and run with LfsUI Studio when it has started you**: you then have the tools of the server `lfsui`, which are the studio itself ([In LfsUI Studio](#in-lfsui-studio)). Started in another way, by hand in this folder for example, use LfsUI Runner Console, `LfsUIRunnerCon.exe` here (in PowerShell `.\LfsUIRunnerCon.exe`): `test=1` behind the project runs its test, `check=1` checks it; without either it runs the project in LFS at once, which you do only when the user asks for it. An agent the studio started takes the commands with it in this guide only for what that section allows.

## 1. What runs, and how

- **Connecting**: LFS opens InSim on a port (`/insim=29999`). LfsUI Runner connects to the LFS on the same computer, sends the screens as InSim buttons and calls the script for what happens. It comes as a window, `LfsUIRunner.exe`, with a list of projects, a group its user saves as a file (`.lfsgroup`): those that are on run with *Run in LFS* (pressed again it ends the run), once they are in a group; it shows their log (*Debug log* off: only the scripts' lines and the program's; *Log console*: what LFS writes on its screen and the chat too) and a race map, and *Reload all* (F5) reads the projects and their scripts again. And as a console program, LfsUI Runner Console, `LfsUIRunnerCon.exe`: it runs a project given on its command line, or several at once, else what it ran last, connects at once, writes its log to the console (`debug=0` on the command line: only the script's lines and the program's; `console=0`: not what LFS writes on its screen) and ends with Q or Ctrl+C; R reloads the project and its script, D switches the debug log, C what LFS writes in it; `LfsUIRunnerCon.exe /?` shows its help. It also runs a project's test, without LFS (section 8). Both can record a run, what the script logs and shows included, for [LfsUI Player](LfsUIPlayer.md) to show it again: *Run > Record* of the window, `record=1` or the key S of the console.
- **The script**: what it gets and calls, when its events come (at connect, its lifetime) and whose screens it reaches (this computer's connection alone, ucid 0, every other one -1; or, in host mode, every player of the server) are in [LfsJsApi.md](LfsJsApi.md), the JavaScript API, beside this guide. Read it whole before writing a script.

## 2. The file

```xml
<?xml version="1.0" encoding="UTF-8"?>
<project>
  <value name="cash" value="$0"/>                      <!-- every value the screens use -->
  <screen name="Shop" kind="menu" command="shop">     <!-- a menu, opened by /i shop -->
    <ui>
      <element type="panel" id="0" left="30" top="40" width="140" height="60" bstyle="32">
        <element type="text" id="1" left="34" top="44" width="132" height="14" bstyle="17" text="Shop ^8| you have {cash}"/>
        <element type="button" id="2" left="34" top="62" width="60" height="10" bstyle="43" text="Buy" onclick="buyClick"/>
        <element type="button" id="3" left="122" top="84" width="44" height="12" bstyle="45" text="Close" onclick="close"/>
      </element>
    </ui>
  </screen>
  <screen name="Hud" kind="overlay" autoshow="1">       <!-- shown at start -->
    <ui>
      <element type="text" id="200" left="40" top="0" width="110" height="8" bstyle="32" text="{cash}"/>
    </ui>
  </screen>
  <script><![CDATA[
function buyClick(ucid, clickId, cflags, text) { setValue(ucid, 'cash', '$100'); }
]]></script>
  <test><![CDATA[
startLfs("BL1");
connectionJoin(0, "me", "Me");
check("the HUD shows the cash", button(200), "$0");
]]></test>
</project>
```

- **Encoding**: UTF-8, no BOM, CRLF line ends (as the studio writes). Escape `&`, `<` and `"` in attributes (`&amp;`, `&lt;`, `&quot;`). The script and the test are one CDATA section each and must not contain `]]>`.
- **Order**: `<about>`, the `<value>` elements, then the `<screen>` elements, then `<script>`, then `<test>`, then `<debug>`. The root has no attributes.
- **`<about>`**: what the project says of itself to those it is given to, left out of one that is for its user alone. Its attributes are `description`, `group` (First steps, Servers and communities, Races, Driving, The car, Tools), `author`, `version` (`1.0`, higher each time it is given to others) and `licence` (MIT, GPL-3.0-or-later, GPL-3.0-only, Apache-2.0, BSD-3-Clause, CC0-1.0), all needed; `needs` (the version of LfsUI it needs), `host="true"` (for every player of a server), `commands="true"` (its script calls `sendCommand`) and `packets="true"` (`sendPacket`). A project with an `<about>` is refused both functions without those two.
- **`<value name value>`**: a value every connection starts with. Nothing requires a declaration (`setValue`, `setGlobal` and `set:` take any name), but declare every value a text uses (`{name}`): it gives the text before the script sets it, documents the name, and lets the studio list it.
- **`<screen>`**: `name` (unique; what actions and the script name), `kind` (`menu` or `overlay`), `command` (optional, unique, any case: `/i command` or `!command` shows it), `autoshow="1"` (shown to every connection at start; usually the overlays). Its `<ui>` holds the layout.
- **`<test>`**: the project's test, a script of its own (section 8). LfsUI Runner does not run it with the project.
- **`<debug>`**: LfsUI Studio's breakpoints and watches of the script and the test, by their line numbers. Leave it out of a project you write. After changing the lines of a script by hand, remove it.

## 3. The script

The JavaScript API, every event with its arguments, every function it calls, its texts and its database, is [LfsJsApi.md](LfsJsApi.md), beside this guide.

## 4. Layouts

### Coordinates and elements
- `left`, `top`, `width` and `height` are whole numbers in **half units**: the screen is 400 x 400 of them, its middle at 200, all of it visible. LFS's own grid is 200 x 200: it gets half of every number.
- **Use even numbers.** An odd one loses its half: `left="35"` is drawn at 34, `width="25"` as 24, so columns of odd widths leave gaps or drift apart.
- The studio's designer and a test's `buttons()` show LFS's units, half of the file's. LFS stretches them over the window's height and up to a 16:9 width, centred.
- `type`: `panel` (a background that holds other elements nested inside it), `button` (clickable when its `bstyle` has 8), `text` (a label). All three are LFS buttons; the type is for the editors.
- `id` (ClickID): 0 to 239, unique within the screen.
- Nested elements keep their own absolute coordinates. Nothing forces them inside their panel, but keep them there: the studio moves and resizes a panel's elements with it.

### Button IDs across screens
- **Menus** are shown one at a time, so menus may share IDs. **Overlays** are shown together with whichever menu is open, so an overlay's IDs must differ from every menu's and every other overlay's. Showing a screen that shares an ID with one already shown fails and changes nothing.
- Convention: menus from 0 up, each overlay in its own block at 200 and above (`200`, `201`, ...).
- Projects running at once need nothing special: the runner gives each its own IDs in LFS, whose 240 they share. Keep to at most 120 different IDs in a project, so that two always fit.

### `bstyle`
The InSim button style: a colour (0 to 7) plus any of the flags; every sum is valid (65 is left-aligned title colour, 129 right-aligned).

| Value | Meaning |
|---|---|
| 0 | light grey text |
| 1 | title colour (yellow) |
| 2 | unselected text (black) |
| 3 | selected text (white) |
| 4 | OK (green) |
| 5 | cancel (red) |
| 6 | text-string colour (pale blue) |
| 7 | unavailable (grey) |
| +8 | clickable (`ISB_CLICK`): a button |
| +16 | light background |
| +32 | dark background |
| +64 | text aligned left |
| +128 | text aligned right (neither: centred) |

The styles the examples use:

| bstyle | Element |
|---|---|
| 32 | a dark panel, or HUD text on a dark strip |
| 17 | a menu's title (light, title colour) |
| 64 | left-aligned text on a panel |
| 128 | right-aligned text (numbers, times) |
| 43 | a dark clickable button, white text |
| 44 | the same, green (go somewhere) |
| 45 | the same, red (Close) |

### Text
- `^0`..`^9` change the colour inside a text: `^1` red, `^2` green, `^3` yellow, `^4` blue, `^5` violet, `^6` cyan, `^7` white, `^8` the button's own colour. In a script, name them (`const RED = '^1'`).
- `{name}` is replaced by a value; names ignore case. See section 5 for where values come from.
- Text that does not fit is narrowed by LFS, and becomes hard to read. Allow roughly 2.5 half units of width per character shown (colour codes take none) at height 8, about 3 at 10, 4 at 14. Use height 8 for HUD lines, HUD buttons and table rows, 10 for menu lines, 12 to 14 for menu buttons and titles.
- At most 240 bytes per button (text plus caption).

### Typing in
- `typein="N"`: a click opens LFS's text dialog for up to N characters (1 to 95). Add 128 to start the dialog with the button's current text (`typein="152"` is 24 characters, started with the text).
- `caption` is the dialog's title. `{name}` placeholders work in it as in the text, on every button.
- What is typed goes to `ontype`. A type-in button sends no click. A script function named in `ontype` gets the arguments of a click's ([LfsJsApi.md](LfsJsApi.md), "A button's function"), with the text typed.
- The button's text may hold placeholders like any other (`To: {payTo}`); with `set:payTo` in `ontype` it shows what was typed.

### Actions (`onclick`, `ontype`)
Several actions can be joined with `;`; they run in order.

| Action | Does |
|---|---|
| `goto:Name` | shows a screen: a menu replaces the open one, which goes on the back history; an overlay is shown (if it is not) |
| `back` | the menu before on the history; with none before, closes the menu |
| `close` | closes every menu (overlays stay) |
| `overlay:Name` | an overlay on or off (a toggle) |
| `set:name=value` | (`onclick`) sets the connection's value |
| `set:name` | (`ontype`) the text typed becomes the value |
| any other name | calls the script's function of that name, case sensitive |

The menus form one history: `goto:` and the script's `show()` add to it the same way; showing a menu that is already on it goes back to it, dropping those after it.

### Layout habits
- **Menus**: a panel of about 140 to 180 x 130 to 150 at `left` 10 to 30, `top` 30 to 40, on the left half of the screen so that the road stays in view. A title at the top (height 14, bstyle 17). Rows of text 8 to 11 units apart, a status line, then the buttons along the bottom, with Close at the right (bstyle 45). Give *Back* only to menus opened from another.
- **HUD**: one or two lines at the top edge (`top` 0 and 8, height 8, bstyle 32), with small buttons (height 8, width 20 to 26, bstyle 43) beside them to open the menus. Centred on the screen is centred on 200: a strip 120 wide starts at 140. Keep clear of the far left and right edges.
- **Drawings** (`draw`) are for what buttons cannot show: dials, lines over time, a small map. Texts and what is clicked stay buttons. Icons are `path` shapes with the path data of an SVG file; what turns or slides goes by `moveDrawing`. Look at them without LFS: `savePicture("dial")` in the test, then `show_screen` with `picture: "dial"`.
- **Tables**: one text element per cell. Name each cell's value by table, row and column: `b1n`, `b1t`... for row 1 of a board.

## 5. Values

- A screen's `{name}` takes, in order:
  1. the connection's value (`setValue`);
  2. the project's value (`setGlobal`, or the `<value>` default);
  3. `{user}` and `{player}` (the connection's LFS user and player name);
  4. a text of the script's `setTexts`, in the player's language;
  5. `{units}` (`km/h` or `mph`, as the player chose);
  6. the script's `onPlaceholder(ucid, name)`, `name` as written in the text.
- A name none of them gives stays as written.
- The texts are worked out again whenever the connection's buttons are: after any value of it changes, or a screen shows. So `onPlaceholder` suits texts computed when shown; for data that changes, set values.
- What the script does with values (`setValue`, `setGlobal`, strings and texts of `setTexts`, what is sent when) is in [LfsJsApi.md](LfsJsApi.md).

## 6. Commands

- `run` is LfsUI Runner's own command (`/i run` lists and switches the projects, `/i run settings` changes their settings, `/i run move` moves their drawings, in LfsUI Studio too): give a project's another name. The static checks tell one that has it.
- `/i name params` typed in LFS (any mode), or `!name params` (the prefix LfsUI Runner sets), is a command. `/i !name` counts as `/i name`.
- The script's `onCommand(ucid, name, params)` runs first, `name` as typed (compare `name.toLowerCase()`). Return `true` when it handled the command.
- Otherwise a screen whose `command` is that name (any case) shows. For an overlay that only shows it: a toggle (`/i hud` on and off) belongs in `onCommand`, with `showing`, `show` and `hide`.
- To fill a menu before it shows, give the screen no `command`. Handle the name in `onCommand`, set the values, then `show(ucid, 'Name')`. Do the same in the button functions that open it, in place of `goto:`.

## 7. Patterns from the examples

- **Formatting**: Prettier's default style: 2-space indent, double quotes, semicolons, lines up to the script editor's right margin (Tools > Options; 120 characters by default), trailing commas where lines break, arrow parameters in parentheses (`(x) => x * 2`).
- **Settings first**: every tunable number as an UPPER_CASE constant at the top, with its unit in a comment. Then the state, then the functions in sections (`// ---- Name`). Those a user may want to change (prices, points, times, limits; five to fifteen, not the thresholds of the code) are settings: `const TOW_PRICE = 150; // setting: Price of a tow, $ [0 to 10000]` ([LfsJsApi.md](LfsJsApi.md), "Settings"). A key or a password is marked `// secret:` instead, or the log shows it. The texts and rules follow them: write no `$150` into a screen, and see that the script works with every value its brackets allow. An admin can change them in LFS too, by a menu of LfsUI Runner's own: a project needs none for them.
- **State by key**:
  - `const sessions = {}` by ucid: fill in `onSessionStart`, delete in `onSessionEnd`.
  - `const cars = {}` by plid: fill in `onPlayerJoin`, delete in `onPlayerLeave`.
- **Race starts**: `onRaceStart` comes for a restart too, in the middle of a lap. Clear there what belongs to the lap in progress; the cars come with no new `onPlayerJoin`.
- **Cars driving already**: when the script loads, the cars in the race come as `onPlayerJoin` with `inRace` true; their lap now was not seen whole (no splits, violations before the script). Treat that lap as partial and say so on the screen ('partly seen'). A car the script never heard of (rare) can be made on its first `onCarUpdate` from `driverName`, `carModel`, `driverUCID`.
- **Car updates are frequent**: `onCarUpdate` runs for every car 10 times a second by default in LfsUI Runner, 33 times in LfsUI Studio. Keep it light: update the car's state there, refresh HUDs in `onTimer` (once a second) or after an event. Call `setCarUpdateInterval` in the top-level code for the rate it needs, fewer too: 500 ms for a check each second.
- **Own drivers only**: a connection's AI drivers share its ucid. Treat a car as the connection's own only when `onPlayerJoin`'s `ai` is false. Check `ucid >= 0` before telling a driver anything. Another computer's drivers (ucid -1, without host mode) cannot see the screens, type commands or be named in `/spec`: give them accounts or ranks only where that makes sense without them seeing it (lap records do, a shop does not).
- **Bursts**: one contact or wall hit can arrive several times in a row. Ignore repeats of the same key within a few seconds:
  ```js
  function repeated(key) { const now = Date.now(), again = lastTime[key] !== undefined && now - lastTime[key] < REPEAT_TIME; lastTime[key] = now; return again; }
  ```
- **For some seconds, or a little later**: `setTimeout(hide, 5000, ucid, "News")`, and `clearTimeout` when it is shown anew or its player leaves ([LfsJsApi.md](LfsJsApi.md), "Later, and again and again"). Do not count seconds in `onTimer` for it: that is for what goes on all the time, such as a HUD. Steps after one another are clearest as an `async` function with `await`. A time of the day is `everyDay("20:30", start)`, on some days `"Fri 20:30"`, `"1st 20:30"`.
- **Tables**: build each row as an object of its columns, then one helper sets them:
  ```js
  function setRow(ucid, prefix, r, columns) { for (const c in columns) setValue(ucid, prefix + r + c, columns[c]); }
  ```
  Use an all-empty row object for rows past the data.
- **Menus filled when they open**: see section 6. After a change, refresh only menus that are `showing(...)`.
- **Global vs per connection**: standings everyone sees go in `setGlobal`; a driver's own figures go in `setValue(ucid, ...)`.
- **Languages**: a project for a server can write to each player in the language of their LFS ([LfsJsApi.md](LfsJsApi.md), "Languages"). Keep all texts in one table for `setTexts`, each with its languages beside each other and `{name}` for what is put in: `kick: { en: "{name} was kicked: {why}", el: "..." }`, English always there; a function only where the words depend on a number. Give them as `[name, given]` to `sendMessage`, `setValue` and `setGlobal`, and write a screen's fixed ones as `text="{close}"`, without a `<value>`: no loop over the players, no `setValue` for a label. A setting (`LANGUAGE`) stands for the language where LFS tells none. In the test `check("the texts", textProblems(), "")` finds a language left out and a `{name}` misspelt; then let a player of each language see each screen, with `checkFit`: another language's words are often longer.
- **Whose results**: keep them under `driverKey(plid)` or `playerKey(ucid)`, never the player name, and move those of a name to its user in `onPlayerKnown` ([LfsJsApi.md](LfsJsApi.md), "Whose results they are"). Compare with `who === playerKey(ucid)` to mark a player's own row.
- **Speeds**: `speedText(ucid, kmh)`, never `km/h` written in the script; `{units}` on a screen.
- **Sounds**: what a driver has to know without looking is said or beeped too: `say`, `playSound` ([LfsJsApi.md](LfsJsApi.md), "Sounds"), on this computer only; for a player of a server a sound of LFS's with the message. Short, once for each thing that happens, and with a volume as a setting.
- **Working with other projects**: when another project may run at once, use what it offers and do without it otherwise: `getShared("bank")` tells whether there is one ([LfsJsApi.md](LfsJsApi.md), "Projects that work together"). Say in the readme which messages and shared values a project knows.
- **Saving**: keep a flag such as `unsaved`. Save when it is set every N `onTimer` ticks, when a connection leaves, and right after money changes hands; nothing runs when the script stops ([LfsJsApi.md](LfsJsApi.md), "When the events come"), so the last few seconds are lost at most. With the database, write each change at once. Use `saveData(name, JSON.stringify(...))` inside `try`, and load with `JSON.parse(loadData(name) || '{}')` inside `try`.
- **Per-track data**: take it in `onTrack`, and key it by the first two letters of the track's name so that every configuration of a track shares it: `BL` Blackwood, `SO` South City, `FE` Fern Bay, `AU` Autocross, `KY` Kyoto Ring, `WE` Westhill, `AS` Aston, `RO` Rockingham, `LA` Layout Square. This guide lists no coordinates of places; an example has some, measured on South City, Westhill, Kyoto and Aston (cameras, stations, stops: `TRACKS` in the [index](.projects/README.md#where-to-find-a-pattern)). For others give a `/i where` command that tells a car's `x`, `y`, so places can be measured in LFS and added; a project whose places are not measured says so in its readme. Lap times and records, unlike places, belong to the full name (`BL1` and `BL1R` differ).
- **Places on the track**: give those a car drives through to `watchPlace` in `onTrack`, and act in `onPlace` ([LfsJsApi.md](LfsJsApi.md), "Places"): no distances worked out in `onCarUpdate`, and a fast car is not missed.

## 8. Testing

A test is JavaScript in the project's `<test>` section that plays what happens in LFS and checks what the project does about it. It runs in the **LFS Emulator**: the project runs as next to LFS, but no LFS is needed, no port is used, and the LFS running on the computer is never touched. `server.ini` is not read, so a test runs the same everywhere. Each check gives a `PASS` or `FAIL` line, and errors of the script are shown too.

### In LfsUI Studio
When LfsUI Studio started you (*Tools > AI assistant*, *File > New project with AI*), check, test and run with its tools. They work on the project as the studio has it, changes that are not saved too, and the user sees what they do; `LfsUIRunnerCon.exe` reads only the saved file, and its user sees nothing of it in the studio. Use it only when the user asks for it, or for a tool script (`<project>.<what>.js`, [Files and parameters](#files-and-parameters)), which the studio does not run. Never run a project in LFS with it: without `test=1`, `check=1` or a tool script it connects to LFS at once. That is `run_in_lfs`, which asks the user first.

| Tool | What it does |
|---|---|
| `project` | What is open, what runs, what the user looks at. Call it first |
| `open_project` | Opens a project: a new one as soon as its first version is written. Go on with it in the studio |
| `read_project` | The script, the test or the whole file as the studio has it, changes that are not saved too |
| `reload_project` | Shows what you changed in the file: after each change. Tells when the script or the test does not compile |
| `show_screen` | A picture of a screen as a player sees it, with the overlays shown at start (`alone`: without them). Look at it after you made or changed one: is it clear, aligned, readable? What the script draws (`draw`) is on it while it runs in LFS. `picture`: a picture the test saved with `savePicture`, in the place of a screen. `running`: what the project shows in LFS now, with a list of its buttons ([In LFS](#in-lfs)) |
| `check` | The static checks below, on the project as it is open |
| `run_test` | Runs the test: what failed, and the total |
| `messages` | The studio's last messages: the log of the test or of the run in LFS |
| `run_in_lfs`, `stop` | Runs the project in LFS ([In LFS](#in-lfs)), on the server chosen in the studio or on another one of those `project` lists (`server`). Ends the run or the test |
| `type_in_lfs` | Types a command of the project that runs in LFS, `/i name` or `!name`; the answers are in `messages`. LFS's own commands and the chat are refused |
| `close_lfs` | Closes the LFS that `run_in_lfs` started, after `stop` |
| `click_button`, `type_in_button` | Clicks a button of the project that runs in LFS, or types a text into one, by its ID in the project, as this computer's player would |
| `screenshot_lfs` | A picture of the LFS window on this computer while the project runs |
| `save_project` | Writes changes the user has not saved to the file, before you change it |
| `resume_work` | The project is read only for its user while you are connected. Only after they have taken it over and then told you to go on |

The user edits the test there as well (*Test* on the tool bar over the editor), runs it (*Run > Run test*) and debugs it with breakpoints (F9).

### Not from inside LfsUI Studio
Without these tools use [LfsUI Runner Console](LfsUIRunnerCon.md), which is in the folder of this guide. It runs the test of a project file, and does all static checks, naming the line of each fault. From that folder (in PowerShell with `.\` before the program's name):

```
LfsUIRunnerCon.exe .projects\mine.lfsproj test=1
LfsUIRunnerCon.exe .projects\mine.lfsproj check=1
```

Without `test=1`, `check=1` or a tool script it runs the project in LFS at once, on the first server of `server.ini`, and does not ask: only when your user wants that. It works on the project's real data then. To try something, run a copy of the project in another folder.

The exit code is the number of checks that failed, or of errors (0: all is well); `debug=1` prints a test's whole log.

### Static checks
What the tool `check`, *Project > Check* in LfsUI Studio and `check=1` look at. They read the project and do not run it: a name misspelled inside a function shows only in a test.

| Check | Errors | Warnings |
|---|---|---|
| xml | what does not parse (with the line), no `<project>`, unknown parts, a kind other than menu and overlay | a BOM, LF line ends, attributes on the root, parts out of order |
| about | an `<about>` without a description, group, author, version or licence, with a part or a value there is not; `sendCommand` or `sendPacket` called without `commands` or `packets` in it | |
| ids | an ID used twice in a screen or outside 0 to 239; one an overlay shares with a menu or another overlay | |
| layout | numbers outside 0 to 400, an element past the screen, a style outside 0 to 255, a button to click or type in without the style's 8, a text over 240 bytes | an element outside its panel, a text too long for its width, a menu that nothing closes |
| references | `goto:` and `overlay:` to no screen, an action the script has no function for, a `{name}` nothing gives, two screens of one name or command, `show`, `hide` or `showing` of no screen | a value set but not declared (one that `onPlaceholder` gives must not be), one that nothing uses, a `<value>` that hides a text of `setTexts`, a button that does nothing, `typein` without `ontype`, the command `run`, which is LfsUI Runner's own |
| script | a script or a test that does not compile (with the line), an event written as a `const` | a function named like an event that is none, such as `onLapp`; a setting's title over 90 characters, which the dialog cuts; a text setting named like a key (`..._KEY`, `SECRET`, `PASSWORD`, `TOKEN`, `WEBHOOK`) without `// secret:` |

- A function that a button or an event calls must be a `function` declaration: the runner does not find a `const` or `let`, so that is an error.
- A screen's name counts in any case, as in the program: `goto:shop` finds *Shop*.
- Names are followed where the script writes them out. `show(0, name)` with a variable, or `setValue(0, "row" + r, ...)`, cannot be: declare the values a table uses.
- What a text needs is an estimate from its default values, by the widths of section 4.

### A test
```js
// The test of mine.lfsproj: the HUD after a lap, the menu and its Reset button.

startLfs("BL1");
connectionJoin(0, "me", "Me");
playerJoin(1, 0, "Me", "XFG");
carUpdate({ plid: 1, speed: 50 });

lap(1, 85000, { lapsDone: 2 });
check("the HUD shows the lap", button(200), /1:25\.00/);

typeLine("/i mymenu");
check("the menu opens", button(1), "My menu");
click(5);
check("Reset empties the HUD", button(200), "no lap yet");

// The next run: what the project saved is still there
startLfs("BL1");
```

- **What happens in a race is named as the script's event without its "on"**, and takes the event's parameters: `lap(plid, lapTime, totalTime, lapsDone, fuel)` brings `onLap`.
- **Every parameter can be given by its name**, in an object after the others: `lap(1, 85000, { lapsDone: 2 })`, `gauges({ plid: 1, gear: 3, speed: 120 })`. One left out has the default below; a name there is not is an error. Only `projectMessage`, `shared` and `saveBytes` take theirs in their order alone.
- **When a function returns, the project has taken what it sent**: look at the buttons and messages at once, no waiting. Wait only for time itself: `onTimer` comes every second, and a project may ignore a repeat for some seconds.
- **`startLfs` is a new start of LFS and of the program**: nobody connected, the values as the project file has them. Call it again for a second run.
- **The project's data is the test's own**: `saveData` files and `data.db` are in a new temporary folder that every `startLfs` of the test shares, deleted at its end. The project's real `.data` folder is neither read nor changed.
- **Begin with `fastClock();`**: from there on `wait`, `onTimer`, `setTimeout` and `Date` go by a time of their own, which runs from one event to the next. A test that waits minutes ends in a second, and to the millisecond the same each time.
- **A race drives itself**: `aiDrivers(4)` and `raceStart("race", 3)` are enough for its laps, positions and results ([AI drivers](#ai-drivers)).
- **The test's own code may run 10 s in all**, else it is stopped (*the script ran longer than 10000 ms*). What it calls and waits for does not count. The 10 s go by the clock, so a busy computer uses them up faster: keep heavy sums, such as a search round the whole track at every update, well below.
- **Each run ends with a check of its own**, `no errors in the run`: a script that does not compile or throws fails the test.
- **What many tests need is built in**: checks of what is shown and said (`checkShown`, `checkSaid`, `checkFit`: do the texts fit their buttons), a table's rows, this computer's driver (`joinMe`), a [test circuit](#the-test-circuit) with cars driving on it, and [files as LFS writes them](#files-as-lfs-writes-them). Do not write them again.
- **What several tests share goes in a file of its own**: `include("shared.js")` runs it first. A file that is not beside the project is taken from `.projects`, so a project in another folder finds it too.
- **A test can call the script's functions too** (all of [LfsJsApi.md](LfsJsApi.md) but `setTexts`, `setTimeout`, `setInterval`, `everyDay`, `clearTimeout` and `clearInterval`): `getValue(0, "nickname")`, `showing(0, "Main")`, `trackName()`, `dbQuery("SELECT ...")`, `loadData("users")`.

### What happens in LFS

| Function | What it does; defaults |
|---|---|
| `startLfs(track, host, ids, move, commands)` | LFS starts on the track (`"BL1"`), the project connects and its script loads. `startLfs({ host: true })`: in host mode. `ids: "120-239"`: as with the runner's `ids`; `button` and `buttons` then have LFS's numbers, so find a button by its text. `move: "0,8"`: as with its `move`. `commands: true`: the project's [commands](#commands-and-the-layout) are done |
| `settings({ NAME: value })` | From the next `startLfs` on the constants of the project's script have these values: `const NAME = ...;` at the start of a line, up to its first `;`. Another call replaces them all, `settings({})` takes them back |
| `stopLfs()` | LFS closes. Only needed to look at the saved data after the end; the next `startLfs` and the test's end do it |
| `reload()` | The script is loaded again while LFS runs on, as *Reload all* of LfsUI Runner and *Apply* of the studio do: its variables are new, the sessions, their values and the cars stay, and it is told of them (`onSessionStart`, `onPlayerJoin`). A project with a state by player needs a check after it |
| `setTrack(track)` | LFS changes to another track (`onTrack`). Its layout is empty. In single player it is emptied once more 0.65 s later, as LFS does when the track is loaded: objects placed in `onTrack` are lost. On a server they stay |
| `connectionJoin(ucid, userName, playerName, remote, admin, language)`, `connectionLeave(ucid)` | A connection comes or goes, its cars first. `remote`: another computer's. `language`: of their LFS, `"el"`, which a project in host mode is told (`setTexts`, `playerLanguage`); left out, LFS does not tell it |
| `adminChange(ucid, admin)` | A connection becomes an admin or no longer is one; `isAdmin` knows it 5 seconds later at most. The host, connection 0, is one from the start, in single player too |
| `playerRename(ucid, name)` | A player takes another name, as does the car they drive (`onPlayerRename`) |
| `playerControls(plid, controls)` | How a player steers and what helps them, an array as `carDetails` has it: `playerControls(1, ["mouse", "autoGears"])`. Before they join, or as they change it while driving; a wheel and no helps without it |
| `playerSetup(plid, setup, fuel)` | A guest has *SS* on and drives with this setup (its text, as `onSetup` gives it; `fuel` 50): LFS sends it to the host at once, behind each `playerJoin` and as a race starts, in the car they drive. `null`: off again. As in LFS none comes in single player, of the host's own player or of an AI driver |
| `joinMe(options)` | This computer's driver: connection 0 (`"me"`, `Me`) comes with its car 1. `options` by name as `playerJoin`'s: `joinMe({ car: "XRG" })` |
| `playerJoin(plid, ucid, name, car, inRace, ai, addedMass, restriction, tractionControl, abs, symmetricWheels, fuel, tyres)`, `playerLeave(plid)` | A car joins or leaves (`car` `"XFG"`; a mod by its SkinID, `"1A2B3C"`). `inRace`: it was driving already when the script loaded. From `addedMass` on what `carDetails` tells. A script with `onJoinRequest` is asked first (not with `inRace`): one kept out does not join, `carDetails(plid)` stays `null` |
| `raceStart(kind, laps, minutes)`, `raceEnd()` | `kind` `"race"` (5 laps, or whole hours by `minutes`), `"qualifying"` (10 minutes) or `"practice"`. The cars stay in it. The green light comes 10 s later, 3 s in a qualifying. A race after another one has its grid by the results, as `/start` says |
| `carUpdate({plid, x, y, speed, heading, direction, position, lap, node, flags}, ...)` | One car update of these cars. Places in metres, speed in km/h, degrees 0 = north, anticlockwise; `lap` 1, everything else 0 (`heading` and `direction` as each other). `flags` an array of `onCarFlag`'s that are up. The race functions know a car from its first one on |
| `lap(plid, lapTime, totalTime, lapsDone, fuel)`, `split(plid, split, splitTime, totalTime, fuel)` | Times in ms; `lapsDone` 1; `fuel` in %, `null` for the script when left out |
| `pitLane(plid, what)`, `pit(plid, lapsDone, stops, fuelAdded, tyres, repairs)`, `pitEnd(plid, stopTime)` | `what` `"enter"`; `tyres` and `repairs` arrays as `onPit` gets them, none changed, nothing repaired |
| `penalty(plid, oldPenalty, newPenalty, reason)`, `carReset(plid)` | LFS's numbers: 0, 1 (a drive-through), 1 (by an admin) |
| `contact(plid1, plid2, closingSpeed, approach1, approach2)` | Two cars touch, in m/s, where the first one was updated last. `contact(1, 2)`: car 1 drives at 12 m/s into car 2, standing. LFS names the car with the lower plid first: `contact(4, 3, 9, 9, 0)` comes as `onContact(3, 4, 9, 0, 9)`. The packet `CON`, and `contactLink`, tell what the drivers of `aiDrivers` do with wheel and pedals; of other cars nothing |
| `objectHit(plid, closingSpeed, x, y)`, `hotlapViolation(plid, kind, speed, x, y)` | 5 m/s; `"wall"`, 20 m/s. At the place of an object of `objects()` it is that one that is hit |
| `finish(plid, raceTime, bestLap, lapsDone, stops)`, `result(plid, name, car, position, raceTime, bestLap, lapsDone, penaltySeconds, disqualified)` | `bestLap` 60000, `lapsDone` 5; `position` 0: not in the table |
| `gauges(plid, gear, speed, rpm, throttle, brake, clutch, fuel, lights)` | The dashboard (`onGauges`): gear 1, 1000 rpm, 50 % fuel, no lights |
| `physics(data)` | `onPhysics`, `data` with the fields given, 0 for the others: `physics({ throttle: 1, rpm: 6500, wheels: [{ slip: 0.4 }] })`. Without `plid` it is of this computer's driver |
| `aiInfo(plid, gear, speed, rpm, x, y, heading, direction, lights, data)` | What LFS tells of an AI car (`onAiInfo`); `data` with `z`, `pitch`, `roll`, `acceleration`, `rotation`, 0 for those left out |
| `setup(plid, car, fuel, setup)` | One setup reaches the project now, whoever's it is; `playerSetup` does it as LFS. `setup` its bytes, two hexadecimal digits each |
| `packet(type, fields)` | Any packet of LFS's, by its fields' names as `packetFields` gives them, those left out 0: `packet("VTN", { UCID: 5, Action: 1 })`. Or its bytes as `onPacket` has them, all of them: the first two, its size and type, are filled in. It brings the event of its kind too, where there is one |
| `webAnswer(name, status, text)` | The web answers a request of the project (`onWebAnswer`); `status` 200, 0 for no answer |
| `projectMessage(project, name, data)`, `shared(project, name, value)` | The test plays another project that runs at once: it says something, or sets a shared value (`null`: takes it back) |

### Commands and the layout
- **Commands are only noted** (`messages()`), unless the run began with `startLfs({ host: true, commands: true })`. Then they are done as LFS does them, those a host or an admin types (`typeLine`) too: `/spec`, `/kick`, `/ban`, the penalties `/p_dt` to `/p_clear` (`onPenalty`; before the green light nothing comes of one), `/pitlane`, `/h_mass`, `/h_tres`; `/laps`, `/hours`, `/qual`, `/wind`, `/weather`, `/start`, `/midrace`, `/mustpit`, `/canreset`, `/fcv`, `/cruise`; `/restart`, `/qualify` and `/end`, 3 s after LFS has told of them (1 s in single player) unless `/cv` comes; `/clear`, `/track`, `/axclear`, `/cars` and `/mods` (with `+=`, `-=` too), `/msg`. Use it for a project that sends any: what does it show of a driver who is gone?
- **They go by the user name**, or by the player name without its colours, as for AI drivers, in any case. LFS answers each with the packet `ACR`: `Result` 1, 2 when nobody has the name or as a guest of a server, 3 for a server's command in single player. `/kick` and `/ban` take any name.
- **A new length** (`/laps`) is that of the race that runs too, as in LFS: for the next one send it after `onRaceEnd`. LFS tells it with `STA`, the switches only in `RST` when asked (`TINY`, `SubT` 19). Asked at once a server tells the switches and the cars of before, here for 0.2 s: ask a second after the command. LFS 0.8 has no `/weather`.
- **A car has one penalty**: a new one takes the place of the one before, a drive-through that of 30 seconds too.
- **LFS's packets come as from LFS**, for `onPacket`: in its order, `STA` at each change of what is in it, and its own lines (`MSO`: *Bob connected*, *Bob left the pits*, *AI 1 won the race*). What the project writes is on LFS's screen too and comes back as `MSO`: a message to all or to this computer, and a line `sendCommand` writes into the chat, which calls `onChat`. Every request of a script is answered (`TINY`, `SMALL`), by what there is.
- **In single player LFS tells no user name**: `userName(0)` is empty there until LfsUI has learnt it, and `/spec` takes the player name. `connectionJoin(0, "", "Me")` plays that, as long as nobody else connects and the run is not in host mode: there it is the own connection of a rented server, which has no user name either.
- **The layout is what `placeObject` put on the track**, called by the project or by the test. A project that asks LFS for it (`sendPacket("TINY", { ReqI: 1, SubT: 25 })`) gets it as `AXM`.
- **InSim checkpoints and circles** in it are told of as cars drive there, by `carUpdate` or by themselves: the packet `UCO`. `placeObject(252, 0, 100, 0, { flags: 1 | (8 << 2) })` is checkpoint 1, 8 m to each side; kind 253 is a circle with that radius. A car crosses it from one update to the next, not at its first one, nor as `moveCar` puts it elsewhere.

### AI drivers
The LFS Emulator has drivers for its cars: they race by themselves, and the project gets everything LFS would tell of it. Use them to test whatever a race as a whole shows: positions, gaps, standings, laps to go, who won. For one event with exact numbers (a lap of 1:25.00, a contact, a penalty) use the functions above.

| Function | What it does |
|---|---|
| `aiDrivers(count, skill)` | So many AI drivers of this computer join (`AI 1`, `AI 2` ... in XFGs) and drive; gives their plids. `skill` 1 to 5, the best (5 when left out) |
| `aiDrive(plid, skill)` | A car already in the race drives by itself from now on, whoever's it is: yours, or another player's of `playerJoin`; `skill` 0: no more |
| `aiSpeed(times)` | Their time runs so many times faster than the clock (1 to 1000), until the next `startLfs`. With `fastClock()` it is not needed |

A whole race, with your own car in it:

```js
fastClock();
startLfs("BL1");
connectionJoin(0, "me", "Me");
playerJoin(1, 0, "Me", "XFG");
aiDrive(1, 3); // my car drives by itself, not too well
const rivals = aiDrivers(3, 5); // three of the best join: [2, 3, 4]

raceStart("race", 3); // they start 10 s later, and take 85 s
const won = waitFor(() => messages().some((text) => /has won/.test(text)), 120000);
check("the winner is announced", won);
check("the HUD has my place", plain(button(200)), "P4 of 4");
```

- **What the project gets**: `onCarUpdate` as often as it asked, with positions, `onSplit`, `onLap`, `onCarFlag` (blue), `onFinish` and `onResult`. Their times begin at the green light. The results come together, 1 s after the last car over the line; there are no positions (0) in the first second of a race.
- **A qualifying** goes on for its minutes: a driver's first lap has no time (`lapTime` 3600000, an hour), each better one after it brings an `onResult`, and there is no `onFinish`.
- **Where they drive**: in a test always round the [test circuit](#the-test-circuit), 588 m in about 27 s, whatever the track of `startLfs`. Without a `raceStart` they just do laps, with no finish.
- **The same test gives the same race** to the thousandth of a second, at any `aiSpeed`, so a check can expect exact places and times. A step of `skill` is about half a second a lap; a driver of 1 is lapped by one of 5 after some 12 laps.
- **They move while the test waits** (`wait`, `waitFor`). When the winner is in, the others are still driving: wait for the last thing you check, such as the last `onResult`.
- **With `aiSpeed` alone `Date.now()` runs as ever**: a project that measures time itself then measures too little. With `fastClock()` everything goes by the same time.
- **They react to each other**: they keep to the right half of the road, hold back behind a slower car and overtake it on the left. Now and then one misjudges that and they touch (`onContact`, some 0.3 to 3 m/s), the more the more cars there are. They see a car that `aiControl` drives too, not one of `carUpdate`.
- **They do not pit**, and all drive like an XFG: give a stop, or a contact at a certain moment, with the functions above, while they drive.
- **A script can drive them**: a car of `aiDrivers` (or an AI car after `aiDrive`) that the project's `aiControl` or `setAiInfoInterval` takes goes where its wheel and pedals take it, `onAiInfo` tells of it, and a race start gives it back to its driver. `trackPath()` is the test's circuit. It is a simple car on a flat road: tyres that slide, five gears, less grip beside the road. It shows a script that steers the wrong way, brakes too late or spins; how fast a car is in LFS, only LFS tells.

An example has a longer one, a server in host mode, its guests and AI drivers racing, and `/spec` done by the test: see the [index](.projects/README.md#where-to-find-a-pattern).

A project's script cannot call these functions: they are for tests. In LFS itself the AI drivers are LFS's own.

### What the driver does

| Function | What it does |
|---|---|
| `typeLine(text, ucid)` | A line typed in LFS: `"/i menu"`, `"!menu"`, a chat line (`onChat`) or, by the host or an admin, a [command](#commands-and-the-layout) |
| `click(clickId, right, ctrl, shift, ucid)` | A click on a button that is shown; one that is not, or not to click, is an error, which ends the test. On one to type in it only opens LFS's dialog: the project hears nothing |
| `typeIn(clickId, text, ucid)` | A text typed into a type-in button, as much of it as the button takes |

In both a text or a pattern can stand for the `clickId`: `click("Close")`, `typeIn(/^Name/, "Bob")`. It is the first button to click (or to type in) with that text on the player's screen, colour codes left out.

A `^` that is typed comes twice, here and behind `/i`, as LFS sends it: `typeIn(5, "^1Bob")` gives the script `"^^1Bob"`, which a button shows as it was typed.

They come from ucid 0 when none is given. In host mode any player can: `typeLine("/i menu", 5)`, `click("Close", { ucid: 5 })`.

### Looking and checking

| Function | What it gives |
|---|---|
| `button(clickId, ucid)` | The text of a button on the screen, colour codes and all; `null` when it is not shown |
| `buttons(ucid)` | Every button shown: `{clickId, left, top, width, height, style, typeIn, text}`, in LFS's units |
| `find(text, ucid)` | The `clickId` of the first button with the text, or matching the pattern, colour codes left out; `null` for none |
| `texts(ucid)` | The texts shown, colour codes left out, in the order of their IDs |
| `plain(text)` | A text, or an array of them, without its colour codes |
| `messages(clear)` | What the project sent so far, oldest first: messages, and commands as typed (`"/spec me"`). `messages({ clear: true })` empties the list after |
| `toldProjects(clear)` | What the project told others with `tellProjects`, oldest first: `{ name, data }` each; `clear` as above. Its shared values: `getShared` |
| `sentPackets(clear)` | The packets the project sent with `sendPacket`, oldest first: `{ type, data }` each, `data` its bytes with size and type (`packetFields(type, data)` gives their names); `clear` as above. The LFS Emulator does them as LFS (messages, lights, camera, buttons, objects, the grid, cars, mods, handicaps, what is asked), but for the screen, screenshots, replays and keys |
| `webRequests(clear)` | What the project asked the web for with `webRequest`, oldest first: `{ name, data: { url, method, headers, body } }` each; `clear` as above. Nothing is sent. The test allows an address with `settings({ WEB_DISCORD: true })` |
| `sounds(clear)` | What the project let be heard, oldest first, `{ name, data }` each; `clear` as above. `"say"` with `{ text, language, urgent, volume, speed }`, `"playSound"` with `{ file, volume }` or `{ tone, ms, volume }`, `"sendMessage"` with `{ ucid, text, sound }` for a message with a sound. In a test nothing is heard, and no file is needed |
| `carUpdateInterval()` | The ms between car updates the project asked for with `setCarUpdateInterval`; without that the program's own, which differs between LfsUI Runner and LfsUI Studio |
| `aiInput(plid, control)` | What the project gave a control of an AI car last, as `aiControl` takes it, `null` for nothing. Also `"aiInfoInterval"` in ms and `"aiHelp"` (LFS's bits: 8 automatic gears, 64 brake help, 512 automatic clutch) |
| `camera()` | The car this computer's camera is on and how: `{ plid, view }`, `view` as `viewCar` takes it (`"driver"` at first), or `"free"` with the values of `setCamera`, `ms` too. To play a player who chooses a car call `viewCar` in the test |
| `movedTo(plid)` | Where the project put a car last with `moveCar`: `{ x, y, heading, repaired }`, `null` for nowhere |
| `lights(number)` | The bulbs that are on of the track's start lights, or of a layout's by their number: `["red1", "red2"]`; `null` while LFS switches them |
| `objects()` | Every object on the track that the project placed, oldest first: `{ kind, color, x, y, heading, z }` each |
| `saveLayout(name)` | What stands on the track, saved as a layout in the project's data folder of the test: for its `loadLayout(name)`, which in a test finds no file of LFS's |
| `saveDatabase(file, sql)` | An SQLite file in that folder, made by the SQL (`CREATE TABLE ...; INSERT ...`): for the project's `dbQueryFile(file, sql)` |
| `saveBytes(file, bytes)` | A file of these bytes (an array of 0 to 255) in that folder: for the project's `loadSetup`, `loadReplay`, `loadLap`, `loadTrackShape` and `loadCarInfo`, which in a test find no files of LFS's. The bytes of LFS's own come from [these functions](#files-as-lfs-writes-them) |
| `drawings()` | What the project draws over LFS, in the order it lies over each other: `{ name, x, y, rotate, scale, opacity, shapes }` each: where `moveDrawing` has it at that moment, and `shapes` as given to `draw` |
| `savePicture(name, ucid)` | A picture of a player's screen as it is now, the buttons and what the project draws over them (on the screen of ucid 0), 1280 x 720 pixels. Gives the PNG file's name with its folder, which the log tells too; it is there after the test. The assistant's `show_screen` shows it by its `name` |
| `runLog()` | The run's log lines since `startLfs`, without their time: the script's `log()` lines, sessions, screens, clicks, commands |
| `check(name, value)` | Passes when the value is truthy |
| `check(name, value, expected)` | Passes when the value is `expected` or matches it, a regular expression; an array when one of its items does. A failure prints both |
| `checkShown(name, expected, ucid)`, `checkNotShown(name, unexpected, ucid)` | A button shows the text or matches the pattern, colour codes left out: now, or within 1.5 s, as a HUD follows every second; none does now |
| `checkButton(name, clickId, expected, ucid)` | The text of this button, colour codes left out |
| `checkSaid(name, expected)`, `checkNotSaid(name, unexpected)` | One of `messages()` is the text or matches the pattern, colour codes left out; none does |
| `checkNear(name, actual, expected, within)` | A number no further than `within` from `expected` |
| `checkFit(name, ucid)` | Every text shown is readable in its button, by the widths of section 4, and none still has a `{name}`, `undefined` or `[object Object]` in it |
| `textProblems()` | What is wrong with the texts of `setTexts`: a language one lacks, a `{name}` that is not in the English one; `""` for nothing |
| `tableRows(firstId, columns, rows, ucid)` | The rows of a table of buttons, each the texts of its cells with spaces between, empty rows left out. Its IDs go from `firstId` (100), `columns` (10) of them to a row, `rows` (8) |
| `fastClock()` | Before `startLfs`: until the test ends time passes at once wherever the test waits, for the test and the project (`onTimer`, `setTimeout`, `Date`, `formatDateTime`, SQL's `now`). Code itself takes none of it: a loop that only looks at `Date.now()` never ends, let it `wait` |
| `wait(ms)`, `waitFor(condition, ms)` | Lets time pass; until the condition, a function, is true (at most `ms`, 3000), and gives whether it was |
| `print(text)` | Prints a line of its own |

### The test circuit
Two straights of 200 m and two left half turns of 30 m radius, driven from the start of the first straight, north. The splits are 200 and 394 m after it. The AI drivers and `trackPath()` of a test have the same one.

| Function | What it does |
|---|---|
| `ovalPlace(metres, right)` | The place so many metres after its line, and `right` metres to the right of it: `{x, y, direction}` |
| `ovalCar(plid, metres, speed, right, position, lap)` | A car there, for `carUpdate`; `lap` follows from the metres when left out |
| `driveFor(ms, cars, step)` | Sends for `ms` what the function `cars(gone)` gives, a car or an array of them, every `step` (40 ms): `driveFor(5000, (ms) => ovalCar(1, 0.06 * ms, 216))` |
| `ovalSize()` | `{length, straight, radius}`, in metres |

### Files as LFS writes them
For the test of a project that reads LFS's own files. Each function gives the bytes for `saveBytes`, under a name with the extension:

```js
saveBytes("night.mpr", replayFile({ track: "BL1", results: [{ name: "Ann" }, { name: "Bob" }] }));
saveBytes("XFG_mine.set", setupFile(text)); // the text of onSetup
saveBytes("fast.raf", lapFile({ track: "BL1", points: [{ speed: 100, trackDistance: 0 }] }));
```

| Function | What it makes |
|---|---|
| `setupFile(setup, version)` | A setup (`.set`) from its text, as `onSetup` gives it; `version` 2 |
| `replayFile(race)` | A replay: a server's (`.mpr`) when `race` has `results`, else one of single player (`.spr`). Fields as `loadReplay` names them, but `laps`, which is LFS's number: 1 to 99, from 191 on hours |
| `lapFile(lap)` | A lap (`.raf`): `points` and the fields as `loadLap` names them |
| `carInfoFile(car)` | A car (`_info.bin`), the fields as `loadCarInfo` names them; those left out, of its `wheels` too, are an XR GT's with its road setup. As many wheels as given, `wheels: [{}, {}, { stiffness: 40 }, { stiffness: 40 }]`, four without |
| `binaryFile(size)` | A file of any other kind, or a damaged one: so many bytes of 0. `text(at, text)` and `u8`, `i8`, `u16`, `i16`, `i32`, `u32`, `f32`, each `(at, ...values)`, put values at a place and can be joined; `bytes()` gives them all: `binaryFile(200).text(0, "LFSSMX").i32(60, 1).bytes()` |

A field left out has a usual value. For a file cut short, `slice` the bytes.

### Files and parameters

A `.js` that checks no project but does a job, a tool, is run the same way: one that makes a report of some files, say. The project it belongs to is the one named before the first dot: `mine.report.js` is a tool of `mine.lfsproj`.

| Function | What it does |
|---|---|
| `include(file)` | Runs a script: its functions and constants are there from then on. A file beside the project comes first, else the one in `.projects`. An error in one of its functions names it: `(shared.js line 42) (line 3)`, the last being the test's line that called it |
| `readFile(file)` | The text of a UTF-8 file, as `saveData` writes them too; `null` for none |
| `listFiles(mask)` | The files of a mask (`"*.lfsproj"`), with their folder |
| `param(name, value)` | `name=value` of the command line, a text; `value` when it is not there |
| `fullPath(file)` | A path as typed on the command line made whole |

A file without a folder is beside the project, a path of `fullPath` starts from the current folder.

A tool is a script like a test in a file of its own, `<project>.<what>.js`: `LfsUIRunnerCon.exe .projects\mine.report.js` runs it on the project of its name, `project=` on another one. Its files are beside itself.

A guest's own computer is a connection that is not `remote`; its session is ucid 0 whatever its number in LFS. Test a project for a server that way (this computer 3, another 1 with `remote`, the host 0). A host is the same without host mode ([LfsJsApi.md](LfsJsApi.md), "Whose screens"): only what a `sendCommand` does on the server differs. For a project meant for host mode test both: with `startLfs({ host: true })` look at each player's own screen (`button(200, 5)`); a message shows whose it is (`"5: text"`, `"255: text"`). The LFS Emulator notes commands and does not act on them unless told to ([Commands and the layout](#commands-and-the-layout)): without that the test itself sends the car away after `/spec`, with `playerLeave`.

### In LFS
From inside LfsUI Studio call `run_in_lfs`, once the test passes, for what the test cannot show: how it looks and feels beside LFS, and what LFS or a server does about the commands and packets it sends.

- `project` lists the servers: the LFS on this computer, a host of the user's, a rented one. The user is asked the first time for each. Name the `server` each time: without it the project runs on the one chosen in the studio.
- Try it on this computer's LFS first. On a server in host mode every player there sees the project and is reached by its commands: say what it will do before you run it there, and call `stop` as soon as you are done.
- **Your run works on a copy** of the project's data and settings on that server, deleted as it ends: lap records, accounts and what the script saves stay as the user had them. Only when they want to keep what the run saves, say with `keep_data` that it is to work on the data itself; they are asked about that too. What goes elsewhere is real in both: LFS, a web address, a Discord channel.
- Use the project as a player does: `type_in_lfs` for its commands, `click_button` and `type_in_button` for its buttons. After each `show_screen` with `running` has what the project shows now, its texts as they are, and the buttons with their IDs; `messages` has the log.
- `screenshot_lfs` is LFS's own window: how the project looks over the game, what LFS writes on its screen. It shows the LFS on this computer, whichever server the project runs on, and not one that is minimized. Take one when the other picture does not tell: the chat and the players' names are on it.
- You are this computer's player, on a server in host mode the host: you cannot click for another player, nor in the menu of `showSettings`. For LFS's own menus and commands, a race to try the project in, and driving see [Acting in LFS yourself](#acting-in-lfs-yourself).
- `reload_project` loads a changed script into the run.
- What the project writes to a player (`sendMessage`) is on LFS's screen for some seconds and not in `messages`: take `screenshot_lfs` at once, or have the script `log` it too while you try it.
- When `run_in_lfs` has started LFS close it with `close_lfs` once you are done, unless the user wants to go on with it. An LFS the user started stays open.

Not from inside the studio open the project in LfsUI Studio and choose Run > Run in LFS, with breakpoints in the script editor if needed. When you change the file of a project that is open there, the studio asks its user to read it again as they come back to it (without a question when it has started you, unless they have changes that are not saved).

### Acting in LFS yourself
In the real LFS nothing is closed to you: beside the project you may use LFS itself, its commands, menus and cars, by your own means. `run_in_lfs` runs the project; what LFS is to do around it (a track, AI drivers, a race, a click in its menus) you do from your shell, on Windows with `lfs.ps1` beside this guide:

```powershell
. 'C:\...\LfsUI Studio\lfs.ps1'                       # its functions are there from then on, in this one call of the shell
Send-Lfs '/sp', '/track BL1', '/laps 3', '/ai', '/ready'; Start-Sleep 7
Drive-Lfs -Lap 2 -Stop                                  # the AI driver's car goes round once and stops
Get-Lfs; Save-Lfs "$PWD\now.png"; $LfsTcp.Close()
```

| Function | What it does |
|---|---|
| `Send-Lfs lines` | Commands, a second apart; a line without `/` is chat. All are in [LFS's manual](https://en.lfsmanual.net/wiki/Commands). Look with `Get-Lfs` or at a picture whether it was done |
| `Get-Lfs`, `Get-LfsCars` | The track (the one chosen last, also when none is loaded yet), the number of cars and what runs; where each car is, its speed, heading and lap |
| `Save-Lfs file` | A picture of the LFS window, as `screenshot_lfs`, which is simpler when you have it. Into a folder you may read, and deleted when you have looked |
| `Click-Lfs x y`, `Press-Lfs key` | A click in LFS, in its units (0 to 200 from the left and the top, as in a layout): take a picture first. A key by its Windows code: 27 is Esc |
| `Drive-Lfs` | Drives an AI driver's car along the track: `-Seconds`, or `-Lap` (until it begins that one: 2 for one lap from the start); `-Top` km/h; `-Grip`, 5 is careful, 6.5 quick, from 8 on a strong car spins; `-Plid` which car, else the last that came; `-Stop`. It follows a slower car ahead, or passes it where there is room. Gives its lap and position, its fastest speed, how far it was off the line, whether it spun or got stuck, and its contacts |

- **After a fresh start LFS has no track loaded**, though it names one. `/ai` and `/ready` do nothing then, without an error: send `/sp` and `/track` first, each time, also for the track it names. Nothing has to be waited for after it.
- **Driving**: you are too slow to steer step by step, so `Drive-Lfs` does it. AI drivers it does not drive race by themselves, which is enough for laps, positions and pit stops. They have the car the player has chosen: `/car XFG` before `/ai` (put back the one there was). Driving blocks the shell until it ends: for two cars at once, or to look meanwhile, run it in a second process. `/ai <name>` with the player's name gives the AI driver that name; a project can tell it from the player all the same (`ai`). For other manoeuvres there are `moveCar` and `aiControl` ([LfsJsApi.md](LfsJsApi.md)), in a small project of your own beside the user's.
- **The player's own car** is steered by the real mouse, when LFS is set so: you would take it from your user. Do that only when they ask for it, and tell them before.
- LFS need not be in front for any of this. As it starts it comes to the front and takes the mouse. Started by `run_in_lfs`, or by `lfs.ps1 -Start` when you have no studio, it is put behind the user's window again at once: start it in no other way.
- **On another server** (its address, port and admin password are in the file of the servers, `server.ini`, unless `project` names another one) every command works too, `/kick` and `/ban` with them. Real people may be driving there: ask your user once before the first command, saying what you will do. Read the password in your script (`lfs.ps1 -Address -Port -Admin`), never write or show it. Windows, keys and pictures are for the LFS on this computer alone.
- Put back what you changed, and ask before you close an LFS the user started.
- A sandbox may keep your shell from the network or from LFS's window: tell your user then, and use the studio's tools.

## 9. Deliverables for a new project

**Something new**: before you suggest or start a project read the [index](.projects/README.md) and look at the projects in the folder. Avoid one similar to what is there: suggest another idea, or to extend the one that comes close. When the user wants it all the same, say which one is similar and go on.

Two files in `.projects`, the folder beside this guide, and a line in its index (a project of the user's own kept in another folder, as when this one cannot be written to, needs no line):

- `<name>.lfsproj`: the project, as above, its script in sections with the settings first, and its test (section 8), with its last run passing, and no error of the static checks. A name of its own: a project of an existing name replaces that example.
- `<name>.md` (UTF-8; LF line ends are fine), with these sections:
  1. a title (`# The <Name> project`) and what it does, in a paragraph;
  2. `## Running`: in LfsUI Studio and with LfsUI Runner, and what needs a host (a `sendCommand` acting on the server, such as `/spec user`, needs this LFS to be the host: [LfsJsApi.md](LfsJsApi.md), "Whose screens"), and whether it is for host mode;
  3. the rules or features (a list or a table);
  4. `## Screens`: a table of screen, kind, how it opens, what it shows; left out by a project without screens, which may be one: it serves other projects, or only writes messages;
  5. the data it keeps and where: `saveData` files or the database's tables, in `<name>.data\<server>` beside the project;
  6. `## The script`: a list of its sections and their main functions;
  7. `## Test`: what its test checks and its number of checks.
- [README.md](.projects/README.md) of the folder: a line for the project in the table it fits, linked to its readme: what it does, what its script shows. Nothing looks whether it is there: look yourself.

**For the [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub)**, when the user wants to share it: an `<about>` (section 2), in it `needs` with the version of LfsUI it is made with (*Help > About* shows it: ask the user; nobody with an older one can install it), a name of small letters, digits and `-` that no example has, the readme and a test with checks. Ask the user for the author's name and the licence. They hand it in themselves (*File > Share in LfsUI Hub*).

Comments in the script describe what the code does and why, in technical terms.
