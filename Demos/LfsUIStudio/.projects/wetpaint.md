# The Wet Paint project

A turf war on the race track. Every car paints the road it drives over, in tiles about 20 m long and a third of the road wide. Faster paint covers slower paint, and all paint loses strength as it dries. Whoever has the most points when the round ends wins it.

## Running

- **LfsUI Studio**: open `wetpaint.lfsproj` and choose Run > Run in LFS.
- **LfsUI Runner**: `LfsUIRunner.exe .projects\wetpaint.lfsproj`, then *Run in LFS*.
- **Track**: any with a lap. An open configuration has no path to divide into tiles; the HUD says so.
- **Single player**: add some AI drivers and start a race with enough laps to last a round, or practice.
- **Host mode**: made for it too. Every player gets the HUD and the standings; only the host changes the round. Without host mode, only this computer sees the screens, but every car in the race paints.

It sends no commands to the server.

## Rules

| Rule | Effect |
|---|---|
| Painting | A car at 20 km/h or more paints the tile it is on, as strong as its speed |
| Covering | A tile changes hands when a car crosses it faster than its strength now |
| Drying | Paint loses 1 km/h of strength a second (0.5 or 2 by the menu). Dried out, it stays its owner's until any car paints over it |
| Last minute | Paint dries twice as fast |
| Points | 1 for a tile, 2 for each of the three when one driver has the full width |
| Dry brush | More than 1.5 m off the road, the pit lane included: no paint until 3 s after coming back |
| Splat | In a contact of 3 m/s or more, a car with at least 70% of the closing speed loses its last 10 tiles to the other |
| Round | 5 minutes (3 or 10 by the menu), then a break of 20 s and a clean road. A race start begins a new round, the end of the race ends it |

The round's clock stands while no car is driving. Drivers are told apart by name: two of the same name paint together. More than six painters share the six colours.

## Screens

| Screen | Kind | Opens | Shows |
|---|---|---|---|
| Hud | overlay | at start; `/i painthud` or *HUD on/off* in the menu | Place, points, share of the track and time left. Below them the next 20 tiles of the left, middle and right lane, nearest first: your paint white, the others' in their colours, bare road black. `>` marks your lane |
| Paint | menu | `/i paint` or *Paint* on the HUD | The first eight painters with their points, share of the track and rounds won; the length of the next round, the drying speed, *New round* |

## Data

`saveData` files in `wetpaint.data\<server>`, beside the project:

- `options.json`: the round's minutes and the drying speed.
- `wins.json`: rounds won, by driver name.

## The script

- **Settings**: every number of the rules above.
- **State**: the cars by plid, the tiles, the painters, the round.
- **The road**: `loadRoad` divides the track's path into rows of tiles; `roadPlace` gives a car's row and lane, and whether it is on the road.
- **Painting**: `paint`, `splat`. A tile stores its speed plus the round's `dryness` at that moment, so raising that one number dries all the paint.
- **Painters and their points**: `painterOf` gives a driver their colour, `updateRanking` counts the points.
- **The round**: `startRound`, `finishRound`, `tickRound` (each second).
- **Screens**: `infoText`, `laneText`, `showHud`, `showStandings`.
- **The menu**: `paintClick` and the settings' buttons, `mayChange` for the host's alone.
- **Events**: the HUD follows its car from tile to tile in `onCarUpdate`, everything else each second in `onTimer`.

## Test

`LfsUIRunnerCon.exe .projects\wetpaint.lfsproj test=1`: 59 checks. Painting, covering and drying, the points of a full width, the dry brush, splats and their blame, a whole round with its winner and the next, the settings and wins kept for the next run, a reload, a round painted by AI drivers, and a guest in host mode.

The test runs in the LFS Emulator, on its own circuit. How the colours and the widths of the strip look, and how the drying speed suits a real track, is for LFS to show.
