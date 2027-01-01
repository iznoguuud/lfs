# LfsUI and Godot InSim with GIS Hub

Two ways to make programs for Live for Speed (LFS) with buttons on its screen. This page compares what each can do now.

- **LfsUI**: LfsUI Studio, LfsUI Runner, LfsUI Runner Console and LfsUI Player, of this repository. GNU GPL, version 3 or later; the components they are made with are under the MIT licence.
- **Godot InSim** 5.7.1 with **GIS Hub** 2.7.2, by Bokujishin: a library for the Godot game engine, and a program that runs modules made with it. MIT licence. [Godot InSim](https://gitlab.com/godot-insim/godot_insim), [GIS Hub](https://gitlab.com/godot-insim/gis-hub).

Compared on 31 December 2026, with the latest release of each. Their side comes from reading their source, documentation and forum threads; it was run only for [Speed and memory](#speed-and-memory). *Not found* means just that.

## In short
| Who | Better served by |
|---|---|
| Somebody who wants an idea on LFS's screen and is no programmer | LfsUI |
| Several projects at once on your own computer | Either |
| A server that runs for days and is managed from the game | Either |
| Something that must answer at once, or take little of the computer beside LFS | LfsUI |
| Finding out afterwards what went wrong on a server | LfsUI, for its recordings |
| Long calculations with decimals in the script | Godot InSim |
| Programs that need a game engine's graphics, or that read the models of LFS's cars or write any of its files | Godot InSim |

## Making a project
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| Needed | The Godot editor and GIS Hub's source | One setup program | LfsUI |
| Language | GDScript | JavaScript | A matter of taste |
| Screens | Buttons placed by typing position and size, in containers, or where a control of the Godot editor lies, with a preview; the code is copied to the clipboard, one way | A designer: drag, resize, snap, align, group, zoom, LFS's own letters. The screen is a part of the project | LfsUI |
| Menus, *back*, `{name}` values in texts | Written by hand | Built in | LfsUI |
| Button IDs in a project | Given by the program | New ones free, clashes marked and repaired (*Give free IDs*) | Even |
| Debugger | Godot's | Breakpoints and watches, for the script and for its test | Even |
| Examples, and what is ready to use | Seven demo modules. Others by themselves, such as races by time with stops to be made, setups checked against limits, lights on the track, the speed in the pit lane of a layout | [Projects](.projects/README.md) for many uses, each with its test, all four of those among them | LfsUI for their number and tests |
| Getting what others made | Modules downloaded by hand and put into a folder, then GIS Hub started again: 18 on its site beside the demo modules, others in LFS's forum | The [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub): a window that searches, installs and updates, and tells first what a project may do. So far it has the examples alone | LfsUI for getting them, GIS Hub for what others made |
| Sharing what you made | A module exported from the Godot editor, or by a ready job on GitLab, put where its author likes | *Share in LfsUI Hub*, by GitHub: checked and tested there before others get it | LfsUI |
| Taking over a project of the other | Nothing found | A guide for the AI assistant or by hand ([FromGodot.md](FromGodot.md)), two modules converted; no converter that does it by itself | LfsUI |
| AI assistants | Nothing from the project; servers of others for Godot in general | Built into the studio: they write, check, test and look at a project | LfsUI |

## Testing without LFS
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| An LFS to test against | Not found for modules; the library's own tests use a bare connection, a demo module sends every packet to a real LFS | The LFS Emulator: connections, laps, contacts, clicks, races and qualifyings of AI drivers; LFS's packets and lines in its order and at its times, compared with LFS 0.8D; commands such as a kick, a penalty, a restart or another track done as LFS does, checkpoints of a layout crossed | LfsUI |
| Cars that race by themselves | Not found | AI drivers on a test circuit who hold back, overtake and sometimes touch, the same race each time | LfsUI |
| Time | Not found | A fast clock: minutes in a second | LfsUI |
| A run again as it was | A log file of each connection, at first on: every packet with its time, shown again as text. Nothing that plays it | *Record*, once switched on, keeps what happened on the last three days or as many as you say, also on a real server. LfsUI Player shows any moment of it without LFS, on a race map, with the menus a driver had on the screen and a timeline of what happened: laps, passes, pit stops, flags, contacts, penalties, chat, commands. A contact can be given to anybody as a link that shows it in a browser | LfsUI |
| Checks without a run | Godot's editor finds errors in the code | The code, and the screens too: IDs used twice, texts too long, buttons that do nothing | LfsUI |

## What a project can do in LFS
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| Events | Packets, their values also in metres and radians; commands registered by name; lists of the connections and players | Events with plain values (`onLap`, `onContact`, `onCommand`), some that LFS sends no packet for (a best lap, a gap, a spin, a car in a place you chose), and `onPacket` | LfsUI for ease |
| Camera on a car, a camera of its own | By packets | `viewCar`, `setCamera` | Even |
| Moving a car | By a packet; a *Teleporter* module | `moveCar` | Even |
| Pit stops and damage | What a stop repairs as LFS's bits, with a summary in words; the dashboard's engine light and its severe damage by name | `onPit` has the places repaired by names, `onGauges` the same lights; a test plays both. LFS tells neither of the two how damaged a car is | LfsUI for ease |
| Who may join | The request handled and answered by the module; LFS asks from the next connection on after the module is switched on | `onJoinRequest`, `return false`; asked for by itself, always answered | LfsUI for ease |
| AI cars driven by the project | By packets | `aiControl`, tested in the emulator | LfsUI for ease |
| Allowed cars, weights, bans, lights | By packets or commands | By commands (`sendCommand`) | Even |
| Start lights | By a packet | `setLights` | Even |
| The dashboard and the forces of the car (OutGauge, OutSim) | Yes | `onGauges`, `onPhysics`; a test plays both | LfsUI for tests |
| Single layout objects | By packets | `placeObject`, by names; they go with the project, and a hit tells which one | LfsUI for ease |
| Any other packet LFS takes | Yes, by classes with named fields, their values in metres and radians too | `sendPacket` and `packetFields`, by LFS's own names of the fields; what would end the connection of the other projects is refused | Even |
| Database | SQLite | SQLite | Even |
| Addresses on the web | Godot's `HTTPRequest`; the library has LFS's API and LFS World's statistics ready | `webRequest`, its answer `onWebAnswer`; examples show LFS World's records and statistics and the names of mods | Godot InSim for what is ready |
| Each player's language | Told by a packet; the module's texts follow the language of the program | The script's texts in each player's own, from one table (`setTexts`) | LfsUI for ease |
| Sounds | LFS's own with a message; WAV, MP3 and Ogg files, effects and speech by Godot's own classes, but only with its window: `--headless` has neither sound nor speech | LFS's own with a message; `say` with Windows' voices, `playSound` for WAV files and tones, in the console too; a test sees what would be heard | Godot InSim for files and effects, LfsUI without a window and for tests |
| LFS's files | Tracks, layouts, setups, replays, cars, a car's data exported in the garage and more, some written too; the laps LFS writes of a replay (RAF) not found | Read only: the track's path, layouts, setups, the races and results of replays, laps (RAF), shapes of tracks (SMX), a car's data exported in the garage, and which files there are (`lfsFiles`). No models of cars | Godot InSim for the models of cars and writing, LfsUI for laps |
| Graphics of its own over LFS | A window over the whole screen, with all the engine can draw; the user places its parts | `draw`: lines, areas, circles, arcs, SVG paths, texts, pictures, with gradients, outlines, groups and clipping, in a window that follows LFS's; `moveDrawing` glides, turns, sizes and fades them. Moved and sized with the mouse too. A test sees the shapes and saves a picture. No 3D, particles, shaders or blur | Godot InSim for effects and 3D, LfsUI for tests |

## Running
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| Several projects at once | Modules in one program, on one connection, each switched on or off meanwhile | The same: a list in LfsUI Runner's window, or several named to its console | Even |
| Their buttons, the answers to their requests | Kept apart by the program | Kept apart by the program | Even |
| Car positions at different rates | One rate for all, made shorter when a module asks for it; asked for while connected it is marked and waits for the next connection | Each project gets its own | LfsUI |
| Two projects decide who may join | Nothing found that settles it: each module answers LFS itself | A driver joins when no project says no | LfsUI |
| The camera, the start lights, an AI car | Nothing found that settles it | The last one has the camera and the lights, the first one the car; one that ends leaves them to the other | LfsUI |
| Menus and HUDs of several projects | Of buttons nothing found; what several modules draw lies in one window, where the user places each | One menu open at a time; the log tells HUDs that cover each other and where they fit | LfsUI |
| Projects that work together | Modules call each other's functions and share signals; one names those it needs, which are switched on too | Messages and shared values (`tellProjects`, `setShared`); a test can play the other project | Even |
| Switching projects without the window | By commands, in a terminal or typed in LFS by an admin | `/i run` in LFS by the host and admins; keys and typed commands in the console | Even |
| Settings changed without the window | None of its own commands does it; a module can have one that its author wrote | Every setting of every project, by a menu in LFS for admins or a command, but for keys and passwords | LfsUI |
| A project's own page in the program | Yes, a tab for each module, made by its author | A dialog of its settings, from comments in the script; its screens are in LFS | GIS Hub for more than settings |
| The connection is lost | Tries again by itself for more than an hour, but not when LFS is not there at first | Tries again by itself, until told to stop; also when LFS is not there yet | LfsUI |
| Told when something fails | Its log and its window; a message sent elsewhere not found | The log, and once an address is set a Discord channel or a phone too: LFS is gone or back, a script has an error | LfsUI |
| Every player of a server | Yes | Yes (host mode) | Even |
| Without a window | Yes | Yes (the console) | Even |
| A host elsewhere, a rented one | By its address | By its address (`server.ini`) | Even |
| Several servers | The settings of each, with the modules that are on, saved as a file and loaded in the window; one at a time, and the modules' data is the same for all | A list, made and changed in a window; one chosen from the tool bar or on the command line, each with its own projects, settings and data; a program for each | LfsUI |
| A newer release | Once switched on, GIS Hub tells of one of itself as it starts, and of each module whose author wrote that in, and opens the page to get it | LfsUI Studio and LfsUI Runner's window tell of one, looking once a day, download the setup and start it; the console tells it in its log. Of single projects LfsUI Runner and its console tell in their log which ones of the list have a newer version in the LfsUI Hub, whose window installs it | LfsUI |
| Beside other InSim programs | A range of button IDs in the settings | A range on the command line (`ids=`) | Even |
| Tried on the real server before it counts | Not found | *Watch only*: the projects run, nothing they do reaches LFS, the log tells what it would have been | LfsUI |
| Systems | Windows, Linux | Windows, as LFS itself; the console under Wine too, without a display as well. Linux counts only for LFS under Wine, or for a program on another computer than LFS | Godot InSim on Linux, else even |
| What a project may reach | Everything Godot can, files too | Its own data, some of LFS's files to read, and the addresses on the web that its user allows, none at first | LfsUI for safety |

## Speed and memory
Measured on 29 December 2026 with the same job written for each: LfsUI Runner Console (its look for a newer release off, `updates=0`), a program made with Godot InSim 5.7.1 (Godot 4.7.2, exported as a release, with GIS Hub's own settings for speed), and a module in GIS Hub 2.7.2 as released. A small program played LFS and measured from outside. Medians of 3 runs, one after another. All without a window, as the console has none (`--headless`). With their window Godot InSim and GIS Hub were ready after 1.0 and 1.2 s and took some 380 MB.

| | Godot InSim | GIS Hub | LfsUI | Ahead |
|---|---|---|---|---|
| Ready after its start | 0.6 s | 0.8 s | 0.05 s | LfsUI |
| Memory of its own | 85 MB | 123 MB | 9 MB | LfsUI |
| Processor while nothing happens, % of a core | 2.0 | 2.2 | 0.02 | LfsUI |
| From a lap to the script's message: usual / slowest | 4.9 / 11 ms | 5.8 / 11 ms | 0.5 / 1.1 ms | LfsUI |
| 40 cars 10 times a second, % of a core | 1.7 | 2.7 | 0.5 | LfsUI |
| 40 cars 33 times a second | 2.8 | 5.3 | 1.7 | LfsUI |
| 40 cars 100 times a second | 5.6 | 12.1 | 3.9 | LfsUI |
| 20,000 laps at once, each | 8 µs | 401 µs | 4 µs | LfsUI |
| Script: 5 million square roots added up | 116 ms | 126 ms | 177 ms | Godot InSim, 1.5 times |
| Script: 500,000 numbers made and sorted | 99 ms | 98 ms | 59 ms | LfsUI |
| Script: 4 million counts by a name | 423 ms | 455 ms | 277 ms | LfsUI |
| Script: 200,000 texts joined and split | 102 ms | 96 ms | 53 ms | LfsUI |
| Script: 200,000 objects made and read | 214 ms | 216 ms | 40 ms | LfsUI |
| Limits of a script | None found | None found | 64 MB, 1 second a call | Godot InSim |

