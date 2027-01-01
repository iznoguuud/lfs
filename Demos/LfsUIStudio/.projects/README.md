# The example projects

Each project is one file, `<name>.lfsproj`: its screens, its script and its test. Its readme, `<name>.md`, tells how to use it. [sample](sample.md) is the place to start.

- **Run one**: open it in LfsUI Studio and press F9 (*Run in LFS*), or add it to LfsUI Runner's list and press *Run in LFS* there. The runner runs several at once.
- **Run its test**, without LFS: `LfsUIRunnerCon.exe .projects\<name>.lfsproj test=1`.
- **Check it for errors**, without running it: `LfsUIRunnerCon.exe .projects\<name>.lfsproj check=1`.

## First steps
| Project | What it does | What its script shows |
|---|---|---|
| [sample](sample.md) | The smallest complete project: two menus and a HUD | Menus, values, a small race part |

## Servers and communities
| Project | What it does | What its script shows |
|---|---|---|
| [admin](admin.md) | Looks after a server: votes, idle drivers, the chat, the next race, tracks and cars in turn, a menu for admins, for the next race, the track, the cars, handicaps, the layouts and the mods allowed too; the rules of a league: races by minutes or km, pit stops to make, levels, a pit window, speeding in the pit lane, resets, slow laps, controls, the grid, qualifying groups. *Server admin* in LfsUI Runner | LFS's host commands, votes from `onPacket`, buttons that share a function |
| [discord](discord.md) | Tells a Discord channel the results of races, records, a season's standings, wins, kicks and contacts, whatever your projects tell it, as cards with tables. With a bot it reads there too: chat, questions, commands | Web requests, one at a time and again when there is no answer; the web asked every few seconds; news taken from other projects |
| [steward](steward.md) | Judges how drivers race: points, licences, warnings, drive-throughs | Judging incidents, commands to LFS, a contact as a link (`contactLink`) |
| [marshal](marshal.md) | Race control for admins: the lights of the track and of a layout, which flash by themselves before a car in trouble, and the pit lane of a layout with its speed limit and an exit that can be closed | A layout's objects read with `sendPacket` and `onPacket` (`AXM`), its InSim checkpoints (`UCO`), its lights switched by the order of the lap |
| [scrutineer](scrutineer.md) | Checks the setups drivers send against the limits an admin sets for each car, tells what does not fit, and who has not sent one | The values of a setup by `onSetup` and `loadSetup`, rules typed as text (`5 to 10`), a table of buttons to type in |
| [laptimes](laptimes.md) | A lap times league with records, personal bests, boards, and the gap to them at each split; the world records of LFS World | The database, rankings shared by connections |
| [career](career.md) | Driver careers: XP for laps, clean streaks and personal bests; levels, titles and ranks | Levels kept in the database |
| [cruise](cruise.md) | A cruise server: money, a car shop, speed cameras, fuel and repairs, police, delivery jobs | Saved accounts, places on the tracks |
| [cruise-xt](cruise-xt.md) | A larger cruise server: accounts with their history, owned cars, wanted levels and pursuits, statistics | Everything in the database |

## Races
| Project | What it does | What its script shows |
|---|---|---|
| [spotter](spotter.md) | The gaps ahead and behind in seconds, cars alongside, slow cars ahead, said by a voice too | Gaps from the cars' places, headings and sides |
| [strategist](strategist.md) | Race strategy: the stint's pace, the fuel, where a pit stop would bring you back; a voice says when to stop for fuel | Fuel, pit stops, the gauges |
| [rivals](rivals.md) | Your record against every other driver: passes, battles, contacts, results | Passes and contacts judged over time |
| [handicap](handicap.md) | Races between drivers of different speed, ranked by their usual pace | A race ranked by the script |
| [results](results.md) | Tells the result of each race as a table, with the gaps, penalties and the fastest lap, for your Discord channel | A race's results collected and corrected, news and an answer for other projects |
| [season](season.md) | A championship: calendar, points and standings, for every player of a server too | Race results over many races, by the user name |
| [knockout](knockout.md) | An elimination race: the last car of each lap is out | A race judged lap by lap, with and without host mode |
| [wetpaint](wetpaint.md) | A turf war: every car paints the road it drives over, faster paint covers slower, and the most points win the round | The road divided into tiles from `trackPath` |
| [hotpotato](hotpotato.md) | A party game: a ticking bomb is passed on by staying close to another car, and the last car with lives wins | Cars near each other judged over time, an alert for one player |
| [touge](touge.md) | A 1v1 cat-and-mouse duel with a live gap bar along the track, role swaps, and match records | Signed gap along `trackPath`, host-mode challenges, standings in SQLite |
| [relay](relay.md) | Two pairs race a circuit each, passing the baton at a stop in a zone the host marks. Solo practice is available | Team rosters, signed distance along the circuit, timed handoffs and a HUD for each driver |
| [reporter](reporter.md) | Comments on a race while it runs, then prints a front page about it: headline, driver of the day, key moments | News weighed and said one at a time, texts made from a race's events |
| [tote](tote.md) | A betting office with play money: odds from each driver's results, bets on the winner and the podium | Odds from ratings, money moved in transactions |
| [tow](tow.md) | A tow service: a stuck car is put back on the road when no one is near, for some time and a number of tows a race | Cars moved with `moveCar`, a safe place found from `trackPath` |
| [director](director.md) | A TV director: the camera on the incident, the finish or the closest battle of a race you watch | The camera moved with `viewCar` and `setCamera`, shots weighed against each other |
| [archive](archive.md) | Keeps the results of every multiplayer replay LFS has saved, and shows them again: the races, their results, your wins and best laps | LFS's replays read with `loadReplay`, many files in portions, statistics by SQL |
| [safetycar](safetycar.md) | A safety car after a crash or on call: an AI driver leads the field, speeding and overtaking are noted; a virtual one without it | An AI car driven along `trackPath`, a race judged while neutralised |

