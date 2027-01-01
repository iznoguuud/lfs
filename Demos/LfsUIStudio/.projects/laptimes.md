# The Lap times project

`laptimes.lfsproj` is a lap times league kept in a database: every lap driven is stored with its driver, track, car, splits and whether it was clean, and the records, personal bests and boards come from it. It shows what a script does with `dbQuery` and `dbExec`.

## Running
- In LfsUI Studio: open it and choose Run > Run in LFS.
- With [LfsUI Runner](../LfsUIRunner.md): `LfsUIRunner.exe laptimes.lfsproj`.

Its commands (`/i laps`, `/i mylaps`) are the script's, so they work while the script runs.

## Laps and records
- **Clean laps**: only clean laps count for the records. A lap is not clean when it is an out lap (the first of a race, after the pits or after joining), or when the car stopped in the pits, was reset or broke a hotlap rule (off the track, a wall, out of bounds, pit speeding). Every lap is kept anyway, with the reason it is not clean, but for one LFS gives no time, the first of a qualifying. A race start or restart drops the lap in progress.
- **Messages**: a new record for a car on a track is announced, a personal best told to its driver. They show on this computer's screen only, the records of other computers' drivers too; in LfsUI Runner's host mode on every player's.

- **Splits**: at each split and at the line a second line under the HUD shows how far you are ahead (green) or behind (red) of your best lap in this car here, and of the record when it is somebody else's: `split 2 57.310 | your best -0.240 | record +0.512`. With [LFS World](#lfs-world) the world record is there too: `world +1.204`. It stays for `SPLIT_TIME` seconds (6), which *Settings* in LfsUI Runner changes; 0 turns it off. There is none without a best lap or without its splits.
- **A driver** is their LFS user name. With another player name their laps go on, shown under the name they drove with last; who takes the name of a fast driver gets none of their laps.
- **Where LFS does not tell the user name** the player name stands for it:
  - in single player the program remembers your user name from the last time online, so your laps are the same there;
  - laps from before the user names were kept count for the one user who drove with that player name; when there is none, or several, for a driver of their own;
  - AI drivers and, without host mode, the drivers of other computers are always drivers of their own, whatever their names.
- **Languages**: in host mode each player reads the screens and messages in the language of their LFS: English, Dutch, French, German, Greek, Norwegian, Spanish or Turkish. Without host mode LFS does not tell it, and the setting `LANGUAGE` counts; the news for other projects is written in it too. The French, Dutch and Norwegian texts have not been read by native speakers yet: corrections are welcome.
- **Mods** have their names when [mods](mods.md) runs too, else their codes (`C52608`). Long names are cut in the tables.

