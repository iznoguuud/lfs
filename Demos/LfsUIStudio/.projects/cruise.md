# The Cruise project

`cruise.lfsproj` runs a cruise server: drivers earn money by driving, buy cars, pay fines, take delivery jobs and can join the police. `/i cruise` shows its commands in LFS.

## Running
- In LfsUI Studio: open it and choose Run > Run in LFS.
- With [LfsUI Runner](../LfsUIRunner.md): `LfsUIRunner.exe cruise.lfsproj`.

`/spec` and `/pitlane`, which send a driver to the spectators or the pit lane, work when the program runs on the host, with its rights. As a guest on a server the program has only this computer's driver's account; its radar still sees every car.

Its prices, fines and pay are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Playing
- **Money**: $20 a km while your car has fuel and is not wrecked. Speed cameras and crashes cost money; crashes damage the car too.
- **Shop**: `/i shop` (or the HUD's Shop button) sells ten road cars. A new account has $1000 and the UF1. Join in a car you do not own and you go to the spectators.
- **Fuel and repairs**: a 20 litre tank. Stand at a service station to fill up and repair, paid. Empty or wrecked, you earn nothing and go to the pit lane.
- **Speed cameras**: passing one too fast costs $20 a km/h over its limit, once in 10 s. The HUD warns of a camera ahead. Speeds are shown in km/h or mph, as [each player chose](../LfsUIRunner.md#commands-in-lfs).
- **Crashes**: a contact costs $25 and 2% damage per m/s, shared by how fast each car closed the gap; a wall $100 and 10%; an object $50 and 3%.
- **Police**: `/i cop` switches it on or off. Your radar finds a car over the track's limit within 100 m; stop it next to you and it pays $500, you get $250. Chased, pull over, or get 300 m away for 20 s to escape.
- **Jobs**: `/i job` gives a delivery to a stop at least 300 m away, paid in full in time, half when late; `/i job cancel`.
- **Money between drivers**: `/i pay username amount`. Admins (`ADMINS` in the script) have `/i give` and `/i take username amount`, and `/i reset username`.

## With other projects
Projects that run at once can charge a driver, as [tow](tow.md) does for a tow (`LfsUIRunnerCon.exe cruise.lfsproj tow.lfsproj`):

- it shares `bank`, `{ currency: "$" }`;
- the message `charge` with `{ ucid, amount, why }` takes the money when the account has it; `charged` with `{ ucid, why, paid }` answers.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| CruiseHud | overlay, shown at start | `/i cruisehud` | your cash, speed, km and a camera ahead; fuel, damage and what you are doing (a pursuit, a job, police); Shop and Help buttons |
| Shop | menu | `/i shop` | the cars with their prices; Buy, or owned |
| Help | menu | `/i cruise` | the commands |

## Tracks
South City, Westhill, Kyoto and Aston have their places in the script's `TRACKS`, by the first two letters of the track's name: the police's speed limit, the speed cameras (with their radius and limit), the service stations and the job stops. `/i where` tells you your place, to add new ones. On another track there are no cameras, stations, stops or police.

## The script
- **Settings** at the top: every price, rate and distance, the cars (`CARS`) and the tracks' places (`TRACKS`).
- **Accounts**: kept by LFS user name in `cruise.data\<server>\users.json` beside the project. In single player, where LFS gives none, it is the one of the last time online, which the program remembers, else the player name (`keyOf`). They are saved every 10 s when changed, when a connection leaves, and after a purchase, payment or admin change.
- **Cars on the track**: `onCarUpdate` does the work: `drive` (money and fuel), `lookAhead` (a camera ahead), `service`, `deliver` and, for a cop, `hunt` (`radar`, then `follow`). The cameras are places of `watchPlace`: `onPlace` fines who is too fast there. The HUD is refreshed once a second (`onTimer`) and after crashes, services, deliveries, purchases and commands, not on every car update.
- **Crashes and fines**: `crash` charges and damages; `charge` fines without damage.
- **Commands**: `COMMANDS` maps each `/i` command to its function.
- **The shop**: `buyCar`, named by every Buy button, finds the car by the button's ClickID (`BUY_FIRST_ID`).

## Test
The test (43 checks) plays on South City with this computer's driver and one of another computer: a car not owned, money for driving, a speed camera, crashes, the shop, the police, a delivery job, a wreck repaired, the commands refused, another project that charges the driver, and the account kept for a second run and in single player.
