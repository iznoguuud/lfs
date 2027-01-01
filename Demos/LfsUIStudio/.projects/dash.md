# The Dash project

A dashboard drawn over LFS: a rev counter, the pedals, the fuel, the warning lights, a map of the track, the lap times, the speed against the best lap, a radar, the flags, the forces on the car, its tyres and its steering wheel. Its script is also a guide to `draw` and `moveDrawing`: each item shows other ways to use them, and is a function of its own to copy or change.

## Running
- LfsUI Studio: open `dash.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\dash.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver, at this computer. LFS has to run in a window or borderless: over a full screen of its own nothing can be drawn. What each item needs in LFS's `cfg.txt` (edit it while LFS is closed):

| Items | Need |
|---|---|
| Rev counter, pedals, fuel, lights | OutGauge: `OutGauge Mode 1`, `OutGauge Port 30001`. `OutGauge Delay 1` makes them smoothest |
| Map, lap times, speed, radar, flags | nothing |
| Forces, tyres, steering wheel | OutSim: `OutSim Mode 1`, `OutSim Port 30000`, `OutSim Opts 1ff`. LFS sends it only while you look from the driver's seat or a custom view |

An item whose source is off stays away, the others work without it. Only one program can receive on a port: another one that uses OutGauge or OutSim needs a port of its own.

Type `/i run move` in LFS to put each item elsewhere with the mouse, and to size it with its wheel. Which items are shown, the length of the pedals' lines, the seconds they go back and a picture of your own on the dial (a PNG or JPEG in `dash.data\<server>`) are settings: *Settings* in LfsUI Runner or *Project > Edit settings...* in LfsUI Studio ([more](../LfsUIRunner.md#settings-of-a-project)). In a window narrower than 16:9 the items at the right reach over the edge at first, and some lie over each other.

## The items
- **The rev counter** goes to 6000 rpm at first and grows by 1000 when the engine revs higher. Another car begins anew. Its **red part** starts where LFS's shift light came on, for each car since the project was started. Until it came on once there is none. In it the gear is red. A new gear pops up, and the dial glows red while the shift light is on.
- **The pedals**: green is the throttle, red the brake, 0 at the bottom.
- **The fuel** is red from 10 % down, or when the car's own fuel light is on.
- **The lights**: indicators, low and high beam, fog lights; handbrake, ABS, traction control, pit limiter, and a triangle for oil, battery or engine: orange for engine damage, red once that is severe and for the others. One that is off is seen faintly.
- **The map** has north up and a chequered line at the finish. You are the orange arrow, the leader is yellow, the others white. A car in its garage is not on it. A track without a path of LFS's, such as an open configuration, has no map.
- **The lap times**: the driver's name in its colours, this lap, the last and the best one. A **new best lap** is told by a sign that slides in at the top for 4 seconds. The bar is the gap to your best lap at the same place of the track, green to the left when you are faster, up to 2 seconds. It compares with the fastest lap that was seen whole, so it comes after the first lap driven from line to line while the car was viewed. In a race's first lap the time starts at the first split. Another car or track begins anew.
- **The speed** along the lap, orange, over that of your best lap, the dashed line: where the orange line drops first you brake earlier. The number at the right is how much faster you are here, in km/h or, [when you chose so](../LfsUIRunner.md#commands-in-lfs), mph, the one at the left the speed at the top. The best lap is the one the gap goes by.
- **The radar** shows the cars up to 20 metres around you from above, up is where you point to. One beside you is red. Every car is drawn 4.4 by 1.9 metres.
- **The flags** are a glow around the screen: blue when you are in the way of a car a lap ahead, yellow when you, or a car up to 300 metres ahead, are slow or stopped in a dangerous place. On a track without a path only your own yellow shows. On a screen wider than 16:9 it goes around the middle of it.
- **The forces**: up is faster, down braking, to the side a bend; the rings are 1 g and 2 g, the tail the last 0.7 seconds.
- **The tyres**, front ones above: the higher one is filled, the more of the car lies on it (half: a quarter of it). They go from green over yellow to red with LFS's slip.
- **The steering wheel** turns 15 times as far as the front wheels: LFS tells their angle, not the wheel's. Change `WHEEL_TURN` for another car.

It shows the car you look at, an AI car too; the forces, tyres and steering wheel are only of a car LFS sends physics for. An item goes 1.5 seconds after LFS sent the last of what it needs.

| Command | Does |
|---|---|
| `/i dash` | the dashboard off, and on again |

Shift+B and Shift+F hide it with LFS's buttons and display.

## Screens
None: everything is drawn with `draw`.

| Drawing | Fed by | What it shows of `draw` and `moveDrawing` |
|---|---|---|
| `dial.face` | `onGauges` | Gradients from a middle and along a line; small marks as one arc with `dash`; `font`, `italic`; an `image` with `opacity` |
| `dial.needle` | `onGauges` | Drawn once, then `moveDrawing` with `rotate`: smooth between two messages |
| `dial.shift` | `onGauges` | A glow: a gradient into a see-through colour (`#ff404000`), shown at once and faded out by `opacity` |
| `dial.gear`, `dial.speed` | `onGauges` | A text with an `outline`; `scale` with `"out"` makes it pop up. Names with one word before the dot are moved as one by the mouse |
| `pedals` | `onGauges` | Lines over time with few points, their colour running along the height |
| `fuel` | `onGauges` | A `group` with `clip`: a bar cut off along round corners; an icon as a `path`, `evenOdd` for its hole |
| `lights.*` | `onGauges` | Icons as paths from a table, one turned; `group` with `x`, `y` to place them; drawn once for its colour, faded by `opacity` |
| `map.track`, `map.cars` | `onCarUpdate` | A long line from `trackPath`, scaled to fit; a chequered line of `dash`; dots and an arrow with `rotate` that move over it |
| `laps` | `onCarUpdate` | `codes`: a name in LFS's colours, cut off by a `clip`; texts in columns, a bar that grows to either side |
| `news` | `onLap` | Slides with `y`, `"out"` and `"in"`, and is taken away by `setTimeout`; an icon of an SVG file with `scale` |
| `speed.best`, `speed.now` | `onCarUpdate` | A dashed line, and a filled one: an area that fades to the bottom; a text turned by `rotate` |
| `radar.face`, `radar.cars` | `onCarUpdate` | Boxes with `rotate` and `corner` in a round `clip` |
| `flagTop`, `flagBottom`, `flagLeft`, `flagRight` | `onCarFlag`, `onCarUpdate` | What reaches every edge in a window of any shape; comes softly with `"inOut"` |
| `forces.face`, `forces.dot` | `onPhysics` | A smooth line that comes out of nothing, `ends` round and square |
| `tyres` | `onPhysics` | Colours worked out from a number, `opacity` of a group |
| `wheel.face`, `wheel.rim` | `onPhysics` | Drawn once as it stands straight, then turned |

