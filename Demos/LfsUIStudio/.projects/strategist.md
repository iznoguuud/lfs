# The Strategist project

Race strategy on the HUD: the pace of your stint and how it fades, how far the fuel goes and what to add, and where you would come back if you stopped for the pits now. A voice says when the fuel makes you stop.

## Running
- LfsUI Studio: open `strategist.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\strategist.lfsproj`, then *Run in LFS*.

It needs no host. For the fuel it needs one of two:
- `/showfuel yes`, a setting of the host, with which LFS tells the fuel at each lap;
- or OutGauge on in LFS's `cfg.txt` (`OutGauge Mode 1`, `OutGauge Port 30001`), which tells your own car's fuel at any time.

Without either the HUD says *Fuel: not told*, and the rest works.

## What it works out
| Line | From |
|---|---|
| Stint | its laps, their mean, and the last lap against the stint's best. Laps over 10% slower than the best (out of the pits, a spin) are left out of the mean |
| Fuel | the consumption over the newest five laps of the stint; the laps it lasts; and in a race of known length what to add to finish with half a lap to spare, and by which lap. A race by time counts on at your pace |
| Stop | the median cost of the newest ten stops measured on this track, else a guess of 30 s |
| Back | your place after a stop now, and the cars just ahead and behind then, by the gaps at the last lap both have done |

- **A stop's cost** is measured from every car's stops, not only yours: the lap into the pits and the one out of them, against the pace before. So it holds the pit lane, the standing time and the cold tyres. It takes a car with a lap at pace before its stop; a cost under 5 s or over 3 minutes is thrown away.
- **The voice** speaks at the line, in a race whose length LFS tells, when the fuel does not last to the finish: with three laps of fuel left, with one (*Box this lap*, and how much to add), and with none.
- The place after a stop does not guess who else will stop: the *Rejoin* menu lists every car's stops so far.

| Command | Does |
|---|---|
| `/i pit` | your stints |
| `/i pit rejoin` | the order after a stop |

| Setting | At first | Does |
|---|---|---|
| `VOICE_VOLUME` | 100 | How loud the voice is, in %; 0: it is silent |

*Settings* in LfsUI Runner changes it ([more](../LfsUIRunner.md#settings-of-a-project)). The voice is Windows' own for English; the voices Windows has are in its settings, *Time & language*, *Speech*.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| StrategyHud | overlay | at start | the lines above |
| Strategy | menu | `/i pit`, *Strategy* | your stints: laps, mean, best, fade, fuel a lap, standing time; what a stop costs. *Forget stops* deletes this track's |
| Rejoin | menu | `/i pit rejoin`, *Rejoin* | the whole order after a stop, with gaps, laps and stops |

## Data
`strategist.data\<server>\data.db` beside the project: `stops`, every stop measured, with its track, driver, cost and standing time in ms.

## The script
- **Laps and stints**: `clearRace`, `cleanLaps`, `pace`.
- **What a stop costs**: `pitCost`, `measureStop`.
- **Coming back**: `gaps`, `rejoin`.
- **Fuel**: `fuelNow`, `fuelPerLap`, `lapsToGo`, `fuelPlan`, `sayFuel`.
- **Screens** and **Events**.

## Test
The test (33 checks) runs a race with known lap times, fuel and stops and compares each line: the stint, the fuel to add, the measured cost of two stops, the place after one, a race by time, what is kept between runs, and what the voice says.