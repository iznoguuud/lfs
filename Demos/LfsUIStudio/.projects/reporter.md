# The Reporter project

A reporter at the track. While a race runs it comments on what matters: new leaders, passes that last, battles, crashes, penalties, retirements and the last lap. When the race is over it prints *The Paddock Post*, a front page with a headline chosen from how the race went, the result, the driver of the day, the battle of the race, the hard luck story and the key moments. Every paper is kept.

## Running
- LfsUI Studio: open `reporter.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\reporter.lfsproj`, then *Run in LFS*.

It runs with and without host mode, and with AI drivers. In host mode, on the LFS that hosts the server, every player gets the comments and can read the papers. It sends no commands to the server.

## What is news
Everything is kept for the paper. Of what is fresh the weightiest is said, one comment every 4 s at most; what could not be said within 12 s is not said any more.

| Weight | News |
|---|---|
| 6 | the win |
| 5 | a pass for the lead, the leader leaving the race |
| 4 | the start, the last lap, a crash (8 m/s or more), a battle for the lead, a lead by a pit stop, a charge through the field |
| 3 | a pass into the first three, a battle for P2 or P3, a penalty, a driver leaving, a spin, the leader's stop, second and third |
| 2 | a pass into P4 to P6, a contact, a hit, a car reset, a stop, the fastest lap |
| 1 | any other pass or battle |

- **Passes** count once they last 2 s, not in the first 10 s of a race, and not against a car in the pit lane. A pass just before the line is confirmed by the finish.
- **Battles** are two cars within a second at three timing points (splits and the line) in a row, from the end of the first lap on.
- **Contacts**: who brought 70% of the closing speed ran into the other.
- **The headline** is the most dramatic that is true: a win by a disqualification, a lead lost on the last lap, a photo finish (0.5 s), a win from far back, many lead changes, many cars out, a close finish, a win from start to finish; else just the win.
- **The driver of the day** has the most points: places gained 3 each, passes 2 each, the win 5, second and third 2, the best lap 3; a contact of their fault costs 3, a penalty 5.
- **The paper comes out** when every car has its result or has left, 90 s after the winner's finish, or when the race ends. A race nobody finished, or with a single car, has none.

| Command | Does |
|---|---|
| `/i paper` | the latest paper |
| `/i paper 3` | the third paper |

*Talk* sets which comments come as messages: all, normal (weight 2 and more), big news (4 and more) or off. It is one setting for everybody, the host's or an admin's to change. The HUD shows the comments in any case.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| ReporterHud | overlay | at start | the latest comment, else the lap, the leader and the gap at the last timing point |
| Paper | menu | `/i paper`, *Paper* | a front page; *Older* and *Newer* turn to the others |
| News | menu | *All news* | everything that was news in that race, by lap |

## Data
`reporter.data\<server>` beside the project: `settings.json`, and `data.db` with `issues` (a front page each, as JSON) and `news` (the news of each race).

## The script
- **Texts**: `PHRASES`, the ways to say a thing, taken in turn by `phrase`.
- **The news**: `report` keeps a piece of news and queues it, `comment` says the weightiest, `standing` is the HUD between two comments.
- **Places**: `followPlaces`, `followLeader`, `reportPass`.
- **Timing points**: `passPoint`, `followBattle`.
- **The paper**: `classification`, `angles` (the headlines), `driverOfTheDay`, `hardLuck`, `keyMoments`, `writePage`, `closeRace`.
- **Screens**: `refreshPaper`, `refreshNews`, `showIssue`.

## Test
The test (69 checks) gives a race event by event and compares what is said, in which order, and what the paper prints of it; then races with other stories (led from pole, a winner disqualified, a win from the back, a race begun again), back issues, the settings, host mode with a guest, and a race six cars drive by themselves. It has not been tried in LFS itself.
