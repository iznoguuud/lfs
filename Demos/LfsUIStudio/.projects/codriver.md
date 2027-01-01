# The Codriver project

A co-driver: record a drive once and it makes pace notes from its corners, then shows the next two, with the metres to them, whenever you drive the stage again, and a voice reads each in time for its corner. The notes can be edited, moved, added and removed in the game.

## Running
- LfsUI Studio: open `codriver.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\codriver.lfsproj`, then *Run in LFS*.

It needs no host. It follows this computer's driver only.

## Using it
1. Press *Record* on the HUD (or `/i notes rec`) and drive the stage, not too fast: the notes come from the line you drive, so keep to the road.
2. Press *Stop* (or `/i notes stop My stage`). The stage is saved with its notes.
3. Drive it. The nearest note is the large one; it turns yellow three seconds before its corner. The voice reads it once, five seconds before it. Off the drive by more than 30 m the notes pause until you are back.

A drive that ends within 30 m of its start is a loop: after its last note comes the first one.

## The notes
`Left 3 long tightens` is a side, a grade and what is special:

| Grade | Smallest radius |
|---|---|
| hairpin | up to 14 m |
| 1, 2, 3 | up to 24, 38, 58 m |
| 4, 5, 6 | up to 85, 120, 160 m |

- **long**: the corner turns 100 degrees or more.
- **tightens**, **opens**: at least 60% of the turn is in its second half, or in its first (corners of 40 m or more).
- A curve wider than 160 m, or turning less than 12 degrees, gets no note.
- LFS tells a script no heights: jumps and crests are yours to add.

The voice reads the notes as they are written, yours too.

| Setting | At first | Does |
|---|---|---|
| `VOICE_VOLUME` | 100 | How loud the voice is, in %; 0: it is silent |
| `VOICE_LANGUAGE` | en | The language it reads in, for notes of your own: `de`, `el`... Windows needs a voice for it |
| `VOICE_TIME` | 5 | Seconds before a corner at which its note is read, 2 to 15 |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)). The voice is one of Windows'; the voices Windows has are in its settings, *Time & language*, *Speech*.

In the *Notes* menu click a note to type another text, `-` and `+` move it 10 m, `x` removes it, *Add here...* adds one at your place on the stage. *Make again* replaces all of them by new ones from the drive.

| Command | Does |
|---|---|
| `/i notes` | the notes of the stage |
| `/i notes rec`, `/i notes stop [name]` | records a drive and saves it |
| `/i stages` | the stages of this track |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Codriver | overlay | at start | the next two notes; *Record* / *Stop* and *Stages* |
| Stages | menu | `/i stages`, the HUD's button | the track's stages; a click chooses the one to follow. *Rename...*, *Delete* |
| Notes | menu | *Notes*, `/i notes` | the stage's notes, to edit |

## Data
`codriver.data\<server>\data.db` beside the project: `stages` (the drive's path as JSON, its length, whether it is a loop) and `notes` (metres from the start, text). Stages are kept for a track's first two letters, as its configurations share places.

## The script
- **Driven paths**: `extendPath`, `locate`, `pathValue`.
- **Corners of a path**: `findCorners`, from the curve measured along the path.
- **Making the notes**: `noteText`, `makeNotes`. The grades and limits are the settings at the top.
- **Recording a drive**: `startRecording`, `stopRecording`.
- **Stages**: `loadStages`, `follow` (where the car is on the stage), `nextNotes`.
- **The voice**: `readNotes`.
- **Screens** and **Events**.

## Test
The test (39 checks) records a lap of a test circuit of two straights and two half turns, checks when each note is read, the notes made and their distances at places around it, off the stage and past the loop's end, edits them, and starts again on the saved stage.