## Driving
| Project | What it does | What its script shows |
|---|---|---|
| [coach](coach.md) | Where a lap was lost, corner by corner against your best | Laps compared by distance |
| [telemetry](telemetry.md) | Draws one or two laps of a replay over the game: speed, pedals, the time between them and the line on a map | Laps read with `loadLap` and compared by metres, lines and a map drawn with `draw` |
| [doppelganger](doppelganger.md) | An AI car that drives your own best lap, at a pace you set or just ahead of or behind you | An AI car driven by the script |
| [checkpoints](checkpoints.md) | Time trials on courses you place while driving, with live gaps and medals | Times between car updates, courses in the database, a layout of LFS's on the course |
| [codriver](codriver.md) | Pace notes made from a drive, shown and read to you when you drive the stage again | Corners found in a recorded drive |
| [daily](daily.md) | A challenge a day, with medals and streaks | Goals by the date, a calendar |
| [regularity](regularity.md) | A regularity rally: hold a set average speed past secret controls, the fewest points win | The ideal time along the lap from `trackPosition`, the moment at a control worked out between two car updates |
| [reaction](reaction.md) | A reaction game with the track's start lights: who drives off first after green, and who too early | The start lights switched with `setLights`, times between car updates |
| [slalom](slalom.md) | A slalom put on the road before your car, with seconds for cones hit or passed on the wrong side | Objects placed with `placeObject`, and which one was hit |
| [drift](drift.md) | Drifts scored by their angle, speed and duration, in combos, for every player of a server too | The angle between heading and direction, a score and a board for each player |
| [fragile](fragile.md) | A delivery game: delicate cargo, paid for what survives the drive. It needs OutSim | A cargo simulated from the forces in `onPhysics`, pictures made of buttons |

## The car
| Project | What it does | What its script shows |
|---|---|---|
| [dash](dash.md) | A dashboard drawn over LFS: rev counter, pedals, fuel, warning lights, a map of the track, lap times and speed against the best lap, a radar, flags, forces, tyres and the steering wheel. It needs OutGauge, and OutSim for the last three | A guide to `draw` and `moveDrawing`: gradients, icons, groups that are cut off, parts that stay and parts that move, what is drawn only as it changes |
| [shifter](shifter.md) | A shift light that learns the car, beeps, and judges your shifts and pedals. It needs OutSim | The engine and the gears learned from `onPhysics` |
| [testbench](testbench.md) | Measures laps, starts and stops of your setups, and tells which is better | Runs measured and compared, setups known from `onSetup` |
| [setups](setups.md) | Compares two saved setups value by value, and tells which of them a player has sent | Setups read with `loadSetup`, and one of `onSetup` known by its values |
| [engineer](engineer.md) | Tells what a setup amounts to: ride frequency, damping, balance in roll, downforce and top speed, from the car LFS exports in the garage; compares two of them | A car read with `loadCarInfo`, new files of LFS's noticed, figures worked out of springs, dampers and wings |
| [grip](grip.md) | Shows understeer, oversteer, locked wheels and wheelspin, and where they keep happening. It needs OutSim | Slides judged from the wheels in `onPhysics` |

## Tools
| Project | What it does | What its script shows |
|---|---|---|
| [surveyor](surveyor.md) | Measures places on a track, for another project's script | Places edited in the game, exported as source |
| [teleporter](teleporter.md) | Puts your car at a place chosen in a menu; places are added while driving. Converted from a module of GIS Hub | A menu that scrolls, places kept for each track, a car moved with `moveCar` |
| [mods](mods.md) | Tells the other projects the names of LFS's mods, which it asks LFS's web API for. It looks through all of them too. It has no screens | A token asked for and renewed, names kept in the database and offered as a shared value |
| [sessionstate](sessionstate.md) | Tells the other projects which cars are stopped, in the pit lane or under a flag. It has no screens. Converted from a module of GIS Hub | State offered as a shared value and messages, packets read with `onPacket` |

