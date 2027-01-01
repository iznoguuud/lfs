# The Reaction project

A reaction game with the track's own start lights. They go red one after the other, stay red for a time nobody knows, and turn green. Everybody who stood still when it began is measured: the reaction, and from there to 100 km/h. Who drives off too early has a false start.

## Running
- LfsUI Studio: open `reaction.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\reaction.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: for your own car, in single player or on a server you host.
- **In host mode**, on the LFS that hosts the server: for every player, all at once.

LFS lets only the host of a server switch the lights, and single player. Use it in practice, not while a race is about to start: a race start has the lights for itself and ends the game.

## How it goes
1. Stop where you see the start lights, and press *Start* (or `/i reaction start`). In host mode everybody who stands still then takes part.
2. The three red lights come on, one a second.
3. They stay on for 1 to 4 seconds.
4. **Green**: the time runs. The reaction ends as the car is faster than 2 km/h.
5. It is over when everybody has reached 100 km/h, or 15 seconds after green. LFS has its lights again.

The times come from LFS's car updates, 50 a second: they are no finer than 0.02 seconds, and on a server each driver's connection adds its delay.

AI drivers do not take part: they do not look at these lights.

| Command | Does |
|---|---|
| `/i reaction` | the board |
| `/i reaction start` | begins a start |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Hud | overlay | at start | what to do, then your reaction and your time to 100 km/h; *Start*, *Board* |
| Board | menu | `/i reaction`, *Board* | the last start, your own best, and the best start of each of six drivers |

## Data
`data.db` in `reaction.data\<server>` beside the project: `starts`, each valid one with the driver, the car, the reaction and the time to 100 km/h in ms.

## The script
- **A start**: `begin`, `stepLights` (`setLights`), `measure`, `finish`, `stopRun`, which gives LFS its lights and the car updates their own rate again.
- **Texts**: `fillBoard`, `fillMine`, `tell`, `tellDrivers`.
- **Buttons and commands**: `startClick`, `boardClick`, `onCommand`.

## Test
The test (39 checks) goes through the lights one by one, a reaction and the time to 100 km/h, a false start, a start nobody drives, drivers who leave, a race start in between, the board of the next run, and two players in host mode.
