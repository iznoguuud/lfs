# The Fragile project

A solo delivery game. You take an order, carry something delicate in the car and are paid for what survives, with a tip for being early. The script simulates the cargo live from the car's real forces (LFS's OutSim), so smooth driving wins, not just fast driving. The way is counted in metres driven: it works on every track, with no places measured.

## Running

- **LFS's `cfg.txt`** (in LFS's folder; edit it while LFS is closed, LFS writes it again when it ends) needs these lines:

  ```
  OutSim Mode 1
  OutSim Delay 1
  OutSim IP 127.0.0.1
  OutSim Port 30000
  OutSim ID 0
  OutSim Opts 1ff
  ```

  Only one program can receive on a port: another OutSim program (a motion rig, a dashboard) needs a port of its own.
- **The view** must be the driver's seat or a custom view: LFS sends no physics in the others.
- **LfsUI Studio**: open `fragile.lfsproj`, then Run > Run in LFS.
- **LfsUI Runner**: `LfsUIRunner.exe .projects\fragile.lfsproj`, then *Run in LFS*; or `LfsUIRunnerCon.exe .projects\fragile.lfsproj`.
- **Commands**: `/i orders`, `/i history`, `/i best`, and `/i hud`, which turns the HUD on and off.
- **Host or guest**: nothing needs a host, no command is sent to the server. It is a game for this computer's driver: physics exist for that car only. In host mode the host alone gets the screens and the commands.

## The rules

### Cargo

| Cargo | From reputation | What it hates | What happens |
|---|---|---|---|
| Cup of water | 0 | A quick left-right | The water is a damped spring: it swings late, and spills when its surface reaches the rim. The emptier the cup, the more it takes |
| Wedding cake | 0 | Long hard bends, braking half as much | It leans slowly and recovers. From 60% of the limit icing drops off; at the limit it collapses for good, and 10% can still be eaten |
| Tower of plates | 15 | Bumps and kerbs | Wobble adds up and fades. At the limit one of 10 plates falls, a tenth of the fee each |
| Sleeping cat | 30 | High revs and jerks | One eye opens, then it wakes up (15% lost) and sulks (2% a second) until it has calmed down |
| Nitroglycerin | 50 | One big hit | A shock over the limit, or a contact with a car, an object or a wall, ends the run |

The cat's quiet limit is the same 4500 rpm for every car, so a high-revving car wakes it sooner.

### Orders, pay and reputation

- The menu has three random orders; click one to take it. The clock starts when the car drives off.
- **Pay** = fee x what survives, then a tip or a fine on that:
  - early: a tip of the share of the deadline that is left, at most 50%;
  - late: a fine of twice the share of the deadline exceeded, at most all of the pay.
- **Reputation** goes from 0 to 100 and starts at 5. A whole cargo brings 8 points, half of it none, nothing left costs 10. An acceptable cargo (half or more) on time brings 2 more, being late costs 3.
- **Abandoning** an order costs 5 points once it is under way. Before driving off it goes back on the list for free.

### What else can happen to an order

| Event | The order |
|---|---|
| Car reset | Goes on, 15 s are added to its clock. The jump counts neither as driving nor as a force: the cargo feels nothing for 1.5 s |
| Garage (Shift+P) and back | As a car reset |
| Pit lane and pit stop | Goes on, the clock runs |
| Race start or restart, end of the race | Lost if under way, as if abandoned; kept if not started yet |
| Leaving the race (spectating) | The same |
| No physics (another view, LFS paused, OutSim off), or a field missing | The HUD says so. Clock, metres and cargo stand still, contacts do not count |
| Another car's or an AI driver's physics | Ignored |
| The project stops or is reloaded | An order under way is gone, without a penalty |

### Limits

- The tuning numbers have been tried with made-up forces only, not in LFS: expect to adjust them in the car. They are the constants at the top of the script, with their units.
- Slopes and banked bends do not tilt the cargo: only the acceleration does.
- The picture's cells are drawn with `■` (`CELL`). If LFS shows something else, put another character there.

## Screens

| Screen | Kind | Opens | Shows |
|---|---|---|---|
| Hud | overlay | At the start, `/i hud` | Cargo and what is left, metres to go and time left, the gauge of the cargo's limit or why it is paused; the *Orders* button |
| Picture | overlay | While there is an order | The cargo in 7 x 5 coloured cells, seen from behind: the water tilts, the cake leans, the tower sways, the cat opens its eyes, the flask changes colour |
| Orders | menu | `/i orders`, *Orders* | Three orders with distance, deadline, fee and a hint; your order; the next cargo to unlock; *Best runs*, *History*, *Abandon* |
| Receipt | menu | At the end of a run | What survived, time, fee, tip or fine, pay, reputation, the worst spot, the customer's verdict |
| History | menu | `/i history`, *History* | The last 8 orders |
| Best | menu | `/i best`, *Best runs* | The best run of each cargo: average km/h x what survived |

## Data

In the database `fragile.data\<server>\data.db` beside the project:

- `account`: one row, the money and the reputation.
- `deliveries`: every order that ended, with its date, track, car, cargo, outcome (`delivered`, `exploded`, `abandoned`), metres, seconds, share survived, score, pay, change of reputation and worst spot. The best runs are worked out from it.

## The script

- **Settings**: every number to tune, by subject: orders, pay, driving, forces, each cargo, screens.
- **Cargo**: `CARGOS`, one object per kind with its state (`start`), one step of its simulation (`step`), its gauge (`strain`), its picture (`picture`) and its verdicts.
- **Pictures**: `pictureRows`, `leaningRow` and `drawPicture` turn rows of colour digits into cells; `gaugeText` makes the gauge.
- **Losses**: `lose` takes a share away and books it on a spot by its cause; `struck` handles contacts.
- **Forces**: `carSample` turns the world's axes into the car's forward and right; `stepForces` smooths them and finds jerks, bumps and the cause of a loss.
- **Driving**: `drive` counts metres and time and finds gaps and jumps; `stepCargo` runs steps of 10 ms by the physics' own time, so the rate of the messages does not matter; `setBack` handles resets.
- **Orders**: `makeOffers`, `newOrder`, `billFor`, `reputationFor`, `closeOrder`, `finish`, `callOff`.
- **Screens**: `showHud`, at most 10 times a second while driving (`refreshHud`); `fillTable`, `fillOrders`, `fillReceipt`, `openHistory`, `openBest`.
- **Buttons and commands**, **Events**: `takeClick`, `abandonClick`, `onCommand`, `onPhysics` and the race's events.

## Test

```
LfsUIRunnerCon.exe .projects\fragile.lfsproj test=1
```

179 checks, with exact forces:

- each cargo survives gentle driving and is ruined by rough driving, with the right cause on the receipt;
- a quick left-right spills more than a long bend, the same at 20 and at 100 messages a second;
- the water leans outwards in left and right bends, heading north, west and south;
- the cake recovers or collapses, plates fall one by one, the cat wakes up and sleeps again, each kind of hit sets off the nitroglycerin;
- pay, tip and its limit, lateness, the worst spot, reputation and its lower limit, unlocking;
- no physics, a field missing, physics of other cars, reset, garage, pit stop, restart, leaving, the end of the race;
- the saved data after a new start, the history and the best runs, host mode;
- every text fits its button.

The LFS Emulator always sends every field, so the missing one is tested by having the project need a field that does not exist.
