# LfsUI and Godot InSim with GIS Hub

Two ways to make programs for Live for Speed (LFS) with buttons on its screen. This page compares what each can do now.

- **LfsUI**: LfsUI Studio, LfsUI Runner and LfsUI Runner Console, of this repository.
- **Godot InSim** 5.7.1 with **GIS Hub** 2.7.2, by Bokujishin: a library for the Godot game engine, and a program that runs modules made with it. MIT licence. [Godot InSim](https://gitlab.com/godot-insim/godot_insim), [GIS Hub](https://gitlab.com/godot-insim/gis-hub).

Compared on 26 December 2026, with the latest release of each. Their side comes from reading their source, documentation and forum threads; it was run only for [Speed and memory](#speed-and-memory). *Not found* means just that.

## In short
| Who | Better served by |
|---|---|
| Somebody who wants an idea on LFS's screen and is no programmer | LfsUI |
| Several projects at once on your own computer | Either |
| A server that runs for days and is managed from the game | Either |
| Something that must answer at once, or take little of the computer beside LFS | LfsUI |
| Long calculations with decimals in the script | Godot InSim |
| Programs that read LFS's files, or need a game engine's graphics | Godot InSim |

## Making a project
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| Needed | The Godot editor and GIS Hub's source | One setup program | LfsUI |
| Language | GDScript | JavaScript | A matter of taste |
| Screens | Buttons placed by typing position and size, or in containers; the code is copied to the clipboard, one way | A designer: drag, resize, snap, align, group, zoom, LFS's own letters. The screen is a part of the project | LfsUI |
| Menus, *back*, `{name}` values in texts | Written by hand | Built in | LfsUI |
| Button IDs in a project | Given by the program | New ones free, clashes marked and repaired (*Give free IDs*) | Even |
| Debugger | Godot's | Breakpoints and watches, for the script and for its test | Even |
| Examples | Demo modules | 40 projects, each with its test | LfsUI |
| Taking over a project of the other | Nothing found | A guide for the AI assistant or by hand ([FromGodot.md](FromGodot.md)), two modules converted; no converter that does it by itself | LfsUI |
| AI assistants | Nothing from the project; servers of others for Godot in general | Built into the studio: they write, check, test and look at a project | LfsUI |

## Testing without LFS
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| An LFS to test against | Not found for modules; the library's own tests use a bare connection | The LFS Emulator: connections, laps, contacts, penalties, clicks | LfsUI |
| Cars that race by themselves | Not found | AI drivers on a test circuit, the same race each time | LfsUI |
| Time | Not found | A fast clock: minutes in a second | LfsUI |
| Checks without a run | Godot's editor finds errors in the code | The code, and the screens too: IDs used twice, texts too long, buttons that do nothing | LfsUI |

## What a project can do in LFS
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| Events | Packets, their values also in metres and radians | Events with plain values (`onLap`, `onContact`, `onCommand`), and `onPacket` | LfsUI for ease |
| Camera on a car, a camera of its own | By packets | `viewCar`, `setCamera` | Even |
| Moving a car | By a packet; a *Teleporter* module | `moveCar` | Even |
| Who may join | The request handled and answered by the module, an option turned on by hand | `onJoinRequest`, `return false`; asked for by itself, always answered | LfsUI for ease |
| AI cars driven by the project | By packets | `aiControl`, tested in the emulator | LfsUI for ease |
| Allowed cars, weights, bans, lights | By packets or commands | By commands (`sendCommand`) | Even |
| Start lights | By a packet | `setLights` | Even |
| Single layout objects | By packets | `placeObject`, by names; they go with the project, and a hit tells which one | LfsUI for ease |
| Any other packet LFS takes | Yes, by classes with named fields | `sendPacket`, by its bytes; what would end the connection of the other projects is refused | Godot InSim for ease |
| Database | SQLite | SQLite | Even |
| Addresses on the web | Godot's `HTTPRequest`; the library has LFS's API and LFS World's statistics ready | `webRequest`, its answer `onWebAnswer` | Godot InSim for what is ready |
| Each player's language | Told by a packet; the module's texts follow the language of the program | `playerLanguage`, `en`, `de`... for each player | LfsUI for ease |
| LFS's files | Tracks, layouts, setups, replays, cars and more | The track's path, layouts (`loadLayout`) | Godot InSim |
| Graphics of its own over LFS | A window over the whole screen, with all the engine can draw; its parts are moved and sized by the user | `draw`: lines, areas, circles, arcs, texts, pictures from files, in a window that follows LFS's; moved and sized with the mouse too. A test sees the shapes | Godot InSim for what it can draw |

## Running
| | Godot InSim + GIS Hub | LfsUI | Ahead |
|---|---|---|---|
| Several projects at once | Modules in one program, on one connection, each switched on or off meanwhile | The same: a list in LfsUI Runner's window, or several named to its console | Even |
| Their buttons, the answers to their requests | Kept apart by the program | Kept apart by the program | Even |
| Car positions at different rates | One rate for all, set by hand; a module that needs another is marked | Each project gets its own | LfsUI |
| Two projects decide who may join | Nothing found that settles it: each module answers LFS itself | A driver joins when no project says no | LfsUI |
| The camera, the start lights, an AI car | Nothing found that settles it | The last one has the camera and the lights, the first one the car; one that ends leaves them to the other | LfsUI |
| Menus and HUDs of several projects | Nothing found | One menu open at a time; the log tells HUDs that cover each other and where they fit | LfsUI |
| Projects that work together | Modules call each other's functions and share signals | Messages and shared values (`tellProjects`, `setShared`); a test can play the other project | Even |
| Switching projects without the window | By commands, in a terminal or typed in LFS by an admin | `/i run` in LFS by the host and admins; keys in the console | Even |
| A project's own page in the program | Yes, a tab for each module, made by its author | A dialog of its settings, from comments in the script; its screens are in LFS | GIS Hub for more than settings |
| The connection is lost | Tries again by itself, for more than an hour | Tries again by itself, until told to stop; also when LFS is not there yet | Even |
| Every player of a server | Yes | Yes (host mode) | Even |
| Without a window | Yes | Yes (the console) | Even |
| A host elsewhere, a rented one | By its address | By its address (`insim.ini`) | Even |
| Several servers | One address in the settings; no list of them found | A list, one chosen in the window or on the command line, each with its own projects, settings and data; a program for each | LfsUI |
| A newer release | GIS Hub tells of one as it starts, of itself and of its modules, and opens the page to get it | LfsUI Studio tells of one, looking once a day, downloads its setup and starts it. LfsUI Runner does not, and nothing tells of single projects | GIS Hub for modules, LfsUI for getting it |
| Systems | Windows, Linux | Windows, as LFS itself; the console under Wine too, without a display as well. Linux counts only for LFS under Wine, or for a program on another computer than LFS | Little difference |
| What a project may reach | Everything Godot can, files too | Its own data, and the addresses on the web that its user allows, none at first | LfsUI for safety |

## Speed and memory
Measured on 25 December 2026 with the same job written for each: LfsUI Runner Console, a program made with Godot InSim (Godot 4.7.2, exported as a release, with GIS Hub's own settings for speed), and a module in GIS Hub as released. A small program played LFS and measured from outside. Medians of 3 runs, one after another. All without a window, as the console has none (`--headless`); in brackets with their window.

| | Godot InSim | GIS Hub | LfsUI | Ahead |
|---|---|---|---|---|
| Ready after its start | 0.7 s (1.1) | 0.9 s (1.4) | 0.05 s | LfsUI |
| Memory of its own | 84 MB (384) | 122 MB (375) | 8 MB | LfsUI |
| Processor while nothing happens, % of a core | 0.7 (2.0) | 0.9 (2.1) | 0.01 | LfsUI |
| From a lap to the script's message: usual / slowest | 5.3 / 10 ms | 6.1 / 11 ms | 0.3 / 1.2 ms | LfsUI |
| 40 cars 10 times a second, % of a core | 1.1 (2.1) | 1.9 (3.2) | 0.4 | LfsUI |
| 40 cars 33 times a second | 1.7 (2.7) | 3.9 (5.5) | 1.7 | LfsUI and Godot InSim |
| 40 cars 100 times a second | 3.3 (5.1) | 9.3 (11.8) | 4.1 | Godot InSim |
| 20,000 laps at once, each | 8 µs | 421 µs | 4 µs | LfsUI |
| Script: 5 million square roots added up | 117 ms | 129 ms | 196 ms | Godot InSim, 1.7 times |
| Script: 500,000 numbers made and sorted | 105 ms | 116 ms | 60 ms | LfsUI |
| Script: 4 million counts by a name | 435 ms | 461 ms | 279 ms | LfsUI |
| Script: 200,000 texts joined and split | 105 ms | 103 ms | 51 ms | LfsUI |
| Script: 200,000 objects made and read | 232 ms | 231 ms | 37 ms | LfsUI |
| Limits of a script | None found | None found | 64 MB, 1 second a call | Godot InSim |

