# LfsUI Runner

## Introduction
LfsUI Runner runs projects made in [LfsUI Studio](LfsUIStudio.md) in Live for Speed, one or several at once, each with its own script (JavaScript): their menus and HUDs come up in the game, and the script does what their buttons say and follows the race. Change the script in LfsUI Studio, save, press *Reload* (F5) in LfsUI Runner, and the screens run with the new code.

It comes twice: `LfsUIRunner.exe`, a window (a list of your projects, the log, a race map), and `LfsUIRunnerCon.exe`, [LfsUI Runner Console](LfsUIRunnerCon.md), a console program (its log is its output: for a server or a scheduled task). Both run a project the same way.

## Running
1. Start LFS with InSim on a port: `/insim=29999` on its command line, or the line `/insim 29999` in its `data\script\autoexec.lfs`. A port typed in LFS is not found by itself: give it to the server in [insim.ini](#connection-settings-insimini) (`Address=127.0.0.1`, `Port=29999`).
2. Start LfsUI Runner (its shortcut). *Add* (Ctrl+O) puts projects into its list, several at once if you select them (it opens in `.projects`, the folder of the examples and of new projects); *Remove* (Del) takes the selected one out. Drag a project up or down with the mouse to put it elsewhere in the list, also while it runs. The list is there again at the next start.
3. The box before a project switches it on or off. *Run in LFS* connects to the server chosen with *Server*, at first the LFS running on this computer (on the port it opened), and runs those that are on (with none on it only connects, and one switched on later runs at once); the button stays down meanwhile, and pressed again it ends the run. Another LFS, or other settings: [Connection settings](#connection-settings-insimini).
4. While LFS runs you can switch a single project on or off, add one or remove one: the others go on.
5. *Move HUDs* shows the selected project's HUDs elsewhere, when they lie where another project's do: `0,8` is 8 down, a line of a HUD is 4 high ([Several projects at once](#several-projects-at-once)).
6. *Settings*, or a double click on the project, changes the selected project's own settings, such as its prices, points or times ([Settings of a project](#settings-of-a-project)).
7. *Reload* (F5) reads the projects and their scripts again (the connections keep their values and are shown the screens shown at start again). *Help* (F1) opens the help file, `Help.chm`, at this document. *About* shows the version, the copyright and the license.

The list tells what each project does: *running*, *off*, *waiting for LFS*, *its script does not run* or *cannot be read*, the log tells why. The column *Settings* has how many settings a project has, and how many of them you changed (`5, 2 changed`); it is empty for a project without any.

**Without LFS** the runner waits: start LFS, and it connects by itself. When LFS or the host is gone it does the same, looking for it every 5 seconds, until you press *Run in LFS* again. The projects then start as the first time.

The log is below the list, the latest line at the end (it follows, unless you have scrolled up to read: it stays there until you scroll back to the end). Each line has its time and the name of its project: the sessions, the screens shown and hidden, the buttons clicked, the texts typed, the commands, what the script logs and its errors (in red), with their line. Without *Debug log* it shows only the scripts' own lines (what they log, loading them, their errors) and the program's (the projects opened, connection errors). Right click a line to copy it, or to clear the list. The status bar shows how many projects run and the log's last line. The race map beside it shows the cars.

The command line is `LfsUIRunner.exe [project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0|1] [debug=0|1] [ids=120-239] [autoconnect=1]`. With projects on it the window has only those, and your own list stays as it was; `insim=` is [another file of connection settings](#another-file); `server=` is one of [several servers](#several-servers); `admin=1` is [*Server admin*](#server-admin); `autoconnect=1` runs them at start. The list is kept in `LfsUIRunner.<server>.lfsrun` beside the program, the debug setting in `LfsUIRunner.ini`.

A project's test is run in LfsUI Studio, or with [LfsUI Runner Console](LfsUIRunnerCon.md#tests-and-tools).

### LfsUI Runner Console
`LfsUIRunnerCon.exe` runs the projects named on its command line in a command window, or those it ran last, and connects at once. It also runs a project's test and the tools some projects bring, without LFS. [LfsUIRunnerCon.md](LfsUIRunnerCon.md) has its command line, keys, log and exit codes. The rest of this document is for both programs.

### Settings of a project
Many projects have settings: *Settings* on the tool bar, or a double click on a project in the list, shows those of the selected project, each with what it is and the values it can have. *OK* keeps them and reads the project again with them, also while it runs; *Defaults* puts the project's own values back. *Settings* is off for a project without any.

*May reach discord.com on the web* is a setting too: a project can call an address on the web only when you tick it, and it is off in every project. Tick it when you know what the project sends there; its readme tells.

They are kept in `settings.ini` in the folder `<project>.data\<server>` beside the project, for [each server](#several-servers) its own, so a newer version of the project keeps them. LfsUI Runner Console and LfsUI Studio use the same file. It has a line for each value that is not the project's own (`TOW_PRICE=300`), which you can also write yourself: the names are those of the script's constants. A value that does not fit is told in the log, and the project's own is taken.

### Host mode
The project's screens are on the screen of the computer LfsUI Runner runs on, not on the other players'. When your LFS **hosts the server**, *Host mode* on the tool bar changes that:

- every player on the server sees the project's screens, each with their own values, gets its messages and can type its commands;
- the script knows every player's user name, so it can send any driver to spectate or give a penalty.

Turn it on before *Run in LFS*. It is kept as `Host=True` for the server chosen, in `insim.ini`, so LfsUI Studio and LfsUI Runner Console use it too. As a guest on someone else's server it reaches nobody: the log says so, and it should be off.

It suits projects made for many players: the [index of the examples](.projects/README.md#host-mode) tells which. With one made for one driver everyone would see its screens, filled only for the host, and could press its buttons.

### Server admin
*Server admin* on the tool bar looks after your server while your other projects run: it counts votes, sends idle drivers to spectate, watches the chat, starts the next race, takes tracks, cars and mods in turn, gives handicaps and can ask for a lap time before somebody may drive. The host and admins get a menu with `/i admin`, everybody sees the rules with `/i rules`.

The button switches a project of its own, [admin](.projects/admin.md), which comes into the list and stays there. So its box in the list does the same, and [*Settings*](#settings-of-a-project) changes what it does: at first it only sends idle drivers to spectate and stops floods in the chat. It needs [host mode](#host-mode), so the button switches *Host mode* on too; projects that run already begin again then, as LFS has to be told. Switching *Host mode* off switches *Server admin* off too. For LfsUI Runner Console it is `admin=1` on the command line.

### A rented host
A project can run on this computer for a host that is elsewhere, such as one rented from lfs.net. Name it in `insim.ini` beside the program, or with **+** in *Tools > Options* of LfsUI Studio, then choose it with *Server*:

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
One LfsUI looks after as many servers as you have, each with a runner of its own. Name each in `insim.ini`, as above, with all its settings: `[Server Drift]`, `[Server Race night]`.

- **In the window** *Server* on the tool bar has them all; the one chosen is there again at the next start, or the first one when it is not in the file any more. The log and the window's title name it. It cannot be changed while the projects run.
- **For the second one** start LfsUI Runner again and choose it there: a window runs one server. Or make a shortcut for each: `LfsUIRunner.exe "server=Race night" autoconnect=1`. LfsUI Runner Console takes `server=` too. When one of them stops, the others go on.
- **Without a choice**, on a command line too, it is the first server of the file.
- **Its own list**: each server has its own projects, in `LfsUIRunner.<name>.lfsrun` beside the program.
- **Its own data**: a project keeps its settings, records and accounts for each server apart, in a folder of its name in `<project>.data`. So `laptimes` has other records on each, and a new server begins with none and with the project's own settings. To take over another server's, copy the files of its folder into the new one's while nothing runs.
- **The LFS on this computer** is a server as any other: `[Server Local]`, without an `Address`.
- **Images and layouts** you put into `<project>.data` are found for every server; one in the server's folder comes first.
- **The name** is one a folder can have. Another name is another server, with a new list and new data: to keep them, give `LfsUIRunner.<name>.lfsrun` and the folders in `<project>.data` the new name too.

### Commands in LFS
Switch your projects while you drive:

| Command | Does |
|---|---|
| `/i run` | lists the projects with their numbers and what they do |
| `/i run tow` | starts `tow`; its number does as well: `/i run 2` |
| `/i run tow off` | ends it; the others go on |
| `/i run tow reload` | reads it again |
| `/i run move` | lets you move what projects draw over LFS, such as [dash](.projects/dash.md)'s dials, with the mouse: drag a drawing, turn the wheel over it to size it, double click it to have it as the project draws it. A right click or the command again ends it. Each project keeps its places in `drawings.ini` in its folder `<project>.data` |

`!run` does the same. On a server in [host mode](#host-mode) only the host and admins may. A project's own command of that name is not reached while it runs in LfsUI Runner.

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

For the same projects every time write a list, a text file whose name ends in `.lfsrun`. Double click it to open LfsUI Runner with it (your own list stays as it was), start it with `LfsUIRunnerCon.exe evening.lfsrun`, or add it in the window:

```
# my server's evening; a path is from this file's folder
laptimes.lfsproj
director.lfsproj move=0,8
tow.lfsproj run=0
```

A project with `run=0` is in the list, but off.

Two programs side by side, a window and a console for example, need button IDs of their own (LFS takes up to 8 programs like it): `ids=0-119` on the command line of one, `ids=120-239` of the other. Without it a project uses the IDs it was made with, and two write into each other's buttons. Every example project fits into 120 IDs, most of them into 80.

## Connection settings (insim.ini)
LfsUI Runner and LfsUI Studio read `insim.ini` beside their exe, or [another file](#another-file), each time they connect to LFS. The installer puts one there, with every key explained in its comments; an upgrade keeps a file you edited.

```ini
[Server Local]
UpdateRate=urRealtime
Host=False

[Server Garage]
Address=192.168.1.20
Port=29999
UpdateRate=urNormal
```

It has a section `[Server <name>]` for each server, with all its settings. The first one is used until you choose another: with *Server* here, with `server=<name>` on the command line, or in *Tools > Options* of LfsUI Studio. Nothing of one server is used for another.

| Key | Value | Sets |
|---|---|---|
| `Address` | a computer's name or address | the computer LFS runs on; left out, the LFS running on this one, on the port it opened |
| `Port` | `29999` | LFS's InSim port at that address (`/insim=29999`) |
| `AdminPassword` | text | LFS's admin password, when it asks for one |
| `Host` | `True` or `False` | `True`: host mode, every player of the server this LFS hosts is reached ([Host mode](#host-mode)). Left out, it is off |
| `UpdateRate` | `urRealtime`, `urNormal` or `urLow` | how often car positions come: 10, 30 or 100 ms; left out, `urLow` in LfsUI Runner and `urNormal` in LfsUI Studio (a script may ask for another with `setCarUpdateInterval`) |
| `LfsFolder` | `C:\LFS` | LFS's folder, where the track's path is read; left out, that of the LFS running on this computer, else of the one installed. LfsUI Studio starts the LFS in it, else the one installed |
| `Prefix` | `!` | the character a line typed in LFS starts with to be a command (`!name`) |
| `IName` | `LfsUIRunner`, `LfsUIStudio` | the program's name as LFS shows it (up to 15 characters) |
| `Flags` | `[AF_ISF_MCI, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV, AF_ISF_SET]` | what LFS sends: car positions, contacts, object hits, hotlap violations, players' setups; one left out turns the script events that need it off |
| `Version` | `10` | the InSim version asked for |

- Without the file, or without a server in it, there is one server, `Local`: the LFS running on this computer. The programs make the file when you change something.
- A key left out, or with `;` in front, has the program's own value. A value that does not fit is logged and not used.
- A section `[InSim]`, which older versions had, is not read: the log says so. Put its keys into a section of the new kind.

### Another file
`insim=<file>` on the command line of LfsUI Studio, LfsUI Runner or LfsUI Runner Console names a file to use in the place of the `insim.ini` beside the program: `LfsUIRunner.exe "insim=C:\My servers\league.ini"`. The quotes are for a path with a space; one that is not whole starts from the current folder.

- The file is made as `insim.ini` is, and what you change in the program (*Host mode*, the servers in *Tools > Options*) is written to it.
- It begins with the file's first server, or in the two runners with that of `server=<name>`. LfsUI Runner and LfsUI Studio each keep the server you choose for their next start, for each file its own.
- When the file is not there, LfsUI Runner says so and runs nothing, LfsUI Runner Console ends, and LfsUI Studio says so and uses `insim.ini`.
- Lists and data go by the server's name alone: a server of the same name in two files has the same ones. Give them different names to keep them apart.

## The script
JavaScript (ES2023): the buttons call its functions, LFS's events (sessions, commands, laps, contacts, car positions...) call its event functions, and it calls the program's (values, screens, messages, the race, its saved data and its SQLite database). Its whole API is [LfsJsApi.md](LfsJsApi.md), beside this readme. It runs without stopping here (a `debugger;` statement does nothing): to follow it line by line, run it in LfsUI Studio. The log shows names in every language's letters, without LFS's colour codes.

### The projects
Example projects come with it, in the `.projects` folder, each with its readme beside it. [README.md](.projects/README.md) there lists them all and tells what each one does.

To write a new project, [AGENT.md](AGENT.md) holds the file format, the layout rules, the patterns these projects use and how to test one; [LfsJsApi.md](LfsJsApi.md) the script's API.

## License
Copyright (c) 2026 iznoguuud <iznoguuud@proton.me>, GPLv3: see the included `license.txt`. It uses quickjs-ng (the scripts) and SQLite (their databases).
