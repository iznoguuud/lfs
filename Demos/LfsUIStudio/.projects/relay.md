# The Relay Racing project

Ember and Tide race two legs each. The first driver takes the baton around the circuit and stops beside a waiting teammate. After three seconds together the second driver gets the baton. The first team to bring it back wins. Spectators can follow both teams on the timing board.

## Running

Open `relay.lfsproj` in LfsUI Studio and press **F9** to run in LFS, or open the file in LfsUI Runner and press **Run in LFS**. Use a practice session on a closed circuit such as BL1. The relay has its own clock and finish. A timed LFS race may end before the relay does.

- **Four drivers**. On the computer hosting the server, enable **Host mode** before connecting: on Runner's toolbar, or for the server in Studio under **Tools > Edit server list**. Only the host controls the round. The host can race or mark the zone and then spectate. Guests need only LFS.
- **Solo practice**. Leave **Host mode** off. Park, open **Relay > Race control**, select **Mark zone**, then **Start practice**. Drive both legs yourself, stopping in the zone for the handoff.

The project uses InSim car positions. It needs no OutGauge, OutSim or server commands.

## Running a relay

1. The host parks off the racing line near a straight with room for four cars. Open **Relay > Race control > Mark zone**. The centre is the host's current position, within 24 m of the track centreline. Choose a place where cars on the straight can pass through the circle. The HUD gives distance and direction to the mark.
2. In their cars, drivers open **Relay** or type `/i relay` or `!relay`. Pick **Join Ember** or **Join Tide**. Sign-up order determines leg order. The first driver in each column starts. AI cars cannot join.
3. Park all four cars inside the 24 m radius. The host selects **Start relay**. Stay at or below 2 km/h until **GO**. Moving early cancels the three-second countdown.
4. Only the baton holder earns distance. Drive one circuit in the normal direction. Your teammate waits in the zone. On return, stop within 12 m of each other inside the zone for three continuous seconds. Moving, separating or losing position updates breaks the hold.
5. The second driver leaves on **GO**. After one circuit, enter the zone at any speed to finish. The other team can still finish after a winner is declared. Select a team's times on the board to see both legs. The first time includes the exchange.
6. For a rematch the host selects **Reset** and confirms within five seconds. The zone and drivers still in cars stay ready for sign-up.

The script measures signed progress along the nearest section of the track path. Reversing costs distance. The zone allows for different start and return points within the circle. Timing uses the first qualifying position update. Nearby parallel roads can confuse progress, so choose an unambiguous exchange area. Open layouts without a circuit path are unsupported.

Resetting a car, rejoining from the garage or leaving before completing your part retires the team during a live relay. A driver who has passed the baton can spectate. Restarting the LFS session reopens sign-up. Changing track clears the zone.

## Screens

| Screen | Kind | How to open | What it shows |
|---|---|---|---|
| Baton | Overlay | Automatic | Active and next driver, team place, distance, countdown and driving instructions. Spectators see both teams. |
| Relay | Menu | **Relay**, `/i relay` or `!relay` | Sign-up, staging counts, baton holders, standings, finish and leg times |
| Control | Menu | **Race control** or **Rules** on Relay | Rules and zone information. The host can mark, start or reset. |

## Data

The zone, teams and times live in memory. Reloading the script or disconnecting the project clears them. There are no files or database in `relay.data\<server>`.

## The script

- **Settings and round state** define distances, timing, teams, sessions and car lookups.
- **Team selection and race control** use `joinClick`, `markClick`, `startClick` and `resetRound` to prepare a round.
- **Timing and exchanges** use `advance` to follow the circuit across the lap boundary. `exchange` verifies that the hold is continuous. `finishTeam` records the order and times.
- **Connections, car changes and restarts** handle driver departures, car resets and LFS session changes. `onTimer` updates the board every second.
- **Timing board and driver prompts** use `refreshAll` for the shared standings and `refresh` for each connection's instructions and selected times.

## Test

Choose **Run > Run test** in Studio. The 49 checks cover a full race with a spectator, permissions, team capacity, a false start, inactive drivers, interrupted exchanges, stale positions, finish order, leg times, disconnects, reused connections, resets, track changes, reverse driving, solo practice and text fit. The emulator uses the built-in test circuit.
