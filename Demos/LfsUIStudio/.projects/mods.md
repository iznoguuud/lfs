# The Mods project

LFS tells a script only the code of a vehicle mod, such as `C52608`. This project asks LFS's web API for its name and gives it to the other projects that run at once: [laptimes](laptimes.md), [admin](admin.md), [discord](discord.md), [drift](drift.md), [season](season.md), [career](career.md), [touge](touge.md), [handicap](handicap.md), [safetycar](safetycar.md), [checkpoints](checkpoints.md), [coach](coach.md), [doppelganger](doppelganger.md) and [testbench](testbench.md) then show the name. It looks through all of LFS's mods too, for a player or for the menu of `admin`. It has no screens.

## Running
1. **At LFS**: log in at [lfs.net](https://www.lfs.net), open `lfs.net/account/api` and register an application there: *Redirect URI* `https://localhost` (LFS's page says that it is not needed, but without one LFS refuses the key), *Single Page Application* off. You get a client ID and a client secret, which is shown only once. Copy both, do not type them: `I` and `l` look the same there.
2. **In LfsUI Runner**: add `mods.lfsproj` to the list, beside the projects that are to show the names. Open its *Settings*, tick *May reach id.lfs.net on the web* and *May reach api.lfs.net on the web*, and enter the ID and the secret.
3. *Run in LFS*. As a mod comes onto the track, the log tells its name: `C52608: Super GT by Ann`.

With the console: `LfsUIRunnerCon.exe mods.lfsproj laptimes.lfsproj admin=1`, once the settings are made in LfsUI Runner or LfsUI Studio. It works the same with and without host mode, as a guest and in single player.

**Keep the secret to yourself**: it is kept in `mods.data\<server>` beside the project, not in the project, and the log does not show it.

## The rules
- **What is sent** is the ID and the secret, for a token, and with it the code of the mod.
- **Each mod is asked for once**, when somebody drives it or another project wants its name, and again after 30 days, as its author can rename it. One request goes at a time, with a second between two.
- **All mods** are asked for only when somebody looks for one, at most once a day: some 2,000 mods, 2 MB. Until then, and when LFS does not answer, what it told last is looked through. Mods their authors keep to themselves are left out.
- **A mod LFS tells nothing of** stays with its code. One that was taken away keeps the name it had.
- **When LFS does not answer** it tries again every 10 minutes; the log says so once. When the ID or the secret is wrong, or the application has no redirect URI, it stops, and the log says so.
- **Without the settings** nothing is asked for, and the names already known are given all the same.

| Setting | At first | Does |
|---|---|---|
| *May reach id.lfs.net on the web*, *May reach api.lfs.net on the web* | off | Without both nothing is asked for |
| `CLIENT_ID`, `CLIENT_SECRET` | | Of your application at `lfs.net/account/api` |

| Command | Does |
|---|---|
| `/i mods` | tells the mods on the track with their names, how many names are known, and why nothing is asked for |
| `/i mods super gt` | looks through all mods for these words, in the name, the author or the code: the first 8 of them, the most downloaded first |

## For other projects
The names are the shared value `carNames`, an object with the name for each code. One line gives a car's name, or its code where there is none:

```js
const carName = (car) => getShared("carNames")?.[car] ?? car;
```

- `onShared` tells when a name has come: fill the screens again there.
- Keep the code in what you save, and show the name.
- The names of mods that nobody drives now, such as those of a list of records, are asked for with the message `carNamesWanted`: `tellProjects("carNamesWanted", { cars: ["C52608"] })`.
- All mods: `tellProjects("modsWanted", { search: "super gt" })` is answered with the message `modsFound`, `{ search, mods: [{ car, name, author }], count, state }`, 80 mods at most of `count`. `state` is `""` for a full answer, `"asking"` when LFS is asked first and another answer follows, else why LFS gave no list.

## Data
`mods.data\<server>\data.db` beside the project, the table `mods`: `car` (the code), `name` (NULL when LFS tells none), `author` and `asked`, when it was asked for (ms since 1970). The table `list` has all mods as LFS told them last: `car`, `name`, `author`, `downloads`; `list.json`: when.

## The script
- **LFS's web API**: `want` puts a code into the list, `askNext` sends the next request, `takeToken` and `takeMod` take the answers, `fail` waits.
- **All mods**: `takeList` keeps them, `find` looks through them, `lookFor` asks LFS first when they are older than a day.
- **For the others**: `shareNames`, `onProjectMessage`.
- **The command**: `onCommand`.

## Test
The test (80 checks) looks at what would be asked for, without sending anything: no permission and no secret, a token and the mods one after the other, what others ask for, names kept for the next run and asked for again after a month, a mod that is gone or renamed, a token that has ended, LFS not answering, a wrong ID, and the list of all mods: asked for, looked through, kept, and without an answer.
