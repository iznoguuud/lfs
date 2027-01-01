# The Hot Potato project

A party game for cars. One car carries a ticking bomb and hands it on by staying close to another car. Whoever has it when the fuse runs out loses a life, and the last car with lives wins.

## Running

- **LfsUI Studio**: open `hotpotato.lfsproj` and choose Run > Run in LFS.
- **LfsUI Runner**: `LfsUIRunner.exe .projects\hotpotato.lfsproj`, then *Run in LFS*.
- **Track**: any, open configurations too.
- **Single player**: add some AI drivers and start a race with many laps. They race as ever and neither chase nor flee, but the bomb passes between them as they meet.
- **Host mode**: made for it too. Every player gets the HUD, the alert and the menu; only the host or an admin changes the rules. Without host mode only this computer sees the screens, but every car in the race plays.

It sends no commands to the server: who is out may drive on.

Its times and distances are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Rules

| Rule | Effect |
|---|---|
| Start | 15 s after two cars drive (20 km/h or more), a game begins with every car that drove in the last 30 s. Later ones wait for the next |
| Bomb | Goes to a random player, never to the one it last went off with. Its fuse takes 30 to 60 s (20 to 40 or 60 to 90 by the menu) |
| Passing | 1.5 s within 12 m of a car ahead or beside, measured between the cars' middles. A car behind does not get it |
| No return | It cannot go straight back for 5 s |
| Last chance | The first pass with less than 5 s left puts the fuse back to 5 s, once for each bomb |
| Contact | At 4 m/s or more it burns 5 s of the fuse, unless the other car drove into the carrier (the carrier had less than 30% of the closing speed) |
| Explosion | The carrier loses one of 3 lives (1 to 5 by the menu); with none left it is out. The next bomb comes 5 s later |
| Leaving | Who leaves the race is out. Going to the garage keeps the place, and the bomb |
| End | The last one in wins. The next game follows after 10 s and a new countdown |

A race start, the end of a race and *New game* drop the game in progress. If too few are left before a bomb has gone off, nobody wins. The clock stands while LFS sends no car positions.

## Screens

| Screen | Kind | Opens | Shows |
|---|---|---|---|
| PotatoHud | overlay | at start | Who has the bomb, its fuse, how many are left. Below: your lives and where the bomb is, or, when you have it, the nearest car that can take it and how far the pass is |
| Alert | overlay | by itself | `BOMB` with the seconds, for the carrier alone, and `BOOM!` when it went off |
| Potato | menu | `/i potato` or *Potato* on the HUD | The players with their lives, passes and games won; on or off, the lives, the fuse, *New game* |

## Data

`saveData` files in `hotpotato.data\<server>`, beside the project:

- `settings.json`: on or off, the lives, which fuse.
- `winners.json`: games won, by the LFS user name in small letters, else `?` and the player name (AI drivers, and without host mode other computers' drivers). Wins of a player name go to the first user who comes with it, those an older version kept in `wins.json` too.

## The script

- **Settings**: every number of the rules above.
- **Saved data**: `readSaved`, `save`.
- **Whose wins they are**: `driverKey` and `playerKey` of the program; `onPlayerKnown` moves what a player name has to its user.
- **State**: the cars by plid, the players of the game, the bomb, and the phase with the time it still takes.
- **Places**: `placeFrom` gives the distance to a car and how far ahead it is; `takers` those who can get the bomb.
- **The game**: `startGame`, `dropBomb`, `tryPass`, `passBomb`, `explode`, `leaveGame`, `endGame`. `advance` moves the clock on, from the carrier's updates and each second.
- **Screens**: `bombText`, `standText`, `alertText`, `refreshList`.
- **The menu**: `openPotato` and the buttons, `checkRights` for the host's alone.
- **Events**: `onCarUpdate` keeps the places, `onContact` burns the fuse, `onTimer` begins the countdown and refreshes the screens.

## Test

`LfsUIRunnerCon.exe .projects\hotpotato.lfsproj test=1`: 77 checks. The pass, its no return and last chance, contacts and their blame, a pause, explosions, a game to its winner, leaving, the settings and wins kept, host mode with a guest and a spectator, a game among AI drivers, cars that leave at the wrong moment, a reload, another player name in a game, and the wins of an older version.

The test runs in the LFS Emulator. Whether 12 m and 1.5 s suit real traffic is for LFS to show: `PASS_DISTANCE` and `PASS_TIME` at the top of the script change them.
