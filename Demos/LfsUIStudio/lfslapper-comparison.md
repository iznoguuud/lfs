# LfsUI and LFSLapper

Two ways to look after a server of Live for Speed (LFS) and to give its players something to see. This page compares what each can do now.

- **LfsUI**: LfsUI Studio, LfsUI Runner and LfsUI Runner Console, of this repository.
- **LFSLapper** 8.0.0.2, its latest release (8.0.0.3 is being tested), by Robert Braccagni (Gai-Luron), kept up by the LFS community: a console program that runs a server by a script of its own language. GNU GPL, version 3. It is in LFS's [forum](https://www.lfs.net/forum/262-LFSLapper-Development).

Compared on 26 December 2026. LFSLapper's side comes from its source, its documents and the scripts it comes with; it was run for [Speed and memory](#speed-and-memory), beside a stand-in for LFS. *Not found* means just that.

## In short
| Who | Better served by |
|---|---|
| A server that is to run with settings alone, tried by many over many years | LFSLapper |
| World records and racers' statistics of LFS World, commands from a Discord channel | LFSLapper |
| Pit windows, qualifying groups, controls that are not allowed | LFSLapper |
| Somebody who wants screens and rules of their own and is no programmer | LfsUI |
| Rules that have to be right before players meet them | LfsUI, for its tests |
| Several things on one server, each switched, set and reloaded alone | LfsUI |
| Something for a driver on their own computer, without a server | LfsUI |
| A server that runs LFSLapper now | Either: its records, settings and scripts can come along ([FromLapper.md](FromLapper.md)) |

## What a server gets without a script
LFSLapper has these in `LFSLapper.lpr`, a text file. In LfsUI they are settings of the example projects [admin](.projects/admin.md), [laptimes](.projects/laptimes.md), [drift](.projects/drift.md) and [discord](.projects/discord.md).

| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Changed in | A text file, then `!reload` | A dialog, each value with what it is and its limits; also while it runs | LfsUI |
| Idle drivers | Two steps, a list of those spared | One warning, then to spectate; the host, admins and a list are spared | Even |
| Floods and bad words | Yes | Yes | Even |
| Votes | A share for each of restart, qualify and end; allowed laps from and to | A share for each of them; allowed up to a lap | LFSLapper for the first lap |
| The next race, tracks and cars in turn | Yes | Yes, mods too | Even |
| Handicaps | By car, car and track, user: who has too little is sent away | The same, given to the driver by the server | LfsUI |
| A lap time asked for to join | Ten levels, with *and* and *or* | One level, any one of a list of times; from a number of drivers on | LFSLapper |
| Allowed mods | By a function of the script | A setting, for each track if wanted | LfsUI |
| Records and top lists | Up to ten best laps of a driver, car and track; splits against one's best, the server's or the world record | Every lap, with why it did not count; boards, one's own laps; splits against one's best and the record | LFSLapper for the world record, LfsUI for laps |
| Drift | Scores, with several events for scripts | Combos, single drifts and laps, a board | Even |
| Pit windows, car resets, controls allowed, qualifying groups, the order of the grid | Yes | Nothing ready | LFSLapper |
| Menus in LFS for admins | Members, handicaps, the track, the cars and the race (`!gui`), help | Players (spectate, kick, ban), the race, the next track | Even |
| Discord | Writes, also with pictures and colours, and reads | Results, records and kicks written | LFSLapper |
| The players' languages | English, French, Dutch, Norwegian | English, German, Greek, Spanish, Turkish; by the language of their LFS | Even |
| LFS World, LFS's list of mods | World records, racers' statistics, the mods, with a key of one's own | Nothing ready; a script can ask for them (`webRequest`) | LFSLapper |

