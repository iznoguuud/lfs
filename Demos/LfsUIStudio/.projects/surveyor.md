# The Surveyor project

Measures places on a track from the car: drive there, press *Mark*, and the place is kept with its name, kind, direction and radius. The export is a ready `TRACKS` constant to paste into another project's script, for its cameras, stations, stops or gates.

## Running
- LfsUI Studio: open `surveyor.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\surveyor.lfsproj`, then *Run in LFS*.

It needs no host.

## Marking
1. Click the kind on the HUD and type what you are about to mark: one word, as it will be a field of the export (`cameras`, `stations`).
2. Drive to a place and press *Mark*. It is named after its kind and a number; *Mark as...* asks for a name first. Marking works at speed: the place is where the car was at its last update, at most 50 ms before the click came in.
3. *Places* lists them: click a name to change it, `-` and `+` change the radius by 5 m, *Here* moves a place to the car, `x` removes it (both ask for a second click).

| Command | Does |
|---|---|
| `/i mark` | marks a place of the kind chosen |
| `/i mark cameras Main street` | marks one of a kind, with a name |
| `/i mark undo` | takes the last mark back |
| `/i places` | the list |
| `/i places export` | exports |

A place belongs to all configurations of its track (`BL` for `BL1` and `BL2R`).

## The export
*Export* writes the places of every track into `surveyor.data\<server>`, twice:
- `tracks_source.json`: JavaScript to paste into a script. (Its name ends in `.json` as a script can save no other files.)
- `tracks.json`: the same as JSON, for a program.

```js
const TRACKS = {
  BL: {
    cameras: [
      { name: "Main street", x: 100.3, y: -50.5, heading: 90, radius: 20 },
    ],
  },
};
```

`x` and `y` are metres, `heading` is where the car pointed in degrees (0 north, anticlockwise), `radius` metres. In a script, `TRACKS[trackName().slice(0, 2)]` gives a track's places. A script that reads other fields, or places as arrays, needs them renamed: `FIELDS` at the top of `surveyor`'s script sets which fields are written and in what order.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| SurveyHud | overlay | at start | the nearest place within 500 m and the side it is on, the car's `x`, `y` and heading; *Mark*, *Mark as...*, the kind, *Places* |
| Places | menu | `/i places`, the HUD's button | the track's places, to edit and export |

## Data
In `surveyor.data\<server>` beside the project: `data.db` with `places`, `settings.json` with the kind chosen, and the two exports.

## The script
- **Places**: `mark`, `undo`, `nearestPlace`.
- **Export**: `exportedTracks`, `tracksSource`.
- **Screens** and **Events**.

## Test
The test (26 checks) marks places by command and button, edits, moves and removes them, compares both exports with what they must be, and starts again on the saved data.