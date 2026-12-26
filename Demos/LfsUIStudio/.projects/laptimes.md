# The Lap times project

`laptimes.lfsproj` is a lap times league kept in a database: every lap driven is stored with its driver, track, car, splits and whether it was clean, and the records, personal bests and boards come from it. It shows what a script does with `dbQuery` and `dbExec`.

## Running
- In LfsUI Studio: open it and choose Run > Run in LFS.
- With [LfsUI Runner](../LfsUIRunner.md): `LfsUIRunner.exe laptimes.lfsproj`.

Its commands (`/i laps`, `/i mylaps`) are the script's, so they work while the script runs.

## Laps and records
- **Clean laps**: only clean laps count for the records. A lap is not clean when it is an out lap (the first of a race, after the pits or after joining), or when the car stopped in the pits, was reset or broke a hotlap rule (off the track, a wall, out of bounds, pit speeding). Every lap is kept anyway, with the reason it is not clean. A race start or restart drops the lap in progress.
- **Messages**: a new record for a car on a track is announced, a personal best told to its driver. They show on this computer's screen only, the records of other computers' drivers too; in LfsUI Runner's host mode on every player's.

- **Splits**: at each split and at the line a second line under the HUD shows how far you are ahead (green) or behind (red) of your best lap in this car here, and of the record when it is somebody else's: `split 2 57.310 | your best -0.240 | record +0.512`. It stays for `SPLIT_TIME` seconds (6), which *Settings* in LfsUI Runner changes; 0 turns it off. There is none without a best lap or without its splits.
- **Another player name** counts as another driver: the laps from then on are the new name's.

## With other projects
A project that runs at once can ask for a player's lap times, as [admin](admin.md) does for its entry by lap time:

- `lapTimes` is shared as long as this one runs;
- the message `bestLapsWanted` with `{ ucid }` is answered with `bestLaps`: `{ ucid, laps: [{ car, track, ms }] }`, the player's best clean lap in each car on each track. It comes after each of their clean laps too;
- a new record is told as the message `news`, `{ kind: "record", text }`, which [discord](discord.md) writes to a channel.

The lap times go by the LFS user name, as anybody can take another's player name. Laps from before the user names were kept count by the player name.

## Coming from LFSLapper
LFSLapper keeps its lap records in `GripPB.dbs`, in the folder `Databases` of its configuration. To go on with them:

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
| LapsHud | overlay, shown at start | | your car and track, your last lap (and why it did not count), your best and the record; Board and My laps buttons |
| SplitHud | overlay | a split, the line | for some seconds the gap to your best lap and to the record |
| Board | menu | `/i laps` | the best clean lap of each driver in your car on this track, with the gaps, your row marked and where you stand; *All cars* shows the best of each driver and car |
| MyLaps | menu | `/i mylaps` | your 10 latest laps here with their sectors, each marked PB, clean, or why not; your laps, clean laps and time driven |

## The database
The laps are in `laptimes.data\<server>\data.db` beside the project, the table `laps`:

| Column | Holds |
|---|---|
| `driver`, `track`, `car` | the player name as LFS shows it, the track's short name, the car |
| `user` | the LFS user name; empty where LFS does not tell it (other computers' drivers without host mode, AI drivers, laps from before it was kept) |
| `ms` | the lap time in ms |
| `split1`, `split2`, `split3` | the splits in ms from the lap's start (NULL for none) |
| `clean`, `note` | 1 when it counts for the records; else 0 and why |
| `at` | when, local time |

Any SQLite tool opens the file, between runs or while it runs. For example, each driver's number of laps on a track:
```sql
SELECT driver, count(*) FROM laps WHERE track = 'BL1' GROUP BY driver ORDER BY 2 DESC;
```

## The script
- **Settings** at the top: how long a split's gap is shown, the table sizes, the reasons for a hotlap violation, the colours.
- **LFSLapper's records**: `takeLapperLaps`, with `dbQueryFile`.
- **The database**: the table and its indexes, and the queries in `SQL`, each text always the same, so the database keeps it prepared.
- **The cars**: `carOf` follows each car's splits and whether its lap is still clean (`spoil`).
- **Laps**: `onLap` runs `announce` (record or personal best) and then `saveLap`; before them, and at each split, `showSplit` shows the gaps and takes them off with `setTimeout`.
- **Rankings**: `ranking(car)` is one query per car, kept until the laps or the track change (`onTrack`), and shared by every connection.
- **What each connection sees**: `refreshAll` after each lap; `showHud`, and `fillBoard` / `fillMyLaps` when a menu opens and, after a lap, while it is open.

- **Other projects**: `tellBestLaps`.

A lap costs one insert and one ranking query for each car being driven, whatever the number of drivers; a clean one a query for its driver's best laps too.

## Test
The test (64 checks) drives three cars on BL1: laps with splits, one off the track, a new record, the Board and My laps, the laps kept for a second run, a race restarted, the gaps at the splits, another player name, another track, what another project is told, LFSLapper's records taken over, and a database from before the user names.
