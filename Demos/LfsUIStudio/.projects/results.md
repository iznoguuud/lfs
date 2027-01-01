# The Results project

Tells the result of each race on your server: the table with every driver's car and gap, penalties and the fastest lap. [discord](discord.md) writes it to your Discord channel. It has no screens, and serves the other projects.

## Running
- With [LfsUI Runner](../LfsUIRunner.md): add `results.lfsproj` to the list beside `discord.lfsproj`, which has the address of your channel in its settings.
- With the console: `LfsUIRunnerCon.exe results.lfsproj discord.lfsproj`.
- In LfsUI Studio: open it and choose Run > Run in LFS. The studio runs one project alone, so nobody gets the news there.

It is meant for the LFS that hosts the server, in host mode. As a guest, or in single player, it tells the results you see there too, so take it off the list when they are not for your channel.

| Setting | At first | Does |
|---|---|---|
| `TELL_NEWS` | on | Tell the Discord channel each race's result. Off, it is still there for who asks: `!results` in the channel |

*Settings* in LfsUI Runner changes it ([more](../LfsUIRunner.md#settings-of-a-project)).

## What it tells
- **When**: as every car on the track has its result, 3 minutes after the last one, or when the race is ended or started again. LFS can correct a result: the last one counts.
- **The table**: place, name, car and gap. The winner has the time of the race, the others how far behind they were, in seconds or laps. Who was disqualified is at the end.
- **Under it**: who got a penalty in seconds, and the fastest lap.
- **Not told** are qualifying and practice, a race nobody finished, and one of AI drivers alone.
- **Mods** have their names when [mods](mods.md) runs too, else their codes.
- A race that ran already as the project was loaded is told as *Results*, as LFS does not tell its length then.

## With other projects
- The result is the message `news`, `{ kind: "results", title, rows, notes, text }`: `rows` the table, `text` the same as lines.
- The last one is the shared value `!results` too, `getShared("!results")`: [discord](discord.md) writes it when somebody asks for `!results`. Before a race it has only a `text` that says so.

## Data
None: the last result is gone when the project ends.

## The script
- **Settings** at the top.
- **The race**: `onResult` collects the results, `onTimer` tells when they are complete.
- **Its result**: `tellResults` makes the table, `rowOf` a row of it, `gapText` the last column.

## Test
The test (23 checks) drives races of all kinds: with a penalty, a corrected result and a disqualification, begun again, by the clock, without a finisher, of AI drivers alone, one loaded in the middle, and the switch.
