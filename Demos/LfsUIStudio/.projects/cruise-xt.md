# The Cruise XT project

A cruise server for Live for Speed with all its lasting data in the project's SQLite database. Drivers earn money for every kilometre they drive in a car they own, buy and sell cars in a shop (a car not owned is sent to spectate), pay fines to speed cameras and for crashes, are chased and arrested by drivers on police duty, take delivery jobs between stops, send each other money, and buy fuel and repairs at stations; an admin manages money, roles and cameras with commands. Accounts, owned cars with their fuel and damage, statistics, fines, every transaction, deliveries, roles and cameras added in the game are written to the database as they change, so a restart loses nothing.

## Running

- **LfsUI Studio**: open `cruise-xt.lfsproj`, then Run > Run in LFS (LFS with `/insim=29999`).
- **LfsUI Runner**: `LfsUIRunner.exe "C:\...\.projects\cruise-xt.lfsproj"`.
- The project must be a saved file: its database is `cruise-xt.data\<server>\data.db` beside it.
- It is made for LfsUI Runner without host mode: only this computer's user sees the screens and messages and types commands. Every car in the race earns, pays fines and can be a cop or a suspect, keyed by player name when it is another computer's.
- `/spec` (a car not owned) and `/pitlane` (towing, an arrest) act only when this LFS is the host, and only on this computer's user (another computer's user name is unknown to the script). On a guest they do nothing.
- The places (cameras, stations, job stops) in `TRACKS` are placeholders. Measure real ones with `/i where` and put them in the script, or add cameras in the game with `/i addcam`.

Its prices, fines and pay are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Rules and features

