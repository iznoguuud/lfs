# The Tote project

A betting office with play money. Every driver has a rating, made from the races before, and odds that follow from it. Players bet on who wins and who makes the podium, and are paid when LFS has confirmed the results. A rich list tells who knows the field best.

## Running
- LfsUI Studio: open `tote.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\tote.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: one account, this computer's, on races against AI drivers or on a server.
- **In host mode**, on the LFS that hosts the server: every player has an account of their own, spectators too.

It sends no commands to the server.

Its accounts, stakes and the house's part are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## Rules
- A new account has $1000. One with less than $10 and no open bets after a race gets $200 again.
- **Bets** are on the win, or on the podium (the first three) in a field of five or more. The least stake is $10, and an account has five open bets at most. A bet takes two clicks on its odds; when they changed in between, it asks again.
- **When**: at any time between races, and for 45 s after a race start, or until somebody finishes a lap. In those seconds the odds follow the places on the road. A bet keeps the odds it was made at.
- **Taking back**: all open bets at once, until the race starts.
- **Paying**: a bet that wins pays its stake times its odds. A disqualified driver and one who leaves the race lose.
- **Paid back** are bets on a driver who is not in the race when the bets close, podium bets with fewer than five cars, bets the results do not decide (nobody was given the place), and those left open when the project stops.
- **A race begun again**, or ended before anybody has a result, keeps its bets for the next one.
- Bets are settled when every car has its result or has left, 90 s after the first result, or when the race ends.

| Setting | Values | At first |
|---|---|---|
| Open | bets taken 15, 30, 45, 60 or 90 s after the start | 45 s |
| Back | anyone, or own: a driver in the race may back only themselves | anyone |

The host and admins change them in the menu.

| Command | Does |
|---|---|
| `/i tote` | the runners and their odds |
| `/i tote bets` | your bets |
| `/i tote rich` | the rich list |

## The odds
- A new driver is rated 1000. After a race everybody is compared with everybody else: who was ahead against what the ratings said, by 100 points a race at most. Two drivers without a result are not compared.
- A driver rated 400 higher finishes ahead ten times as often. The chances to win follow from that, and those for the podium by drawing the places one after the other.
- The odds are what is fair less 10%, from 1.01 to 50.
- After the start each place on the road is worth 30 points.

The house's part is a setting, the other numbers are constants at the top of the script.

## Languages
In host mode each player reads the screens and messages in the language of their LFS: English, Dutch, French, German, Greek, Norwegian, Spanish or Turkish. Without host mode LFS does not tell it, and the setting `LANGUAGE` counts.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| ToteHud | overlay | at start | whether bets are taken and for how long; your money and bets, and where the driver you back is |
| Tote | menu | `/i tote`, *Tote* | every runner with their last five places and odds, the best rated first; your stake; the settings |
| Bets | menu | `/i tote bets`, *My bets* | your bets and what became of them |
| Rich | menu | `/i tote rich`, *Rich list* | every account: money with open stakes, profit without what the house gave, bets, bets won |

## Data
`tote.data\<server>` beside the project: `settings.json`, and `data.db` with `accounts`, `bets`, `drivers` (the ratings), `races` and `results`. An account belongs to the LFS user name; in single player, where LFS tells none, to the one of the last time online, which the program remembers, else to the player name. 

The ratings go by the LFS user name too (the column `who`, in small letters): with another player name a driver keeps their rating, form and the bets on them, and who takes a good driver's name gets none of it. An AI driver, and without host mode another computer's, is known by the player name. A rating of a player name from before its user was known, one of an older version too, goes to the first user who comes with it.

## The script
- **Texts**: `TEXTS`, each with its languages. For another one add its code (`fr`, `it`...) to each text and to the setting's list.
- **Database**: `inTransaction`; money and the bet it belongs to change together or not at all.
- **Whose ratings they are**: `driverKey` of the program; `onPlayerKnown` moves what a player name has to its user.
- **The runners**: `strengthOf`, `chances`, `oddsOf`, `refreshOdds`.
- **Accounts**: `userOf`, `accountOf`, `loadAccount`.
- **Bets**: `refusal` (why one is not taken), `placeBet`, `endBets`.
- **The race**: `closeBets`, `judgeBet`, `settleRace`, `rateDrivers`.
- **Screens**: `toteText`, `mineText`, `refreshList`.

## Test
The test (268 checks) makes bets, refused ones too, and takes them back; it runs races that settle them, that pay them back, that are begun again, with a disqualified winner and a driver who left after the finish; then a second run on the same data and host mode with two guests. At the end the cars drive twelve races by themselves: the best driver's odds must get shorter, and every account must be the sum of its bets. Last come drivers who take other names, the tables of an older version, and everything shown in each language. Tried in LFS 0.8D with a race of AI drivers, not yet with several players.
