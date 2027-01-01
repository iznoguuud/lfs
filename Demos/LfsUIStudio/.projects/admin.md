# The Server Admin project

Looks after a server you host: it counts votes, sends idle drivers to spectate, watches the chat, starts the next race, takes tracks, cars and mods in turn, gives handicaps, asks for a lap time before somebody may drive, sends away who is too slow or speeds in the pit lane too often, runs races by minutes or km with pit stops to make, and gives the host and admins a menu to manage players, the race and the next one, the track, the cars and the handicaps. It runs beside your other projects.

## Running
- LfsUI Runner: *Server admin* on the tool bar, with *Host mode* on, then *Run in LFS* ([more](../LfsUIRunner.md#server-admin)).
- LfsUI Runner Console: `LfsUIRunnerCon.exe admin=1`, behind the projects to run with it.
- LfsUI Studio: open `admin.lfsproj` and press F9 (*Run in LFS*).

It is for host mode only, on the LFS that hosts the server or for [a rented host](../LfsUIRunner.md#a-rented-host). Without it nothing is done, and the log says so. In single player, with host mode on, you can try the menus, the next race and the tracks; LFS has no allowed cars and no votes there.

## The settings
*Settings* in LfsUI Runner changes them, or an admin in LFS: *Settings* in the menu, `/i admin settings`, opens [LfsUI Runner's menu](../LfsUIRunner.md#settings-from-inside-lfs) with those of every project. As it comes, it only sends idle drivers to spectate and stops floods in the chat; the rest begins when you set it.

| Setting | At first | Does |
|---|---|---|
| `VOTE_RESTART`, `VOTE_QUALIFY`, `VOTE_END` | 0 | The votes that restart a race, begin a qualifying or end the race, each in % of the drivers. 0 leaves it to LFS, which decides at its own number in any case, so a lower one is of use |
| `VOTE_FROM` | 0 | Votes are cancelled until the leader has done so many laps of a race |
| `VOTE_LAPS` | 0 | Once the leader has done so many laps of a race votes are cancelled, until the winner is in |
| `IDLE_TIME` | 120 | Seconds a car may stand on the track. The driver is told 30 seconds before |
| `IDLE_SPARED` | | LFS user names of those who may stand as long as they like: `bob, anna` |
| `FLOOD_LINES` | 5 | Chat lines a player may write in 5 seconds |
| `BAD_WORDS` | | Words nobody may say: `darn, heck*`. Whole words, in capitals or not; `heck*` is every word that begins so |
| `WARNINGS` | 2 | Warnings for the chat, floods and words together, before a player is sent away |
| `SENT_AWAY` | kick | What happens then: `kick` or `spectate` |
| `NEXT_RACE` | 0 | Seconds from the end of a race to the next one; 0 starts none |
| `TRACKS` | | Tracks in turn: `BL1, SO4R, FE2` |
| `CARS` | | The cars allowed on each of them, as LFS's `/cars` takes them: `XFG+XRG, TBO`. One entry is for all tracks |
| `MODS` | | The mods allowed on each of them, as LFS's `/mods` takes them: `C52608+B7B8DC, ALL, NONE`. One entry is for all tracks |
| `TRACK_RACES` | 3 | Races on a track before the next one |
| `HANDICAPS` | | Added mass in kg (up to 200) and intake restriction in % (up to 50): `XRT:50:5` for a car, `XRT/AS1:20:0` on one track, `@bob:30:10` for a user |
| `RACE_TIME` | 0 | [Minutes a race lasts](#races-by-minutes), up to 2879; then the leader ends the lap. 0 leaves the length to LFS |
| `EXTRA_LAPS` | 0 | Laps behind the one in which the time of a [race by minutes](#races-by-minutes) is up |
| `RACE_KM` | 0 | [Length of a race in km](#a-length-in-km), up to 5000, in whole laps of each track; 0 leaves it to LFS. With `RACE_TIME` that one counts |
| `STOPS` | 0 | [Pit stops each driver has to make](#pit-stops-to-make) in a race; 0: none |
| `STOP_TIME` | 0 | Seconds a pit stop has to last to count for `STOPS`; 0: any |
| `PIT_FROM`, `PIT_TO` | 0 | The laps of a race in which a pit stop is allowed, the first and the last one; 0 is no limit |
| `RESETS` | -1 | Car resets allowed in a race; -1 is any number |
| `PIT_SPEEDING` | -1 | Times a driver may [speed in the pit lane](#speeding-in-the-pit-lane) in a race; the next time they spectate. -1 is any number, 0 not once |
| `SLOW_LAP` | 0 | The most a lap of a race may take, in % of the [record in that car](#drivers-who-are-too-slow) on this track: 110 is a tenth longer. 100 and less is no rule |
| `PENALTY` | drive-through | What a pit stop outside its laps or a reset too many brings: `warning`, `drive-through`, `30 seconds` or `spectate`. For [pit stops not made](#pit-stops-to-make) it is a warning or 30 seconds |
| `CONTROLS` | | Controls nobody may use (`-`) or all have to (`+`): `-mouse, -brakeHelp, +shifter`. There are `wheel`, `mouse`, `keyboard`, `autoGears`, `shifter`, `brakeHelp`, `axisClutch`, `autoClutch` and `customView` |
| `AI_DRIVERS` | on | AI drivers may drive here. Off: none is let in, and those who drive are sent to spectate, one that leads as a safety car too |
| `GRID` | LFS | The order of the grid: `LFS` leaves it as it is, `best laps first`, `slowest first`. It needs [laptimes](laptimes.md) beside it |
| `GROUP_SIZE` | 0 | Drivers in a [qualifying group](#qualifying-groups); 0: there are none |
| `GROUP_LEAST` | 2 | Drivers at least in the last group, which is filled up from the one before it |
| `GROUP_USERS` | | LFS user names in the groups: `bob, anna`. Empty: everybody who is here |
| `LEVELS` | | [Levels](#levels) by lap times, the lowest first: `Bronze = XFG:BL1:1:45.00; Gold = XFG:BL1:1:35.00 + XRT:SO4:1:15.00` |
| `ENTRY` | | What it takes to drive here, any one of these: a lap time, several with `+` between them, a level, a user: `XFG:BL1:1:45.00, XFG:BL1:1:50.00 + XRT:BL1:1:44.00, Gold, @bob`. Lap times and levels need [laptimes](laptimes.md) beside it |
| `ENTRY_FROM` | 10 | The drivers on the track from which `ENTRY` holds |
| `TELL_NEWS` | on | Tell the Discord channel who was kicked or banned and why. It needs the project [discord](discord.md) |
| `DAILY` | | Host commands at times of the day, by the clock of the computer this runs on: `20:00 /qualify; 23:30 /msg Good night`. For some days only, what has to fit goes before the time, in English: days of the week (`Fri 21:00 /restart; Mon-Fri 23:30 /msg Good night`), of the month (`1st+15th 20:00 /qualify`, `last 20:00 /qualify`), months (`1st Jan 0:00 /msg Happy new year`), or several of these: `1st-7th Sun 20:00 /restart` is the first Sunday of a month. Three letters of a name are enough |
| `SOUNDS` | on | LFS's own sounds with some of the messages: one for a warning or a refusal, for the driver it is about; another for votes that passed, kicks, and the next race or track, for everybody |

## The rules
- **Who is spared**: the host and admins may stand, and write what they like. Those of `IDLE_SPARED` may stand.
- **Votes**: all players see what is voted for and how many have voted, a second later at most; one LFS decides at once is not shown. A vote counts for 30 seconds.
- **Idle**: a car that has finished the race may stand. One in the garage is not counted.
- **Warnings** stay with the user name, so leaving and coming back does not clear them. They are in the log, and gone when the project ends.
- **The end of a race**: every car is home, or the winner has been for 3 minutes.
- **The next track**: the race is ended, and 6 seconds later LFS gets the cars and the track. The drivers join again with a car that is allowed there, and start when they are ready. A race ended by hand or by a vote counts too, if somebody had finished it.
- **Handicaps**: one given [by the menu](#the-drivers-handicaps) counts before a user's own of the setting, that before the car's on this track, and that before the car's. LFS tells the driver. AI drivers get the car's.
- **The rules of a race** (pit stops to make, pit window, speeding in the pit lane, resets, controls) hold for the host and admins too, not for AI drivers; that of slow laps spares the host and admins.
- **Pit window**: each driver is told as it opens and closes for them. A stop to serve a stop-go penalty does not count. A drive-through can no longer be driven in the last lap: there 30 seconds are added.
- **Resets** are counted by the user name, so joining again does not begin anew; the driver is told how many are left. A car that a project moves, as [tow](tow.md) does, is no reset.
- **Controls**: who joins with others is not let in, who changes them while driving is sent to spectate. Both are told what is wrong.
- **The grid** is put in order in the race setup screen and as a race restarts. A driver without a lap in this car here starts behind those with one. The grid of a qualifying stays.
- **Entry by lap time**: who has none of the laps is told which way in is nearest, and what is missing for it. With users alone in `ENTRY` only they may drive. With fewer drivers than `ENTRY_FROM` everybody may drive, so that somebody new can set a time here at all. Admins may always drive, and who drives already may leave the garage. Without `laptimes` everybody may drive, and the log says so.
- **Told by the log**: an entry of a list that is written wrong is left out.
- **Mods** have their names in the menus and texts when [mods](mods.md) runs too, else their codes. In the settings they are always named by their codes.
- **The place in the list** is kept for the next run. On a track that is not in the list the first one comes next.
- **Languages**: each player reads everything in the language of their LFS, in English, Dutch, French, German, Greek, Norwegian, Spanish and Turkish so far, and in English for any other. The French, Dutch and Norwegian texts have not been read by native speakers yet: corrections are welcome. The log is in English.
- **Told to all**: who was sent away and why, the next race, the next track.

| Command | For | Does |
|---|---|---|
| `/i rules` | everybody | the rules that hold here |
| `/i admin` | the host and admins | the menu |
| `/i admin next` | the host and admins | the next track, now |
| `/i admin race` | the host and admins | the menu of the [next race](#the-next-race) |
| `/i admin track` | the host and admins | the menu of the [tracks](#another-track) |
| `/i admin cars` | the host and admins | the menu of the [cars allowed](#the-cars-allowed) |
| `/i admin handicaps` | the host and admins | the menu of the [drivers' handicaps](#the-drivers-handicaps) |
| `/i admin layouts` | the host and admins | the menu of the [layouts](#the-layouts) |
| `/i admin mods` | the host and admins | the menu of the [mods allowed](#the-mods-allowed) |

| `/i level` | everybody | your level, and what the next one takes |
| `/i groups` | everybody | the qualifying groups |
| `/i group 2` | the host and admins | group 2 drives; `/i group 0`: everybody may |

## Races by minutes
With `RACE_TIME` 45, or `45m` typed as the length in the menu of the [next race](#the-next-race), a race lasts 45 minutes: as they are over, the lap the leader is in is the last one. LFS itself has whole hours only.

- **LFS ends the race**, with its own results, so a season or a table of results needs nothing else. It is given more hours than the race lasts, and the number of laps as the time is up. Without this project such a race would end after those hours.
- **Everybody sees** the time that is left at the top of the screen, then *Last lap*. The time is LFS's, from the green light on.
- **Laps after the time**: with `EXTRA_LAPS` 2 the lap the leader is in is followed by two more, and everybody sees how many are left (*Last laps: 3*).
- **More than 100 laps**: LFS takes tens only, so the race ends with the next ten.
- Whole hours (`60`, `120`, `2h`) are LFS's own races by hours, which show their time themselves; with `EXTRA_LAPS` they go as the others.
- A length somebody sets meanwhile in LFS, such as `/laps 10`, takes the place of the minutes. One typed in the menu lasts until another one, or until this project ends or is loaded again; `RACE_TIME` is for good.

## A length in km
With `RACE_KM` 100, or `100km` typed as the length in the menu of the [next race](#the-next-race), every race is as many whole laps as 100 km take, none shorter: 31 on BL1, 64 on FE1. On another track they are counted anew, so tracks in turn all have races of about that length.

- LFS has it as laps, and shows them. From 100 laps on it takes tens only: the next ten then.
- The length of a lap is that of LFS's path of the track, read from the LFS on this computer. A track without a lap, such as an open one, keeps the length LFS has, which the log tells.
- Laps or hours somebody sets in LFS take its place, on the next tracks too, until `100km` is typed again or this project is loaded anew.

## Pit stops to make
`STOPS` 2 asks two pit stops of each driver in a race, `STOP_TIME` 20 that each of them stands for 20 seconds. Each driver sees their own at the top of the screen, and is told whether a stop counts.

- **It does not count** when it was too short, outside the pit window (`PIT_FROM`, `PIT_TO`), or served a stop-go penalty.
- **Who lacks some as their last lap begins** gets 30 seconds, 45 when they had 30 already. LFS takes no penalty after the finish line, so it is given then. When a single stop is missing, making it in the last lap still takes the seconds back.
- **The last lap** of a driver who is lapped begins as the winner is in.
- An open drive-through or stop-go stays: LFS keeps one penalty a car, and that one costs more. With `PENALTY` `warning` nobody gets seconds.
- **Counted by the user name**, so joining again does not begin anew. AI drivers need none.
- LFS's own *Pit stop required* asks for one stop of any kind and disqualifies; the two do not need each other.

## Drivers who are too slow
With `SLOW_LAP` 110 a lap of a race may take a tenth more than the record in the same car on this track. The first lap over it brings a warning with the driver's time and the time allowed, the next one sends them to spectate.

- **The record** is that of [laptimes](laptimes.md) when it runs beside this project. Without it, or for a car it has none of, it is the best clean lap driven here since the project started. Without either nobody is too slow.
- **Not counted** are the first and the last lap, laps through the pit lane, those in which the car was moved, all while a safety car is out ([safetycar](safetycar.md)), and any once the winner is in.
- **Another race** begins anew: with a warning.
- `/i rules` tells the time that holds for one's own car.

## Speeding in the pit lane
LFS gives a penalty itself for more than 80 km/h in the pit lane, such as a drive-through. With `PIT_SPEEDING` 2 a driver is told after the first and the second time in a race how often it is still let pass, and spectates after the third.

- **Each stay in the pit lane counts once**, however often a car is too fast in it. While a drive-through is still to be driven LFS gives no other one for it, but it counts here.
- **Counted by the user name**, so joining again does not begin anew; the next race does.
- `PENALTY` has nothing to do with it: a drive-through given here would take the place of LFS's own penalty.
- The pit lane of a layout, which LFS does not know, is that of [marshal](marshal.md).

## The next race
*Race* in the menu, or `/i admin race`, shows what LFS has now and what the next race will have. `<` and `>` change a value; click the length or the qualifying to type it: `20` for laps, `2h` for hours, `45m` for [minutes](#races-by-minutes), `100km` for [km](#a-length-in-km), `0` for a practice or no qualifying.

| Setting | Values |
|---|---|
| Length | practice, 1 to 1000 laps (by tens from 100 on), 1 to 48 hours, up to 2879 minutes, up to 5000 km |
| Qualifying | none, up to 240 minutes |
| Wind | none, low, high. LFS's AI drivers do not drive in high wind |
| Start order | fixed, as finished, reversed, random. LFS does not tell it: `-` until somebody has set it. With `GRID` the grid is in that order |
| Join in the race, Pit stop required, Car resets, Cockpit view only, Wrong way allowed | yes, no |
| Weather | 1 to 3, only for an LFS before 0.8, which has no weather to choose any more |

- **During a race or a qualifying** a new length, qualifying, wind or weather waits, in yellow: LFS would take a length for the race that runs, and end it early. It goes to LFS as the race restarts or ends. All else holds at once.
- What another admin types in LFS, such as `/laps 10`, is shown too.
- **What LFS does not take is told**: in single player it knows no *Join in the race*, *Cockpit view only* and *Wrong way allowed*.
- What still waits is gone when this project ends or is loaded again.

## Another track
*Track* in the menu, or `/i admin track`, has LFS's tracks: click a place, one of its configurations, and whether it is driven the normal way, reversed, or open (without a path); what a track does not have is not there.

- **Change now** ends the race that runs; 6 seconds later LFS gets the track, and the drivers join again.
- **After this race** waits until every car is home, or the winner has been for 3 minutes, then tells everybody and changes the track 15 seconds later (or after `NEXT_RACE`). A race ended by hand counts too. The track there is, chosen again, takes it back.
- **With `TRACKS`** the one chosen comes first, with the cars it has in the list; one that is not in it keeps the cars there are. Then the list goes on: behind that track, or with its first one.
- A track this LFS has not, as without its licence, is told to the admin.

## The cars allowed
*Cars* in the menu, or `/i admin cars`, shows which of LFS's own cars may be driven, as LFS tells it. Click one to allow it or to take it off, or one of LFS's groups (`ALL`, `ROAD`, `RACE`, `TBO`, `LRF`, `GTR`) to allow just that.

- It holds at once: who drives one that is taken off goes to spectate (`/enforce`). The last one stays.
- It lasts until the server ends, or `CARS` sets the next ones with another track. For good, put them into `CARS`.
- Mods have [a menu of their own](#the-mods-allowed). In single player all are allowed: LFS refuses a change there, and the menu says so.

## The drivers' handicaps
*Handicaps* in the menu, or `/i admin handicaps`, has a line for each player: the added mass in kg and the intake restriction in %. `<` and `>` change them by 5 kg and 1 %; click a number to type it.

- It holds at once, also while they drive; LFS tells the driver. Who does not drive has it as they join.
- **Kept by the user name**, in every car and for the next evening too, until it is changed here. *As in the settings* takes back all that were given here.
- A player whose user name LFS does not tell is not in the list, as you yourself in single player before you were online once.

## The layouts
*Layouts* in the menu of the race, or `/i admin layouts`, lists the layouts the host has for this track. Click one to load it, at once, in a race too; *Clear* takes the one loaded away. It is LFS's own list (`/axlist`), of the computer that hosts the server.

## The mods allowed
*Mods* in the menu, or `/i admin mods`, shows the mods LFS allows by a list. Click one to take it off. *Search all mods* looks through all of LFS's mods by words of their name, their author or their code, the most downloaded first; click one to allow it.

- The search needs [mods](mods.md) beside it, with its key for LFS's web API. The first one of a day takes some seconds.
- Without a list LFS allows all mods or none, as the host has set it. The first one allowed here makes the list; when the last one is taken off no mod is allowed.
- It holds until the server ends, or `MODS` sets the next list with another track. For good, put the codes into `MODS`.
- LFS takes 120 mods at most. Who drives one that is taken off goes to spectate (`/enforce`).

## Levels
A level is a name with lap times. `Silver = XFG:BL1:1:40.00 + XRT:SO4:1:20.20, FXO:BL1:1:30.00` is reached by the first two laps together, or by the third alone. `;` stands between two levels.

- In `ENTRY` a level lets in who has it or a higher one.
- A driver is told as they reach one, the menu for admins shows each player's. `/i level` tells one's own and what the next one takes.

## Qualifying groups
With more drivers than fit on the track they qualify in groups. The best lap here, in any car, tells who is in which: the fastest are group 1.

1. Set `GROUP_SIZE`, and for a league the drivers in `GROUP_USERS`: their laps count while they are not here too.
2. `/i groups` shows the groups. *Next group*, or `/i group 1`, lets the first one drive: the others are sent to spectate, and cannot join.
3. Start the qualifying (`/i admin`, *Qualify*, or `/qualify`). When it is over, *Next group* is the next one's turn; after the last one everybody may drive.

While a group drives the groups stay as they were when that began, whatever laps are driven, also after a restart of this project. LFS keeps the results of each qualifying apart: the grid over all groups is `GRID`'s, by the best laps.

## With other projects
The lap times are those of [laptimes](laptimes.md): `LfsUIRunnerCon.exe laptimes.lfsproj admin=1`. Any project can have them:

- it shares `lapTimes` as long as it runs;
- it gets the message `bestLapsWanted` with `{ ucid }`, or `{ user }` for one of `GROUP_USERS`, and answers `bestLaps` with `{ user, laps: [{ car, track, ms }] }`, the LFS user name and the player's best lap in each car on each track; it sends that again after a better one.

It takes `lapRecords` of `laptimes` (the best lap of each car on this track) and `safetyCar` of [safetycar](safetycar.md) (it is out) for the drivers who are too slow.

Who was kicked or banned, and why, is told to them as the message `news`, `{ kind: "kick", text }`: [discord](discord.md) writes it to a channel.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Admin | menu | `/i admin` | the players and what they do. Click one, then *Spectate*, *Kick* or *Ban for 12 hours*; below *Restart*, *Qualify*, *End race*, *Next track*, *Mods*, *Race*, *Settings* for LfsUI Runner's menu of the settings, *Track*, *Cars* and *Handicaps* |
| Race | menu | *Race* in it, `/i admin race` | the settings of the race, now and for the next one; *Layouts* |
| Track | menu | *Track* in the menu, `/i admin track` | LFS's tracks, the one chosen; *Change now*, *After this race* |
| Cars | menu | *Cars* in the menu, `/i admin cars` | LFS's own cars, which of them are allowed, its groups; a click allows one or takes it off |
| Handicaps | menu | *Handicaps* in the menu, `/i admin handicaps` | each player's added mass and intake restriction, to change |
| Layouts | menu | *Layouts* in it, `/i admin layouts` | the layouts for this track, the one loaded; a click loads one, *Clear* takes it away |
| Mods | menu | *Mods* in it, `/i admin mods` | the mods allowed, or those found by a search, with their authors; a click allows one or takes it off |
| Rules | menu | `/i rules` | the rules, the cars and the next track |
| Groups | menu | `/i groups` | the drivers with their best lap here and their group, which group drives, your own; for admins *Next group* and *All drive* |
| Vote | overlay | a vote | what for and how many votes, for everybody |
| Clock | overlay | a race by minutes or with pit stops to make | the time left, *Last lap*, one's own pit stops |

## Data
`turn.json` in `admin.data\<server>` beside the project: the place in the lists, and the races driven there; `groups.json`: the group that drives, and who is in which; `handicaps.json`: the handicaps given by the menu; `lfs.json`: whether this LFS has weather to choose. The settings are in `settings.ini` there.

## The script
- **Texts**: `TEXTS`, each with its languages: `kick: { en: "{name} was kicked: {why}", el: "..." }`. For another one add its code (`fr`, `it`...) to each text; one left out is taken in English. `{name}` stands for what is put in, wherever the language wants it. The few with a singular and a plural or an optional part are functions. The buttons' texts have to be short.
- **Lists of the settings**: `listOf`, which leaves out what LFS does not know and tells it in the log.
- **Tracks and cars in turn**: `nextTurn`, `leaveTrack`, `changeTrack`.
- **The mods allowed**: `askAllowed` and `takeAllowed` (LFS's packet `MAL`), `searchMods` and `takeFound` with `mods`, `modClick`.
- **The race and the one after it**: `stepRace`, `onFinish`.
- **Votes**: `takeVote`, `votesNeeded`, `stepVotes`, from LFS's packets in `onPacket`.
- **Handicaps**: `handicapOf`, `giveHandicaps` (LFS's packet `PLH`).
- **The race's settings**: `RACE`, a table with each one's command and values; `takeState`, `takeSwitches` and `takeAnswer` for what LFS tells (its packets `STA`, `RST`, `ACR`), `setRace`, and `sendWanted` for what waits. **The layouts**: `askLayouts`, `takeLine`, `takeLayout`.
- **A length in km**: `kmLength`, `wantKm`, as the track changes.
- **A race by minutes**: `setClock` (LFS's time, from its splits), `planEnd`, `endByTime`, which looks a second ahead whether the leader is about to cross the line, `clockText`.
- **Pit stops to make**: `onPitEnd`, `seekStops`.
- **The track, the cars, the handicaps by the menu**: `PLACES`, `chooseTrack`; `takeCars` (LFS's `SMALL_ALC`), `carClick`; `handicapClick`.
- **The rules of a race**: `breakRule`, `isPast` (what is allowed so many times), `onPit`, `onCarReset`, `onHotlapViolation`, `stepControls`.
- **Drivers who are too slow**: `slowLimit`, `stepSlow`. **AI drivers**: `sendAiAway`.
- **The order of the grid**: `orderGrid` (LFS's packet `REO`), as LFS tells that a race restarts.
- **Lap times**: the messages with `laptimes`; `reaches` and `wantedLaps` for a way of `ENTRY` or a level.
- **Qualifying groups**: `makeGroups`, `letDrive`, `wrongGroup`.
- **Who may drive**: `lacks`, `onJoinRequest`.
- **Host commands at times of the day**: `planDay`, with `everyDay`; those of the same minute go in the order of the setting.
- **Sent away, and penalties**: `WAYS`, `punish`.
- **Cars that stand** and **The chat**: `stepIdle`, `warn`.
- **The menus' buttons**: `BUTTONS` tells what each stands for; `ADMIN_MENUS` what stands behind `/i admin`; `act` checks who clicks, `order` gives LFS a command and tells who gave it when LFS refuses it. `fillRows` fills every table, page by page. `settingsClick` opens the menu of the runner (`showSettings`).

## Test
The test (1116 checks) runs a server with a host and guests: the project as it comes, votes that pass, are cancelled or decided by LFS, a share for one kind of vote alone, idle drivers and those spared, floods and words, the next race, tracks, cars and mods in turn over two runs, handicaps by car, track and user, entry by lap time with `laptimes` coming and going, levels, the pit window, car resets, speeding in the pit lane, slow laps with and without records, AI drivers kept out, controls, the order of the grid, qualifying groups over two runs, commands at times of the day, on days of the week and of the month, the names of mods, the mods allowed by the menu, the next race by the menu before, during and after a race, with what LFS refuses and with an LFS 0.7, races by minutes with cars that drive by themselves, with the leader just before the line, restarted, ended early and loaded again, with laps behind the time, a length in km over several tracks, pit stops that count, are too short or missing, another track now, after the race and taken back, the cars allowed, handicaps kept over two runs, the layouts, the project loaded again while players are there, the menu for the host, an admin and a guest, players with a Greek, an Italian and an English LFS, the menus in every language and whether their texts fit, eleven players on two pages, and the project without host mode.
