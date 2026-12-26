# The Discord project

Tells a Discord channel what happens on your server: the results of races, new lap records, and who was kicked or banned. It only writes there. It has no screens, and runs beside your other projects.

## Running
1. **In Discord**: open the channel's settings, *Integrations*, *Webhooks*, make a new one and copy its address (*Copy Webhook URL*). You need the right to manage webhooks there.
2. **In LfsUI Runner**: add `discord.lfsproj` to the list, and with it [laptimes](laptimes.md) for the records and [admin](admin.md) for the kicks. Open the *Settings* of `discord`, tick *May reach discord.com on the web* and paste the address.
3. *Run in LFS*, then type `/i discord Hello` in LFS: the line comes to the channel.

With the console: `LfsUIRunnerCon.exe discord.lfsproj laptimes.lfsproj admin=1`, once the settings are made in LfsUI Runner or LfsUI Studio.

It is meant for the LFS that hosts the server, in host mode. As a guest, or in single player, it tells the results you see there too, so take it off the list when they are not for your channel.

**Keep the address to yourself**: whoever has it can write to the channel. It is kept in `discord.data\<server>` beside the project, not in the project, and the log does not show it. If it got out, delete the webhook in Discord and make a new one.

## The settings
| Setting | At first | Does |
|---|---|---|
| *May reach discord.com on the web* | off | Without it nothing is sent |
| `WEBHOOK` | | The address of the channel's webhook. For a thread put `?thread_id=` and its number behind it |
| `SERVER` | | The name the messages come under, such as your server's: for several servers in one channel. Empty: the webhook's own |
| `RESULTS` | on | The results of races |
| `RECORDS` | on | New lap records, told by [laptimes](laptimes.md) |
| `KICKS` | on | Who was kicked or banned and why, told by [admin](admin.md) |

## What the channel gets
```
**Race on BL1, 5 laps**
1. Bob (XFG) 8:20.00
2. Eve (XRG) +3.21
3. Cem (XFG) +1 lap
Fastest lap: Eve 1:37.50
New XFG record on BL1: Bob 1:36.100 (-0.400)
Dan was kicked: bad language
```

- **Results** come when every car on the track has its result, 3 minutes after the last one, or when the race is ended or started again. Qualifying is not told, nor a race of AI drivers alone.
- **Names** come without their colours. One like `@everyone` calls nobody, and an address in one shows no preview.
- **Not too many**: news that comes together goes in one message, with at least 2 seconds between two. When Discord asks to wait, it waits.
- **When Discord does not answer** it tries again, after 10 seconds at first and 5 minutes at most, and keeps the last 200 lines. A line can come twice when only the answer was lost. What still waits when the project ends is lost.
- **When the webhook is gone**, or its address is wrong, it stops, and the log says so.

| Command | For | Does |
|---|---|---|
| `/i discord` | the host and admins | how many messages were sent, how many lines wait, or why nothing is sent |
| `/i discord <text>` | the host and admins | writes the text to the channel, under your name |

## With other projects
Any project can tell the channel something, with one line in its script:

```js
tellProjects("news", { kind: "championship", text: "Bob^8 leads with 45 points" });
```

- `text` is one line, of 300 characters at most; LFS's colour codes are taken out.
- `kind` says what it is. `record` and `kick` have a setting here, any other is always told.
- Without this project nobody hears it, and nothing else changes.

## Data
None of its own: only the settings, `settings.ini` in `discord.data\<server>` beside the project.

## The script
- **What goes to the channel**: `say` puts lines into the list, `post` sends what fits into one message, `onWebAnswer` decides whether it goes again. `plain` makes a text of LFS safe for Discord.
- **What other projects tell**: `onProjectMessage`.
- **Results of a race**: `onResult`, `stepRace`, `tellResults`.
- **The command**: `onCommand`, `stateText`.

## Test
The test (84 checks) looks at what would be sent, without sending anything: no permission, no address and wrong ones, news of other projects, long and many ones, Discord asking to wait, not answering, not taking a message and not knowing the webhook, the results of races of all kinds, and the command for the host, a guest and an admin.