## LFS World
[LFS World](https://www.lfsworld.net) has the world records of every car on every track, and each player's statistics. Two settings show them here:

1. Log in at lfsworld.net, and make an Ident-Key in *My LFSW Settings*, *Pubstat access*.
2. In *Settings* of LfsUI Runner tick *May reach www.lfsworld.net on the web*, and enter the key.

- **At the splits** the gap to the world record, on the Board the record of your car, with who drove it. `/i world` shows your own statistics there: distance, laps, wins, places, races, qualifyings, poles.
- **What is sent** is the key, the track and the car, and for the statistics the LFS user name of who typed `/i world`.
- **It is asked seldom**: LFS World takes one request in five seconds, so the first record of a car comes some seconds after its first split. A record is kept in the database and asked for again after a day, statistics after ten minutes.
- **When something is missing** the menu of `/i world` tells which setting: the address to tick, or the key.
- **There is none** for mods and open configurations. When LFS World does not answer, or not with a record (a wrong key), the log tells why and it is left alone for ten minutes. The key is in no log.

## With other projects
A project that runs at once can ask for a player's lap times, as [admin](admin.md) does for its entry by lap time:

- `lapTimes` is shared as long as this one runs;
- `lapRecords` is shared too: `{ track, laps: { XFG: 92340 } }`, the best lap of each car on the track in ms, anew with another track and with each record;
- the message `bestLapsWanted` with `{ ucid }`, or `{ user }` for somebody who may not be here, is answered with `bestLaps`: `{ ucid, user, laps: [{ car, track, ms }] }`, the player's best clean lap in each car on each track. It comes after each better lap of theirs too, and when laps under their player name become theirs;
- a new record is told as the message `news`, `{ kind: "record", text }`, which [discord](discord.md) writes to a channel, unless the setting `TELL_NEWS` is off.

The lap times go by the LFS user name, as everything here. From [mods](mods.md) it takes the names of mods (`carNames`), and asks it for those of the laps kept (`carNamesWanted`).

## Coming from LFSLapper
*File > Import from LFSLapper* of LfsUI Runner [takes the lap records over](../LfsUIRunner.md#import-from-lfslapper), with the server's settings. Without it: LFSLapper keeps them in `GripPB.dbs`, in the folder `Databases` of its configuration. To go on with them:

1. End LFSLapper, or let nobody drive: then the file is whole.
2. Copy `GripPB.dbs` into `laptimes.data\<server>` beside the project, the folder of your server ([Several servers](../LfsUIRunner.md#several-servers)). Start the project once to have the folder made, or make it.
3. Start the project, or *Reload* it. The log says `LFSLapper: 1520 laps taken over from GripPB.dbs`.

- **What comes over**: each driver's best laps in each car on each track, up to ten, with their splits, dates, the player name and the LFS user name. LFSLapper keeps no others, so the numbers of laps begin anew.
- **Each start** the file is read again, as long as it is there. A lap that is there is not taken twice, so you can let both programs run for a while and copy a newer file.
- **Delete the file** from the folder once you use LFSLapper no more; the laps stay. While it is there, a lap you delete from the database comes back at the next start. LFSLapper's file is only read.
- **Not taken over**: drift scores and the values LFSLapper's scripts stored.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| LapsHud | overlay, shown at start | `/i lapshud` | your car and track, your last lap (and why it did not count), your best and the record; Board and My laps buttons |
| SplitHud | overlay | a split, the line | for some seconds the gap to your best lap, to the record and to the world record |
| World | menu | `/i world` | your statistics on LFS World, the world record of your car here and your best lap's gap to it |
| Board | menu | `/i laps` | the best clean lap of each driver in your car on this track, with the gaps, your row marked and where you stand; *All cars* shows the best of each driver and car |
| MyLaps | menu | `/i mylaps` | your 10 latest laps here with their sectors, each marked PB, clean, or why not; your laps, clean laps and time driven |

## The database
The laps are in `laptimes.data\<server>\data.db` beside the project, the table `laps`:

| Column | Holds |
|---|---|
| `driver`, `track`, `car` | the player name as LFS shows it, the track's short name, the car's code |
| `user` | the LFS user name; empty where LFS does not tell it (other computers' drivers without host mode, AI drivers, laps from before it was kept) |
| `who` | the driver it counts for: the LFS user name in small letters, else `?` and the player name |
| `other` | 1: driven by an AI driver, or on another computer whose user LFS did not tell |
| `ms` | the lap time in ms |
| `split1`, `split2`, `split3` | the splits in ms from the lap's start (NULL for none) |
| `clean`, `note` | 1 when it counts for the records; else 0 and why, in English |
| `at` | when, local time |

The table `world` has LFS World's records: `track`, `car`, `driver`, `ms` (NULL for none), the splits, and `asked`, when it was asked for them (ms since 1970).

Any SQLite tool opens the file, between runs or while it runs. For example, each driver's number of laps on a track:
```sql
SELECT who, count(*) FROM laps WHERE track = 'BL1' GROUP BY who ORDER BY 2 DESC;
```

## The script
- **Texts**: `TEXTS`, each with its languages, the reasons a lap does not count among them. For another one add its code (`fr`, `it`...) to each text and to the setting's list.
- **LFS World**: `askWorld`, `sendNext` and `onWebAnswer` send one request after the other; `worldRecord` and `worldStats` keep the answers.
- **Settings** at the top: how long a split's gap is shown, the table sizes, the reasons for a hotlap violation, the colours.
- **LFSLapper's records**: `takeLapperLaps`, with `dbQueryFile`.
- **The database**: the table and its indexes, and the queries in `SQL`, each text always the same, so the database keeps it prepared.
- **Who a lap counts for**: `driverKey` and `playerKey` of the program; `onPlayerKnown` moves the laps of a player name to its user, `SQL.settle` gives laps an older version kept their driver, at each start.
- **Names of mods**: `carName`, `askNames`.
- **The cars**: `carOf` follows each car's splits and whether its lap is still clean (`spoil`).
- **Laps**: `onLap` runs `announce` (record or personal best) and then `saveLap`; before them, and at each split, `showSplit` shows the gaps and takes them off with `setTimeout`.
- **Rankings**: `ranking(car)` is one query per car, kept until the track changes (`onTrack`), and shared by every connection. `saveLap` puts each clean lap into it (`rankLap`) and a driver's new name (`renameIn`), so no lap asks the table again. What somebody changes in the database by hand meanwhile shows after a reload.
- **What each connection sees**: `refreshLap` after each lap brings up to date what it changes: all of the driver's own, the HUDs of those in the same car at a record, the open Boards it is on. `refreshAll` for all else, such as a new name; `showHud`, and `fillBoard` / `fillMyLaps` when a menu opens and while it is open.

- **Other projects**: `tellBestLaps`.

A lap costs one insert, whatever the number of drivers and of the laps kept; a best one a query for its driver's best laps too.

## Test
The test (290 checks) drives three cars on BL1: laps with splits, one off the track, a new record, the Board and My laps, the laps kept for a second run, a race restarted, the gaps at the splits, another player name and that of somebody else, single player before and after a server, an AI driver and another computer's driver with one's own name, the names of mods, another track, LFS World's records and statistics, its errors, its pauses and the settings it lacks, what another project is told, the rankings after 240 laps by chance against those of the table, LFSLapper's records taken over, everything shown in each language, and the databases of two older versions.
