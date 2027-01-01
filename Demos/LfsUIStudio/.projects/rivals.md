# The Rivals project

Keeps your record against every other driver: who passed whom, contacts and whose fault they were, battles won and lost, and who finished ahead. The HUD shows the record against the nearest one while you drive.

## Running
- LfsUI Studio: open `rivals.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\rivals.lfsproj`, then *Run in LFS*.

It needs no host. AI drivers are rivals like any other.

## What counts
| | Rule |
|---|---|
| Pass | in a race, two cars within 50 m of each other swap race positions, and the swap lasts two seconds. Swaps through the pits, a car reset or a race start are none |
| Contact | touching at 1 m/s or more; repeats with the same car within three seconds are one. It is the fault of the car that brought 70% or more of the closing speed, else nobody's |
| Battle | ten seconds or more within one second of each other, both driving. It ends when the gap stays larger for three seconds, or with the race; whoever is ahead then has won it |
| Race | your place in the results against the other's; a disqualified driver is behind everyone placed, and a race in which neither has a place counts for nobody |

- Passes, battles and races count in races only, not in qualifying or practice; contacts always. When the program starts in the middle of a session LFS does not say which it is: it is taken as a race.
- The gap is in seconds of driving: time a car stands, on the grid or after a spin (below 10 km/h), is no part of it, and there is none while either stands.
- LFS tells a script no user names of other computers' drivers, so a rival is known by the player name, colours and all: one who changes it is a new rival.

`/i rivals` opens the menu.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| RivalHud | overlay | at start | the nearest car within five seconds: its gap, your passes and races against it, and *Battle* during one |
| Rivals | menu | `/i rivals`, the HUD's button | every rival: races, passes, battles (yours first), contacts, and those of your fault |
| Rival | menu | a click on a rival | what happened between you, newest first. *Forget* deletes it |

## Data
`rivals.data\<server>\data.db` beside the project: `meetings`, a row for each pass, contact, battle and race with a rival. The records are counted from it.

## The script
- **Trails and time gaps**: `extendTrail`, `timeSincePass`, `nearest`.
- **Records**: `loadRecords`, `meet` (adds a row).
- **On the track**: `followPlaces` (passes), `followBattle`, `endBattle`, `lookAround`.
- **Results**: `endRace`.
- **Screens** and **Events** (`onContact` finds the fault).

## Test
The test (26 checks) drives a race against a driver of another computer and an AI driver: a pass, a swap that does not last, one far apart, a battle, contacts of each kind of fault, results, a qualifying session, what is kept between runs, and a stop and a standing start close to each other. It shortens the battle's times to run faster.