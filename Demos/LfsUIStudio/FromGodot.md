# Converting a module of GIS Hub

How a module written in Godot for [GIS Hub](https://gitlab.com/godot-insim/gis-hub), or a program made with Godot InSim, becomes an LfsUI project. It is written for AI agents and for anyone who does it by hand. Compared with GIS Hub 2.7.2 and Godot InSim 5.7.1. What each does better is in [godot-insim-comparison.md](godot-insim-comparison.md).

Read [AGENTS.md](AGENTS.md) and [LfsJsApi.md](LfsJsApi.md) first: this guide only tells what stands for what. Two such conversions, each with a list of what changed: [teleporter](.projects/teleporter.md), a menu, and [sessionstate](.projects/sessionstate.md), which has no screens and serves other projects.

## The way to go
1. **Read all of the module**: its `.gd` files, the `.tscn` of its page, the files it reads (`res://`), its `README`. Write down what it does for a player, not how.
2. **Look for a project that does it already** in the [index](.projects/README.md). Extend that one instead of making a second.
3. **Tell the user what cannot come along** ([below](#what-has-no-counterpart)) before you write, when it is a part they would miss.
4. **Write the project anew from what it does.** Do not go through the GDScript line by line: half of a module makes buttons, keeps lists of players and saves a page's fields, which LfsUI does by itself.
5. **Write the test**, one check at least for each thing the module does.
6. **Keep the licence**: a converted module is still its author's work. Put the licence's text with its copyright line into the project's readme, and a line in the script that says where it comes from. The licence is a file `LICENSE` in the module's folder or at the root of what it came from; the modules that come with GIS Hub are under GIS Hub's own, whose text is in [teleporter](.projects/teleporter.md). With none to be found, tell the user: without its author's leave such a module may not be passed on.

## The parts of a module
| In GIS Hub | In LfsUI |
|---|---|
| `_initialize_module`: name, version; `_check_for_updates` | The project's name is its file's, its `version` is in its `<about>`. A newer one in the LfsUI Hub is told by LfsUI Runner, without a line of script |
| `set_module_dependencies`, `is_module_enabled(name)` | `getShared(...)`: a value the other project shares tells that it runs. Do without it when it does not |
| `set_insim_requirements(..., flags, interval)` | Nothing for the flags; `setCarUpdateInterval(interval)` when it needs a rate of its own |
| `LocalRemote.LOCAL` / `HOST` / `BOTH` | Say in the readme whether it is for host mode; `isHost()` in the script. Try both in the test, `startLfs({ host: true })` for host mode |
| `_ready_module`, `_on_insim_connected` | The script's top-level code; `onSessionStart(ucid)` for what belongs to a player. The track is not known in the first yet: it comes with `onTrack`. Nor is the player's name in the second: take it in the first `onTimer` that has it |
| `_on_insim_disconnected`, `_on_module_disabled` | Nothing: buttons, drawings and objects go by themselves |
| `GISModuleConfig` with `@export`, `_initialize_config`, `_load_config`, `_save_config` | Constants with `// setting:`, a key or a password with `// secret:` |
| The module's page (`.tscn`, `@onready`, `%SpinBox`) | The settings, which an admin can change [in LFS](LfsUIRunner.md#settings-from-inside-lfs) too, by the runner's own menu; what a player needs while driving becomes a menu |
| `register_host_command("name", f)`, `register_local_command` | `onCommand`, or a screen's `command` |
| `register_admin_command` | The same, with `if (ucid !== 0 && !isAdmin(ucid))` |
| `register_cli_command` (typed in the hub's terminal, or as `gishub ...` in LFS by an admin) | A command for the host and admins, its answer a message or a menu. It can be typed in LfsUI Runner Console too (`/i name`), where a message is in the log and a menu is not seen |
| Files in `get_data_directory()` | `saveData`, `loadData`: JSON of the project's own, for each server apart. A list the author wrote goes into the script as a constant |
| `open_or_create_database` | `dbQuery`, `dbExec`. What a module has kept can come along: its user copies the file into the project's data folder, and `dbQueryFile(file, sql)` reads it |
| `register_module_signal`, then `emit`; `_on_module_emitted_signal` at the other end | `tellProjects`; `onProjectMessage` at the other end |
| `register_module_function` for one that gives something | A shared value, set again at each change (`setShared`); the others read it with `getShared` |
| `register_module_function` for one that does something | A message the others send, taken in `onProjectMessage`; an answer is a message too |
| `emit_targeted_signal(module, ...)` | `tellProjects`: every project gets it, so name the one it is for in its name or data |
| `call_module_function(...)` | `getShared`, or `tellProjects`, as the other project offers it |
| `tr()`, `i18n`, `_on_translation_language_changed` | `setTexts` with a table of texts, each with its languages, so that each player reads their own, in host mode; else one language ([LfsJsApi.md](LfsJsApi.md), "Languages"; [admin](.projects/admin.md), [laptimes](.projects/laptimes.md), [season](.projects/season.md) and others do it) |

A project whose module shows a player nothing, as it only serves others, needs no screen. Messages go to every project: begin their names, and those of shared values, with your project's (`sessionState:add`), and list them in the readme.

## Events
| In GIS Hub | In LfsUI |
|---|---|
| `_on_isp_ncn_received`, `_on_isp_cnl_received`, `_on_insim_player_lists_updated` | `onSessionStart`, `onSessionEnd` |
| `_on_isp_cpr_received` (a new name) | `onPlayerRename(ucid, name, oldName)` |
| `_on_isp_nci_received` | Nothing to do: the texts of `setTexts` follow; `playerLanguage(ucid)` gives the code |
| `_on_isp_npl_received` | `onPlayerJoin`; `onJoinRequest` when it asks whether one may join (`num_players` 0) |
| `_on_isp_pll_received` | `onPlayerLeave` |
| `_on_isp_plp_received` (into the garage) | No event: `onPacket("PLP")`, in a test `packet("PLP", { PLID: plid })` |
| `_on_isp_mci_received`, `_on_isp_nlp_received`, those of UDP | `onCarUpdate`, once for each car |
| `_on_isp_lap_received`, `_on_isp_spx_received` | `onLap`, `onSplit` |
| `_on_isp_rst_received`, `_on_tiny_ren_received` | `onRaceStart`, `onRaceEnd` |
| `_on_isp_fin_received`, `_on_isp_res_received` | `onFinish`, `onResult` |
| `_on_isp_pit_received`, `_on_isp_psf_received`, `_on_isp_pla_received` | `onPit` (`work`: its `repairs` and `tyres`, by names), `onPitEnd`, `onPitLane` |
| `_on_isp_con_received`, `_on_isp_obh_received`, `_on_isp_hlv_received` | `onContact`, `onObjectHit`, `onHotlapViolation` |
| `_on_isp_flg_received` | `onCarFlag`; `onPacket("FLG")` when the car behind matters |
| `_on_isp_pfl_received` (helps changed) | No event: `carDetails(plid).controls` has them |
| `_on_isp_pen_received`, `_on_isp_crs_received`, `_on_isp_set_received` | `onPenalty`, `onCarReset`, `onSetup` |
| `_on_isp_mso_received`, `_on_isp_iii_received` | `onChat`; `onCommand` for commands |
| `_on_isp_btc_received`, `_on_isp_btt_received` | The function named in the button's `onclick`, `ontype` |
| `_on_isp_bfn_received` | Nothing: Shift+B and Shift+I are the program's |
| `_on_isp_sta_received` | `onTrack` for the track; `viewedCar()`, looked at in `onTimer`; the rest by `onPacket("STA")` |
| `_on_isp_aii_received` | `onAiInfo` |
| `_on_outgauge_packet_received`, `_on_outsim_packet_received` | `onGauges` (`DLF_ENGINE_SEVERE`: the light `"engineSevere"`), `onPhysics` |
| `_on_tiny_clr_received` (a host's `/clear`) | `onPlayerLeave` for every car |
| `_on_small_vta_received` ... | `onPacket("SMALL")`, `onPacket("TINY")`: `SubT` tells which |
| Any other, such as `csc`, `vtn`, `toc`, `cim`, `axm` | `onPacket(type, data)`, `packetFields(type, data)` gives its fields by LFS's names |
| `_on_packet_sent` | None |

The bytes of those often wanted, the first being `data[0]` (in all of them 0 is the size, 1 the type and 2 `ReqI`):

| Packet | Bytes |
|---|---|
| `PLP` a car into the garage | 3 plid |
| `FLG` a flag | 3 plid, 4 on (1) or off (0), 5 the flag: 1 blue, 2 yellow, 6 the plid of the car behind |
| `CSC` a car stops or starts | 3 plid, 5 what: 0 stops, 1 starts; 20 bytes in all |
| `PFL` a driver's helps changed | 3 plid, 4 and 5 the flags |
| `CCH` a driver's view changed | 3 plid, 4 the view |
| `TOC` a car taken over | 3 plid, 4 the old and 5 the new connection |
| `VTN` a vote | 4 connection, 5 what for |
| `CIM` where a player is in LFS's menus | 3 connection, 4 to 6 where |

The names of the others, and what their numbers mean, are in LFS's own `docs\InSim.txt`. When you cannot read it, ask the user to copy it beside the project; do not write numbers from memory without saying so.

## Functions
| In GIS Hub | In LfsUI |
|---|---|
| `send_message_to_connection(ucid, text)`, `send_local_message(text)` | `sendMessage(ucid, text)`, `sendMessage(0, text)`, with LFS's sounds as `sendMessage(ucid, text, "error")` ([LfsJsApi.md](LfsJsApi.md), "Sounds") |
| `AudioStreamPlayer`, `DisplayServer.tts_speak(text, voice)` | `playSound("beep.wav")`, whose user puts the file into the project's data folder, or a tone; `say(text, { language: "en" })`; on this computer |
| `send_message_to_player(plid, text)` | `sendMessage(driverUCID(plid), text)` |
| `send_message_to_admins(text)` | `sendMessage` to the connections kept from `onSessionStart` for which `isAdmin` is true |
| `send_message(text)`, a chat line or a command | `sendCommand(text)` |
| `get_mso_sender(packet)`, `get_mso_message(packet)` | `name` and `text` of `onChat` |
| `get_connection_nickname(ucid)`, `get_connection_username(ucid)` | `playerName(ucid)`, `userName(ucid)` |
| `get_player_nickname(plid)`, `get_player_username(plid)` | `driverName(plid)`, `userName(driverUCID(plid))` |
| `get_lfs_players()`, `get_player_from_ucid(ucid)`, `get_lfs_connections()` | Objects of your own, by `plid` filled in `onPlayerJoin`, by `ucid` in `onSessionStart`. An AI car has the `ucid` of who brought it: keep `ai` with it |
| `get_lfs_state().track` | `trackName()` |
| `is_insim_host()` | `isHost()` |
| `InSimJRRPacket` with a place | `moveCar` |
| `InSimSCCPacket`, `InSimCPPPacket` | `viewCar`, `setCamera` |
| `InSimAICPacket`, `InSimOCOPacket` | `aiControl`, `setLights` |
| `InSimAXMPacket`, `LYTFile` | `placeObject`, `removeObject`, `loadLayout` |
| `PTHFile` | `trackPath()`, `trackPosition(x, y)` |
| `SETFile`, `SPRFile`, `MPRFile`, `SMXFile`, `CarInfo` | `loadSetup`, `loadReplay` (both kinds), `loadTrackShape`, `loadCarInfo`; `lfsFiles(kind)` tells which there are. They only read |
| `HTTPRequest`, `APIRequest`, `LFSAPI`, `LFSPubStat` | `webRequest` and `onWebAnswer`, to each host whoever runs the project allows (`const WEB_LFS = false; // web: api.lfs.net`; its token comes from `id.lfs.net`: [mods](.projects/mods.md) does it, and tells other projects the names of mods; LFS World's statistics from `www.lfsworld.net`: [laptimes](.projects/laptimes.md#lfs-world)). A key or secret is a setting marked with `// secret:`, never in the script or the log |
| `CarLights`, `CarSwitches` | `sendPacket("SMALL", ...)`; an AI car's by `aiControl` |
| `write_cli_message`, `write_cli_warning`, `write_cli_error`, `print` | `log(text)` |
| `get_lfs_directory()`, `get_lfs_data_directory(...)` | None: a script reads LFS's files by their names alone, with `trackPath` and the `load` functions ([LfsJsApi.md](LfsJsApi.md), "LFS's own files") |
| `connect_insim()`, `disconnect_insim()` | None: whoever runs the project connects |
| Any other `send_packet` | `sendPacket(type, { ViewPLID: 5 })`, the fields by LFS's names |
| `send_packet_await_packet`, `await_packet` | `sendPacket` with a `ReqI` of your own, and the answer in `onPacket` |
| An overlay of Godot's controls | A screen of buttons, or `draw` for what buttons cannot show |
| A `Tween` of a control's position, rotation, scale or `modulate` | `moveDrawing(name, { x, y, rotate, scale, opacity }, ms)` |
| `Path2D`, an SVG texture | A `path` shape with the SVG's path data |

## Units
| | In Godot InSim | In LfsUI |
|---|---|---|
| Places | `gis_position`, metres | The same, `x` and `y` |
| Directions | `gis_heading`, radians, 0 north, anticlockwise, below 0 too | Degrees, 0 to 360, the same way round |
| A car's speed | `gis_speed`, m/s | km/h in `onCarUpdate`; m/s in contacts and hits. Shown with `speedText(ucid, kmh)`, in the player's units |
| Times | `gis_lap_time`, seconds; `lap_time`, ms | ms |
| Fuel | `gis_fuel` in %, -1 for not told | %, `null` for not told |
| A button's place and size | 0 to 200 | Twice that in a layout: 0 to 400 |
| A button's style | `ISB_...` | The same numbers in `bstyle` |

## Buttons
A module makes its buttons in code and finds them again by name (`get_button_by_name`, `get_buttons_by_prefix`); here a screen has them, and the script only gives their texts.

- **`add_solo_button`, `add_multi_button`** become elements of a `<screen>`, with IDs you choose. A button for one player and one for all are the same: each player has a screen of their own.
- **`update_solo_button`** becomes `setValue(ucid, name, text)`, the button's text being `{name}`.
- **`delete_buttons`** becomes `hide` or `closeMenus`; *Cancel* needs no code (`onclick="close"`).
- **As many buttons as a list is long**: give the screen a fixed number of rows, and an empty text to those not needed. A longer list scrolls: keep the first row shown for each `ucid`.
- **The row clicked** is `clickId` less the first row's ID, not the button's text: two rows can have the same.
- **A colour made in code** goes into the text (`^0` for one that has no use now), as `bstyle` is fixed.

## GDScript and JavaScript
| GDScript | JavaScript | |
|---|---|---|
| `7 / 2` is 3 | `Math.trunc(7 / 2)` | Whole numbers divide to a whole number in GDScript only |
| `for key in dictionary` | `for (const key in object)` | Keys are texts here: `Number(key)` for a `plid` or `ucid`, or use a `Map` |
| `if not list:` | `if (!list.length)` | An empty array or object counts as true here |
| `list == other` | Compare what is in them | Here it asks whether it is the same array |
| `list.erase(value)` | `list.splice(list.indexOf(value), 1)`, when it is in it | `dictionary.erase(key)` is `delete object[key]` |
| `list[-1]` | `list.at(-1)` | |
| `list.sort()` | `list.sort((a, b) => a - b)` | Without a function numbers are sorted as texts |
| `list.sort_custom(func(a, b): return a.x < b.x)` | `list.sort((a, b) => a.x - b.x)` | |
| `clampi(v, a, b)`, `roundi(v)` | `Math.min(Math.max(v, a), b)`, `Math.round(v)` | |
| `wrapf(v, 0, 360)`, `fposmod` | `((v % 360) + 360) % 360` | |
| `Vector2(x, y).distance_to(p)` | `Math.hypot(p.x - x, p.y - y)` | |
| `"%s: %d" % [name, n]` | `` `${name}: ${n}` `` | |
| `match value:` | `switch`, or an object by the value | |
| `Time.get_ticks_msec()` | `Date.now()` | |
| `await get_tree().create_timer(5).timeout` | `await new Promise((resolve) => setTimeout(resolve, 5000))`, in an `async` function | `onCommand`, `onJoinRequest` and `onPlaceholder` have to answer at once: no `async` there |
| A `Timer` node, its `timeout` | `setInterval(f, ms)`, once with `setTimeout(f, ms)`; `stop()` is `clearInterval`, `clearTimeout` | In ms, not seconds |
| `_process(delta)` | `onCarUpdate`, `onGauges` or `onTimer` | There are no frames |

## What has no counterpart
- **A page with controls** in the program's window. Settings, and menus in LFS, take its place.
- **What needs a game engine**: 3D, particles, shaders, blur. `draw` has lines, areas, SVG paths, gradients, texts, pictures and groups, and `moveDrawing` moves, turns, sizes and fades them.
- **Sounds other than WAV files**, music that is faded or moved in space.
- **Files anywhere, other programs.** A script has its own data, and reads some of LFS's files. Of the network it has web requests, to the hosts whoever runs the project allows ([LfsJsApi.md](LfsJsApi.md), "Web requests").
- **The models of cars** read from LFS's files (what is exported in the garage is: `loadCarInfo`), setups or shapes of tracks written to one, and the place of the sun (`GISTime`, `GISSky`).
- **A call of longer than a second**, and more than 64 MB.

## Before you hand it over
- The test passes, and the check finds no error (sections 8 and 9 of [AGENTS.md](AGENTS.md)).
- The readme has a table of what differs from the module, and its licence.
- What you could not try, such as places on a track or what LFS does with a packet, is said to the user: only LFS shows it.
