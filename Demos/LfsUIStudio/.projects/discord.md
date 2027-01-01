# The Discord project

Tells a Discord channel what happens on your server: the results of races, new lap records, a season's standings, who won a knockout or a duel, who was kicked or banned, and which cars touched, with a link that shows it. With a bot of your own it reads the channel too: chat between Discord and LFS, questions such as `!players`, and commands for your server. It has no screens, and runs beside your other projects.

## Running
1. **In Discord**: open the channel's settings, *Integrations*, *Webhooks*, make a new one and copy its address (*Copy Webhook URL*). You need the right to manage webhooks there.
2. **In LfsUI Runner**: add `discord.lfsproj` to the list, and with it those that tell it something: [results](results.md) for the results of races, [laptimes](laptimes.md) and [drift](drift.md) for records, [admin](admin.md) for kicks, [season](season.md), [knockout](knockout.md), [touge](touge.md), and [steward](steward.md) for contacts. Open the *Settings* of `discord`, tick *May reach discord.com on the web* and paste the address.
3. *Run in LFS*, then type `/i discord Hello` in LFS: the line comes to the channel.

With the console: `LfsUIRunnerCon.exe discord.lfsproj results.lfsproj laptimes.lfsproj admin=1`, once the settings are made in LfsUI Runner or LfsUI Studio.

It is meant for the LFS that hosts the server, in host mode. As a guest, or in single player, your projects tell it what you see there too, so take it off the list when that is not for your channel.

### To read the channel too
A webhook can only write. To read, Discord wants a bot, of which only its key is used: nothing has to run for it.

1. **Make the bot**: at `discord.com/developers/applications` choose *New Application*, then *Bot*. *Reset Token* shows its token once: copy it. Below, switch on *Message Content Intent*, without which Discord leaves the texts out.
2. **Invite it**: under *OAuth2* tick *bot*, and as its rights *View Channels* and *Read Message History*. Open the address it makes and choose your Discord server. For a private channel give the bot the right to see it there.
3. **In LfsUI Runner**: paste the token into `TOKEN`. Which channel it is the webhook tells.
4. Write something in the channel: it appears in LFS a few seconds later.

**Commands** are for nobody at first. Put the Discord users who may give them into `COMMANDERS`, by their user ID: in Discord switch on *Settings*, *Advanced*, *Developer Mode*, then right click the user and choose *Copy User ID*. A name does not do, as anybody can take one.

**Keep the address and the token to yourself**: whoever has the address can write to the channel, and with the token be the bot. They are kept in `discord.data\<server>` beside the project, not in the project, and the log does not show them. If one got out, delete the webhook in Discord and make a new one, or press *Reset Token* for the bot.

## The settings
| Setting | At first | Does |
|---|---|---|
| *May reach discord.com on the web* | off | Without it nothing is sent |
| `WEBHOOK` | | The address of the channel's webhook. For a thread put `?thread_id=` and its number behind it |
| `SERVER` | | The name the messages come under, such as your server's: for several servers in one channel. Empty: the webhook's own |
| `TOKEN` | | The token of your bot. Empty: the channel is not read |
| `READ_CHAT` | on | What is written in the channel appears in LFS |
| `TELL_CHAT` | off | What is written in LFS's chat goes to the channel. It needs no bot |
| `QUESTIONS` | on | Questions are answered in the channel |
| `COMMANDERS` | | Discord users who may give commands, by their user IDs: `123456789012345678, 234567890123456789` |
| `COMMANDS` | restart, qualify, end, clear, kick, spec, ban, unban, track, laps, msg | The commands of LFS they may give |
| `READ_EVERY` | 3 | Seconds between two looks at the channel |
| `LOOK` | cards | How it looks: `cards` with a colour and a table of the results, or `lines` of text |

**What the other projects tell** each of them decides, in its own settings: `TELL_NEWS` of [results](results.md) for races, of [laptimes](laptimes.md) and [drift](drift.md) for records, of [admin](admin.md) for kicks, of [season](season.md) for standings, of [knockout](knockout.md) and [touge](touge.md) for wins, all on at first; `TELL_CONTACTS` of [steward](steward.md) for contacts, off at first. This project writes whatever it is told.

## From the channel to LFS
| Written in Discord | By | Does |
|---|---|---|
| anything | everybody there | appears in LFS as `Discord Bob: good race!`, for all players of a server you host, else on your screen |
| `!players` | everybody there | who is on the server, and what they drive |
| `!track` | everybody there | the track, whether a race, qualifying or practice runs, and how many cars are on it |
| `!results` | everybody there | the results of the last race, when [results](results.md) runs too |
| `!help` | everybody there | these, and the commands. `!results` only while [results](results.md) runs |
| `!restart`, `!kick bob`, `!track BL1`... | those of `COMMANDERS` | the command of LFS, with `/` for `!`. The channel is told whether LFS took it |