What it leaves out: `part` of an image, for one file with several pictures.

## Data
Its script keeps none: the lap times and red parts go as it ends. Where you moved the drawings is in `drawings.ini` in `dash.data\<server>` beside the project.

## The script
- **The rest of the look**: `PLACES`, where each item is, and the sizes; `LIGHTS`, the table of the warning lights with their icons.
- **The sources**: `sources` names the drawings each of the three events feeds. `due` tells whether it is time for a picture, at most every 30 ms; `changed` whether one that seldom changes looks another way; `forget` takes those of a source away.
- **Moved instead of drawn**: `once` draws what is the same all the time the first time only, `turnTo` turns it.
- **Shapes**: `box`, `text`, `line`, `circle` make the shapes most drawings have, `fade` a gradient, `panel` and `disc` what lies behind an item; `turned` gives a way along the world's axes as a car sees it.
- **A section for each item**, its function `draw...` in it: `drawFace`, `drawNeedle`, `drawShift` and `drawNumbers`, `drawPedals`, `drawFuel`, `drawLights`, `drawTrack` and `drawCars`, `drawLaps`, `showNews` and `hideNews`, `drawSpeed`, `drawRadar`, `drawFlag`, `drawForces`, `drawTyres`, `drawWheel`.
- **What they are worked out from**: `learn` finds the red part and the last number of the dial, `keepPedals` leaves out the points of a pedal that stays as it is, `followTrack` takes the track's path, `followLap` and `againstBest` compare a lap with the best one by the distance, `flagFor` tells which flag matters to you, `feelForce` evens out the forces along the car's own axes.
- **Events**: `onGauges`, `onCarUpdate` and `onPhysics` draw, `onTimer` takes away what no longer hears from LFS.

**An item of your own**: give it a place in `PLACES` and a setting, put its name into the `drawings` of its source, write a function that calls `draw`, and call that in the source's event after `due`.

## Test
The test (148 checks) sends gauges, cars and physics and looks at the drawings: the needle on its way and there, a gear that pops up, the red part and the shift light, the pedals' lines, the fuel, the lights that are on and fade, the triangle's two colours, the map's size and dots, the lap times and the gap, the sign for a best lap coming and going, the speed's two lines, the cars on the radar, the flags' glow, the dot of the forces, the tyres, the steering wheel. And another car, another track, a race start, a source that ends, `/i dash`, and the settings. It saves a picture of all of it (`savePicture`), whose place the log tells.
