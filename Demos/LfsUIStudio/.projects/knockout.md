# The Knockout project

An elimination race: after the warm-up the last car of every lap is out, until one is left. The HUD tells each driver how safe they are and by how much, and wins are kept from race to race. AI drivers take part like any other.

## Running
- LfsUI Studio: open `knockout.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\knockout.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: alone against AI drivers, or on a server for your own screen. Those out are only marked as out.
- **In host mode**, on the LFS that hosts the server: every player sees their own standing, and a driver who is out is sent to spectate (`/spec`), again if they come back in the same race.

AI drivers who are out drive on, as LFS has no user name to send them away by; they no longer count.

## Rules
- A knockout begins with a race start. Every car in the race takes part, and one that joins before anybody has finished a lap. It takes two cars at least.
- As soon as no more cars still have the round's lap to finish than are to go, those are out. Of several the one farthest behind gets the last place.
- Leaving the race is being out at once. The round goes on for the others. A car that leaves before anybody has finished a lap was not in it.
- If the race ends first, the order at the finish gives the places. A race nobody finished, or that is begun again, does not count.
- One winner of N cars takes the warm-up laps and (N - 1) / cars out a lap; a race too short for it is told at the start.

| Setting | Values | At first |
|---|---|---|
| Active | yes, no | yes |
| Warm-up | 0 to 5 laps | 1 |
| Out a lap | 1 to 3 cars | 1 |
| Spectate | yes, no (host mode only) | yes |

The host and admins change them in the menu; they count from the next race start.

| Command | Does |
|---|---|
| `/i knockout` | the race and the settings |
| `/i knockout records` | the records |

The gaps are those at the last split or line both cars have passed. The place is LFS's.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| KnockoutHud | overlay | at start | the round, how many are left and how many go; your place, and after the warm-up the gap to the first in danger or the last safe car |
| Knockout | menu | `/i knockout`, *Knockout* | every car: safe, in danger, through, or out and in which round; the settings |
| Records | menu | `/i knockout records`, *Records* | each driver's races, wins, most wins in a row and rounds survived. *Forget* deletes them all |

## Data
`knockout.data\<server>` beside the project: `settings.json`, and `data.db` with `events` (a race each) and `results` (each driver's place and round in it). Drivers are known by their player name, colours and all: one who reconnects during a race keeps their place in it.

## The script
- **The race**: `startGame`, `whoLeads`, `gapBetween`, `judge` (ends the rounds that are decided), `knockOut`, `endGame`.
- **Screens**: `roundText`, `standText`, `raceRow`, `records`.
- **Settings**: `mayChange`, `change`.
- **Events**: `closeRace` decides whether a race that ended counts.

## Test
The test (66 checks) gives races lap by lap and compares who is out and when: one and two out a lap, overtaking, leaving, a race too short and one begun again, the records, and host mode with a second player. Then six cars race by themselves on a server: every player's own screen, who is sent to spectate, one who comes back and one who comes late. That race takes a few seconds; with `speed=1` on the command line (`LfsUIRunnerCon.exe knockout.lfsproj test=1 speed=1`) it is driven in its own time, three minutes, and one check more tells whether every HUD keeps up with the cars. Tried in LFS 0.8D too, against AI drivers and without host mode.