- **What begins with `!`** is not shown in LFS's chat.
- **Commands** are LFS's own, so they are what LFS takes at that moment: `/track` in the race setup screen only. `/kick` and `/spec` want the LFS user name, which `!players` shows where it is another one. Each is in the log, with who gave it. A command that is not in `COMMANDS` is refused; think twice before you add `exit` or `insim`.
- **Bans**: `!ban bob 7` is for 7 days, `!ban bob` for 12 hours, `!unban bob` takes it back. The user name is LFS's here too; one that ends in a number needs the days, as `!ban Mr 5 0`, or the number is taken for them.
- **A long message** comes in three lines at most. Pictures and files are told as `[1 file]`. Bots are left out.
- **When it starts** it reads from then on, not what was written before. The same after a minute or more without an answer: a command would come too late.
- **When Discord refuses**, as for a wrong token or a channel the bot may not see, it stops reading, and the log and `/i discord` say why. News go on.

## What the channel gets
Each piece of news is a card: the results of a race with a blue edge, a record with a yellow one, a kick with a red one, a season's standings with a purple one, a win with a green one, a contact with an orange one, anything else with a grey one, and with its time, which everybody sees in their own time zone.

> **Race on BL1, 5 laps**
> ```
> 1  Bob  XFG       8:20.00
> 2  Eve  Super GT    +3.21
> 3  Cem  XFG        +1 lap
> ```
> Eve: 30 s penalty
> Fastest lap: Eve 1:37.50

and a contact:

> Bob and Eve touch, 43 km/h: Bob at fault
> [Watch](../LfsUIPlayer.md#show-a-contact-to-somebody)

Who has embeds switched off in their Discord does not see cards. For such a channel set `LOOK` to `lines`:

```
**Race on BL1, 5 laps**
1. Bob (XFG) 8:20.00
2. Eve (XRG) +3.21
3. Cem (XFG) +1 lap
Fastest lap: Eve 1:37.50
New XFG record on BL1: Bob 1:36.100 (-0.400)
Dan was kicked: bad language
```

- **In a table** a name has 18 letters at most, so that it fits on a phone.
- **Mods** have their names when [mods](mods.md) runs too, else their codes.
- **Names** come without their colours. One like `@everyone` calls nobody, and an address in one shows no preview.
- **Not too many**: news that comes together goes in one message, up to ten cards, with at least 2 seconds between two. What is longer than Discord takes, such as `!players` on a full server, comes in several. When Discord asks to wait, it waits.
- **When Discord does not answer** it tries again, after 10 seconds at first and 5 minutes at most, and keeps the last 200 pieces of news. One can come twice when only the answer was lost. What still waits when the project ends is lost.
- **When the webhook is gone**, or its address is wrong, it stops, and the log says so.
- **No results of races?** They come from [results](results.md): the log says after 10 seconds when it does not run.

| Command | For | Does |
|---|---|---|
| `/i discord` | the host and admins | how many messages were sent, how much waits, whether the channel is read, or why not |
| `/i discord <text>` | the host and admins | writes the text to the channel, under your name |

## With other projects
Any project can tell the channel something, with one line in its script:

```js
tellProjects("news", { kind: "championship", text: "Bob^8 leads with 45 points" });
```

- `text` is what is written, without LFS's colour codes: one line, or several with `\n` between them, of which the first is a title then. Each has 300 characters at most.
- `kind` says what it is. `results`, `record`, `kick`, `standings`, `win` and `contact` have a colour here, any other is grey. Whether to tell it at all is a setting of your project.
- **A link**: give `link`, and *Watch* under the text opens it. Only an address on `https://lfsui.io/` is taken, such as `contactLink` gives; any other is left out.
- **A table**: give `title`, `rows` and `notes` too, and the card has a table of the rows with the notes under it. Each row has as many texts, the first and the last are numbers; 50 rows at most. Give `text` all the same: it is what is written where `LOOK` is `lines`.

```js
const rows = [["1", "Bob", "45"], ["2", "Eve", "38"]];
tellProjects("news", { kind: "standings", title: "Winter cup", rows, notes: ["Bob won"], text: "Winter cup: Bob 45, Eve 38" });
```

- **An answer to a word**: share the same under a name with `!` before it, `setShared("!standings", { text: "Bob leads" })`, and `!standings` in the channel gets it, as `!results` does.
- Without this project nobody hears it, and nothing else changes.

## Data
None of its own: only the settings, `settings.ini` in `discord.data\<server>` beside the project.

## The script
- **What goes to the channel**: `tellChannel` puts a piece of news into the list, `post` sends what fits into one message, as cards (`cardOf`) or lines, `onWebAnswer` decides whether it goes again. `plain` makes a text of LFS safe for Discord.
- **What is written in the channel**: `listen` asks Discord every few seconds for what came after the last message, `heard` takes the answer, `readMessage` decides what a message is.
- **Questions and commands**: `ANSWERS`, `answer`; `onPacket` hears from LFS what became of a command (`ACR`).
- **What other projects tell**: `onProjectMessage`, and `writeNews`, which makes a card or lines of it: `tableOf` the table, `cardText` what is under it too.
- **The command**: `onCommand`, `stateText`.

## Test
The test (211 checks) looks at what would be sent, without sending anything: no permission, no address and wrong ones, news of other projects, long and many ones, tables of theirs, whole and wrong ones, Discord asking to wait, not answering, not taking a message and not knowing the webhook, news of several lines, all of it as lines and as cards, a table of 47 drivers, the command for the host, a guest and an admin, the channel read, questions, commands and who may give them, what Discord refuses, and the chat of LFS.