## Host mode
In LfsUI Runner's host mode every player of the server you host gets the screens. `sample`, `discord`, `results`, `steward`, `laptimes`, `career`, `cruise`, `drift`, `knockout`, `season`, `wetpaint`, `hotpotato`, `touge`, `relay`, `reporter`, `tote`, `tow`, `reaction`, `regularity`, `safetycar`, `mods`, `sessionstate`, `teleporter`, `marshal` and `scrutineer` suit it, and `admin` is for it alone. The others are for one driver: everyone would see their screens, filled only for the host.

## Where to find a pattern
| Pattern | Project |
|---|---|
| Filling a menu before it shows | laptimes |
| A list longer than its menu, scrolled | teleporter |
| A module of GIS Hub converted | teleporter, sessionstate |
| A project without screens, which serves others | sessionstate, mods |
| Clearing the lap in progress at a race start | career, laptimes |
| A lap that was not seen whole | laptimes |
| Knowing a driver in single player as online (`userName(0)`) | career, cruise, cruise-xt |
| A driver's laps kept together over another player name, by the user name (`driverKey`) | laptimes, drift, season, knockout, tote, handicap, hotpotato, regularity |
| The name of a mod in the place of its code (`carName`) | laptimes, admin, discord, drift |
| Places measured on the tracks (`TRACKS`) | cruise |
| How damaged a car is, which LFS does not send | cruise |
| A dial, lines over time, bars, lights, a map of the track, a radar or a frame around the screen, drawn over LFS | dash |
| The time and the speed against the best lap at every place of the track | dash |
| Objects on the track, taken away again | slalom |
| A layout made in LFS's editor, put on the track | checkpoints |
| Files of LFS's own, listed and read: replays, setups, laps, cars | archive, setups, telemetry, engineer |
| A file LFS has just written, noticed while it runs | engineer |
| More work than a call may take, done in portions | archive |
| Settings its user changes in LfsUI Runner | tow, cruise, career; lists in a text, and a button for the runner's menu of them in LFS (`showSettings`): admin |
| Projects that work together: one has the money or the lap times, the other asks for it | cruise, tow; laptimes, admin |
| The records or the state of the race shared as a value (`setShared`) | laptimes, safetycar; admin reads both |
| Something for a Discord channel told by any project (`news`), a table too | discord, results, season; laptimes, drift, knockout, touge, admin, steward |
| An address on the web, and its secret, given by whoever runs the project | discord, laptimes, mods |
| Requests one after the other, their answers kept | laptimes, mods |
| The web asked again and again for what is new | discord |
| What became of a command of LFS (`ACR`) | discord |
| Something at a time of the day, or on some days of the week or the month | admin |
| The grid put into another order (`sendPacket`) | admin |
| The objects and the InSim checkpoints of a layout read | marshal |
| Lights of the track and of a layout | marshal, reaction |
| A setup's values looked at one by one | scrutineer, setups |
| A packet of LFS's by the names of its fields (`packetFields`) | admin |
| A race of LFS's ended by the project as its time is up (`/laps` while it runs) | admin |
| The time left and each driver's pit stops over the road | admin |
| Speed cameras, and any place a car drives through (`watchPlace`, `onPlace`) | cruise |
| A menu that searches, with what another project finds | admin, mods |
| A menu for the host and admins only | admin, marshal, scrutineer |
| Each player told in their own language (`setTexts`) | admin, laptimes, drift, season, knockout, tote, touge, tow |
| Speeds in km/h or mph, as each player wants them (`speedText`) | cruise, cruise-xt, safetycar, touge, coach, daily, dash, fragile, grip, regularity, shifter, steward |
| Something about a car that has spun (`onSpin`) | reporter |
| A screen shown for some seconds | laptimes |
| Something said by a voice (`say`): at once, or one after the other | spotter; codriver, strategist |
| A beep (`playSound`), LFS's sounds with a message | shifter; admin |
| Whose fault a contact was | steward |
| A test as a guest on a server | steward |
| A test of a server in host mode, with AI drivers racing | knockout |
| A test in which the project's commands are done, a guest's setup comes by itself, a car drives through checkpoints | marshal, scrutineer |

## Adding a project
A new project gets a line in one of the tables above, linked to its readme. The table's heading and what the project does are the `group` and `description` of its `<about>` too, and a project for host mode has `host="true"` there: the [LfsUI Hub](https://github.com/iznoguuud/lfsui-hub) lists it by them. It offers a changed project as an update once its `version` is higher. A project renamed or removed changes its line too. `LfsUIRunnerCon.exe .projects\*.lfsproj check=1` checks every project of this folder. [AGENTS.md](../AGENTS.md) tells how to write a project.