| Feature | Rule |
|---|---|
| Accounts | Made at a driver's first appearance: $5,000 and the starter cars UF1 and XFG. This computer's driver by LFS user name (in single player, where LFS gives none, the one of the last time online, else the player name), others by player name; AI cars have none |
| Money for distance | $120 per km driven in an owned car (jumps over 150 m between updates do not count) |
| Car shop | 20 LFS cars from $6,000 to $200,000; sold for 60% of the price; starter cars cannot be sold. A car not owned (or not in the list) is sent to spectate |
| Fuel | Each car has its tank and use (l/km), kept per owned car. Empty: towed ($500) and given 10 l |
| Damage | 1.5% per m/s of a contact's closing speed (objects, walls: half). 100%: towed and repaired ($500 plus $30 per %) |
| Stations | Stop (under 5 km/h) inside a fuel station or a repair shop: filled at $2/l or repaired at $30 per %, as far as the cash goes. A pit stop does both |
| Speed cameras | Per track; over the limit by more than 5 km/h: $200 plus $15 per km/h over, and one wanted level. 10 s before the same camera flashes the same car again |
| Crash fines | $300 plus $20 per m/s; the car with 70% or more of the approach pays it all, else both half. Objects $50, walls $100, pit lane speeding $250, a reset $150 |
| Police | Admins make cops (`/i addcop`); a cop goes on duty with `/i duty` (cameras ignore cops on duty). Wanted levels (up to 5) last 300 s after the last offence. A cop on duty within 150 m of a wanted car starts a pursuit; within 15 m with the suspect under 10 km/h for 3 s: arrested, $1,000 per level, half to the cop, sent to the pit lane. Over 400 m apart for 10 s: escaped. Leaving the race during a pursuit: fined as an arrest, still wanted. Hitting a cop on duty: wanted |
| Delivery jobs | Three offers between the track's stops; pick up and deliver by stopping (under 10 km/h) within 20 m. $300 plus $0.80 per metre, 50% more for an average of 40 km/h or faster; 600 s to deliver |
| Transfers | `/i pay NAME AMOUNT` or the Bank menu; $1 to $1,000,000, never more than the cash. Fines and tows may leave a debt |
| Admins | `ADMINS` in the script and the `admin` role; with none at all, the first user of this computer to use an admin command becomes admin |
| HUD | Cash, car, speed (red over the track's limit), fuel, damage, and a line for pursuit, wanted, job or duty, with a Menu button |

Commands (`/i name` or `!name`):

| Command | Does |
|---|---|
| `menu`, `shop`, `garage`, `jobs`, `bank`, `stats`, `top`, `help` | open the menus |
| `hud` | the HUD on or off |
| `where` | the track and the car's x, y |
| `buy CODE`, `sell CODE` | buy or sell a car |
| `pay NAME AMOUNT` | send money |
| `job cancel` | drop the job |
| `duty` | a cop on or off duty |
| `give NAME AMOUNT`, `take NAME AMOUNT` | (admin) money |
| `addcop NAME`, `delcop NAME`, `addadmin NAME`, `deladmin NAME` | (admin) roles |
| `duty NAME`, `clearwanted NAME`, `account NAME` | (admin) a cop's duty, a wanted level, an account's figures |
| `fuel NAME LITRES` | (admin) the fuel in a driver's car |
| `addcam LIMIT [RADIUS]`, `delcam ID`, `cams` | (admin) a camera at this computer's car, removing one added, the list |

## Screens

| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Hud | overlay | shown at start; `/i hud` toggles it | cash, car, speed, fuel, damage, status line, Menu button |
| Main | menu | `/i menu`, the HUD's Menu | cash, car, km driven, cars owned, roles and wanted; buttons to the other menus |
| Shop | menu | `/i shop`, Main | the cars, 8 a page, with price, owned or starter, Buy / Sell |
| Garage | menu | `/i garage`, Main | fuel and tank, damage, prices, the cost to fill and repair now, cars owned, the track's stations by distance |
| Jobs | menu | `/i jobs`, Main | the job taken and its time left, three offers with Take, New offers, Cancel job |
| Bank | menu | `/i bank`, Main | type-ins for whom and how much, Send, the last 6 transactions |
| Stats | menu | `/i stats`, Main | cash, km, earnings, fines, crashes, jobs, arrests, cars, member since |
| Top | menu | `/i top`, Main | the 8 richest drivers with their km |
| Help | menu | `/i help`, Main | the rules and the commands |

## Data

Everything lasting is in the SQLite database `cruise-xt.data\<server>\data.db` beside the project, through `dbQuery` / `dbExec` (the one `saveData` file, `user.json`, keeps this computer's LFS user name for single player):

| Table | Holds |
|---|---|
| `accounts` | per driver: cash, metres driven, money earned driving, fines and their total, crashes, jobs, arrests made and suffered, created, last seen |
| `owned` | each account's cars with their fuel and damage |
| `transactions` | every change of cash: amount, balance after, kind (`start`, `drive`, `fine`, `tow`, `reset`, `service`, `buy`, `sell`, `transfer`, `job`, `reward`, `admin give`, `admin take`), the other account, a note |
| `fines` | every fine: kind, amount, track, detail |
| `deliveries` | every job delivered: track, stops, metres, pay, seconds |
| `roles` | `admin` and `cop` by account name |
| `cameras` | cameras added with `/i addcam`, by track (the first two letters) |

Fuel and damage are written at each payment, service, tow and every 10 seconds; money at once. Wanted levels, pursuits, duty and jobs in progress last only while the script runs.

## The script

- **Settings**: money, driving, cameras and fines, fuel and towing, police, jobs, screens; `CARS` (price, tank, use) and `TRACKS` (limit, cameras, services, stops per track).
- **State**: `sessions`, `cars`, `accounts` (cache of the database), `roles`, `wanted`, `onDuty`, `jobs`, `place`.
- **Database**: `SQL` (every query, constant), `inTransaction` (all or nothing, nested calls join).
- **Helpers**: `money`, `km`, `dist`, `near`, `repeated`, `setRow`, `tell` (this computer's screen and the log), `announce`.
- **Accounts and money**: `userOf` and `keyOf` (a connection's account name), `account`, `findAccount`, `addMoney` (with the history row), `fine`, `transfer`.
- **Roles**: `hasRole`, `setRole`, `isAdmin`.
- **Cars**: `newCar`, `carFromRace`, `ready` (account, ownership, `/spec`, fuel and damage), `ownCar`, `localCar`, `flushCar`.
- **Driving**: `drive` (km pay, fuel), `tow`, `addDamage`.
- **Places**: `checkPlace`, `loadPlace` (the script's places and the database's cameras).
- **Speed cameras**: `checkCameras`.
- **Crashes and fines**: `onContact`, `onObjectHit`, `onHotlapViolation`, `onCarReset`.
- **Fuel and repairs**: `checkServices`, `serve`, `onPit`.
- **Police**: `raiseWanted`, `policeTick` (pursuits, escapes), `arrest`.
- **Delivery jobs**: `makeOffers`, `takeJob`, `cancelJob`, `checkJob`, `jobsTick`.
- **Car shop**: `buyCar`, `sellCar`.
- **HUD**: `hudInfo`, `refreshHud`.
- **Menus**: `MENUS`, `openMenu`, `refreshShowing`, `fillMain` ... `fillTop`.
- **Buttons**: the menus' `*Click` and type-in functions.
- **Commands**: `COMMANDS`, `ADMIN_COMMANDS`, `onCommand`.
- **Events**: `onSessionStart`, `onPlayerJoin`, `onPlayerLeave`, `onCarUpdate`, `onTimer`.
- **Start**: the tables, the roles, the help texts.

## Test

The test checks every feature above, then starts the project again on the same database to check what was kept, and in single player: 136 checks.