## Making something of your own
| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Language | Its own (`.lpr`) | JavaScript | LfsUI, as it is known and described everywhere |
| Editor | Any text editor | Completion, tips, checks while typing, a formatter | LfsUI |
| Screens | Buttons opened and closed one by one, by numbers in the script | A designer; `{name}` values in the texts, menus with *back* | LfsUI |
| Finding a mistake | The log names file and line; lines written to the console | The same, and breakpoints, steps, variables | LfsUI |
| Testing without LFS | Not found | A test in each project: players, laps, clicks and whole races in the LFS Emulator | LfsUI |
| AI assistants | Nothing from the project | Built into the studio; a guide for others ([AGENT.md](AGENT.md)) | LfsUI |
| Events ready made | Many: a new best split, gaps, a place on the track, acceleration, spinning, idle | Fewer: what LFS tells, the rest made from it | LFSLapper for ease |
| Things by the clock | In some seconds (`DelayedCommand`), at a time of the day (`RegisterScheduleAction`) | In some ms, once or again and again (`setTimeout`, `setInterval`), steps after one another (`await`); the time of the day compared each second | LfsUI for short times, LFSLapper for those of the day |
| Data | Values by a name, for the server or a user | The same, and SQL | LfsUI |
| Pictures, dials and lines over LFS | None | `draw`, for the player at the computer | LfsUI |
| AI cars, the camera, the forces and the dashboard | Not found | Yes | LfsUI |
| Files | Reads, writes and deletes text files | Its own data, databases its user puts there | LFSLapper for reach, LfsUI for safety |
| The web | An address called, its answer run as script | An address its user allows, the answer as text | LfsUI for safety |
| Scripts by others | Many years of them in the forum | 40 example projects, each with its test | LFSLapper |

## Running
| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Several things at once | Parts of one script: an error that ends one starts all of it again, and after five in a short time it waits; a change reloads all | Projects of their own: one that fails, is changed or switched off leaves the others | LfsUI |
| Several servers | One program for all of them (`LFSServers.cfg`) | A program for each, so that a fault stops one only (`insim.ini`) | A matter of taste |
| Without LFS, or when it is gone | Tries again every minute | Tries again every 5 seconds | Even |
| A newer release | Told of in the forum; no check by the program found | LfsUI Studio looks once a day, downloads its setup and starts it. LfsUI Runner does not look | LfsUI |
| Needs | .NET Framework 4.8.1 | Nothing else | LfsUI |
| Systems | Windows; Linux with Mono | Windows; Linux with Wine | LFSLapper |
| On one's own LFS, as a guest or alone | Made for a host | Yes | LfsUI |
| Open to the network | A port for remote control (3002) on all of the computer's addresses | None | LfsUI |
| Tried on servers | By many, since 2005 | By few, since December 2026 | LFSLapper |

## Speed and memory
Measured on 26 December 2026. A small program played a server with 40 players and measured from outside. LFSLapper ran as it comes, LfsUI Runner Console with *admin* and *laptimes*, so that both kept records and watched the players; both with the same small script for the answers, each in its language. Medians of 3 runs, one after another.

| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Ready after its start | 0.5 s | 0.2 s | LfsUI |
| Memory of its own | 27 MB | 11 MB | LfsUI |
| Processor while nothing happens, % of a core | 0.50 | 0.07 | LfsUI |
| From a lap to the script's message: usual / slowest | 94 / 121 ms | 0.4 / 1.5 ms | LfsUI |
| 40 cars 10 times a second, % of a core | 0.8 | 0.7 | Even |
| 40 cars 20 times a second | 1.1 | 1.5 | LFSLapper |
| A lap, with all that is done with it | 0.3 ms | 1.8 ms | LFSLapper |
| Script: 10,000 square roots added up | 109 ms | 1.1 ms | LfsUI |
| Script: 10,000 counts by a name | 150 ms | 2.6 ms | LfsUI |

- **LFSLapper looks for news from LFS every tenth of a second**, which is what its answers wait for. A menu in LFS feels it; a record told a tenth later does not matter.
- **LfsUI does more with a lap**: *laptimes* stores every one, not only the best, and brings the screens of all 40 players up to date.
- None of it is much for a computer: with 40 cars either takes less than a fiftieth of one core.
