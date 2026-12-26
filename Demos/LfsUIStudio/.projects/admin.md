# The Server Admin project

Looks after a server you host: it counts votes, sends idle drivers to spectate, watches the chat, starts the next race, takes tracks, cars and mods in turn, gives handicaps, asks for a lap time before somebody may drive, and gives the host and admins a menu to manage players and the race. It runs beside your other projects.

## Running
- LfsUI Runner: *Server admin* on the tool bar, with *Host mode* on, then *Run in LFS* ([more](../LfsUIRunner.md#server-admin)).
- LfsUI Runner Console: `LfsUIRunnerCon.exe admin=1`, behind the projects to run with it.
- LfsUI Studio: open `admin.lfsproj` and press F9 (*Run in LFS*).

It is for host mode only, on the LFS that hosts the server or for [a rented host](../LfsUIRunner.md#a-rented-host). Without it nothing is done, and the log says so. In single player, with host mode on, you can try the menus, the next race and the tracks; LFS has no allowed cars and no votes there.

## The settings
*Settings* in LfsUI Runner changes them. As it comes, it only sends idle drivers to spectate and stops floods in the chat; the rest begins when you set it.

| Setting | At first | Does |
|---|---|---|
| `VOTE_RESTART`, `VOTE_QUALIFY`, `VOTE_END` | 0 | The votes that restart a race, begin a qualifying or end the race, each in % of the drivers. 0 leaves it to LFS, which decides at its own number in any case, so a lower one is of use |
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
| `ENTRY` | | Lap times to drive here, one of them is enough: `XFG:BL1:1:45.00, XRT:BL1:1:38.50`. It needs [laptimes](laptimes.md) beside it |
| `ENTRY_FROM` | 10 | The drivers on the track from which `ENTRY` holds |

## The rules
- **Who is spared**: the host and admins may stand, and write what they like. Those of `IDLE_SPARED` may stand.
- **Votes**: all players see what is voted for and how many have voted, a second later at most; one LFS decides at once is not shown. A vote counts for 30 seconds.
- **Idle**: a car that has finished the race may stand. One in the garage is not counted.
- **Warnings** stay with the user name, so leaving and coming back does not clear them. They are in the log, and gone when the project ends.
- **The end of a race**: every car is home, or the winner has been for 3 minutes.
- **The next track**: the race is ended, and 6 seconds later LFS gets the cars and the track. The drivers join again with a car that is allowed there, and start when they are ready. A race ended by hand or by a vote counts too, if somebody had finished it.
- **Handicaps**: a user's own one counts before the car's on this track, and that before the car's. LFS tells the driver. AI drivers get the car's.
- **Entry by lap time**: who has none of the laps is told which one is nearest and by how much it is missed. With fewer drivers than `ENTRY_FROM` everybody may drive, so that somebody new can set a time here at all. Admins may always drive, and who drives already may leave the garage. Without `laptimes` everybody may drive, and the log says so.
- **Told by the log**: an entry of a list that is written wrong is left out.
- **The place in the list** is kept for the next run. On a track that is not in the list the first one comes next.
- **Languages**: each player reads everything in the language of their LFS, in English, German, Greek, Spanish and Turkish so far, and in English for any other. The log is in English.
- **Told to all**: who was sent away and why, the next race, the next track.

| Command | For | Does |
|---|---|---|
| `/i rules` | everybody | the rules that hold here |
| `/i admin` | the host and admins | the menu |
| `/i admin next` | the host and admins | the next track, now |

## With other projects
The lap times are those of [laptimes](laptimes.md): `LfsUIRunnerCon.exe laptimes.lfsproj admin=1`. Any project can have them:

- it shares `lapTimes` as long as it runs;
- it gets the message `bestLapsWanted` with `{ ucid }`, and answers `bestLaps` with `{ ucid, laps: [{ car, track, ms }] }`, the player's best lap in each car on each track; it sends that again after a better one.

Who was kicked or banned, and why, is told to them as the message `news`, `{ kind: "kick", text }`: [discord](discord.md) writes it to a channel.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Admin | menu | `/i admin` | the players and what they do. Click one, then *Spectate*, *Kick* or *Ban for 12 hours*; below *Restart*, *Qualify*, *End race*, *Next track* |
| Rules | menu | `/i rules` | the rules, the cars and the next track |
| Vote | overlay | a vote | what for and how many votes, for everybody |

## Data
`turn.json` in `admin.data\<server>` beside the project: the place in the lists, and the races driven there. The settings are in `settings.ini` there.

## The script
- **Texts**: `TEXTS`, each with its languages: `kick: { en: "{name} was kicked: {why}", el: "..." }`. For another one add its code (`fr`, `it`...) to each text; one left out is taken in English. `{name}` stands for what is put in, wherever the language wants it. The few with a singular and a plural or an optional part are functions. The buttons' texts have to be short.
- **Lists of the settings**: `listOf`, which leaves out what LFS does not know and tells it in the log.
- **Tracks and cars in turn**: `nextTurn`, `leaveTrack`, `changeTrack`.
- **The race and the one after it**: `stepRace`, `onFinish`.
- **Votes**: `takeVote`, `votesNeeded`, `stepVotes`, from LFS's packets in `onPacket`.
- **Handicaps**: `handicapOf`, `giveHandicaps` (LFS's packet `PLH`).
- **Who may drive**: `lacks`, `onJoinRequest`, and the messages with `laptimes`.
- **Sent away**: `WAYS`, `sendAway`.
- **Cars that stand** and **The chat**: `stepIdle`, `warn`.
- **The menus' buttons**: `BUTTONS` tells what each stands for; `act` checks who clicks.

## Test
The test (272 checks) runs a server with a host and guests: the project as it comes, votes that pass, are cancelled or decided by LFS, a share for one kind of vote alone, idle drivers and those spared, floods and words, the next race, tracks, cars and mods in turn over two runs, handicaps by car, track and user, entry by lap time with `laptimes` coming and going, the menu for the host, an admin and a guest, players with a Greek, a French and an English LFS, the menus in every language and whether their texts fit, eleven players on two pages, and the project without host mode.
