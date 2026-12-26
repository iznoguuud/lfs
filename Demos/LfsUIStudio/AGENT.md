# Writing LfsUI projects: a guide for AI agents

An LfsUI project (`.lfsproj`) is one XML file that holds in-game screens for Live for Speed (LFS) and a JavaScript script that drives them. [LfsUI Runner](LfsUIRunner.md) runs it next to LFS; [LfsUI Studio](LfsUIStudio.md) edits it, runs it and debugs its script and its test. This guide holds what you need to write a correct project by hand, test it without LFS and document it.

Working examples are in the `.projects` folder LfsUI Studio installs beside this guide, each a `<name>.lfsproj`, its test in it (section 8), with its `<name>.md`. [README.md](.projects/README.md) there is their index: what each one does, what its script shows, and where to find a pattern. This guide holds all a project needs without them.

**To convert a module of GIS Hub**, or another program made with Godot InSim, read [FromGodot.md](FromGodot.md) too, beside this guide: what stands for what. **For a script of LFSLapper** (`.lpr`), or a server that ran it, that is [FromLapper.md](FromLapper.md).

**Check, test and run with LfsUI Studio when it has started you**: you then have the tools of the server `lfsui`, which are the studio itself ([In LfsUI Studio](#in-lfsui-studio)). LfsUI Runner Console (`LfsUIRunnerCon.exe`) is only for an agent that was not started from inside LfsUI Studio: every command with it in this guide is meant for that case.

## 1. What runs, and how

- **Connecting**: LFS opens InSim on a port (`/insim=29999`). LfsUI Runner connects to the LFS on the same computer, sends the screens as InSim buttons and calls the script for what happens. It comes as a window, `LfsUIRunner.exe`, with a list of projects: those that are on run with *Run in LFS* (pressed again it ends the run); it shows their log (*Debug log* off: only the scripts' lines and the program's) and a race map, and *Reload* (F5) reads the projects and their scripts again. And as a console program, LfsUI Runner Console, `LfsUIRunnerCon.exe`: it runs a project given on its command line, or several at once, else what it ran last, connects at once, writes its log to the console (`debug=0` on the command line: only the script's lines and the program's) and ends with Q or Ctrl+C; R reloads the project and its script, D switches the debug log; `LfsUIRunnerCon.exe /?` shows its help. It also runs a project's test, without LFS (section 8).
- **The script**: what it gets and calls, when its events come (at connect, its lifetime) and whose screens it reaches (this computer's connection alone, ucid 0, every other one -1; or, in host mode, every player of the server) are in [LfsJsApi.md](LfsJsApi.md), the script's API, beside this guide. Read it whole before writing a script.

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
- **Order**: the `<value>` elements, then the `<screen>` elements, then `<script>`, then `<test>`, then `<debug>`. The root has no attributes.
- **`<value name value>`**: a value every connection starts with. Nothing requires a declaration (`setValue`, `setGlobal` and `set:` take any name), but declare every value a text uses (`{name}`): it gives the text before the script sets it, documents the name, and lets the studio list it.
- **`<screen>`**: `name` (unique; what actions and the script name), `kind` (`menu` or `overlay`), `command` (optional, unique, any case: `/i command` or `!command` shows it), `autoshow="1"` (shown to every connection at start; usually the overlays). Its `<ui>` holds the layout.
- **`<test>`**: the project's test, a script of its own (section 8). LfsUI Runner does not run it with the project.
- **`<debug>`**: LfsUI Studio's breakpoints and watches of the script and the test, by their line numbers. Leave it out of a project you write. After changing the lines of a script by hand, remove it.

## 3. The script

The script's API, every event with its arguments, every function it calls, its texts and its database, is [LfsJsApi.md](LfsJsApi.md), beside this guide.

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
- **Drawings** (`draw`) are for what buttons cannot show: dials, lines over time, a small map. Texts and what is clicked stay buttons. Look at them in LFS: `show_screen` shows buttons only.
- **Tables**: one text element per cell. Name each cell's value by table, row and column: `b1n`, `b1t`... for row 1 of a board.

## 5. Values

- A screen's `{name}` takes, in order:
  1. the connection's value (`setValue`);
  2. the project's value (`setGlobal`, or the `<value>` default);
  3. `{user}` and `{player}` (the connection's LFS user and player name);
  4. the script's `onPlaceholder(ucid, name)`, `name` as written in the text.
- A name none of them gives stays as written.
- The texts are worked out again whenever the connection's buttons are: after any value of it changes, or a screen shows. So `onPlaceholder` suits texts computed when shown; for data that changes, set values.
- What the script does with values (`setValue`, `setGlobal`, strings only, what is sent when) is in [LfsJsApi.md](LfsJsApi.md).

## 6. Commands

- `run` is LfsUI Runner's own command (`/i run` lists and switches the projects, `/i run move` moves their drawings, in LfsUI Studio too): give a project's another name. The static checks tell one that has it.
- `/i name params` typed in LFS (any mode), or `!name params` (the prefix LfsUI Runner sets), is a command. `/i !name` counts as `/i name`.
- The script's `onCommand(ucid, name, params)` runs first, `name` as typed (compare `name.toLowerCase()`). Return `true` when it handled the command.
- Otherwise a screen whose `command` is that name (any case) shows. For an overlay that only shows it: a toggle (`/i hud` on and off) belongs in `onCommand`, with `showing`, `show` and `hide`.
- To fill a menu before it shows, give the screen no `command`. Handle the name in `onCommand`, set the values, then `show(ucid, 'Name')`. Do the same in the button functions that open it, in place of `goto:`.

## 7. Patterns from the examples

- **Formatting**: Prettier's default style: 2-space indent, double quotes, semicolons, lines up to the script editor's right margin (Tools > Options; 120 characters by default), trailing commas where lines break, arrow parameters in parentheses (`(x) => x * 2`).
- **Settings first**: every tunable number as an UPPER_CASE constant at the top, with its unit in a comment. Then the state, then the functions in sections (`// ---- Name`). Those a user may want to change (prices, points, times, limits; five to fifteen, not the thresholds of the code) are settings: `const TOW_PRICE = 150; // setting: Price of a tow, $ [0 to 10000]` ([LfsJsApi.md](LfsJsApi.md), "Settings"). The texts and rules follow them: write no `$150` into a screen, and see that the script works with every value its brackets allow.
- **State by key**:
  - `const sessions = {}` by ucid: fill in `onSessionStart`, delete in `onSessionEnd`.
  - `const cars = {}` by plid: fill in `onPlayerJoin`, delete in `onPlayerLeave`.
- **Race starts**: `onRaceStart` comes for a restart too, in the middle of a lap. Clear there what belongs to the lap in progress; the cars come with no new `onPlayerJoin`.
- **Cars driving already**: when the script loads, the cars in the race come as `onPlayerJoin` with `inRace` true; their lap now was not seen whole (no splits, violations before the script). Treat that lap as partial and say so on the screen ('partly seen'). A car the script never heard of (rare) can be made on its first `onCarUpdate` from `driverName`, `carModel`, `driverUCID`.
- **Car updates are frequent**: `onCarUpdate` runs for every car 10 times a second by default in LfsUI Runner, 33 times in LfsUI Studio. Keep it light: update the car's state there, and refresh HUDs in `onTimer` (once a second) or after an event, not on every update. Call `setCarUpdateInterval` in the script's top-level code when it needs another rate.
- **Own drivers only**: a connection's AI drivers share its ucid. Treat a car as the connection's own only when `onPlayerJoin`'s `ai` is false. Check `ucid >= 0` before telling a driver anything. Another computer's drivers (ucid -1, without host mode) cannot see the screens, type commands or be named in `/spec`: give them accounts or ranks only where that makes sense without them seeing it (lap records do, a shop does not).
- **Bursts**: one contact or wall hit can arrive several times in a row. Ignore repeats of the same key within a few seconds:
  ```js
  function repeated(key) { const now = Date.now(), again = lastTime[key] !== undefined && now - lastTime[key] < REPEAT_TIME; lastTime[key] = now; return again; }
  ```
- **For some seconds, or a little later**: `setTimeout(hide, 5000, ucid, "News")`, and `clearTimeout` when it is shown anew or its player leaves ([LfsJsApi.md](LfsJsApi.md), "Later, and again and again"). Do not count seconds in `onTimer` for it: that is for what goes on all the time, such as a HUD. Steps after one another are clearest as an `async` function with `await`.
- **Tables**: build each row as an object of its columns, then one helper sets them:
  ```js
  function setRow(ucid, prefix, r, columns) { for (const c in columns) setValue(ucid, prefix + r + c, columns[c]); }
  ```
  Use an all-empty row object for rows past the data.
- **Menus filled when they open**: see section 6. After a change, refresh only menus that are `showing(...)`.
- **Global vs per connection**: standings everyone sees go in `setGlobal`; a driver's own figures go in `setValue(ucid, ...)`.
- **Languages**: a project for a server can write to each player in the language of their LFS ([LfsJsApi.md](LfsJsApi.md), "Languages"). Keep all texts in one table, each with its languages beside each other and `{name}` for what is put in: `kick: { en: "{name} was kicked: {why}", el: "..." }`, English always there; a function only where the words depend on a number. A screen's fixed texts become values, set as it opens. In the test let a player with that language see each screen, with `checkFit`: another language's words are often longer.
- **Working with other projects**: when another project may run at once, use what it offers and do without it otherwise: `getShared("bank")` tells whether there is one ([LfsJsApi.md](LfsJsApi.md), "Projects that work together"). Say in the readme which messages and shared values a project knows.
- **Saving**: keep a flag such as `unsaved`. Save when it is set every N `onTimer` ticks, when a connection leaves, and right after money changes hands; nothing runs when the script stops ([LfsJsApi.md](LfsJsApi.md), "When the events come"), so the last few seconds are lost at most. With the database, write each change at once. Use `saveData(name, JSON.stringify(...))` inside `try`, and load with `JSON.parse(loadData(name) || '{}')` inside `try`.
- **Per-track data**: take it in `onTrack`, and key it by the first two letters of the track's name so that every configuration of a track shares it: `BL` Blackwood, `SO` South City, `FE` Fern Bay, `AU` Autocross, `KY` Kyoto Ring, `WE` Westhill, `AS` Aston, `RO` Rockingham, `LA` Layout Square. This guide lists no coordinates of places; an example has some, measured on South City, Westhill, Kyoto and Aston (cameras, stations, stops: `TRACKS` in the [index](.projects/README.md#where-to-find-a-pattern)). For others give a `/i where` command that tells a car's `x`, `y`, so places can be measured in LFS and added; a project whose places are not measured says so in its readme. Lap times and records, unlike places, belong to the full name (`BL1` and `BL1R` differ).

## 8. Testing

A test is JavaScript in the project's `<test>` section that plays what happens in LFS and checks what the project does about it. It runs in the **LFS Emulator**: the project runs as next to LFS, but no LFS is needed, no port is used, and the LFS running on the computer is never touched. `insim.ini` is not read, so a test runs the same everywhere. Each check gives a `PASS` or `FAIL` line, and errors of the script are shown too.

### In LfsUI Studio
When LfsUI Studio started you (*Tools > AI assistant*, *File > New project with AI*), use its tools and nothing else to check, test and run, never `LfsUIRunnerCon.exe`:

| Tool | What it does |
|---|---|
| `project` | What is open, what runs, what the user looks at. Call it first |
| `open_project` | Opens a project: a new one as soon as its first version is written. Go on with it in the studio |
| `read_project` | The script, the test or the whole file as the studio has it, changes that are not saved too |
| `reload_project` | Shows what you changed in the file: after each change. Tells when the script or the test does not compile |
| `show_screen` | A picture of a screen as a player sees it, with the overlays shown at start (`alone`: without them). Look at it after you made or changed one: is it clear, aligned, readable? |
| `check` | The static checks below, on the project as it is open |
| `run_test` | Runs the test: what failed, and the total |
| `messages` | The studio's last messages: the log of the test or of the run in LFS |
| `run_in_lfs`, `stop` | Runs the project in LFS, which is started when it is not running; its user is asked. Ends the run or the test |
| `save_project` | Writes changes the user has not saved to the file, before you change it |
| `resume_work` | The project is read only for its user while you are connected. Only after they have taken it over and then told you to go on |

The user edits the test there as well (*Test* on the tool bar over the editor), runs it (*Run > Run test*) and debugs it with breakpoints (F9).

### Not from inside LfsUI Studio
Without these tools use [LfsUI Runner Console](LfsUIRunnerCon.md). It runs the test of a project file, and does all static checks, naming the line of each fault:

```
LfsUIRunnerCon.exe .projects\mine.lfsproj test=1
LfsUIRunnerCon.exe .projects\mine.lfsproj check=1
```

The exit code is the number of checks that failed, or of errors (0: all is well); `debug=1` prints a test's whole log.

### Static checks
What the tool `check`, *Project > Check* in LfsUI Studio and `check=1` look at. They read the project and do not run it: a name misspelled inside a function shows only in a test.

| Check | Errors | Warnings |
|---|---|---|
| xml | what does not parse (with the line), no `<project>`, unknown parts, a kind other than menu and overlay | a BOM, LF line ends, attributes on the root, parts out of order |
| ids | an ID used twice in a screen or outside 0 to 239; one an overlay shares with a menu or another overlay | |
| layout | numbers outside 0 to 400, an element past the screen, a style outside 0 to 255, a button to click or type in without the style's 8, a text over 240 bytes | an element outside its panel, a text too long for its width, a menu that nothing closes |
| references | `goto:` and `overlay:` to no screen, an action the script has no function for, a `{name}` nothing gives, two screens of one name or command, `show`, `hide` or `showing` of no screen | a value set but not declared, one that nothing uses, a button that does nothing, `typein` without `ontype`, the command `run`, which is LfsUI Runner's own |
| script | a script or a test that does not compile (with the line), an event written as a `const` | a function named like an event that is none, such as `onLapp` |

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
- **Every parameter can be given by its name**, in an object after the others: `lap(1, 85000, { lapsDone: 2 })`, `gauges({ plid: 1, gear: 3, speed: 120 })`. One left out has the default below; a name there is not is an error.
- **When a function returns, the project has taken what it sent**: look at the buttons and messages at once, no waiting. Wait only for time itself: `onTimer` comes every second, and a project may ignore a repeat for some seconds.
- **`startLfs` is a new start of LFS and of the program**: nobody connected, the values as the project file has them. Call it again for a second run.
- **The project's data is the test's own**: `saveData` files and `data.db` are in a new temporary folder that every `startLfs` of the test shares, deleted at its end. The project's real `.data` folder is neither read nor changed.
- **Begin with `fastClock();`**: from there on `wait`, `onTimer`, `setTimeout` and `Date` go by a time of their own, which runs from one event to the next. A test that waits minutes ends in a second, and to the millisecond the same each time.
- **A race drives itself**: `aiDrivers(4)` and `raceStart("race", 3)` are enough for its laps, positions and results ([AI drivers](#ai-drivers)).
- **The test's own code may run 10 s in all**, else it is stopped (*the script ran longer than 10000 ms*). What it calls and waits for does not count. The 10 s go by the clock, so a busy computer uses them up faster: keep heavy sums, such as a search round the whole track at every update, well below.
- **Each run ends with a check of its own**, `no errors in the run`: a script that does not compile or throws fails the test.
- **What many tests need is built in**: checks of what is shown and said (`checkShown`, `checkSaid`, `checkFit`: do the texts fit their buttons), a table's rows, this computer's driver (`joinMe`), and a [test circuit](#the-test-circuit) with cars driving on it. Do not write them again.
- **What several tests share goes in a file of its own**: `include("shared.js")` runs it first. A file that is not beside the project is taken from `.projects`, so a project in another folder finds it too.
- **A test can call the script's functions too** (all of [LfsJsApi.md](LfsJsApi.md) but `setTimeout` and `setInterval`): `getValue(0, "nickname")`, `showing(0, "Main")`, `trackName()`, `dbQuery("SELECT ...")`, `loadData("users")`.

### What happens in LFS

| Function | What it does; defaults |
|---|---|
| `startLfs(track, host, ids, move)` | LFS starts on the track (`"BL1"`), the project connects and its script loads. `startLfs({ host: true })`: in host mode. `ids: "120-239"`: as with the runner's `ids`; `button` and `buttons` then have LFS's numbers, so find a button by its text. `move: "0,8"`: as with its `move` |
| `settings({ NAME: value })` | From the next `startLfs` on the constants of the project's script have these values: `const NAME = ...;` at the start of a line, up to its first `;`. Another call replaces them all, `settings({})` takes them back |
| `stopLfs()` | LFS closes. Only needed to look at the saved data after the end; the next `startLfs` and the test's end do it |
| `reload()` | The script is loaded again while LFS runs on, as *Reload* and *Apply* do: its variables are new, the sessions, their values and the cars stay |
| `setTrack(track)` | LFS changes to another track (`onTrack`) |
| `connectionJoin(ucid, userName, playerName, remote, admin, language)`, `connectionLeave(ucid)` | A connection comes or goes. `remote`: another computer's. `language`: of their LFS, `"el"`, which a project in host mode is told (`playerLanguage`); left out, LFS does not tell it |
| `adminChange(ucid, admin)` | A connection becomes an admin or no longer is one; `isAdmin` knows it 5 seconds later at most |
| `playerRename(ucid, name)` | A player takes another name, as does the car they drive (`onPlayerRename`) |
| `joinMe(options)` | This computer's driver: connection 0 (`"me"`, `Me`) comes with its car 1. `options` by name as `playerJoin`'s: `joinMe({ car: "XRG" })` |
| `playerJoin(plid, ucid, name, car, inRace, ai, addedMass, restriction, tractionControl, abs, symmetricWheels, fuel, tyres)`, `playerLeave(plid)` | A car joins or leaves (`car` `"XFG"`; a mod by its SkinID, `"1A2B3C"`). `inRace`: it was driving already when the script loaded. From `addedMass` on what `carDetails` tells. A script with `onJoinRequest` is asked first (not with `inRace`): one kept out does not join, `carDetails(plid)` stays `null` |
| `raceStart(kind, laps, minutes)`, `raceEnd()` | `kind` `"race"` (5 laps, or whole hours by `minutes`), `"qualifying"` (10 minutes) or `"practice"`. The cars stay in it |
| `carUpdate({plid, x, y, speed, heading, direction, position, lap, node, flags}, ...)` | One car update of these cars. Places in metres, speed in km/h, degrees 0 = north, anticlockwise; `lap` 1, everything else 0 (`heading` and `direction` as each other). `flags` an array of `onCarFlag`'s that are up. The race functions know a car from its first one on |
| `lap(plid, lapTime, totalTime, lapsDone, fuel)`, `split(plid, split, splitTime, totalTime, fuel)` | Times in ms; `lapsDone` 1; `fuel` in %, `null` for the script when left out |
| `pitLane(plid, what)`, `pit(plid, lapsDone, stops, fuelAdded, tyres)`, `pitEnd(plid, stopTime)` | `what` `"enter"`; `tyres` an array as `onPit` gets it, none changed |
| `penalty(plid, oldPenalty, newPenalty, reason)`, `carReset(plid)` | LFS's numbers: 0, 1 (a drive-through), 1 (by an admin) |
| `contact(plid1, plid2, closingSpeed, approach1, approach2)` | Two cars touch, in m/s. `contact(1, 2)`: car 1 drives at 12 m/s into car 2, standing |
| `objectHit(plid, closingSpeed, x, y)`, `hotlapViolation(plid, kind, speed, x, y)` | 5 m/s; `"wall"`, 20 m/s. At the place of an object of `objects()` it is that one that is hit |
| `finish(plid, raceTime, bestLap, lapsDone, stops)`, `result(plid, name, car, position, raceTime, bestLap, lapsDone, penaltySeconds, disqualified)` | `bestLap` 60000, `lapsDone` 5; `position` 0: not in the table |
| `gauges(plid, gear, speed, rpm, throttle, brake, clutch, fuel, lights)` | The dashboard (`onGauges`): gear 1, 1000 rpm, 50 % fuel, no lights |
| `physics(data)` | `onPhysics`, `data` with the fields given, 0 for the others: `physics({ throttle: 1, rpm: 6500, wheels: [{ slip: 0.4 }] })`. Without `plid` it is of this computer's driver |
| `aiInfo(plid, gear, speed, rpm, x, y, heading, direction, lights, data)` | What LFS tells of an AI car (`onAiInfo`); `data` with `z`, `pitch`, `roll`, `acceleration`, `rotation`, 0 for those left out |
| `setup(plid, car, fuel, setup)` | A player sends a setup; `setup` its bytes, two hexadecimal digits each |
| `packet(type, data)` | Any packet of LFS's, with its bytes as `onPacket` has them; the first two, its size and type, are filled in: `packet("VTN", [0, 0, 0, 0, 5, 1, 0, 0])`. Give all its bytes, as many as LFS sends: none are added. It brings the event of its kind too, where there is one |
| `webAnswer(name, status, text)` | The web answers a request of the project (`onWebAnswer`); `status` 200, 0 for no answer |
| `projectMessage(project, name, data)`, `shared(project, name, value)` | The test plays another project that runs at once: it says something, or sets a shared value (`null`: takes it back) |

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

raceStart("race", 3); // they start 4 s later, and take 85 s
const won = waitFor(() => messages().some((text) => /has won/.test(text)), 120000);
check("the winner is announced", won);
check("the HUD has my place", plain(button(200)), "P4 of 4");
```

- **What the project gets**: `onCarUpdate` as often as it asked, with positions, `onSplit`, `onLap`, `onCarFlag` (blue), `onFinish` and `onResult`.
- **Where they drive**: in a test always round the [test circuit](#the-test-circuit), 588 m in about 27 s, whatever the track of `startLfs`. Without a `raceStart` they just do laps, with no finish.
- **The same test gives the same race** to the thousandth of a second, at any `aiSpeed`, so a check can expect exact places and times. A step of `skill` is about half a second a lap; a driver of 1 is lapped by one of 5 after some 12 laps.
- **They move while the test waits** (`wait`, `waitFor`). When the winner is in, the others are still driving: wait for the last thing you check, such as the last `onResult`.
- **With `aiSpeed` alone `Date.now()` runs as ever**: a project that measures time itself then measures too little. With `fastClock()` everything goes by the same time.
- **They do not see each other**, touch, pit or make mistakes, and all drive like an XFG: give a contact or a stop with the functions above, while they drive.
- **A script can drive them**: a car of `aiDrivers` (or an AI car after `aiDrive`) that the project's `aiControl` or `setAiInfoInterval` takes goes where its wheel and pedals take it, `onAiInfo` tells of it, and a race start gives it back to its driver. `trackPath()` is the test's circuit. It is a simple car on a flat road: tyres that slide, five gears, less grip beside the road. It shows a script that steers the wrong way, brakes too late or spins; how fast a car is in LFS, only LFS tells.

An example has a longer one, a server in host mode, its guests and AI drivers racing, and `/spec` done by the test: see the [index](.projects/README.md#where-to-find-a-pattern).

A project's script cannot call these functions: they are for tests. In LFS itself the AI drivers are LFS's own.

### What the driver does

| Function | What it does |
|---|---|
| `typeLine(text, ucid)` | A line typed in LFS: `"/i menu"`, `"!menu"` or a chat line (`onChat`) |
| `click(clickId, right, ctrl, shift, ucid)` | A click on a button that is shown; one that is not is an error, which ends the test |
| `typeIn(clickId, text, ucid)` | A text typed into a type-in button |

In both a text or a pattern can stand for the `clickId`: `click("Close")`, `typeIn(/^Name/, "Bob")`. It is the first button to click (or to type in) with that text on the player's screen, colour codes left out.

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
| `sentPackets(clear)` | The packets the project sent with `sendPacket`, oldest first: `{ type, data }` each, `data` with its size and type; `clear` as above. The LFS Emulator does what it knows of them (messages, lights, camera, buttons) and nothing about the others |
| `webRequests(clear)` | What the project asked the web for with `webRequest`, oldest first: `{ name, data: { url, method, headers, body } }` each; `clear` as above. Nothing is sent. The test allows an address with `settings({ WEB_DISCORD: true })` |
| `carUpdateInterval()` | The ms between car updates the project asked for with `setCarUpdateInterval`; without that the program's own, which differs between LfsUI Runner and LfsUI Studio |
| `aiInput(plid, control)` | What the project gave a control of an AI car last, as `aiControl` takes it, `null` for nothing. Also `"aiInfoInterval"` in ms and `"aiHelp"` (LFS's bits: 8 automatic gears, 64 brake help, 512 automatic clutch) |
| `camera()` | The car this computer's camera is on and how: `{ plid, view }`, `view` as `viewCar` takes it (`"driver"` at first), or `"free"` with the values of `setCamera`, `ms` too. To play a player who chooses a car call `viewCar` in the test |
| `movedTo(plid)` | Where the project put a car last with `moveCar`: `{ x, y, heading, repaired }`, `null` for nowhere |
| `lights(number)` | The bulbs that are on of the track's start lights, or of a layout's by their number: `["red1", "red2"]`; `null` while LFS switches them |
| `objects()` | Every object on the track that the project placed, oldest first: `{ kind, color, x, y, heading, z }` each |
| `saveLayout(name)` | What stands on the track, saved as a layout in the project's data folder of the test: for its `loadLayout(name)`, which in a test finds no file of LFS's |
| `saveDatabase(file, sql)` | An SQLite file in that folder, made by the SQL (`CREATE TABLE ...; INSERT ...`): for the project's `dbQueryFile(file, sql)` |
| `drawings()` | What the project draws over LFS, in the order it lies over each other: `{ name, x, y, shapes }` each, `shapes` as given to `draw`. A test sees the shapes, not a picture |
| `runLog()` | The run's log lines since `startLfs`, without their time: the script's `log()` lines, sessions, screens, clicks, commands |
| `check(name, value)` | Passes when the value is truthy |
| `check(name, value, expected)` | Passes when the value is `expected` or matches it, a regular expression; an array when one of its items does. A failure prints both |
| `checkShown(name, expected, ucid)`, `checkNotShown(name, unexpected, ucid)` | A button shows the text or matches the pattern, colour codes left out: now, or within 1.5 s, as a HUD follows every second; none does now |
| `checkButton(name, clickId, expected, ucid)` | The text of this button, colour codes left out |
| `checkSaid(name, expected)`, `checkNotSaid(name, unexpected)` | One of `messages()` is the text or matches the pattern, colour codes left out; none does |
| `checkNear(name, actual, expected, within)` | A number no further than `within` from `expected` |
| `checkFit(name, ucid)` | Every text shown is readable in its button, by the widths of section 4 |
| `tableRows(firstId, columns, rows, ucid)` | The rows of a table of buttons, each the texts of its cells with spaces between, empty rows left out. Its IDs go from `firstId` (100), `columns` (10) of them to a row, `rows` (8) |
| `fastClock()` | Before `startLfs`: until the test ends time passes at once wherever the test waits, for the test and the project (`onTimer`, `setTimeout`, `Date`, `formatDateTime`). Code itself takes none of it: a loop that only looks at `Date.now()` never ends, let it `wait` |
| `wait(ms)`, `waitFor(condition, ms)` | Lets time pass; until the condition, a function, is true (at most `ms`, 3000), and gives whether it was |
| `print(text)` | Prints a line of its own |

### The test circuit
Two straights of 200 m and two left half turns of 30 m radius, driven from the start of the first straight, north. The AI drivers and `trackPath()` of a test have the same one.

| Function | What it does |
|---|---|
| `ovalPlace(metres, right)` | The place so many metres after its line, and `right` metres to the right of it: `{x, y, direction}` |
| `ovalCar(plid, metres, speed, right, position, lap)` | A car there, for `carUpdate`; `lap` follows from the metres when left out |
| `driveFor(ms, cars, step)` | Sends for `ms` what the function `cars(gone)` gives, a car or an array of them, every `step` (40 ms): `driveFor(5000, (ms) => ovalCar(1, 0.06 * ms, 216))` |
| `ovalSize()` | `{length, straight, radius}`, in metres |

### Files and parameters

A `.js` that checks no project but does a job is run the same way: `recorder.replay.js` is such a tool. The project it belongs to is the one named before the first dot.

| Function | What it does |
|---|---|
| `include(file)` | Runs a script: its functions and constants are there from then on. A file beside the project comes first, else the one in `.projects`. An error in one of its functions names it: `(shared.js line 42) (line 3)`, the last being the test's line that called it |
| `readFile(file)` | The text of a UTF-8 file, as `saveData` writes them too; `null` for none |
| `listFiles(mask)` | The files of a mask (`"*.lfsproj"`), with their folder |
| `param(name, value)` | `name=value` of the command line, a text; `value` when it is not there |
| `fullPath(file)` | A path as typed on the command line made whole |

A file without a folder is beside the project, a path of `fullPath` starts from the current folder.

A tool is a script like a test in a file of its own, `<project>.<what>.js`, such as `recorder.replay.js`: `LfsUIRunnerCon.exe .projects\recorder.replay.js` runs it on the project of its name, `project=` on another one. Its files are beside itself.

A guest's own computer is a connection that is not `remote`; its session is ucid 0 whatever its number in LFS. Test a project for a server that way (this computer 3, another 1 with `remote`, the host 0). A host is the same without host mode ([LfsJsApi.md](LfsJsApi.md), "Whose screens"): only what a `sendCommand` does on the server differs. For a project meant for host mode test both: with `startLfs({ host: true })` look at each player's own screen (`button(200, 5)`); a message shows whose it is (`"5: text"`, `"255: text"`). The LFS Emulator notes commands and does not act on them: after `/spec` the test itself sends the car away with `playerLeave`.

### In LFS
From inside LfsUI Studio call `run_in_lfs`. Else open the project in LfsUI Studio and choose Run > Run in LFS, with breakpoints in the script editor if needed. When you change the file of a project that is open there, the studio asks its user to read it again as they come back to it (without a question when it has started you, unless they have changes that are not saved).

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

Comments in the script describe what the code does and why, in technical terms.
