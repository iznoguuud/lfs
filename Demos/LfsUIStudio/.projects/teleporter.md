# The Teleporter project

A menu of places on the track: a click puts your car there. Some places of Blackwood and Westhill come with it; the host and admins add others by driving there.

It is converted from the *Teleporter* module of [GIS Hub](https://gitlab.com/godot-insim/gis-hub), as an example for [FromGodot.md](../FromGodot.md), the guide to such conversions.

## Running
- LfsUI Studio: open `teleporter.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\teleporter.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: for your own car, in single player or on a server you host.
- **In host mode**, on the LFS that hosts the server: for every player, each with a menu of their own.

LFS moves cars in single player and for the host, so as a guest on another server it can do nothing.

The distance to other cars and the repair are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## The rules
- **Only while driving**: not from the garage or as a spectator.
- **Not onto another car**: a place with a car within 6 metres is not free; the menu stays open to try again.
- **The damage stays**, unless the setting *Repair the car* is on.
- **Places belong to a track** in all its configurations: one added at BL1 is there at BL2R too.
- **Drive off the grid first**: LFS gives a car moved on the grid a drive-through and a stop-go.

| Command | Does |
|---|---|
| `/i teleport` | the menu |
| `/i teleport add <name>` | adds the place where your car is now, facing as it does; one of that name is replaced. For the host and admins |
| `/i teleport remove <name>` | takes an added place away. For the host and admins |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Teleport | menu | `/i teleport` | eight places, ▲ and ▼ to scroll when there are more, *Cancel* |

## Data
`places.json` in `teleporter.data\<server>` beside the project: the places added, by the first two letters of the track.

## The script
- **Places**: `PLACES`, those that come with it; `places` (with those added), `loadPlaces`, `changePlaces`.
- **Cars**: `carOf` (a connection's car that is driving), `isTaken`, `teleport` (`moveCar`).
- **The menu**: `fillMenu`, `openMenu`, `placeClick`, `upClick`, `downClick`.
- **Commands**: `addPlace`, `removePlace`, `onCommand`.

## Changed from the module
| In GIS Hub | Here |
|---|---|
| Three places at a time | Eight |
| Places written into a text file for each track | Added in the game with a command; those of the two files are in the script |
| The menu's place set on the module's page | Moved in LfsUI Studio's designer |
| Nothing looks for other cars | A place with a car on it is not free |
| The height of a place given | The highest ground there: a place under a bridge would be on it |
| Texts in French too | English |

## Test
The test (46 checks) opens the menu, goes to a place, meets a car that is in the way, tries it from the garage, adds, replaces and removes places, scrolls, changes the track, looks at what is kept in the next run, and plays a guest and an admin in host mode.

## Licence
The script follows the module, and its places are the module's. GIS Hub's licence:

> MIT License
>
> Copyright (c) 2025 Cyril Bissey
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
