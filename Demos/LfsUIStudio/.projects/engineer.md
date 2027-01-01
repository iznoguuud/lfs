# The Engineer project
Tells what a setup amounts to on its car: how fast each end swings on its springs, how it is damped, which end takes the roll, downforce, top speed. Change something in the garage, export the car again, and a message tells you there what it did: *83 kg less downforce, top speed 25 km/h higher*. Two exports are shown side by side.

## Running
- LfsUI Studio: open `engineer.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\engineer.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver, at this computer.

1. In LFS's garage set *Driver* and *Fuel*, at the left, to **In**: without them the car is lighter than it ever drives. A message tells when one is missing.
2. Press **O**. LFS says *Car info output to RAF folder*, and the project keeps the export and tells its first figures.
3. Change the setup and press O again: it tells what changed since the export before of the same car.

`/i engineer` opens the menu with all exports, on the track: LFS shows no buttons in the garage.

## The figures
Two numbers are the front and the rear.

| Line | Is |
|---|---|
| Weight, on the front | The car as exported, with its driver and fuel |
| Power, kW for each tonne | Its peak power by its weight |
| Centre of mass | Above the ground |
| Ride frequency | How often a second the car swings on its springs and tyres. Higher is stiffer for its weight, so that a light car and a heavy one can be compared |
| Bump, rebound damping | In % of critical, at which a wheel no longer swings |
| Travel left | What the suspension has left before it is at its end, standing |
| Roll stiffness | Of springs, bars and tyres together: how much it takes to lean the car by a degree |
| Roll on the front | The front's part of it |
| Balance: roll less weight | The front's part of the roll less its part of the weight. **Higher: it pushes more** (understeer). **Lower: the rear slides sooner** |
| Downforce, on the front | At the speed of the setting, all wings and the floor together |
| Drag | At the same speed |
| Top speed by the power | Where the drag takes all the power that reaches the road, as LFS tells it in the garage. The car gets there only with a gear for it |
| Gears at peak power | The speed in each gear at the rpm of the peak power, not at the limit |

- **Compare, do not judge**: a figure says little by itself. LFS's own setups have a balance of about +5 to +10 %. What it does when you change something is what counts.
- **The balance knows springs, bars and tyres' stiffness only**, not how much a tyre grips, the differential or the ride height. Tyres of another kind are told of as a change, but no figure follows them.
- **An export is a car standing in the garage**: nothing here follows wear, heat or damage.

| Setting | At first | Does |
|---|---|---|
| `AERO_SPEED` | 150 | The speed the downforce and the drag are told for, in km/h |
| `TELL` | on | Tells of a new export in a message |
| `KEEP` | 30 | Exports kept. The oldest without a name go first |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)). Speeds are in km/h or mph, as you choose with `/i run units`.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Exports | menu | `/i engineer` | The exports, the newest first. A click chooses one, a second one opens both; *Show* the one chosen, *Last two* the newest beside the one before of the same car. *Name* and *Delete* are for the one chosen |
| Sheet | menu | two chosen, *Show*, *Last two* | The figures of one or two, the older at the left, what differs in colour, and in words the three changes that count most |

LFS has one file for each car, `XRG_info.bin` in `data\raf`, and writes over it. The project reads it and changes nothing there; each export is kept in its own data, `exports.json` in `engineer.data\<server>` beside the project. A mod has its code in the place of a name.

## The script
- **What a car amounts to**: `axleOf` (springs, damping and roll of an axle, or of a motorbike's one wheel), `figuresOf`.
- **How it reads**: `FIGURES`, each line of the sheet: a new one is a line there. `changesOf`, what differs, the most telling first.
- **The exports**: `lookForExports` (`lfsFiles` every 2 s, `loadCarInfo` for a file written since), `keepExport`, `announce`.
- **Screens**: `fillList`, `fillSheet`.
- **Buttons** and **Events**.

## Test
The test (71 checks) has LFS write cars with `carInfoFile`: one, a stiffer one, other tyres, one with wings, one without its driver, a motorbike with two wheels. It compares the figures with those worked out apart from the script, looks at both menus, names and deletes, meets a broken file, and starts anew with other settings and more exports than are kept.
