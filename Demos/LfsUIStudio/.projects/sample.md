# The sample project

`sample.lfsproj` is the smallest complete LfsUI project: two menus, a HUD and a script of about 60 lines. It is installed with LfsUI Studio and is the place to start: open it in the studio, look at its script and, with F12, at each screen, then run it.

## Running
- In LfsUI Studio: open it and choose Run > Run in LFS.
- With [LfsUI Runner](../LfsUIRunner.md): `LfsUIRunner.exe sample.lfsproj`.

LFS needs InSim open (`/insim=29999`). Then type `/i menu` (or `!menu`) in LFS.

Its one setting, how hard a contact must be for a warning, is changed with *Settings* in LfsUI Runner ([more](../LfsUIRunner.md#settings-of-a-project)).

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Main | menu | `/i menu` | a greeting with your nickname and units; Settings, HUD on / off, Ping the program (counts your pings), Close |
| Settings | menu | `/i settings`, Main's Settings | your nickname (click and type), Metric / Imperial, Back, Close |
| Hud | overlay, shown at start | `/i hud`, Main's HUD on / off | your nickname, the clock and your units; `x` hides it |

Most of it needs no script: the buttons' actions go to another screen (`goto:Settings`), back, close the menus, switch an overlay (`overlay:Hud`) and set values (`set:units=metric`, `set:nick` from the text typed). Texts show values with placeholders: `{nick}`, `{clock}`, `{units}`, `{pings}`.

## The script
Its menus' part gives what the actions cannot:
- `onSessionStart`: each connection starts metric, with no pings.
- `onTimer`: the clock of every connection, every second (`setGlobal('clock', ...)`).
- `pingClick`: named by Main's Ping button (its *Click handler*), counts the connection's pings.
- `onPlaceholder`: a connection that typed no nickname shows its player name.

Its race part uses the race events:
- `onPlayerJoin`: a driver joining is welcomed with how to open the menu (not the cars driving already when the script loads: `inRace`).
- `onLap`: each lap time is sent to its driver (`timeText` writes it as m:ss.hh).
- `onContact`: contacts are counted per driver; a hard one (`HARD_CONTACT`, 5 m/s or more) warns both drivers (`warn`).

`LfsJsApi.md`, beside LfsUI Runner's readme, lists every event and every function a script can call.

## Test
The test (21 checks) goes through the HUD and its clock, the menus and their buttons, a nickname typed, then a driver welcomed, a lap time sent, and contacts counted and warned about.
