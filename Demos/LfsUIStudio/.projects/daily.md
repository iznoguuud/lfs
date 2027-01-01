# The Daily project

A challenge a day, picked from the date: everyone who runs it gets the same one that day. Each has three goals for a bronze, silver and gold medal; days in a row with a medal make a streak, and a calendar shows them all.

## Running
- LfsUI Studio: open `daily.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\daily.lfsproj`, then *Run in LFS*.

It needs no host, and no certain track or car: every challenge can be done with any. The day is this computer's.

## The challenges
The goals are those of a normal day; an easy one asks 0.8 of them, a hard one 1.3.

| Challenge | Bronze | Silver | Gold |
|---|---|---|---|
| Drive clean laps | 4 | 8 | 15 |
| Drive steady laps in a row: clean, each within 1% of the one before | 3 | 5 | 8 |
| Drive a distance | 15 km | 35 km | 70 km |
| Drive a distance without touching anything | 6 km | 15 km | 30 km |
| Stay over 100 km/h | 15 s | 30 s | 60 s |
| Reach a speed | 130 km/h | 160 km/h | 190 km/h |
| Beat your first clean lap of the day, same track and car | 0.3 s | 0.8 s | 1.5 s |
| Win places in one race, from the start to the result | 1 | 3 | 6 |

- Every kind comes once in eight days, in an order that changes, and never twice in a row.
- **Clean**: seen from its start, without a contact, an object hit, a hotlap violation (off the track, a wall), a reset or the pit lane.
- **Streak**: the days in a row with a medal of any colour. Today's challenge still to be done does not end it; a day left out does.
- After a restart of the program on the same day, laps and distance go on where they were; the challenges that are one go (steady laps, clean distance, staying fast) keep the best so far and begin a new go.

`/i daily` opens the calendar.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| DailyHud | overlay | at start | the next goal, what was reached today, the streak |
| Daily | menu | `/i daily`, the HUD's button | the three goals, the streak and the longest one, and a month: each day with a medal in its colour with a `*`, today with a `>`. `<` and `>` change the month; a click on a day tells its challenge and its medal |

## Data
`daily.data\<server>\data.db` beside the project: `days`, a row for each day something was reached: `day` (its number since 1970-01-01), `kind`, `value` and `medal` (0 to 3). The challenges are not stored: the date gives them. Changing the kinds or their order in the script changes the past days' challenges, not their medals.

## The script
- **Days**: `today`, `dateOf`.
- **The challenge of a day**: `daysOfRound`, `kindOfDay`, `challengeOf`, `medalFor`. A new kind is a line in `KINDS` and a `reach` where it is measured.
- **Today**: `startDay`, `reach`, `save`.
- **Streaks**: `countMedals`.
- **What is counted while driving**: `countLap`, `countDriving`, `touched`.
- **Screens** and **Events**.

`DAY_OFFSET` and `FORCED_KIND` at the top are for trying another day or a certain challenge.

## Test
The test (42 checks) changes those two for each start and goes from day to day: each of the eight kinds with its medal, the streak and its end, the count kept on the same day, the calendar, and that a date always has the same challenge and no kind comes twice in a row.