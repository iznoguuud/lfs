# The Setups project

Compares two setups you have saved in LFS and shows only what differs: springs, dampers, wings, gears, tyres. And when a guest of the server you host sends their setup, it tells which of yours it is, or which one it is like.

## Running
- LfsUI Studio: open `setups.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\setups.lfsproj`, then *Run in LFS*.

It needs no host, and is for one driver, at this computer. It reads the setups in LFS's `data\setups` and changes none.

`/i setups` opens the menu: with the setups of the car you drive, of all cars when you drive none.

## How it works
- **Click two setups**: the first is green, the second yellow, here and in the comparison. A second click takes one back.
- **Only what differs** is shown at first, *All values* shows all 61. Two numbers, `150 / 160`, are the left and the right wheel.
- **A setup's car** is the one its name begins with, as LFS saves them: `XFG_fast`.
- **A setup a player sends** reaches only the LFS that hosts, from guests who have switched on *SS* beside the host in LFS's list of connections: then at each start from the garage. It comes without its name. The project compares its values with every setup of that car: `Bob: XFG_fast` when all are the same, `Bob: like XFG_fast, 3 values differ` for the nearest one, *a setup you have not saved* when more than 10 values differ.

| Setting | Does |
|---|---|
| Tell which saved setup a player's is, when they send it | that message |
| Values that may differ for "like" a saved one | 10; 0 tells only of the same ones |

*Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Setups | menu | `/i setups` | ten setups a page, the last saved first; *All cars* or *Only XFG* |
| Compare | menu | the second setup clicked | the values of the two side by side, 14 a page; *All values* or *Differences*, *Swap* |

It keeps no data.

## The script
- **What a setup has**: `VALUES`, each value's name and how it reads: a new one is a line there. `textsOf` has all of a setup, `countOther` how many differ in two.
- **The files**: `isOf` (those of a car), `textsOfFile` (`loadSetup`, once until LFS writes the file again).
- **Screens**: `fillFiles`, `fillValues`, `setArrows`.
- **A setup a player sends**: `onSetup`, which finds the nearest one.
- **Buttons** and **Events**.

## Test
The test (31 checks) saves setups made from one of LFS's own with some bytes changed, compares them in both menus, scrolls, swaps, meets one that cannot be read and two that are the same, and sends setups: a saved one, one nearly so, one that is not, and one saved again meanwhile.
