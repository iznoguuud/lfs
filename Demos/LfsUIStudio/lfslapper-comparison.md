# LfsUI and LFSLapper

Two ways to look after a server of Live for Speed (LFS) and to give its players something to see. This page compares what each can do now.

- **LfsUI**: LfsUI Studio, LfsUI Runner, LfsUI Runner Console and LfsUI Player, of this repository. GNU GPL, version 3 or later; the components they are made with are under the MIT licence.
- **LFSLapper** 8.0.0.2, its latest release, of 30 May 2026 (8.0.0.3 is being tested), by Robert Braccagni (Gai-Luron), kept up by the LFS community: a console program that runs a server by a script of its own language. GNU GPL, version 3. It is in LFS's [forum](https://www.lfs.net/forum/262-LFSLapper-Development).

Compared on 31 December 2026. LFSLapper's side comes from its source, its documents and the scripts it comes with; it was run for [Speed and memory](#speed-and-memory), beside a stand-in for LFS. *Not found* means just that.

## In short
| Who | Better served by |
|---|---|
| A server that is to run with settings alone, tried by many over many years | LFSLapper |
| Commands from a Discord channel | LfsUI, by settings; LFSLapper, by a script |
| A league: races by minutes or km, pit stops to make, pit windows, resets, controls, setups, groups, the order of the grid | LfsUI, by settings; LFSLapper, tried for longer, but for setups and a grid by lap times |
| Somebody who wants screens and rules of their own and is no programmer | LfsUI |
| Rules that have to be right before players meet them | LfsUI, for its tests |
| Finding out afterwards what went wrong on a server | LfsUI, for its recordings |
| Several things on one server, each switched, set and reloaded alone | LfsUI |
| Something for a driver on their own computer, without a server | LfsUI |
| A server that runs LFSLapper now | Either: LfsUI Runner [imports](LfsUIRunner.md#import-from-lfslapper) its servers, settings and lap records from LFSLapper's folder, its scripts can be converted ([FromLapper.md](FromLapper.md)), and LfsUI can be tried beside it first, without doing anything there ([*Watch only*](LfsUIRunner.md#watch-only)) |

## What a server gets without a script
LFSLapper has these in `LFSLapper.lpr`, a text file. In LfsUI they are settings of the example projects [admin](.projects/admin.md), [laptimes](.projects/laptimes.md), [drift](.projects/drift.md), [discord](.projects/discord.md), [mods](.projects/mods.md), [scrutineer](.projects/scrutineer.md) and [marshal](.projects/marshal.md). On both sides many are off until they are set; those for idle and for slow drivers have to be uncommented in LFSLapper's file.

| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Changed in | A text file, then `!reload` | A dialog, each value with what it is and its limits; also while it runs | LfsUI |
| Idle drivers | A warning, then to spectate, in a race; a list of those spared | One warning, then to spectate; the host, admins and a list are spared | Even |
| Drivers who are too slow | A warning, then to spectate, by a share of the lap time set for the track and car | The same, by a share of the record in that car on the track | Even |
| AI drivers kept out | A setting | A setting | Even |
| Setups held to limits | By a script (`GetPlayerSetup`) | Limits typed for each car in a menu; who does not fit is told what is wrong, or sent to spectate | LfsUI |
| The lights of a layout, its pit lane | Lights by a script (`StartLightControl`); a pit lane not found | A menu for the lights, which flash by themselves before a car in trouble; a speed limit in the pit lane, and an exit that can be closed | LfsUI |
| Floods and bad words | Yes | Yes | Even |
| Votes | A share for each of restart, qualify and end; allowed laps from and to | The same | Even |
| The next race, tracks and cars in turn | Yes | Yes, mods too | Even |
| Handicaps | By car, car and track, user: who has too little is sent away. A menu (`!hc`) for each player's own; given by the server with a script | By car, car and track, user, given to the driver by the server; by a menu for admins too, kept for each driver | LfsUI |
| A lap time asked for to join | Ten levels, with *and* and *or*, users who always may; from a number of drivers on | The same, any number of levels; a driver is told what is missing | Even |
| Allowed mods | By a function of the script | A setting, for each track if wanted; a menu that looks through all of LFS's mods | LfsUI |
| Records and top lists | Up to ten best laps of a driver, car and track; splits against one's best of the session, one's best on the server or the world record | Every lap, with why it did not count, by the LFS user name; boards, one's own laps; splits against one's best, the server's and the world record | LfsUI for laps |
| Drift | The best scores by the LFS user name, car and track, a board, a meter to switch on, several events for scripts | Combos, single drifts and laps, by the LFS user name; a board | Even |
| Races by minutes or km, pit stops to make | By scripts it comes with, to be switched on in a file: minutes with extra laps, or a length in km (`!mins`, `!kms`), the time left shown; who has not made LFS's required stop is reminded at 50, 70 and 85 % of the race. More than that one stop by a script of one's own | Minutes with extra laps, or km, counted anew on each track, typed in the menu or a setting, the time left shown; a number of pit stops, their least duration, each driver's own shown, 30 seconds for those not made | LfsUI |
| Pit windows, car resets | The pit window is told of, a penalty needs a script; each reset after the first lap brings a drive-through, 30 seconds in the last one | Both told of, a number of resets allowed, with the penalty chosen: a warning, a drive-through, 30 seconds, to spectate | LfsUI |
| Speeding in the pit lane too often | LFS's penalties for it are counted; what happens then is commented out: a kick | Each time counted, also while a penalty of LFS's is open; the driver is told how often it is let pass, then to spectate | LfsUI |
| Controls allowed | Asked for or not allowed, then to spectate | The same, and not let in to begin with | Even |
| Qualifying groups | A driver's place and group are told | The same, and one group drives at a time | LfsUI |
| The order of the grid | LFS's own from a menu: fixed, as finished, reversed, random; by the best laps a setting without effect in this release | LFS's own from a menu, the same four; by the best laps, the best or the slowest first | LfsUI, for lap times |
| Host commands at a time of the day | By a line of script, on days of the week, the month or the year too | A setting, on the same days, and on such as the first Sunday or the last day of a month | LfsUI |
| Menus in LFS for admins | Members, handicaps, the track, layouts (`!ll`), the cars, the race with its laps, qualifying, wind, weather, start, a required pit stop, the cockpit view and joining later (`!gui`), help | Players (spectate, kick, ban), the track, now or after the race, the cars, the mods, handicaps, layouts, the race with the same and hours, minutes or km, car resets and the wrong way; a length set during a race waits for the next one, as LFS would cut the race that runs. Weather only before LFS 0.8, which has none to choose | LfsUI for players, mods and handicaps, LFSLapper for members |
| Settings changed in LFS | Those of the menus above; others in its file, read again by `!reload`; some by a line of script (`SetConfigVar`), until it is read again | Every setting of every project, by a menu for admins or a command, but for keys and passwords; kept, and in use once the race has ended or at once | LfsUI |
| A safety car | A panel for admins (`!sc`), which tells the drivers | The project [safetycar](.projects/safetycar.md): an AI driver leads the field, or a virtual one; speeding and overtaking are noted | LfsUI |
| Discord | Writes, also with pictures and colours, and reads up to five channels | Results and a season's standings as tables, records, wins and kicks written, as cards with colours, and contacts, each with a link that shows it in a browser; one channel read, for chat both ways, questions, and commands of those named | LfsUI for what is ready |
| Without being in LFS | LFS's commands typed in its console, for all its servers at once, and `start`, `stop` for each; commands from a Discord channel, with a script for them | Commands from a Discord channel, by settings; LFS's and the projects' commands, chat and changed settings typed in LfsUI Runner Console | LfsUI for the projects' commands and Discord, LFSLapper for several servers at once |
| Sounds | LFS's own with a message | LFS's own with warnings, votes and kicks, switched by a setting; for a driver at their own computer speech and beeps too | LfsUI |
| The players' languages | English, French, Dutch, Norwegian, its menus and help in English alone; English until a player chooses another (`!myconfig`) | English, Dutch, French, German, Greek, Norwegian, Spanish, Turkish, menus too, in eight projects for servers; by the language of the player's LFS, without a choice. The French, Dutch and Norwegian texts are new, no native speaker has read them yet | LfsUI |
| km/h or mph | Each player chooses (`!myconfig`) | Each player chooses (`/i run units`) | Even |
| LFS World, LFS's list of mods | World records, racers' statistics, the mods, with a key of one's own | World records, a player's statistics, all mods by their names, with a key of one's own | Even |

## Making something of your own
| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Language | Its own (`.lpr`) | JavaScript | LfsUI, as it is known and described everywhere |
| Editor | Any text editor | Completion, tips, checks while typing, a formatter, search by regular expressions, several carets, a map of the script | LfsUI |
| Screens | Buttons opened and closed one by one, by numbers in the script | A designer; `{name}` values in the texts, menus with *back* | LfsUI |
| Finding a mistake | The log names file and line; lines written to the console, and the events, subs and variables as they come, when switched on | The log names the line, with lines of the script's own; breakpoints, steps, variables | LfsUI |
| Testing without LFS | Not found | A test in each project: players, laps, clicks and whole races in the LFS Emulator, which does kicks, penalties, restarts, track changes and the race's settings as LFS too | LfsUI |
| A run again as it was | Not found | *Record*, once switched on, keeps what happened on the last three days or as many as you say, also on a real server. LfsUI Player shows any moment of it without LFS, on a race map, with the menus a driver had on the screen and a timeline of what happened: laps, passes, pit stops, flags, contacts, penalties, chat, commands. A contact can be given to anybody as a link that shows it in a browser | LfsUI |
| AI assistants | Nothing from the project | Built into the studio; a guide for others ([AGENTS.md](AGENTS.md)) | LfsUI |
| Events ready made | Many: a best lap, each split with one's best, gaps, a place on the track, acceleration, spinning, idle | What LFS tells, best laps and splits, gaps, a place on the track, spinning, idle; acceleration is made from the car updates | Even |
| Things by the clock | In some seconds (`DelayedCommand`; from 0.1 s on in the test version 8.0.0.3), at a time of the day, on such days too (`RegisterScheduleAction`) | In some ms, once or again and again (`setTimeout`, `setInterval`), steps after one another (`await`), at a time of each day or of some days of the week, the month and the year (`everyDay`) | LfsUI |
| Data | Values by a name, for the server or a user | The same, and SQL | LfsUI |
| Objects on the track, start lights | Yes, by LFS's numbers | Yes, by names; layouts saved in LFS too | LfsUI for ease |
| A player's setup | Its values by name (`GetPlayerSetup`), as they send it | The same (`setupValues`); one saved in LFS and a car exported in the garage too, on this computer | LfsUI |
| A pit stop | The tyres put on, the fuel and the times; what was repaired as a text (`PitWork`): mechanical, minor or major damage | `onPit`: the tyres put on, the fuel, and the places repaired, each by its name | LfsUI for the places repaired |
| Pictures, dials and lines over LFS | None | `draw`, for the player at the computer, with icons, gradients and parts that move by themselves (`moveDrawing`) | LfsUI |
| AI cars, the camera, the forces and the dashboard | Not found | Yes | LfsUI |
| Files | Reads, writes, moves and deletes files and folders | Its own data, databases its user puts there; reads LFS's layouts, setups, replays' results, laps, shapes of tracks and cars exported in the garage by name | LFSLapper for reach, LfsUI for safety |
| The web | An address called, its answer run as script | An address its user allows, the answer as text | LfsUI for safety |
| Scripts by others | Many years of them in the forum | The example projects, each with its test; none by others yet | LFSLapper |
| Getting and sharing them | Copied from the forum by hand, into one's own script | The [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub): a window that searches, installs and updates projects, and tells first what each may do; one handed in is checked and tested before others get it | LfsUI |

## Running
| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Several things at once | Parts of one script: a mistake in it ends the sub it is in, one the program does not foresee starts all of it again, and after five in a short time it waits; a change reloads all | Projects of their own: one that fails, is changed or switched off leaves the others | LfsUI |
| Several servers | One program for all of them, each with a script, data and logs of its own; listed in a file (`LFSServers.cfg`), taken up while it runs | A program for each, so that one that ends takes no other with it; listed in `server.ini`, changed in a window | A matter of taste |
| Tried on the real server before it counts | Not found | *Watch only*: the projects run beside another program, nothing they do reaches LFS, the log tells what it would have been | LfsUI |
| Telling its owner | A mail when it fails; the records sent to a site by FTP | What fails, and that LFS is back, to a Discord channel or a phone; its log and recordings; what happens on the server to Discord | LfsUI; LFSLapper for FTP |
| Without LFS, or when it is gone | Tries again every minute | Tries again every 5 seconds | Even |
| A newer release | Told of in the forum; no check by the program found | LfsUI Studio and LfsUI Runner's window look once a day, download the setup and start it; the console tells it in its log. Newer versions of the projects that run are told there too | LfsUI |
| Needs | .NET Framework 4.8.1; LFS 0.8C or later, older releases for an older LFS | Nothing else; tried with LFS 0.7F and 0.8D | LfsUI |
| Systems | Windows; Linux with Mono | Windows; Linux with Wine | LFSLapper |
| On one's own LFS | In single player, by its authors; as a guest on a server not found | In single player and as a guest | LfsUI |
| Open to the network | A port (3002) on all of the computer's addresses, behind a password made anew at each start | None. Only a project that shows the dashboard or the forces of an LFS on another computer receives them on a port | LfsUI |
| Tried on servers | By many, since 2005 | By few, since December 2026 | LFSLapper |

## Speed and memory
Measured on 31 December 2026. A small program played a server with 40 players and measured from outside. LFSLapper 8.0.0.2 ran as it comes, LfsUI Runner Console with *admin* and *laptimes* (its look for a newer release off, `updates=0`), so that both kept records and watched the players; both with the same small script for the answers, each in its language. Medians of 3 runs, one after another, each begun with the same records: none in LfsUI, those of one driver in LFSLapper.

| | LFSLapper | LfsUI | Ahead |
|---|---|---|---|
| Ready after its start | 0.5 s | 0.3 s | LfsUI |
| Memory of its own | 27 MB | 15 MB | LfsUI |
| Processor while nothing happens, % of a core | 0.51 | 0.19 | LfsUI |
| From a lap to the script's message: usual / slowest | 93 / 120 ms | 0.4 / 1.2 ms | LfsUI |
| 40 cars 10 times a second, % of a core | 0.7 | 0.5 | LfsUI |
| 40 cars 20 times a second | 1.0 | 1.0 | Even |
| A lap, with all that is done with it | 0.3 ms | 0.6 ms | LFSLapper |
| Script: 10,000 square roots added up | 109 ms | 1.2 ms | LfsUI |
| Script: 10,000 counts by a name | 146 ms | 2.2 ms | LfsUI |

- **LFSLapper looks for news from LFS every tenth of a second**, which is what its answers wait for. A menu in LFS feels it; a record told a tenth later does not matter.
- **LfsUI does more with a lap**: *laptimes* stores every one, not only the best, and brings the screens it changes up to date. It costs about the same with many laps kept.
- **Moving cars**: a project says how often it wants to be told of them. *admin* takes two updates a second, *laptimes* one; a project that takes them all costs more.
- None of it is much for a computer: with 40 cars either takes some 1 % of one core.
