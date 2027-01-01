# LfsUI Runner Console

## Introduction
`LfsUIRunnerCon.exe` is [LfsUI Runner](LfsUIRunner.md) as a console program: it runs projects made in [LfsUI Studio](LfsUIStudio.md) in Live for Speed, one or several at once, and writes its log to the console. Use it on a server, in a scheduled task or from a script. It also runs a project's test, without LFS.

It runs a project the same way as LfsUI Runner's window. What both share is described there: [a project's settings](LfsUIRunner.md#settings-of-a-project), [host mode](LfsUIRunner.md#host-mode), [server admin](LfsUIRunner.md#server-admin), [watch only](LfsUIRunner.md#watch-only), [a rented host](LfsUIRunner.md#a-rented-host), [being told when something fails](LfsUIRunner.md#when-something-fails), [the commands in LFS](LfsUIRunner.md#commands-in-lfs), [several projects at once](LfsUIRunner.md#several-projects-at-once), [recordings](LfsUIRunner.md#recordings) and [the connection](LfsUIRunner.md#connection-settings-serverini).

## Running
1. Start LFS with InSim on a port, [as for LfsUI Runner](LfsUIRunner.md#running).
2. Open a command window in the program's folder and start it with a project:
   ```
   LfsUIRunnerCon.exe .projects\<name>.lfsproj
   ```
3. It connects at once to the first server of `server.ini`, which is the LFS running on this computer unless you changed it. For another one, or other settings, see [Connection settings](LfsUIRunner.md#connection-settings-serverini).
4. Q ends it.

- **Without a project** on the command line it runs what it ran last. With none to run it shows its help and ends.
- **Without LFS**, or when it is gone, it waits and connects by itself once LFS is there.

## On Linux
It runs under Wine, also on a server without a display (tried with Wine 10.0 and 11.23, with LFS 0.8D on another computer; not yet with LFS under Wine too):

```
wine LfsUIRunnerCon.exe .projects/<name>.lfsproj
```

- **LFS in the same Wine prefix:** put `/insim 29999` into LFS's `data\script\autoexec.lfs`. Wine does not tell the port on LFS's command line.
- **LFS on another computer:** a server with its `Address` and `Port` in [`server.ini`](LfsUIRunner.md#connection-settings-serverini).
- **LFS on this computer, but in another prefix:** a server with these keys too, and start LFS first. The runner does not see it when it comes later or comes back.
- **End it with Q or Ctrl+C**, in a terminal. A signal (`kill`) ends it at once: it does not say goodbye to LFS, and does not keep the projects run last.

As a service it runs in `tmux`, and Q is pressed for it when the service stops. `~/.config/systemd/user/lfsui.service`, with your own folders:

```ini
[Unit]
Description=LfsUI Runner Console

[Service]
Type=forking
WorkingDirectory=/home/me/lfsui
Environment=WINEPREFIX=/home/me/.wine
ExecStart=/usr/bin/tmux -L lfsui new-session -d -s lfsui "wine LfsUIRunnerCon.exe .projects/<name>.lfsproj"
ExecStop=/bin/sh -c "tmux -L lfsui send-keys -t lfsui q; while tmux -L lfsui has-session -t lfsui; do sleep 0.2; done"

[Install]
WantedBy=default.target
```

- `systemctl --user enable --now lfsui` starts it, now and at each login; `loginctl enable-linger` also without a login.
- `tmux -L lfsui attach` shows its log and takes its keys; Ctrl+B, then D leaves it running.
- `record=1` behind the project [records](#recordings) what happens. The files are in `.recordings` in its folder: copy them to a computer with Windows for LfsUI Player.
- For [several servers](LfsUIRunner.md#several-servers) make a service for each, with its `server=<name>`, and another name than `lfsui` for its `tmux` in all three places.
- Two services in the same Wine prefix can end each other when one is stopped: give each a prefix of its own.

## Command line

```
LfsUIRunnerCon.exe [project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0|1] [debug=0|1] [console=0|1] [ids=120-239] [record=1] [flush=1] [days=3] [updates=0]
LfsUIRunnerCon.exe <group>.lfsgroup [insim=<file>] [server=<name>] [admin=0|1] [debug=0|1] [console=0|1] [updates=0]
LfsUIRunnerCon.exe <project> ... test=1 [debug=1]
LfsUIRunnerCon.exe <project or mask> ... check=1
LfsUIRunnerCon.exe <tool>.js [project=...] [debug=1]
LfsUIRunnerCon.exe /?
```

| Parameter | Does |
|---|---|
| `project` | A project to run, or several. A path starts from the current folder |
| `<group>.lfsgroup` | [A group of projects](LfsUIRunner.md#groups), saved in LfsUI Runner or written by hand, to run the same ones every time |
| `move=0,8` | Moves the HUDs of the project before it to the right and down, when they lie where another project's do |
| `ids=120-239` | The button IDs to use, when another runner runs beside this one |
| `insim=<file>` | Takes the servers and their connections from [another file](LfsUIRunner.md#another-file) than the `server.ini` beside the program. A file that is not there ends the program |
| `server=<name>` | Runs for [one of several servers](LfsUIRunner.md#several-servers), a section `[Server <name>]` in `server.ini`: with its connection, the projects run last for it and its own data. Without it the first one there. A name with a space: `"server=Race night"`. A name that is not there ends the program |
| `admin=1` | Looks after the server too, with the project [admin](.projects/admin.md) ([Server admin](LfsUIRunner.md#server-admin)). It is kept with the projects run last; `admin=0` ends that |
| `debug=0`, `debug=1` | [What the log shows](#the-log) |
| `console=0`, `console=1` | Whether [LFS's messages](#the-log) are in it |
| `record=1` | [Records](#recordings) what happens, from the start on. Without it nothing is recorded until you press S |
| `flush=1` | How many minutes [the recording](#recordings) collects in memory before it is written to the disk |
| `days=3` | How many days of recordings are kept, 3 without it; [those before are deleted](LfsUIRunner.md#recordings). `days=0` keeps all |
| `updates=0` | Does not look for [a newer version](#a-newer-version) of LfsUI or of a project |
| `test=1` | Runs [the projects' tests](#tests-and-tools) |
| `check=1` | [Checks projects for errors](#checks) without running them |
| `<tool>.js` | Runs [a tool](#tests-and-tools), on the project of its name or the one of `project=` |
| `/?` | Shows the help, as `-?`, `-h` and `--help` do |

## Keys

| Key | Does |
|---|---|
| L | Lists the projects, each with its number and what it does |
| 1 to 9 | Switches the project of that number on or off; the others go on |
| R | Reads the projects and their scripts again, after you saved them in LfsUI Studio. The connections keep their values and are shown the screens shown at start again |
| D | Switches the debug log on or off |
| C | Switches LFS's messages in the log on or off |
| S | Starts or stops [the recording](#recordings); the projects go on |
| / or ! | Begins [a line](#typing-as-in-lfs) typed as in LFS, T an empty one for the chat |
| Q | Ends the connection and the program, as Ctrl+C or closing its window does |

## Typing as in LFS
Manage a server without being in LFS: a line typed in the console does what it does in LFS, typed by the player at this computer. On a server you host, or a rented one, that is the host.

| Line | Does |
|---|---|
| `/i discord Race at 8`, `!mods gt` | A command of the projects, or the runner's own (`/i run`) |
| `/i run steward settings`, `/i run steward WARN_POINTS 6` | [A project's settings](LfsUIRunner.md#settings-from-inside-lfs): their names, told here in the place of the menu in LFS, and one changed |
| `/restart`, `/kick bob`, `/track BL1` | A command of LFS |
| T, then `Welcome` | A line of the chat |

- **Enter** sends the line, **Esc** leaves it, **Up** and **Down** bring back those typed before. The log goes on above it. It has 63 characters at most, as in LFS.
- **With [watch only](LfsUIRunner.md#watch-only)** only the commands of your projects are taken (`/i rules`): LFS gets no command and no chat from here.
- **What is answered** in the next 5 seconds is in the log, with `console=0` too: the messages of the projects, LFS's own lines and the chat.
- **Menus** open in LFS, not in the console: use the commands that answer with a line, such as `/i admin next`, `/i group 2` or `/i mods gt`.

## The log
Each line has its time and its project's name. Errors are in red.

- **`debug=1`** shows everything: the sessions, the screens shown and hidden, the buttons clicked, the texts typed, the commands, what the script logs and its errors, with their line. It is so at the first start.
- **`debug=0`** shows only the scripts' own lines (what they log, loading them, their errors) and the program's (the projects opened, connection errors).
- **LFS's messages**, all it writes on its screen, the chat too, are in the log with either, in LFS's colours (black as dark grey); `console=0` or the key C leaves them out. It is kept for the next start, as `debug=` is.

To keep the log, send it to a file. It is written in UTF-8, each line at once, without colours:

```
LfsUIRunnerCon.exe .projects\<name>.lfsproj > run.log
```

## When something fails
With an `AlertAddress` in the server's section of `server.ini`, a Discord webhook or `https://ntfy.sh/<name>`, the errors of the log are written there too, and that LFS is back ([more](LfsUIRunner.md#when-something-fails)):

```ini
[Server Race night]
Address=192.168.1.20
Port=29999
AlertAddress=https://ntfy.sh/<name>
```

The log tells whether the first message was taken, or why not. A program that has ended tells nothing: a service that starts it again is still of use.

## A newer version
As it starts to run projects, and then once a day, it asks GitHub for the latest release of LfsUI, and the [LfsUI Hub](LfsUIStudio.md#lfsui-hub) for the projects it runs. The log tells what is newer, once:

```
20:15:03  LfsUI 1.1.0.0 is available, you have 1.0.0.0: https://github.com/iznoguuud/lfs/releases/latest
20:15:03  mods 1.1 is in the LfsUI Hub, you have 1.0: LfsUI Runner's Project > LfsUI Hub updates it
```

- It downloads nothing and goes on running. When GitHub does not answer, nothing is said.
- Of the projects those are told that are where the hub puts them, in `.projects` beside the program. After an update there press R.
- `updates=0` on the command line turns it off, as does LfsUI Studio's *Tools > Options*, for the studio and LfsUI Runner too.

## Recordings

A recording keeps what happened, as in LfsUI Runner's window: [what is in it, where it is and who may see it](LfsUIRunner.md#recordings).

- **`record=1`** on the command line records each connection to LFS from its beginning:
  ```
  LfsUIRunnerCon.exe .projects\<name>.lfsproj record=1
  ```
  Without it nothing is recorded: it is not kept for the next start, so put it into the shortcut, the scheduled task or the service.
- **S** starts and stops it while the program runs, also in the middle of a race; the projects go on. Started again it goes on in the same file of the day.
- **The last 3 days are kept**, those before are deleted: `days=30` keeps 30, `days=0` all.

The log tells the file as a recording begins. It is in `.recordings` beside the program, or in the folder [`lfsui.ini`](#files) names.

[LfsUI Player](LfsUIPlayer.md) shows a recording again. It is a program for a computer with a desktop: copy the file there from a server without one.

It is written to the disk every minute (`flush=` says otherwise) and as it ends. So end the program with Q or Ctrl+C: closed by force it loses what was not written yet.

## Checks
`check=1` looks for errors in projects without running them, as *Project > Check* does in LfsUI Studio. No LFS is needed. It takes one project, several, or a mask for all of a folder:

```
LfsUIRunnerCon.exe .projects\mine.lfsproj check=1
LfsUIRunnerCon.exe C:\work\*.lfsproj check=1
```

It writes a line for each thing it finds, with its line in the file, a `PASS` line for each project without an error, and a total:

```
FAIL  mine.lfsproj(14): error references: screen Shop, element 10: onclick sellClick: the script has no such function
mine.lfsproj(20): warning layout: screen Shop, element 12: its text needs about 90 units, it has 60
0 passed, 1 failed
```

Warnings do not count. The projects are only read. [What it looks at](AGENTS.md#static-checks).

## Tests and tools
`test=1` plays the test in a project, in the LFS Emulator inside the program:

```
LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1
```

Several projects, or a group of them (`.lfsgroup`), are tested one after the other. It writes a line for each check, PASS or FAIL, and the total at the end; `debug=1` shows the run's log too. LFS may run meanwhile: the test does not reach it, nor the project's saved data. [AGENTS.md](AGENTS.md#8-testing) tells how to write one.

A tool is a `.js` file that comes with a project and does a job in place of a test, such as a report of some files. It is run in the same way, on the project of its name (`mine.report.js`: `mine.lfsproj`) or on the one of `project=`. Other `name=value` parameters are the tool's own:

```
LfsUIRunnerCon.exe .projects\mine.report.js project=.projects\other.lfsproj month=12
```

## Exit code

| Started for | Exit code |
|---|---|
| Projects | 0; 1 with no project to run, or none that it can open, an `insim=` that is not there, or a `server=` that is not in the file |
| `check=1` | The number of errors, 0 when there are none |
| A test or a tool | The number of checks that failed, 0 when all passed; 1 when it could not run |

## Files
Beside the program:

| File | Holds |
|---|---|
| `LfsUIRunnerCon.<server>.lfsgroup` | The projects run last on a server, for a start without one. A test, a tool or `check=1` leaves it as it was |
| `LfsUIRunnerCon.ini` | Whether the debug log is on (`Debug`) and LFS's messages are logged (`Console`) |
| `.recordings\` | [The recordings](#recordings), those of LfsUI Runner's window too: a folder for each server and in it a file for each day. Not here when `lfsui.ini` names another folder |
| `lfsui.ini` | What all the programs of LfsUI share: whether newer versions are looked for (`CheckForUpdates=0` in `[LfsUI]`: no) and another folder for the recordings (`Recordings=D:\Recordings` there, or *Tools > Options* of LfsUI Runner). It is only read |
| `players.ini` | Your LFS user name, for single player, and which players have [speeds in miles](LfsUIRunner.md#commands-in-lfs); the same file for LfsUI Studio and LfsUI Runner |
| `server.ini` | [The connection to LFS](LfsUIRunner.md#connection-settings-serverini), the same file for LfsUI Runner and LfsUI Studio; `insim=` names another one |
