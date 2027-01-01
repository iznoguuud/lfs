# The Scrutineer project

Holds setups to limits. An admin says for each car what a setup may have, such as a rear wing from 5 to 10 or tyres of one kind; drivers let LFS send their setup to the host, and each is told at once what does not fit. Who drives without a setup that fits is reminded or, if you want, sent to spectate.

## Running
- LfsUI Runner: with *Host mode* on, add `scrutineer.lfsproj` and press *Run in LFS*.
- LfsUI Runner Console: `LfsUIRunnerCon.exe .projects\scrutineer.lfsproj`.
- LfsUI Studio: open `scrutineer.lfsproj` and press F9 (*Run in LFS*).

It is for host mode, on the LFS that hosts the server or for [a rented host](../LfsUIRunner.md#a-rented-host). On your own computer it holds setups saved in LFS to the limits you typed, for instance those of a league.

## How it goes
1. An admin types the limits (`/i setup limits`), or takes them from a setup of their own with *As my setup*, then frees or widens what may differ.
2. A driver switches on **SS** beside the host in LFS's list of connections: in the setup screen, or with the key N while driving. From then on LFS sends the setup they drive with by itself: at once, each time the car leaves the garage, and as a race starts.
3. Each time the driver reads whether it fits, and what does not. `/i setup` shows every limit beside their own values.
4. Who drives a car with limits and has not switched on *SS* is told how after 5 seconds, and again each minute; so is who drives on with a setup that does not fit. With a `DEADLINE` they are sent to spectate after that time. It stands still in the garage.

| Typed | Allows |
|---|---|
| `5` | this value alone |
| `5 to 10`, `5-10`, `-3 to -1` | from one to the other, both included |
| `from 5`, `min 5`, `>= 5` | 5 and more |
| `up to 10`, `max 10`, `<= 10` | 10 and less |
| `R1, R2` | one of these: tyres, differentials, `yes` or `no` |
| `free`, or nothing | anything |

- **Both wheels** of an axle have to fit where a setup has a value for each (camber, pressure).
- **Values** are compared as finely as LFS shows them.
- **Limits belong to a car**: a car without any is not checked. A mod has its code of six digits.
- **Switched off again**, the next car out of the garage comes without a setup, and counts as one without.
- **The player at the LFS that hosts** has no *SS*: LFS sends their setup to nobody. They are never reminded or sent away. With *Saved setup* in the menu they name one saved in LFS (`XFG_race`, without `.set`), to look at it or to take the limits from it. The part of its name before the `_` tells the car; its fuel is not known.
- **AI drivers** are not checked: LFS sends no setup of theirs.

| Setting | At first | Does |
|---|---|---|
| `DEADLINE` | 0 | Seconds on the track without a setup that fits until its driver is sent to spectate; 0: they are only told |
| `SOUNDS` | on | LFS's sound for an error with a setup that does not fit |

| Command | For | Does |
|---|---|---|
| `/i setup` | everybody | the limits of your car and your setup |
| `/i setup limits` | the host and admins | the limits, to change them |
| `/i setup drivers` | the host and admins | who has sent a setup, and whether it fits |

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Setup | menu | `/i setup` | what is limited in your car, what is allowed, and what your setup has, red where it does not fit; its other buttons only for who may use them |
| Limits | menu | *Limits*, `/i setup limits` | every value of a car: click one to type what is allowed; *As my setup*, *Clear* |
| Drivers | menu | *Drivers*, `/i setup drivers` | the drivers, their cars and their setups: fits, does not fit, not sent |

## Data
`data.db` in `scrutineer.data\<server>` beside the project: the table `limits` (`car`, `field`, `rule`), a row for each value that is limited. The setups sent are not kept.

## The script
- **What a setup has**: `FIELDS`, each value with its name and how it is read out of `setupValues`.
- **What is allowed**: `readRule` and `ruleText`, a rule as it is typed and as it is shown; `isAllowed`.
- **Judging**: `problemsOf`, `stateOf`, `onSetup`; `savedTyped`, a setup saved in LFS; `stepCar`, the time without one that fits.
- **The menus**: `fillPage` for all three, `fillSetup`, `fillLimits`, `fillDrivers`.
- **The limits changed**: `ruleTyped`, `mineClick`, `isSure` for the second click.

## Test
The test (95 checks) types limits of every kind and wrong ones, takes them from a setup, sends setups that fit and that do not, as LFS does behind the garage and a race start, lets drivers go without one until they are reminded and sent away, names saved setups, and looks at the menus, at what guests may not do, at the limits after the next start, and at a driver alone.

Tried in LFS 0.8D, as a guest of a rented host: *SS* switched on and off, setups judged out of the garage, the reminder, both reasons to be sent to spectate, and the menus; in single player a setup saved in LFS.
