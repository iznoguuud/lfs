# The race and its views

The state of the race, and what shows it: the race map, the track, what they are drawn on, the radar and the 3D view. Part of the [documentation](../DOCUMENTATION.md).

- [Race](#race-lfsrace)
  - [Main members](#main-members)
  - [Updates](#updates)
  - [Cars around a car](#cars-around-a-car)
- [Race map](#race-map-lfsracemap)
  - [The world on the control](#the-world-on-the-control)
  - [Mouse](#mouse)
  - [Rotation](#rotation)
  - [Tilt](#tilt)
  - [Drawing your own things](#drawing-your-own-things)
  - [Appearance](#appearance)
- [Track](#track-lfstrack)
  - [Track and path](#track-and-path)
  - [Learned roads](#learned-roads-tlfstrackroads)
  - [Drawing](#drawing)
  - [Constants](#constants-lfstrackpas)
  - [Lookups](#lookups)
- [Canvases](#canvases)
  - [Shared by all](#shared-by-all)
  - [Canvases that draw on the window](#canvases-that-draw-on-the-window)
  - [GDI+](#gdi-lfsgdippas)
  - [Direct2D](#direct2d-lfsd2dpas)
  - [OpenGL](#opengl-lfsopenglpas)
- [Radar](#radar-lfsradar)
- [3D view](#3d-view-lfsrace3d)
  - [Camera](#camera)
  - [The track](#the-track)
  - [The cars](#the-cars)
  - [Appearance](#appearance-1)
  - [Engines](#engines)

## Race (LfsRace)

`TLfsRace` follows a game (`Race.Game := Game`) and keeps the race's state.

### Main members
| Member | What it does |
|---|---|
| `Player(ID, IsUCID)` | A player by PLID or UCID; `nil` for 0 and for a connection without a player |
| `NextReady(Slot, Player)` | Goes through the players whose position is known |
| `ViewPLID`, `View(PLID)` | The car viewed in LFS; another one shown as if it were, until LFS tells of one |
| `Refresh`, `Reset` | Asks LFS for the state again; empties it |
| `Traces`, `UnitsPerTrace` | How many points of each car's trace are kept (a circular buffer), and the metres between them |
| `UpdateInterval` | The least ms between two updates (default 50; 0 after every batch) |
| `Track`, `TrackPath`, `TrackRoads`, `TrackBounds` | The track, see [Track](#track-lfstrack) |
| `RoadsFolder` | Where learned roads go. Paths come from the game's `FindLfsFolder` |
| `OnUpdate`, `OnViewerChange`, `OnPlayerAdd`, `OnPlayerRemove` | The events |

### Updates
- Every packet is applied as it comes. The update (player events, the views, `OnUpdate`) runs once per batch, and only after packets that change the race: `VER`, `NONE`, `RST`, `STA`, `NCN`, `NPL`, `PLL`, `CPR`, `TINY_REN`, `MCI`.
- `UpdateInterval` slows it down while packets keep coming; a timer runs the update after the last change.
- Without a game (packets given to `GamePacket`) it updates at once.
- Names and plates are stored with one extra byte, so they always end with a zero (LFS sends plates without one).

### Cars around a car
- `Radar(Info1, Info2, Radar)` adds the direction of car 2 seen from car 1: left or right up to 20 m sideways within 3 m along the car, front or back up to 20 m within 6 m sideways.
- The zones overlap, so four flags give eight directions (`right` and `front`: ahead on the right). A car within 3 m along the car is only beside it; one in front or behind is also left or right when more than 2 m sideways.
- Flags collected over several cars merge and cannot tell "front" from "front-left". For display use one direction per car: `Directions(Player)`, `Distances(Player)`, `DirectionsToStr`.
- `NearCars(Player)` gives every car within 20 m, those in no direction too: metres to the right (`Side`) and ahead (`Ahead`), and the degrees it is turned clockwise (`Turn`).

## Race map (LfsRaceMap)

`TLfsRaceMap` shows a race (`Race`), and with `CanvasType` chooses its canvas: GDI+ (default), Direct2D or OpenGL. `BeginUpdate` and `EndUpdate` batch changes.

### The world on the control
- `FitToWindow` fits everything, `BoundsMargin` pixels (10) from the edges; `FitTo(Area)` a part of the world, until the next `FitToWindow`. The closest is 20 pixels per metre.
- `Zoom` is pixels per metre, `ZoomUnit` (1.1) a wheel step's factor; `TranslatePoint` puts a world position (metres) on the control, `TranslatePoint3D(Point, Z)` one at a height.
- The world holds the track, grown by `TrackPadding` percent (default 10), and the cars with `ExtendPadding` metres (250) around them. It only grows; a view that was zoomed or panned keeps its place then.
- `OnBuildWorld` adds the application's own positions, each with `ExtendWorldTo(P)`.
- With `FollowView` a map that is zoomed or panned goes along with the car in view (`ViewPLID`), kept in its middle part (`FollowCar`). Not once it is dragged away or after `FitTo`, until another car is in view or the whole is fitted.
- `AddPath` shows the way a car drove, a line under the cars; the car itself has its colour then, and a name above it. `ClearPaths` takes them away.

### Mouse
| Action | Does |
|---|---|
| Wheel | Zooms |
| Left drag | Pans |
| Right drag | Turns the map (a degree per 2 pixels) and tilts it (up: toward the horizon) |
| Double click | Back to tilt 0 and `Rotation`; zoom and pan kept |

Without `ZoomEnabled` the map stays fitted: no zoom and no panning.

`MouseActions` (default none) adds:

- `rmaViewOnClick`: a click on a car makes LFS view it (`ViewCar`);
- `rmaFitOnDblClick`: a double click also fits the view;
- `rmaCarHint`: a hint with the PLID and the name over a car (turns on `ShowHint`).

Details:
- A drag starts after 2 pixels and ends when the button is released, outside the control too. A click at the end of a pan does nothing; `OnMouseUp` still sees `IsPanning`.
- `OnMouseUp` and `OnDblClick` run before the map's own actions, and `OnPointClick(Map, MapPoint)` before `rmaViewOnClick`.
- The map passes on only real moves. Windows repeats `WM_MOUSEMOVE` at the same place when windows change, which would restart the hint pause each time.

### Rotation
- `Rotation` (0 to 359 degrees clockwise) is where the map starts and returns to; `RotationAngle` is the angle now. `Rotate` turns by `RotateStep` (default 90).
- A panned map turns about the middle of the control, any other about its own middle.
- The scale's text shows the angle and, when tilted, the tilt: `106m 0° 55°`.

### Tilt
`Tilt` is degrees off straight down (0 to 89). At 0 the map is exact, to scale. Tilted it is a perspective view drawn by the same canvas.

- The road's edges, the learned roads, the traces and the cars are at their heights, raised `HeightScale` percent (default 200) to be seen. Heights not known are left out.
- Cars stand on the map as lit solids with a shadow, drawn from the farthest to the nearest, each with its label. Untilted the tracked car is last, on top.
- Sizes are in pixels. Untilted the zoom leaves them alone; tilted, nearer cars are larger, never more than 1.6 times either way (`MarkerSize`).
- Clicks, hints, `CarStyle`, `OnPaintWorld` and `FitToWindow` work at any tilt.
- Points too near the eye or behind it are left out.

### Drawing your own things
- `CarStyle`: `csPoint` (a disc with a heading line), `csTearDrop` (a drop pointing ahead) or `csCustom`, drawn by `OnCustomDraw(Map, Car, MapPoint)`.
- `OnPaintWorld(Map, MapCanvas)` draws over the track and the traces, under the cars.
- `OnObjectAt(Map, Point, Found, Hint, Area)` tells the map what of yours is under the mouse: it shows a hand and the hint. `Area` is where it stays the same object (`ScreenArea` gives the pixels round a position). A car comes first where both are, and your object's clicks are yours (`OnMouseUp`).
- `PointFromScreenPoint(Point)` finds a car; `ScreenDistance(World, Point)` the pixels between a position and the mouse.

Both drawing events use a local canvas, `LocalCanvas(World, Z, Heading, OnGround)`: coordinates in pixels about a place, X ahead and Y to the left. The map turns, tilts and places what is drawn.

| Method | Draws |
|---|---|
| `SolidDrop`, `SolidCircle`, `SolidBox` | A shape with its outline: flat untilted; tilted a ball with a cone, a ball, a cube, lit, with a shadow |
| `FillStrip`, `FillPolygon` (convex), `FillDrop`, `FillCircle` | Filled, flat on the map, with an optional opacity |
| `StrokeCircle`, `Line` | Lines, flat on the map |
| `Text`, `TextAbove`, `TextBelow` | Upright text at a point, or over or under what was drawn |
| `Place`, `Center`, `Canvas` | A point of the control, the place's, and the map's own canvas |

- `OnGround` makes the pixels the map's own (metres times `Zoom`), for an area of the ground such as a hotspot.
- `Height` (pixels above the map) lifts a solid, a line or a text. `AheadToEye` tells that what is ahead of the place is behind a solid there: draw it first.
- On a tilted map the solids of `OnPaintWorld`, and what is drawn after them at the same place, are kept and drawn among the cars by depth. What is flat and has no solid stays on the ground.
- Solids are filled strips of the canvas, so they look the same on GDI+, Direct2D and OpenGL.

### Appearance
`BackgroundColor`, `BoundsBackgroundColor`, `BoundsColor`; `BorderStyle` and `Ctl3D` (`TLfsPanel`'s: `bsNone` as it is made); `Caption`, `CaptionVisible`, `Font` (the caption's); `ScaleVisible`, `ScaleFont`, `ScaleLineColor`, `ScaleLineSize`; `PointRadius`, `PointFont`, `PointLineColor`, `PointColorTracking`, `PointColorMoving`, `PointColorStationary`; `ShowTraces`, `TraceLineColor`; `ShowTrack`, `TrackColor`.

## Track (LfsTrack)

A track configuration has a path file, or, when it is open (such as SO7 or AU1X), its roads are learned from where cars drive.

### Track and path

- The race reads the track name from the state packet (`IS_STA.Track`, e.g. `BL1`, `AU1X`) into
  `TLfsRace.Track`.
- The path is loaded from `<folder>\data\smx\<Track>.pth` (`LoadTrack`) into `TLfsRace.TrackPath` (`TLfsTrackPath`)
  when the track comes up. The folder is `FindLfsFolder`: `LfsFolder` of the race's game or, when
  that is empty, the folder of the `LFS.exe` running on this computer
  (the first one found, through `QueryFullProcessImageName`, so a 64-bit LFS works from a
  32-bit program), else that of the LFS installed (`LfsInstalledExe`); nothing at design time.
- Path file formats:
  - `SRPATH` (LFS 0.8): 56 byte header (at 24 the node of the finish line, at 28, 32 and 36 those
    of the splits, -1 for none), then 44 byte nodes: `Section: Integer`,
    `X, Y, Z: Integer` (1/65536 m), the direction in x, y and z (`DirX`, `DirY`; the third is not kept), `OuterLeft, OuterRight`,
    `RoadLeft, RoadRight` (`Single`).
  - `LFSPTH` (older): 16 byte header (at 12 the finish line), then 40 byte nodes (the same without
    `Section`).
- `Finish`, `Splits`, and `LapCount` and `LapNodes[i]`: the nodes of a lap in driving order, from the finish
  line. A file holds other
  roads too (the pits), before or after the lap's nodes and sometimes without a gap: the lap is the
  nodes round the finish line whose last one leads straight to the first. Drag strips, skid pads and
  open configurations have none. `LapLength` is its length, `Locate(X, Y, Place)` tells where a place is
  beside it (`TLfsTrackPlace`: metres along and to the right), `LapSplits` the metres to each split,
  `SectorAt(Along)` the sector of a place, 0 without splits.
- The nodes of LFS's files lie `LfsPathAboveCar` (0.43 m, measured) above the position of a car on them.
- `MakeCircuit` makes a built-in circuit of 588 m with two splits instead of a file's, for a game that drives on it
  (`TLfsBaseGame.BuiltInCircuit`: the LFS Emulator in a test).
- `Connected(i)`: nodes `i - 1` and `i` belong to one continuous piece (same section, no gap
  longer than three average steps). `RoadEdge(i, Side)` is the edge of the road at node `i`.
  `Bounds(Rect)` is the rectangle of the nodes. The path never changes, so the pieces (`Joined`),
  the road edges (`Edges[Side]`) and the bounds are worked out once, on loading; painting it
  allocates and computes nothing.
- Open configurations have no nodes (an empty or missing file). Their roads are learned.

### Learned roads (`TLfsTrackRoads`)

While the track has no path, every sample of a moving car's trace (every `UnitsPerTrace`
metres, the same samples as the car traces) goes to `TLfsRace.TrackRoads.Add(PLID, A, B)`: the
car moved from `A` to `B`.

#### One line per road

Each road is one continuous centre line of points (metres), not one line per car or lane.

- Points are at most `RoadsPointSpacing` (3 m) apart. Longer steps are split.
- **Known road**: a position within `RoadsMergeDistance` (6 m) of a learned segment that it
  projects onto, or of a corner of a line that it is past both segments of (the outside of a
  bend). That covers both lanes and both directions of a road. Beyond the end of a line is
  not on it.
- **New road**: a car off every known road extends its own open line. It starts where the car
  left a known road (the point on that road), or where it was.
- **Joining**: a car reaching a known road ends its open line on that road (the point on the
  road), so a branch meets the road it joins.
- **Driving on from an end**: a car leaving the last point of a road that no car extends and
  that does not end on another road continues that road; it does not start a new one beside it.
- **Own track**: the last 12 m of a car's own open line do not count as known road (that is
  where it just came from).
- **Jumps**: a move longer than `RoadsMaxJump` (40 m: pits, reset, spectate) ends the car's
  line. So does `Forget(PLID)` when the car leaves (`IS_PLL`).

#### Corrected while learning

The first car's line is where that car drove, not the middle of the road. Each later sample on
a known road moves the line across toward the sample:

- Only across the road: the shift is from the closest point on the line to the sample.
- Points within `RoadsMergeDistance` along the line take part, the nearer the more (weight
  `1 - distance / RoadsMergeDistance`), so the line stays smooth.
- Each point is a running average of the samples (`Weights`, capped at `RoadsMaxWeight` = 30
  so it keeps following the traffic).

Two lanes in opposite directions end up as one line in the middle.

#### Width

The same weighted average of the squared distance of the samples across the road is the
spread of the cars on it (`Spread`). Cars spread evenly over a road of width `W` drive their
centres over `W - RoadsCarWidth`, which has a squared spread of `(W - RoadsCarWidth)^2 / 12`,
so `Width = Sqrt(12 * Spread) + RoadsCarWidth`, at least `RoadsLaneWidth` (4 m). A road where
cars keep to one lane is a lane wide; a two-lane road or a wide area is wider, changing along
the road.

#### Heights

LFS gives a track without a path no heights, so the roads learn them from the cars too:
`Add(PLID, A, B, Z)` takes the car's height `Z` (metres, `CompCar.Z`) at `B`.

- A new point gets the height of the car that learned it; the points between two samples rise
  or fall evenly from the height of the line's end.
- Each later sample on a known road moves the heights of the same points as the correction
  across (above), the same way: a running average (`HeightWeights`, capped at
  `RoadsMaxWeight`). A car more than `RoadsLevelGap` (3 m) higher or lower than a point is on
  another level (a bridge over the road, a road under it) and leaves it as it is.
- Smoothing resamples the heights and fits them as it does the points, where all heights in
  the reach are known.
- `Height(Line, Index, Z)`: the height of a point, false where it is not known yet: the roads
  of files of version 4 and older have none until cars drive
  over them again. The 3D view (`TLfsRace3D`) draws the road surface `CarGround` (0.4 m)
  below it.
- `StretchHeights(Line, First, Size, Z, Known)`: the heights of a stretch of points, for
  drawing it: the known ones, and between two of them across a gap of at most
  `RoadsHeightGap` (25 m), evenly; `Known` says which points have one. Longer stretches
  without heights are left out by the 3D view and the tilted map (`TLfsRaceMap.Tilt`) until
  cars drive there: they could be anywhere above or below, and the height of a point nearby
  (a bridge, a ramp) would stand them in the air.

#### Off the road and rarely used: revisits

LFS reports nothing about the surface a car drives on, so the roads show themselves through
traffic:

- `Visits[i]`: how often cars came back over point `i` after it was learned. A car's step from
  `A` to `B` on known roads (both samples on a road) visits the learned points along its way:
  within `RoadsMergeDistance` of the step and on a line running about the same way (either
  direction). A road joining or crossing there runs another way and is not visited by it.
- A car's continuous pass visits a point once: each car remembers the last
  `RoadsRecentPoints` (64) learned points it visited (about 50 to 100 m of road), and a point
  among them is the same pass, also when cars in a pack take turns over it. Another car, or the
  same car on a later lap (long gone from its recent points), visits it again.
- Learning a road (the step that joins it to a known road, or a lap closing onto its own start)
  visits nothing.
- **Road**: a run of points with at least `MinVisits` visits: `RoadsMinVisits` (2), and
  `RoadsBusyShare` (10%) of the busiest point (`FBusiest`). Quiet stretches of at most
  `RoadsMaxGap` (12 m) inside a road are bridged, so a road is one solid piece. A road is at
  least `RoadsMinLength` (12 m) long (`NextStretch`).
- Where one car went once (off the road, a spin, a cut) is never a road; spurs and short cuts
  that cars rarely take disappear as the main roads get busy. A road shows from its third pass
  on.
- Past sessions fade: on loading (`FadeVisits`) the visits are scaled down so the busiest point
  has `RoadsLoadedBusiest` (20). Without it the visits would add up over the sessions and a new
  road would need more passes every session (10% of hundreds). The roads stay roads (at least
  `RoadsMinVisits`), the other points stay below it (they had less than 10% of the busiest),
  and a new road needs `RoadsMinVisits` again, then 10% of the new traffic.

#### Smooth curves

A cleaned up road is smoothed, so it flows like a road and not like the wobbles of the
traffic (`Smooth`):

- Its points are spaced evenly, `RoadsSmoothSpacing` (2.5 m) apart along it.
- Each point, and the spread, becomes a local quadratic fit (Savitzky-Golay) over the points
  within `RoadsSmoothReach` (15 m) each way. A quadratic follows the arc of a bend, so wobbles
  shorter than the reach go while bends keep their radius, also when a road is cleaned up
  again every minute. Near the ends the reach shrinks to stay centred; the ends, where roads
  join, stay where they are.
- Every point of a kept road gets at least the visits a road needs, so the bridged quiet
  stretches stay part of it: a road is one solid piece.

#### Clean-up, saving and loading

- `CleanUp` splits every line into its roads, smoothed (above), and the pieces between them
  that are no road yet (where cars went off the road, rarely go, or drove only once so far).
  Those are kept as **pending** lines: not drawn, but known roads that cars keep visiting, so
  they can still become roads, also in a later session.
- `CleanUp` (final, the end of a session): all lines; the cars' lines end, and every pending
  piece ages a session (`Sessions`). One that is still no road after `RoadsPendingSessions` (5)
  sessions goes. Only a session in which cars drove on the track counts (`Driven`, set by
  `Add`): a program started and closed again, or connected while nobody drives there, ages
  nothing, and `TLfsRace` then leaves the file as it is.
- `CleanUp(StaleAfter)`: only the lines no car extends that got no point for `StaleAfter` ms;
  the others are still being learned and stay as they are. Pending pieces keep their age.
- `SaveToFile` writes all lines, roads and pending lines, with their weights, spread, visits
  and age; `LoadFromFile` reads them back and learning goes on from them. A short session
  (disconnected soon) therefore loses nothing: its first passes are saved pending and become
  roads when cars drive them again, in this session or a later one.
- `TLfsRace.RoadsFolder` (published): folder of the `<Track>.roads` files, a relative one
  from the program's folder. Empty: `.tracks` beside the program.
- The race keeps the learned roads of a track without a path:
  - every `RoadsSaveInterval` (60 s) while on the track (the first time at its first car
    update): stale lines (`RoadsStaleTime`, 5 minutes) are cleaned up and the file is saved, so
    a crash loses a minute at most;
  - when leaving: track change, `RoadsFolder` change, a disconnect, the race
    destroyed: the final clean-up, and the file is saved;
  - when the track comes up again, its file is loaded.

File format (`LFSROADS`, little endian):

| Field | Type |
|---|---|
| Magic | 8 chars `LFSROADS` |
| Version | `Integer` (4) |
| Line count | `Integer` |
| per line: point count | `Integer` (at least 2) |
| per line: Sessions | `Word` (0 = road, else the sessions it ended pending) |
| per point: X, Y, Weight, Spread | 4 x `Single` (metres, samples, square metres) |
| per point: Visits | `Word` |
| per point: Height, HeightWeight | 2 x `Single` (metres, samples; 0 samples = not known) |

Versions 1 to 3 held roads only: version 1 X, Y, Weight (loaded with `RoadsMinVisits` visits),
version 2 also Visits, version 3 also Spread. Version 4 had no heights (loaded as not known).
Version 5 (heights) cannot be read by programs built before it: rebuild every program that
shares a roads folder.

### Drawing

- `TLfsRaceMap.ShowTrack` (default true) and `TrackColor`.
- With a path: both road edges of every continuous piece, 1 px.
- Learned roads: every road filled as wide as it is (`TLfsTrackRoads.Width`, at least 1 px),
  one solid piece with smooth edges (`TLfsCanvas.DrawRoad`): the centre is a
  Catmull-Rom curve through the points (cubic Bezier segments), the width changes smoothly
  between them, and the edges are offset along mitred normals (`MiterNormals`). GDI+ and
  Direct2D fill the outline as a polygon (nonzero winding); OpenGL fills a triangle strip with
  an anti-aliased one-pixel edge.
- Lines (traces, path edges) use the same curve (`DrawPolyline`). GDI+
  (`DrawLines`, round joins) and OpenGL (one strip per anti-aliasing band, mitred) draw the
  polyline in one piece, as Direct2D does (`DrawLines`, one geometry with round joins).
- The track is part of the map's world (`TLfsRace.TrackBounds`: the path or the learned roads,
  loaded or learned as cars drive), grown about its centre by `TrackPadding` (published, 10 % of
  its width on the left and the right, of its height at the top and the bottom: `LfsGrowRect`), so
  the map fits it, not only the cars. The cars are in it with `ExtendPadding` (250 m) around them,
  and so are the application's own positions (`OnBuildWorld`: `ExtendWorldTo` for each). The world
  only grows: with the track as it is learned, with cars and positions outside it.

### Constants (`LfsTrack.pas`)

| Constant | Value | Meaning |
|---|---|---|
| `RoadsMergeDistance` | 6 m | closer to a learned road is that road |
| `RoadsPointSpacing` | 3 m | most between two learned points |
| `RoadsMaxJump` | 40 m | a longer move is not driving |
| `RoadsMaxWeight` | 30 | most samples a learned point averages |
| `RoadsMinLength` | 12 m | a shorter stretch is no road |
| `RoadsMaxGap` | 12 m | a road goes on over a shorter quiet stretch |
| `RoadsMinVisits` | 2 | revisits of a road at the least |
| `RoadsPendingSessions` | 5 | sessions a line may end without being a road |
| `RoadsBusyShare` | 10% | revisits of a road at the least, as a share of the busiest point |
| `RoadsLoadedBusiest` | 20 | visits of the busiest point after loading (past sessions fade) |
| `RoadsRecentPoints` | 64 | learned points a car remembers visiting (one pass) |
| `RoadsSmoothSpacing` | 2.5 m | between the points of a cleaned up road |
| `RoadsSmoothReach` | 15 m | quadratic fit of a cleaned up road, each way |
| `RoadsCarWidth` | 2 m | a car's width |
| `RoadsLaneWidth` | 4 m | a road is at least this wide |
| `RoadsLevelGap` | 3 m | a car higher or lower than a point is on another level |
| `RoadsStaleTime` | 5 min | a line no car extended for this long is learned |
| `RoadsSaveInterval` | 60 s | how often a race cleans up and saves |

### Lookups

Learned points are found through a grid of `RoadsMergeDistance + RoadsPointSpacing` (9 m)
cells: an open addressing hash table from cell to a linked list of the points in it. A
position within `RoadsMergeDistance` of a segment is within one cell of one of the segment's
ends, so the 3 x 3 cells around a position hold every segment it can be on. A point moved by a
correction is added to its new cell too.

## Canvases

What the race map and the window over LFS ([Drawings](running.md#drawings-lfsuidrawingpas-lfsoverlaypas)) draw on. `TLfsCanvas` is the abstract base, for any `TCustomControl`; a new backend descends from it. `BeginKept`, `EndKept` and `DrawKept` keep what stays the same as a picture (GDI+ and Direct2D): the map's ground and track (`PaintGround`), a script's drawings.

| Canvas | Draws with |
|---|---|
| `TLfsGdiPlusCanvas` | GDI+ into a DIB section, copied with `BitBlt` (about 3.5 times faster than `DrawImage`) |
| `TLfsD2DCanvas` | Direct2D and DirectWrite |
| `TLfsGLCanvas` | OpenGL 1.1 |

### Shared by all
- Shapes: `DrawLine`, `DrawEllipse` and `DrawRectangle` (with a pixel snap), `DrawPolyline`, `DrawRoad`, `FillStrip`, `FillPolygon` (not on OpenGL), `Clear`. Fills take an opacity, and `Opacity` is that of all that is drawn.
- Text is turned into UTF-16 with the process code page first, so it is the same on every backend. Literals that are not ASCII must be in that code page.
- `TLfsCanvasFontCache` keeps each backend's fonts by their attributes, not by the font handle, which Windows may reuse.
- `FrameInterval` limits repaints while panning (30 ms on Direct2D and OpenGL).

### Canvases that draw on the window
Direct2D and OpenGL draw on the window itself (`DrawsOnWindow`).

- Such a canvas is made when the map gets its first points. Until then, and always in a designer, the map paints its title and frame with GDI+.
- It is made by a one-shot timer, not inside a paint: one made during a paint lost its first frame and left the window black.
- Once made it paints everything, the title after a disconnect too: painting in the device context between its frames left the next one black.

### GDI+ (`LfsGdiP.pas`)
- Declares only the flat functions used here, with no wrapper classes. GDI+ starts and ends with the unit.
- `TLfsGPPicture` is a picture of a file as premultiplied pixels; Direct2D's canvas keeps it as a bitmap while each paint has it.
- `LfsGPColor` (a `TColor` as opaque ARGB), `LfsGPCreateFontOf`, `LfsGPCreateFont` (falls back to the generic sans serif for a font GDI+ lacks), `LfsGPCreateTextFormat`, `TLfsGPSurface`. The radar and the 3D view's labels use them too.

### Direct2D (`LfsD2D.pas`)
- A line through many points is one shape with round joints (`DrawLines`). `TargetProperties` lets a descendant have another kind of target; `Lost` tells that a new canvas is needed.
- Declares only what the canvas uses and loads `d2d1.dll` and `dwrite.dll` on first use. Where they are missing the map uses GDI+.
- `LfsD2DFactory` and `LfsDWriteFactory` are one for all canvases, on the main thread: geometries, stroke styles and texts laid out serve every canvas and outlive a lost one.
- For a script's drawings only, not in `TLfsCanvas`: `Transform`, `PushLayer` (a mask, an opacity of all as one), `FillShape` and `StrokeShape` with a `TLfsPaint` (a colour or a gradient), `DrawLaidOut` (`TLfsD2DText`: coloured runs, an outline), `DrawPicture` with a part and an opacity.
- `LfsD2DGeometry` makes a geometry of a `TLfsPath`, `LfsD2DStroke` a stroke style (dashes, ends, corners).
- `BeginKept`, `EndKept` and `DrawKept` keep what was drawn as a bitmap of the canvas.
- `TLfsD2DBitmapCanvas` draws over what is on a `TBitmap`, through a device context (`ID2D1DCRenderTarget`).
- Frames are presented at once: waiting for the display's refresh held the main thread up to 16 ms a paint.

### OpenGL (`LfsOpenGL.pas`)
- Declares the OpenGL 1.1 functions used by the canvas and the 3D view, and links `opengl32.dll` statically.
- `TLfsGLContext` is a window's context: 4x multisampled where it can, with a depth buffer of `DepthBits`. `MakeCurrent` switches only when needed, so several windows take turns.
- The unit masks floating point exceptions (x87, and SSE on Win64), as drivers raise them in their own code.
- Lines and ellipses are smoothed with a one pixel alpha ramp along their edges, whatever the driver does.
- `TLfsGLFont` keeps smoothed glyphs in textures: characters 32 to 255 in one atlas, others on first use. With `PixelSnap` a text sits on whole pixels (still labels), without it at its exact place (moving ones).

## Radar (LfsRadar)

`TLfsRadar` shows the viewed car in the middle, front at the top, and the cars around it up to `RadarReach` (20 m). `Style` tells how:

| `Style` | What it shows |
|---|---|
| `rsPlaces` (default) | A round face with rings at 5, 10 and 15 m, each car on it at its place and turned as it is, all to scale. The rim is lit in the directions that have a car |
| `rsBands` | The car in a ring of eight sectors, each of three bands: one lit for a car beyond 12 m, two within 12 m, three within 6 m |

- The colour goes by the distance too, between the middles of the cars: `FarColor`, `MiddleColor` within 12 m, `NearColor` within 6 m.
- Set `Race` and it updates itself. Without one, set `Distances` (metres, `RadarNoCar` for none) or `Directions`, for `rsPlaces` also `Cars` (`TLfsRaceNearCars`).
- In the IDE it shows three cars as a sample, whatever its `Race`.
- A car in none of the eight directions, as on another part of the track, is on the face of `rsPlaces` without its rim lit.
- Sizes: `CarLength`, `Gap` and `ZoneSize` (the ring) make the radius in both styles, `CarWidth` is the car's in proportion to its length, `SectorGap` (degrees) is between two sectors. With `AutoFit` the drawing scales with the control, these giving the proportions of a 120 x 120 radar.
- `CarColor` is the viewed car's. `ZoneColor` is the ring without cars; the face and the lines of `rsPlaces` are made of it, so a dark `Color` needs a dark `ZoneColor`.
- `Color` is the ground (`clWindow` as it is made). `BorderStyle` and `Ctl3D` are `TLfsPanel`'s: `bsNone` as it is made; the drawing is centred inside the border.
- `TLfsRadarPen` paints it: polygons from the points of half a shape, mirrored, moved, turned and scaled.

## 3D view (LfsRace3D)

`TLfsRace3D` shows a race in 3D and updates itself (`Race`). Several views of one race show it from several cameras, each with its own device or context.

### Camera
| `Camera` | Where it is |
|---|---|
| `rcChase` | Behind and above the followed car |
| `rcHelicopter` | High above it, north up |
| `rcTrackside` | A TV camera beside the track ahead of the car, zooming to keep it the same size; moves on once the car is 110 m away |
| `rcOrbit` | Above the middle of the whole track |

- A left drag turns the camera round what it looks at (not the TV camera), the wheel zooms, a double click returns to its place (`ResetCamera`).
- `FollowPLID` picks the car: 0 (default) the one viewed in LFS, else the first. `OnCarClick` and `CarAt(X, Y)` find a car within 24 pixels.
- From above the cars are drawn larger the farther the camera is.
- `FrameRate` (default 60) draws in step with the screen (`TLfsFrameTimer`) and moves the cars between LFS's packets by their speed, direction and turn rate, at most 0.3 s on from when each came (`TLfsDriver.InfoTime`). 0 draws only with each update.
- A new position comes a little early or late: the car goes on from where it was drawn and gets to it in some 0.1 s (`CatchUp`), or at once when it is over 10 m off (a reset, the pits).

### The track
- **With a path**: asphalt between the road's edges, grass verges, red and white kerbs in bends tighter than 140 m, a white line elsewhere, and trees outside the outer limits (the same every time).
- **Without one**: the learned roads, as wide and as high as cars drive on them. Stretches without heights are left out. No trees.
- **The terrain** (`TLfsRace3DTerrain`) is a grid of up to 180 points each way that follows the track's heights 0.35 m under it, so it never shows through, and eases down to a plain that fades into the haze. Where several heights fall on a point the lowest counts (the road under a bridge). While roads are learned it is made again every 15 s, or with the next roads once a car is under it.
- **Learned roads** are built again every 3 s, the views in turns. The terrain takes some 75 ms: a thread makes it (`TLfsRace3DTerrainBuild`) while the view goes on with the one before. Its mesh is in 16 pieces, and the engine gets one a frame (`Prepare`).

### The cars
- Every car is one dummy car (`LfsBuildDummyCar`), the tilted race map's `csPoint`: a ball 1.8 m across in the player's colour, with a black line to where the car heads (`LfsHeadingTip`, the map's too), a small white ball at its end. LFS's car models and skins are not read.
- The nose follows the slope. The car leans out of a corner by speed times turn rate (0.01 radians per m/s², at most 0.12). That is body roll: LFS sends no banking.
- The shadow lies on the ground, drawn 0.3 m nearer the camera so that a road slightly above it does not hide it.

### Appearance
`SkyColor`, `HazeColor` (the horizon and what the distance fades into), `GroundColor`, `RoadColor`, `VergeColor`, `LineColor`, `ShowNames`, `ShowTitle`, `Font`, `BorderStyle`; `Color` is the ground while there is no picture. The grass's texture holds only fine grain, as larger patches would repeat; its light and dark patches come from a noise over the world, in the vertex colours.

### Engines
`Engine` is `reDirect3D` (default) or `reOpenGL`; changing it makes the window again. Where an engine cannot draw, the view says so.

The view decides what is drawn. An engine, a `TLfsRace3DRenderer`, only carries the states and draws, so both give the same picture:

| Method | Does |
|---|---|
| `BeginFrame`, `EndFrame`, `SetCamera`, `SetWorld` | The frame and the transforms |
| `SetFog`, `SetFogOn`, `SetDepth`, `SetBlend` | The states |
| `SetSurface`, `SetPaint` | `sfWorld` lit with vertex colours, `sfUnlit`, `sfPaint` shiny |
| `NewImage`, `UseImage` | Textures, from ARGB pixel levels |
| `Prepare`, `DrawMesh` | A mesh; one of 300 vertices or more gets a buffer of the engine, before it is drawn or on its first draw |
| `BeginOverlay`, `DrawScreenQuad`, `EndOverlay` | Labels, in pixels |

- **Direct3D 9** (`LfsRace3DD3D`, `LfsD3D9`): windowed, presents at once, keeps Delphi's floating point precision (`D3DCREATE_FPU_PRESERVE`), 24 bit depth and 4x multisampling where there are. Buffers and textures are managed, so a lost device needs nothing made again. No D3DX.
- **OpenGL** (`LfsRace3DGL`): the fixed functions of 1.1, large meshes as display lists. Several views take turns with their contexts.
- **Maths** (`LfsMath3D`): vectors, 4 x 4 matrices of row vectors and ARGB colours, for both engines. Right-handed: X east, Y north, Z up. `LfsMatPerspective` builds either engine's depth range (`TLfsClipDepth`).
