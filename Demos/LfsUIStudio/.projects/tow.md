# The Tow Service project

Puts a car that is stuck back on the road, beside the place where it stands and facing the right way, once no other car is near. It costs time, and a number of tows a race; with [cruise](cruise.md) running at once, money too.

## Running
- LfsUI Studio: open `tow.lfsproj` and press F9 (*Run in LFS*).
- LfsUI Runner: `LfsUIRunner.exe .projects\tow.lfsproj`, then *Run in LFS*.

It runs with and without host mode:
- **Without**: for your own car, in single player or on a server you host.
- **In host mode**, on the LFS that hosts the server: for every player, each with their own offers and tows.

LFS moves cars in single player and for the host, so as a guest on another server it can do nothing. The track needs a path of LFS's: no tows on an open layout.

Its prices and times are settings: *Settings* in LfsUI Runner changes them ([more](../LfsUIRunner.md#settings-of-a-project)).

## The rules
- **Offered**: a car that stands for 6 seconds beside the road, or the wrong way round, is offered a tow. *No* ends the offers until it has moved. *Tow me* in the menu works for any standing car.
- **The time**: a tow takes 5 seconds, 20 with the repair. Driving on calls it off.
- **The place**: on the road beside the car, 2 metres inside the edge, standing.
- **Traffic**: it waits while another car is within 12 metres of the place, or comes from up to 120 metres behind it.
- **Not on the grid**: a car that has not driven off since the race started is not towed, as LFS gives it penalties for that.
- **The number**: 3 a race and in qualifying, any number in practice.
- **The price**: nothing, unless a project with a bank runs at once. Then a tow costs $150 of that money, $600 with the repair, paid as the car is moved. A driver without the money is not towed.

## With other projects
`LfsUIRunnerCon.exe tow.lfsproj cruise.lfsproj` runs it with `cruise`, whose money pays the tows. Any project can be the bank:

- it shares `bank`, an object with its `currency`;
- it gets the message `charge` with `{ ucid, amount, why }`, and answers `charged` with `{ ucid, paid }`.

| Command | Does |
|---|---|
| `/i tow` | the menu |
| `/i tow me` | a tow |
| `/i tow repair` | a tow with the repair |

## Languages
In host mode each player reads the screens and messages in the language of their LFS: English, Dutch, French, German, Greek, Norwegian, Spanish or Turkish. Without host mode LFS does not tell it, and the setting `LANGUAGE` counts.

## Screens
| Screen | Kind | Opens with | Shows |
|---|---|---|---|
| Offer | overlay | by itself | the offer, or the tow that is on its way; *Tow me*, *And repair*, *No* |
| Tow | menu | `/i tow` | the state, the tows left, who was towed last; for the host and admins the tows a race (1, 3, 5, any) and the offers on or off |

## Data
`options.json` in `tow.data\<server>` beside the project: the tows a race and the offers.

## The script
- **Places on the road**: `placeFor` (from `trackPosition` and the road's edges of `trackPath`), `isBusy`, `inTrouble`.
- **The bank**: `tellPrices`, `onShared`, `onProjectMessage`.
- **The tows**: `order`, `stepJob`, `finishJob` (`moveCar`), `offer`.
- **Texts**: `TEXTS`, each with its languages: for another one add its code (`fr`, `it`...) to each text and to the setting's list. `say` is a message of the service, `tell` what a driver's screens show.
- **Buttons and commands**: `towClick`, `repairClick`, `noClick`, `limitClick`, `offersClick`, `onCommand`.

## Test
The test (166 checks) puts a car on, beside and across the road of the test circuit: what is offered, where the car is put, the repair, traffic, the tows a race, what is refused, a bank that is paid, does not pay or goes away, the settings of the next run, a guest in host mode, and everything shown in each language.
