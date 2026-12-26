# The Dash project

A dashboard drawn over LFS: a rev counter with the gear and the speed, and the throttle and the brake of the last seconds as lines. The red part of the rev counter is learned: it begins at the rpm at which LFS's own shift light first came on.

## Running
- LfsUI Studio: open `dash.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\dash.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver, at this computer. It needs:
- OutGauge on in LFS's `cfg.txt`: `OutGauge Mode 1`, `OutGauge Port 30001`. `OutGauge Delay 1` makes it smoothest.
- LFS in a window or borderless: over a full screen of its own nothing can be drawn.

Type `/i run move` in LFS to put the rev counter and the lines elsewhere with the mouse, and to size them with its wheel. The length of the lines, the seconds they go back and whether they are shown are settings: *Settings* in LfsUI Runner or *View > Project settings...* in LfsUI Studio ([more](../LfsUIRunner.md#settings-of-a-project)). In a window narrower than 16:9 the rev counter reaches over the right edge at first.

## How it works
- **The rev counter** goes to 6000 rpm at first and grows by 1000 when the engine revs higher. Another car begins anew.
- **The red part** starts where LFS's shift light came on, for each car since the project was started. Until it came on once there is none. In it the gear is red.
- **The lines**: green is the throttle, red the brake, 0 at the bottom.
- It shows the car you look at, an AI car too, and goes 1.5 seconds after LFS sent the last gauges.

| Command | Does |
|---|---|
| `/i dash` | the dashboard off, and on again |

Shift+B and Shift+F hide it with LFS's buttons and display.

## Screens
None: everything is drawn with `draw`.

| Drawing | Shows |
|---|---|
| `dial.face` | the numbers and the red part; drawn only when they change |
| `dial.needle` | the needle, the gear, the speed in km/h |
| `pedals` | the lines |

## Data
Its script keeps none. Where you moved the drawings is in `drawings.ini` in `dash.data\<server>` beside the project.

## The script
- **Drawing**: `angleOf` and `dialPlace` (a place on the dial), `drawFace`, `drawNeedle`, `drawPedals`.
- **What the gauges tell**: `keepPedals` leaves out the points of a pedal that stays as it is, `learn` finds the red part and the last number.
- **Events**: `onGauges` draws at most every 30 ms, `onTimer` takes it all away when no gauges come any more.

## Test
The test (31 checks) sends gauges and looks at the shapes drawn: the needle's angle, the numbers, the red part after the shift light, the ends of the lines, another car, no gauges, `/i dash`, and the settings.
