# The Telemetry project

Draws a lap of a replay over the game: speed, throttle and brake along the track, and its line on a map. With a second lap both are drawn over each other, with the time between them, and it tells where most of it was lost.

## Running
- LfsUI Studio: open `telemetry.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\telemetry.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver, at this computer. LFS has to run in a window or borderless: over a full screen of its own nothing can be drawn.

**The laps** are files LFS writes: play a replay of single player, press Esc and choose *Output lap data*. They are in LFS's `data\raf`. Laps of others can be put there too.

`/i telemetry` opens the menu.

## How it works
1. Click a lap, then *Show*; or click a second one to compare. Both have to be of the same track.
2. The first lap is green, the second yellow. In *Gap* the yellow line is above the middle where the second lap is behind the first; the number beside it is what the edge means, in seconds.
3. `<<` `<` `>` `>>` move the white line along the lap. Beside it are the metres, the time between the two, and for each lap the speed, the gear and the pedals (throttle / brake); the dots on the map show where.
4. `+` and `-` show a smaller or larger part of the lap, which is white on the map.

- **Laps are compared by metres**, not by time: LFS writes for each moment how far along the track the car is.
- **A file that begins before the line or ends after it** is cut to the lap between two passes of the line.
- **The setting** *Metres between two values that are compared* is 5: less is finer, and slower to draw.
- **The drawing can be moved and sized** with the mouse: `/i run move`. Its buttons stay where they are.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Laps | menu | `/i telemetry`, *Laps* | eight laps a page, the last written first |
| Telemetry | overlay | *Show*, or the second lap clicked | under the drawing: whose laps, their times, where most was lost, the buttons |

It keeps no data.

## The script
- **A lap by its metres**: `wholeLap`, `atEachStep` (the values every 5 m, from points in time), `readLap` (`loadLap`), `gapsOf`, `worstPart`.
- **Drawing**: `drawLaps` (the lines and the map, `telemetry.back`) and `drawCursor` (what a step changes, `telemetry.cursor`): so a step does not draw the lines again.
- **The menu** and **Buttons**.

## Test
The test (33 checks) makes laps of a round track with speeds it knows: one even, one 2 s slower in one place, one that begins before the line, one of another track and an empty file. It compares them, moves along the lap, looks closer, and reads the drawing's lines and texts. It saves pictures of it (`savePicture`), whose places the log tells.
