# The Steward project

`steward.lfsproj` judges how drivers race, by the rules of the Steward demo (and one of its own, the blue flag), as a project's script: every incident gets points for the driver to blame, and too many points bring a warning, then drive-throughs.

## Running
- In LfsUI Studio: open it and choose Run > Run in LFS.
- With [LfsUI Runner](../LfsUIRunner.md): `LfsUIRunner.exe steward.lfsproj`.

Drive-throughs (`/p_dt`) work when the program runs on the host, with its rights. As a guest on a server it judges every car it sees but can penalise no one.

Its points and limits are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Contacts in your Discord channel
With the project [discord](discord.md) beside it the steward tells the channel who touched whom, how fast and who was at fault, and *Watch* under it opens the contact in a browser: both cars on their piece of road from 5 seconds before to 3 seconds after, slowly, on a phone too. Two settings, off at first:

| Setting | At first | Does |
|---|---|---|
| `TELL_CONTACTS` | none | Which contacts: `none`, `points` (somebody got points for it) or `all` |
| `TELL_FROM` | 20 | Only those from this closing speed on, km/h. 0: any |

- **Everybody in the channel sees the names** of the two drivers, and a link cannot be taken back. [What is in it](../LfsUIPlayer.md#show-a-contact-to-somebody).
- It comes 3 seconds after the contact. Cars that touch several times in a row are told once, by the first time.
- On a track without a path, or when LFS is not on the computer the steward runs on, the link has the cars without the road.

## The rules
| Incident | Points |
|---|---|
| Contact under 2 m/s (a touch) | 0 |
| Contact from 2, 5 and 10 m/s | 1, 2, 4 |
| Wall | 2 |
| Off the track, out of bounds, pit speeding | 1 each |
| Object hit (2 m/s or more) | 1 |
| Blue flag ignored: 15 s in the way of a car a lap ahead, as LFS sees it | 1, again every 15 s |

- **Blame**: a contact's points go to the car that closed the gap: one whose speed toward the other is at least 70% of both. When both closed it, a racing incident shares them.
- **Repeats**: the same incident again within 3 s counts once.
- **Licence**: from a driver's points per 10 km driven: Rookie under 2 km, then A under 1, B under 2.5, C under 5, else D.
- **Penalties**: a warning at 8 points; every 15 points a drive-through, announced in a message. Its messages show on this computer's screen only; in LfsUI Runner's host mode on every player's.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| StewardHud | overlay, shown at start | `/i stewardhud` | your licence, points, incidents and km; Standings and Mine buttons |
| Standings | menu | `/i steward` | the 10 drivers with most points: licence, km, incidents, points |
| Incidents | menu | `/i incidents` | your 8 latest incidents with their speed, points and verdict |

The standings are the project's values (`setGlobal`: the same for everyone), a driver's own figures the connection's (`setValue`).

## The script
- **Settings** at the top: the speeds, points, limits and table sizes (`WARN_POINTS`, `LIMIT_POINTS`, `VIOLATIONS`, `BLUE_TIME`, `LICENCES`...).
- **The drivers**: `driverOf` finds a car's driver, kept by name when they leave and come back. `onCarUpdate` adds up the km each car drives.
- **Incidents**: `onContact`, `onHotlapViolation`, `onObjectHit` and `judgeBlueFlags` (from `onCarFlag`) decide the points. `record` counts each incident and adds it to the driver's latest; `judge` warns and penalises. `tellContact` tells `discord` of a contact, with its link.
- **What the screens show**: `refresh` writes the standings and each driver's own figures, after each incident and every second.

Drivers and points last while the script runs; they are not saved.

## Test
The test (30 checks) drives three cars: each kind of incident and its points, a repeated contact, the warning and the drive-through, the HUD and both menus, blue flags, and the contacts told with their links.
