# LfsUI Runner

## Introduction
LfsUI Runner runs projects made in [LfsUI Studio](LfsUIStudio.md) in Live for Speed, one or several at once, each with its own script (JavaScript): their menus and HUDs come up in the game, and the script does what their buttons say and follows the race. Change the script in LfsUI Studio, save, press *Reload* (F5) in LfsUI Runner, and the screens run with the new code.

It comes twice: `LfsUIRunner.exe`, a window (a list of your projects, the log, a race map), and `LfsUIRunnerCon.exe`, [LfsUI Runner Console](LfsUIRunnerCon.md), a console program (its log is its output: for a server or a scheduled task). Both run a project the same way.

## Running
1. Start LFS with InSim on a port: `/insim=29999` on its command line, or the line `/insim 29999` in its `data\script\autoexec.lfs`. A port typed in LFS is not found by itself: give it to the server in [server.ini](#connection-settings-serverini) (`Address=127.0.0.1`, `Port=29999`).
2. Start LfsUI Runner (its shortcut, or *Tools > LfsUI Runner* in LfsUI Studio). Every command is in its menu, and nearly all of them are on the tool bar too: rest the mouse on a button to read what it does.
3. *Project > Add projects* (Ctrl+O) puts projects into its list, several at once if you select them (it opens in `.projects`, the folder of the examples and of new projects); *Project > Remove from the list* (Del) takes the selected one out. *Project > LfsUI Hub* shows the [projects people share](#the-projects). Drag a project up or down with the mouse to put it elsewhere in the list, also while it runs. *File > Save group* (Ctrl+S) keeps the list for the next start: [Groups](#groups).
4. The box before a project switches it on or off. *Run > Run in LFS* (F9) connects to the server chosen with *Server*, the first button of the tool bar, at first the LFS running on this computer (on the port it opened), and runs those that are on (with none on it only connects, and one switched on later runs at once); its button stays down meanwhile, and pressed again it ends the run. Projects that are in no group yet are saved as one first. Another LFS, or other settings: [Connection settings](#connection-settings-serverini).
5. While LFS runs you can switch a single project on or off, add one or remove one: the others go on.
6. *Project > Move HUDs* shows the selected project's HUDs elsewhere, when they lie where another project's do: `0,8` is 8 down, a line of a HUD is 4 high ([Several projects at once](#several-projects-at-once)).
7. *Project > Settings*, or a double click on the project, changes the selected project's own settings, such as its prices, points or times ([Settings of a project](#settings-of-a-project)). *Project > Open in LfsUI Studio*, also in the menu of a right click on it, opens the project selected in [LfsUI Studio](LfsUIStudio.md) to change it: save it there, then *Reload all* here.
8. *Project > Reload all* (F5) reads the projects and their scripts again (the connections keep their values and are shown the screens shown at start again).
9. *Run > Record*, or the camera with a red dot on the tool bar, records all that happens in a run, for [LfsUI Player](LfsUIPlayer.md) to show it again. It is off at first: switch it on before the race. [Recordings](#recordings).
10. *Help > Help* (F1) opens the help file, `Help.chm`, at this document. *Help > About LfsUI Runner* shows the version, the copyright and the license.

Once a day, as its window opens, it asks GitHub for a newer release and offers it. *Update* downloads the setup; the runner then closes, which ends the run, and the setup starts. *Later* leaves it for another day. LfsUI Studio's *Tools > Options* switches this off for both, and for LfsUI Runner Console, which [tells it in its log](LfsUIRunnerCon.md#a-newer-version).

It also looks which projects of its list the [LfsUI Hub](#the-projects) has a newer version of, at each start and then once a day, and tells them in its log: `mods 1.1 is in the LfsUI Hub, you have 1.0: Project > LfsUI Hub updates it`. Nothing is changed by itself. The same option switches it off.

The list tells what each project does: *running*, *off*, *waiting for LFS*, *its script does not run* or *cannot be read*, the log tells why. The column *Settings* has how many settings a project has, and how many of them you changed (`5, 2 changed`); it is empty for a project without any.

**Without LFS** the runner waits: start LFS, and it connects by itself. When LFS or the host is gone it does the same, looking for it every 5 seconds, until you press *Run in LFS* again. The projects then start as the first time.

The log is below the list, the latest line at the end (it follows, unless you have scrolled up to read: it stays there until you scroll back to the end). Each line has its time and the name of its project: the sessions, the screens shown and hidden, the buttons clicked, the texts typed, the commands, what the script logs and its errors (in red), with their line. With *View > Log console*, on at first, what LFS writes on its screen is there too, the chat with it, in LFS's colours. Without *View > Debug log* it shows only that, the scripts' own lines (what they log, loading them, their errors) and the program's (the projects opened, connection errors). Right click a line to copy it, or to clear the log. The status bar shows how many projects run, whether they are recorded, and the log's last line. The race map beside it shows the cars.

*Theme* on the title bar has the [themes](LfsUIStudio.md#theme) of the windows, each with its colours, and *Tinted panes*: one choice for LfsUI Studio, LfsUI Runner and LfsUI Player. *Themed message boxes*, on at first, is of LfsUI Runner alone and works at once: without it they are in Windows' own colours. A theme comes with the next start; *Restart* starts the runner again at once, as it was started before, which ends the run.

Drag the lines between the list, the log and the race map to size them. To close one of them, double click the line beside it, or drag it all the way, to either side: five dots stay at the edge, and a click there opens it again.

The command line is `LfsUIRunner.exe [project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0|1] [debug=0|1] [console=0|1] [ids=120-239] [autoconnect=1] [record=0|1] [flush=1] [days=3]`. With projects on it the window has only those, and with a group (`evening.lfsgroup`) that one; the group it opens by itself stays the one you had; `insim=` is [another file of connection settings](#another-file); `server=` is one of [several servers](#several-servers); `admin=1` is [*Server admin*](#server-admin); `autoconnect=1` runs them at start, in a group or not; `record=1` switches [*Record*](#recordings) on and `record=0` off, also for the next start; `flush=` and `days=` are how often a recording is written and how many days are kept ([Recordings](#recordings)). `LfsUIRunner.ini` beside the program has the two settings of the log, whether *Record* is on, the group of each server and the recent ones, and where the window was as you closed it, on which monitor, with the sizes of the list, the log and the race map: it opens so again. The window's theme, *System*, one of Visual Studio's or [your own](LfsUIStudio.md#your-own-theme), is the one chosen in *Theme* on the title bar of any of the programs, from the next start on; the programs share it in `lfsui.ini`.

A project's test is run in LfsUI Studio, or with [LfsUI Runner Console](LfsUIRunnerCon.md#tests-and-tools).

### Groups
A group is a list of projects in a file of its own, `<name>.lfsgroup`: which ones, in which order, on or off, where their HUDs are. Have one for each thing you do, such as a race night or drifting. The window's title names the group that is open and the server (`evening - Local`; one name when both have the same), with a `*` when something in the group was changed and is not saved.

| *File* | Does |
|---|---|
| *New group* (Ctrl+N) | begins with an empty list, in no group until you save it |
| *Open group* (Shift+Ctrl+O) | opens a group in the place of the list |
| *Reopen* | the groups you had last; the arrow beside *Open group* on the tool bar has them too |
| *Save group* (Ctrl+S) | writes the list to its file; asks for a name when it has none yet, and suggests the server's |
| *Save group as* | writes it to another file, which is the open group from then on |

- **Nothing is saved by itself.** With changes that are not saved you are asked before the window closes, another group is opened, a new one is begun or another server is chosen: *Yes* saves them, *No* drops them, *Cancel* leaves all as it is.
- **To run in LFS** the projects must be in a group: *Run in LFS* asks you to save them as one when they are not, and runs nothing until they are. Changes to a group need no saving for it.
- **While projects run** you can open another group or begin a new one too: the projects of the old one end, those of the other begin.
- **Each server** opens the group you had last with it. A group can be used with several servers; it is the same file then.
- **The lists of before**, `LfsUIRunner.<server>.lfsgroup` beside the program, are the groups their servers begin with.
- LfsUI Runner Console [runs a group](#several-projects-at-once) too. A group is a text file that you can also write yourself; *Save group* writes it anew, without your comments.

### LfsUI Runner Console
`LfsUIRunnerCon.exe` runs the projects named on its command line in a command window, or those it ran last, and connects at once. It also runs a project's test and the tools some projects bring, without LFS. [LfsUIRunnerCon.md](LfsUIRunnerCon.md) has its command line, keys, log and exit codes. The rest of this document is for both programs.

### Settings of a project
Many projects have settings: *Project > Settings*, or a double click on a project in the list, shows those of the selected project, each with what it is and the values it can have. *OK* keeps them and reads the project again with them, also while it runs; *Defaults* puts the project's own values back. *Settings* is off for a project without any. A key or a password is shown as stars, and is not in the log.

*May reach discord.com on the web* is a setting too: a project can call an address on the web only when you tick it, and it is off in every project. Tick it when you know what the project sends there; its readme tells.

They are kept in `settings.ini` in the folder `<project>.data\<server>` beside the project, for [each server](#several-servers) its own, so a newer version of the project keeps them. LfsUI Runner Console and LfsUI Studio use the same file. It has a line for each value that is not the project's own (`TOW_PRICE=300`), which you can also write yourself: the names are those of the script's constants. A value that does not fit is told in the log, and the project's own is taken.

An admin of the server can change them from inside LFS too, without going to the computer LfsUI Runner is on: [Settings from inside LFS](#settings-from-inside-lfs). What is changed at two places at once does not get lost: each keeps only what was changed there.

### Host mode
The project's screens are on the screen of the computer LfsUI Runner runs on, not on the other players'. When your LFS **hosts the server**, *Host mode* on the tool bar changes that:

- every player on the server sees the project's screens, each with their own values, gets its messages and can type its commands;
- the script knows every player's user name, so it can send any driver to spectate or give a penalty.

Turn it on before *Run in LFS*. It is kept as `Host=True` for the server chosen, in `server.ini`, so LfsUI Studio and LfsUI Runner Console use it too. As a guest on someone else's server it reaches nobody: the log says so, and it should be off.

It suits projects made for many players: the [index of the examples](.projects/README.md#host-mode) tells which. With one made for one driver everyone would see its screens, filled only for the host, and could press its buttons.

### Server admin
*Server admin* on the tool bar looks after your server while your other projects run: it counts votes, sends idle drivers to spectate, watches the chat, starts the next race, takes tracks, cars and mods in turn, gives handicaps, can ask for a lap time before somebody may drive, and has the rules of a league: races by minutes or km, pit stops to make, a pit window, a number of car resets, speeding in the pit lane, controls that are not allowed, the order of the grid, qualifying groups. The host and admins get a menu with `/i admin`, for the players, the next race, the track, the cars and mods allowed, handicaps and the layouts, everybody sees the rules with `/i rules`.

The button switches a project of its own, [admin](.projects/admin.md), which comes into the list and stays there. So its box in the list does the same, and [*Settings*](#settings-of-a-project) changes what it does: at first it only sends idle drivers to spectate and stops floods in the chat. It needs [host mode](#host-mode), so the button switches *Host mode* on too; projects that run already begin again then, as LFS has to be told. Switching *Host mode* off switches *Server admin* off too. For LfsUI Runner Console it is `admin=1` on the command line.

### Watch only
LFSLapper or another program looks after your server, and you want to know what LfsUI would do there. With *Watch only*, the eye on the tool bar, your projects run beside it and follow everything, but nothing they do reaches LFS. The log tells what was not sent:

```
19:40:18  admin: Not sent: bob is kept out of the race
19:41:00  admin: Not sent: /msg Good night
```

1. Turn it on before *Run in LFS*, *Host mode* too for a server. The window's title and the status bar say *watch only* from then on. It is kept as `WatchOnly=True` for the server chosen, in `server.ini`: a restart at night does not end it, and LfsUI Studio and LfsUI Runner Console go by it too.
2. Let the other program run as ever. It gets every command, those with `!` too, and answers who may join. The players see nothing of LfsUI.
3. Switch [*Record*](#recordings) on to look at the evening later: LfsUI Player has these lines in its row *Scripts*.
4. For real: end the other program, press the eye again, then *Run in LFS*.

- **Not sent** are commands, messages, screens, answers of `/i run`, lights, the camera, objects and cars moved. Of screens, lights, the camera and what an AI car is told there is one line for each project.
- **A driver your projects would refuse** joins all the same. So a project can try something again every second: a line that comes again and again is told once, until it has stopped for 30 seconds.
- **Not all would come so for real**: nobody can click in menus nobody sees, a vote your projects would cancel counts, a race they would start does not begin.
- **Not held back** is what does not go to LFS: lap records and other data of the projects, sounds and drawings on this computer, and web addresses you allowed. When the other program writes to your Discord channel, leave *May reach discord.com* off.

### Import from LFSLapper
Your server runs LFSLapper: *File > Import from LFSLapper* takes over what it is set to, so that you need not type it anew. LFSLapper's folder is only read, and LFSLapper can go on meanwhile.

1. Choose the folder `LFSLapper.exe` is in, the one with `LFSServers.cfg`. On another computer: a copy of it.
2. Look at what comes along. The servers are at the top, all that are checked are imported. Below are, for the one you select, its rules, each as it is in LFSLapper and as it will be here, and what does not come along with the reason. Rest the mouse on a row to read all of it.
3. *Import*. Each server is in the server list then, with a group of [admin](.projects/admin.md), [laptimes](.projects/laptimes.md) and, switched off, [drift](.projects/drift.md).
4. Press *Run in LFS*. With [*Watch only*](#watch-only), which is on at first, LFSLapper goes on looking after the server, and the log tells what LfsUI would do.
5. When you like what you see, end LFSLapper, switch *Watch only* off and run again. Back again: start LFSLapper, its files are as they were.

- **What comes along**: the address and the admin password; idle drivers, floods and bad words, votes, tracks and cars in turn, handicaps, licences, pit windows, car resets, controls, qualifying groups, AI drivers, host commands by the clock. Lists in files of their own too, such as the bad words. [The whole table](FromLapper.md#what-lfslapper-does-by-itself).
- **As LFSLapper does it, not only as it is set**: a rule whose command is commented out in `LFSLapper.lpr` sends nobody away there, so it is off here. What depends on something while LFSLapper runs, or cannot be the same here, is listed and not guessed.
- **The lap records** come with the first start of `laptimes`. Import when nobody drives: then LFSLapper's file is whole.
- **Your own scripts** are listed. The AI assistant of LfsUI Studio [makes projects of them](assistant.md#coming-from-lfslapper).
- **Import again** as often as you like: a server with the same address and port is not added twice. Its rules and lap records are taken anew, and a rule you took out of LFSLapper goes here too. Settings that stand for nothing of LFSLapper's stay as you chose them.

### A rented host
A project can run on this computer for a host that is elsewhere, such as one rented from lfs.net. Add it with *Edit server list* in the menu of *Server*, then choose it there. In `server.ini` beside the program it looks so:

```ini
[Server My server]
Address=<the host's IP>
Port=<its InSim port>
AdminPassword=<its admin password>
Host=True
```

- **On the host's page** at lfs.net are the IP and the InSim port. A padlock beside the port means that it answers only the computers you allow: allow this one's IP address.
- **The track's path** (`trackPath` of a script) is read from the LFS on this computer, the one running or else the one installed. When there is another one, or it is not found, name its folder: `LfsFolder=C:\LFS`. Without any LFS here the path is `null`.
- The log says `Connecting to ...`, then `Host of <name>`. Without an answer it tells so after some 20 seconds.
- The runner has to go on running here as long as the project is to be there.
- LFS 0.7, which such hosts may still run, works as 0.8 does. Only 0.7F and older cannot have a script drive AI cars; the log tells it.

### Several servers
One LfsUI looks after as many servers as you have, each with a runner of its own. Each has a name and all its settings: `[Server Drift]`, `[Server Race night]` in `server.ini`.

- **In the window** *Server* on the tool bar has them all; the one chosen is there again at the next start, or the first one when it is not in the file any more. The log and the window's title name it. It cannot be changed while the projects run. *Edit server list*, at the end of its menu and in the *Tools* menu, changes them ([The window of the servers](#the-window-of-the-servers)).
- **For the second one** start LfsUI Runner again and choose it there: a window runs one server. Or make a shortcut for each: `LfsUIRunner.exe "server=Race night" autoconnect=1`. LfsUI Runner Console takes `server=` too. When one of them stops, the others go on.
- **Without a choice**, on a command line too, it is the first server of the file.
- **Its own group**: each server opens the [group](#groups) you had last with it.
- **Its own data**: a project keeps its settings, records and accounts for each server apart, in a folder of its name in `<project>.data`. So `laptimes` has other records on each, and a new server begins with none and with the project's own settings. To take over another server's, copy the files of its folder into the new one's while nothing runs.
- **The LFS on this computer** is a server as any other: `[Server Local]`, without an `Address`.
- **Images and layouts** you put into `<project>.data` are found for every server; one in the server's folder comes first.
- **The name** is one a folder can have. Another name is another server, with no group and new data: open its group again with *File > Reopen*, and give the folders in `<project>.data` the new name too.

### When something fails
A server runs at night, and nobody looks at its log. Give LfsUI Runner an address, and it writes there what goes wrong: *Edit server list* in the menu of *Server*, field *Tell errors at* (`AlertAddress` in `server.ini`), one for each server. *Try* sends a line there at once. LfsUI Runner Console does the same.

| Address | Where it is read |
|---|---|
| A Discord webhook: a channel's settings, *Integrations*, *Webhooks*, *Copy Webhook URL* | in that channel |
| `https://ntfy.sh/<name>`, the name one of your own that nobody guesses | on a phone, in the app [ntfy](https://ntfy.sh) with the same name subscribed; no account is needed |
| Any other `https` address that takes a text sent to it (`POST`) | there |

- **What is told**: the red lines of the log. LFS is not there or is gone, a script has an error (with its project and line), a recording is not written. When LFS is back it says so too.
- **When**: 5 seconds after it happened, with all that comes in that time. At most one message a minute with 10 lines; more are counted. The same error is told again after an hour, or once LFS was gone and is back.
- **It has to run to tell it**: a program that was closed or a computer that fails tells nothing.
- **Not told**: what fails while you do something at the program, a project's test, and what runs from LfsUI Studio.
- **Keep the address to yourself**: who knows it can write there, on `ntfy.sh` read along too, and an error can have a player's name in it. The log never shows it, only its host.

### Recordings
Something went wrong on your server last night: a penalty for nothing, a vote that failed. A recording keeps all that happened, and [LfsUI Player](LfsUIPlayer.md) shows it again as often as you like, without LFS: any moment of it. What was not recorded cannot be looked at, so switch it on before.

- **Switch it on**: it is off at first.
  - In LfsUI Runner: *Run > Record* or its button on the tool bar, the camera with a red dot, which stays down. It is one switch for all your servers and stays as it is for the next start.
  - In LfsUI Runner Console: `record=1` on its command line, or the key S while it runs. It is not kept: a server that is always to be recorded needs `record=1` each time.
  - LfsUI Studio records nothing: run the project in one of these two.
- **When it records**: each connection to LFS, from its beginning until it ends. Switched on or off meanwhile it begins or ends there, and the projects go on; switched on again it goes on in the same file. The log tells the file, and the status bar says *recording*. A project's test is never recorded.
- **What is in it**: everything LFS sent, what was typed and clicked, what the projects did, and those you added, switched or read again meanwhile. All projects are in one recording.
- **Where it is**: one file for each day, `.recordings\<server>\2026-12-28.lfsrec` beside the program. Everything of that day goes into it, also after LFS or the program was started again, that of the console too; at midnight the next one begins. A second program on the same server writes `2026-12-28 (2).lfsrec`. *Tools > Options*, Recordings, sets another folder in the place of `.recordings`: at once, also while it records, for LfsUI Runner Console and LfsUI Player from their next start on. Recordings made before stay where they are. *Run > Open recordings folder* shows them all; a double click on one opens it in LfsUI Player.
- **How large it is**: nearly all of it is where the cars are, ten times a second. 10 cars take some 4 MB an hour, 30 to 45 cars 8 to 15 MB.
- **How long they stay**: the last 3 days that have a recording, for each server. Those before are deleted each time a recording begins, and the log says so. `days=30` on the command line keeps 30, `days=0` all. **To keep one for good** give the file another name or put it elsewhere: only files named by their day are deleted.
- **Who may see it**: the players' names and the chat are in it, and what the projects logged and showed. Not in it are the admin password and the players' IP addresses. Think of that before you give it to somebody, and tell your players that you record.
- **When it is written**: it collects in memory and is added to the file every minute, and as it ends; `flush=10` on the command line makes it 10 minutes. So today's file can be looked at while it grows: an open LfsUI Player takes what is added by itself. A program that is closed by force, or a computer that fails, loses what was not written yet. When the disk takes nothing the log says why; it is kept in memory and tried again.

### Commands in LFS
Switch your projects while you drive:

| Command | Does |
|---|---|
| `/i run` | lists the projects with their numbers and what they do |
| `/i run tow` | starts `tow`; its number does as well: `/i run 2` |
| `/i run tow off` | ends it; the others go on |
| `/i run tow reload` | reads it again |
| `/i run settings` | opens a menu with the [settings](#settings-from-inside-lfs) of all projects, `/i run tow settings` those of `tow` |
| `/i run tow TOW_PRICE 200` | changes a setting; without the value it tells what it is and can be |
| `/i run move` | lets you move what projects draw over LFS, such as [dash](.projects/dash.md)'s dials, with the mouse: drag a drawing, turn the wheel over it to size it, double click it to have it as the project draws it. A right click or the command again ends it. Each project keeps its places in `drawings.ini` in its folder `<project>.data` |
| `/i run units mph` | has your speeds in miles, in every project that shows some; `/i run units km/h` changes back, `/i run units` tells what they are |

`!run` does the same. On a server in [host mode](#host-mode) only the host and admins may, but for `units`, which each player chooses for themselves.

The program remembers the units by the LFS user name, in `players.ini` beside it. Your own user name is in it too, as LFS tells none in single player: your records and accounts are the same there as online. A project's own command of that name is not reached while it runs in LfsUI Runner.

### Settings from inside LFS
`/i run settings` opens a menu in LFS with every project of the list; a click on one shows its settings, ten to a page. The button *Settings* in the menu of [admin](.projects/admin.md) opens it too.

![The settings of the project steward in LFS during a race, two of them changed and waiting for its end](.screenshots/runner-settings-v2.jpg)

- **A click changes a value**: a switch goes on or off, one with a few values goes to the next, a number or a text is typed in LFS's dialog, up to 95 characters. A value that is not the project's own is yellow.
- **The project's own value again**: a right click, or type `default` where a value is typed.
- **It is kept at once**, in the same `settings.ini` as in the window. The project has to be loaded again to use it, and then forgets what it has only in memory, such as the points of [steward](.projects/steward.md) or the race that runs in [season](.projects/season.md). So it waits until the race has ended or is started again; while none runs, until you leave the page. *Load now* does it at once. On a server where a race never ends use that.
- **Not there** are keys, passwords and what a project may reach on the web: nobody who is an admin in LFS gets to see or change those. They are in the window alone.

The same by a command, for one you know the name of (it is that of the script's constant, in any case):

| Command | Does |
|---|---|
| `/i run steward WARN_POINTS` | tells its value, what it is and what it can be |
| `/i run steward WARN_POINTS 6` | changes it, and loads the project again at once |
| `/i run steward WARN_POINTS 6 later` | changes it, and loads the project again when the race has ended; `/i run` tells which ones wait |
| `/i run steward WARN_POINTS default` | the project's own value again |
| `/i run admin AI_DRIVERS off` | a switch, `on` or `off` |
| `/i run admin BAD_WORDS ""` | an empty text; a text that ends in *later* or is the word *default* goes in quotes too |

On a server only the host and admins may, and LFS is asked anew at every change. The log tells each one: who changed what, from what to what. A project called `settings` goes by its number.

### Several projects at once
LfsUI Runner runs all the projects of its list that are on, LfsUI Runner Console as many as you name, over one connection to LFS:

```
LfsUIRunnerCon.exe .projects\laptimes.lfsproj .projects\director.lfsproj move=0,8
```

- Their buttons do not get into each other's way, whatever IDs they were made with. LFS shows 240 buttons at a time; if there are more, the log tells it and some are missing.
- `move=0,8` moves the overlays (the HUDs) of the project before it that far to the right and down, for two that lie at the same place. The units are the designer's: the screen is 200 by 200, a line of a HUD 4 high. Below 0 is to the left and up. Its menus stay.
- Each project keeps its own data. When one says no to a driver who wants to join, the driver stays out.
- As the projects start, the log tells when the HUDs of one cover another's, and which `move=` shows them below.
- A player has one menu open: when a project opens one, that of another project closes. HUDs stay.
- Two projects with the same command, such as `/i menu`, both answer it. The camera and the start lights follow the project that set them last; one that ends gives them back only when no other has them. An AI car stays with the first project that drives it.
- Some projects work together when they run at once: with `cruise` beside it `tow` takes money for a tow. Their readmes tell.

For the same projects every time use a [group](#groups). Double click its file to open LfsUI Runner with it, or start it with `LfsUIRunnerCon.exe evening.lfsgroup`; *Project > Add projects* puts the projects of one to those that are in the list. It is a text file with a line for each project:

```
# my server's evening; a path is from this file's folder
laptimes.lfsproj
director.lfsproj move=0,8
tow.lfsproj run=0
```

A project with `run=0` is in the list, but off.

Two programs side by side, a window and a console for example, need button IDs of their own (LFS takes up to 8 programs like it): `ids=0-119` on the command line of one, `ids=120-239` of the other. Without it a project uses the IDs it was made with, and two write into each other's buttons. Every example project fits into 120 IDs, most of them into 80.

## Connection settings (server.ini)
LfsUI Runner and LfsUI Studio read `server.ini` beside their exe, or [another file](#another-file), each time they connect to LFS. The installer puts one there, with every key explained in its comments; an upgrade keeps a file you edited.

```ini
[Server Local]
Host=False

[Server Garage]
Address=192.168.1.20
Port=29999
UpdateRate=urNormal
```

It has a section `[Server <name>]` for each server, with all its settings. The first one is used until you choose another: with *Server* here, with *Server* in LfsUI Studio, or with `server=<name>` on the command line. Nothing of one server is used for another.

| Key | Value | Sets |
|---|---|---|
| `Address` | a computer's name or address | the computer LFS runs on; left out, the LFS running on this one, on the port it opened |
| `Port` | `29999` | LFS's InSim port at that address (`/insim=29999`) |
| `AdminPassword` | text | LFS's admin password, when it asks for one |
| `Host` | `True` or `False` | `True`: host mode, every player of the server this LFS hosts is reached ([Host mode](#host-mode)). Left out, it is off |
| `WatchOnly` | `True` or `False` | `True`: the projects run, but nothing they do reaches LFS ([Watch only](#watch-only)). Left out, it is off |
| `UpdateRate` | `urRealtime`, `urNormal` or `urLow` | how often car positions come: 10, 30 or 100 ms; left out, `urLow` in LfsUI Runner and `urNormal` in LfsUI Studio (a script may ask for another with `setCarUpdateInterval`) |
| `LfsFolder` | `C:\LFS` | LFS's folder, where the track's path is read; left out, that of the LFS running on this computer, else of the one installed. LfsUI Studio starts the LFS in it, else the one installed |
| `Prefix` | `!` | the character a line typed in LFS starts with to be a command (`!name`) |
| `IName` | `LfsUIRunner`, `LfsUIStudio` | the program's name as LFS shows it (up to 15 characters) |
| `Flags` | `[AF_ISF_MCI, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV, AF_ISF_SET]` | what LFS sends: car positions, contacts, object hits, hotlap violations, players' setups; one left out turns the script events that need it off, but for the car positions, which always come |
| `Version` | `10` | the InSim version asked for |
| `AlertAddress` | an `https` address | where LfsUI Runner writes what fails on this server ([When something fails](#when-something-fails)); left out, nowhere |

- Without the file, or without a server in it, there is one server, `Local`: the LFS running on this computer. The programs make the file when you change something.
- A key left out, or with `;` in front, has the program's own value. A value that does not fit is logged and not used.
- A section `[InSim]`, which older versions had, is not read: the log says so. Put its keys into a section of the new kind.

### The window of the servers
*Edit server list* in the menu of *Server* or in *Tools*, in LfsUI Runner and in LfsUI Studio, shows the servers at the left and the settings of the one selected at the right. It is off while projects run:

- *Add* makes a new one: type its name, then where LFS runs, on this computer or at an address. *Remove* takes one out; its group and the data of its projects stay on the disk.
- Drag a server up or down to move it: the first one is used until you choose another.
- A field left empty shows in grey what the program takes. What is wrong is told below as you type.
- *Tell errors at* is the address for [what fails](#when-something-fails), *Try* sends a line there.
- *OK* writes what you changed; comments and all else in the file stay. `Flags` and `Version` are not in the window: change them in the file.
- The server in use stays in use under a new name, but it begins without a group and with new data ([Several servers](#several-servers)).

### Another file
`insim=<file>` on the command line of LfsUI Studio, LfsUI Runner or LfsUI Runner Console names a file to use in the place of the `server.ini` beside the program: `LfsUIRunner.exe "insim=C:\My servers\league.ini"`. The quotes are for a path with a space; one that is not whole starts from the current folder.

- The file is made as `server.ini` is, and what you change in the program (*Host mode*, the servers) is written to it.
- It begins with the file's first server, or in the two runners with that of `server=<name>`. LfsUI Runner and LfsUI Studio each keep the server you choose for their next start, for each file its own.
- When the file is not there, LfsUI Runner says so and runs nothing, LfsUI Runner Console ends, and LfsUI Studio says so and uses `server.ini`.
- Groups and data go by the server's name alone: a server of the same name in two files has the same ones. Give them different names to keep them apart.

## The script
JavaScript (ES2023): the buttons call its functions, LFS's events (sessions, commands, laps, contacts, car positions...) call its event functions, and it calls the program's (values, screens, messages, the race, its saved data and its SQLite database). Its whole API is [LfsJsApi.md](LfsJsApi.md), beside this readme. It runs without stopping here (a `debugger;` statement does nothing): to follow it line by line, run it in LfsUI Studio. The log shows names in every language's letters, LFS's own lines and the chat in LFS's colours, all others without them.

### The projects
Example projects come with it, in the `.projects` folder, each with its readme beside it. [README.md](.projects/README.md) there lists them all and tells what each one does.

*Project > LfsUI Hub* shows those and the projects other people share, in the [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub): *Install* gets one, *Update* a newer version of one you have, *Add to list* puts it into the runner's list. Choose *Project > Reload all* when it runs already. It is the window LfsUI Studio has ([LfsUI Hub](LfsUIStudio.md#lfsui-hub)). Whether a project gives LFS commands or sends packets is told before it is installed: on a server it can kick and ban with them. So are the web addresses it can ask for, which it reaches only once you allow it in its *Settings*, and the version of LfsUI it needs.

To write a new project, [AGENTS.md](AGENTS.md) holds the file format, the layout rules, the patterns these projects use and how to test one; [LfsJsApi.md](LfsJsApi.md) the JavaScript API.

## License
Copyright (c) 2026 iznoguuud <iznoguuud@proton.me>, GPLv3: see the included `license.txt`. It uses quickjs-ng (the scripts) and SQLite (their databases).
