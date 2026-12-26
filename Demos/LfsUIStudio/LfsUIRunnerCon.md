# LfsUI Runner Console

## Introduction
`LfsUIRunnerCon.exe` is [LfsUI Runner](LfsUIRunner.md) as a console program: it runs projects made in [LfsUI Studio](LfsUIStudio.md) in Live for Speed, one or several at once, and writes its log to the console. Use it on a server, in a scheduled task or from a script. It also runs a project's test, without LFS.

It runs a project the same way as LfsUI Runner's window. What both share is described there: [a project's settings](LfsUIRunner.md#settings-of-a-project), [host mode](LfsUIRunner.md#host-mode), [server admin](LfsUIRunner.md#server-admin), [a rented host](LfsUIRunner.md#a-rented-host), [the commands in LFS](LfsUIRunner.md#commands-in-lfs), [several projects at once](LfsUIRunner.md#several-projects-at-once) and [the connection](LfsUIRunner.md#connection-settings-insimini).

## Running
1. Start LFS with InSim on a port, [as for LfsUI Runner](LfsUIRunner.md#running).
2. Open a command window in the program's folder and start it with a project:
   ```
   LfsUIRunnerCon.exe .projects\<name>.lfsproj
   ```
3. It connects at once to the first server of `insim.ini`, which is the LFS running on this computer unless you changed it. For another one, or other settings, see [Connection settings](LfsUIRunner.md#connection-settings-insimini).
4. Q ends it.

- **Without a project** on the command line it runs what it ran last. With none to run it shows its help and ends.
- **Without LFS**, or when it is gone, it waits and connects by itself once LFS is there.

## On Linux
It runs under Wine, also on a server without a display (tried with Wine 10.0 and 11.23, with LFS 0.8D on another computer; not yet with LFS under Wine too):

```
wine LfsUIRunnerCon.exe .projects/<name>.lfsproj
```

- **LFS in the same Wine prefix:** put `/insim 29999` into LFS's `data\script\autoexec.lfs`. Wine does not tell the port on LFS's command line.
- **LFS on another computer:** a server with its `Address` and `Port` in [`insim.ini`](LfsUIRunner.md#connection-settings-insimini).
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
- For [several servers](LfsUIRunner.md#several-servers) make a service for each, with its `server=<name>`, and another name than `lfsui` for its `tmux` in all three places.
- Two services in the same Wine prefix can end each other when one is stopped: give each a prefix of its own.

## Command line

```
LfsUIRunnerCon.exe [project [move=0,8]] ... [insim=<file>] [server=<name>] [admin=0|1] [debug=0|1] [ids=120-239]
LfsUIRunnerCon.exe <list>.lfsrun [insim=<file>] [server=<name>] [admin=0|1] [debug=0|1]
LfsUIRunnerCon.exe <project> test=1 [debug=1]
LfsUIRunnerCon.exe <project or mask> ... check=1
LfsUIRunnerCon.exe <tool>.js [project=...] [debug=1]
LfsUIRunnerCon.exe /?
```

| Parameter | Does |
|---|---|
| `project` | A project to run, or several. A path starts from the current folder |
| `<list>.lfsrun` | [A list of projects](LfsUIRunner.md#several-projects-at-once), to run the same ones every time |
| `move=0,8` | Moves the HUDs of the project before it to the right and down, when they lie where another project's do |
| `ids=120-239` | The button IDs to use, when another runner runs beside this one |
| `insim=<file>` | Takes the servers and their connections from [another file](LfsUIRunner.md#another-file) than the `insim.ini` beside the program. A file that is not there ends the program |
| `server=<name>` | Runs for [one of several servers](LfsUIRunner.md#several-servers), a section `[Server <name>]` in `insim.ini`: with its connection, the projects run last for it and its own data. Without it the first one there. A name with a space: `"server=Race night"`. A name that is not there ends the program |
| `admin=1` | Looks after the server too, with the project [admin](.projects/admin.md) ([Server admin](LfsUIRunner.md#server-admin)). It is kept with the projects run last; `admin=0` ends that |
| `debug=0`, `debug=1` | [What the log shows](#the-log) |
| `test=1` | Runs [the project's test](#tests-and-tools) |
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
| Q | Ends the connection and the program, as Ctrl+C or closing its window does |

## The log
Each line has its time and its project's name. Errors are in red.

- **`debug=1`** shows everything: the sessions, the screens shown and hidden, the buttons clicked, the texts typed, the commands, what the script logs and its errors, with their line. It is so at the first start.
- **`debug=0`** shows only the scripts' own lines (what they log, loading them, their errors) and the program's (the projects opened, connection errors).

To keep the log, send it to a file. It is written in UTF-8, each line at once:

```
LfsUIRunnerCon.exe .projects\<name>.lfsproj > run.log
```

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

Warnings do not count. The projects are only read. [What it looks at](AGENT.md#static-checks).

## Tests and tools
`test=1` plays the test in a project, in the LFS Emulator inside the program:

```
LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1
```

It writes a line for each check, PASS or FAIL, and the total at the end; `debug=1` shows the run's log too. LFS may run meanwhile: the test does not reach it, nor the project's saved data. [AGENT.md](AGENT.md#8-testing) tells how to write one.

A tool is a `.js` file that a project brings, run in the same way: one runs a project on a recorded race. It is in the [index of the projects](.projects/README.md#tools). Other `name=value` parameters are the tool's own:

```
LfsUIRunnerCon.exe .projects\recorder.replay.js project=.projects\mine.lfsproj speed=4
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
| `LfsUIRunnerCon.<server>.lfsrun` | The projects run last on a server, for a start without one. A test, a tool or `check=1` leaves it as it was |
| `LfsUIRunnerCon.ini` | Whether the debug log is on |
| `insim.ini` | [The connection to LFS](LfsUIRunner.md#connection-settings-insimini), the same file for LfsUI Runner and LfsUI Studio; `insim=` names another one |
