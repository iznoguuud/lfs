# The AI assistant

An AI assistant can make your project with you in [LfsUI Studio](LfsUIStudio.md): you say what you want, it changes the project, tests it in a simulated race, looks at the screens, and tries it in Live for Speed (LFS) when you let it. You watch in the studio, and can take over at any time.

The studio has no assistant of its own. It works with one you install, by your own account with its maker: Claude Code, Codex, Antigravity, GitHub Copilot, OpenCode, or [another one](#a-command-of-your-own).

- [Quick start](#quick-start)
- [What to ask for](#what-to-ask-for)
- [While it works](#while-it-works)
- [In Live for Speed](#in-live-for-speed)
- [What asks you first](#what-asks-you-first)
- [Sessions](#sessions)
- [Choosing the assistant](#choosing-the-assistant)
- [What it can reach](#what-it-can-reach)
- [Without the studio](#without-the-studio)
- [Converting a module of GIS Hub](#converting-a-module-of-gis-hub)
- [Coming from LFSLapper](#coming-from-lfslapper)

## Quick start
1. **Install one of these**, the version for the command line, and sign in to it once: [Claude Code](https://code.claude.com/docs/en/setup), [Codex](https://developers.openai.com/codex/cli), [Antigravity](https://antigravity.google/docs/cli/install) (Google's, `agy`), [GitHub Copilot](https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/install-copilot-cli) or [OpenCode](https://opencode.ai/docs). The studio finds it by itself; while there is none it says so, with a button that opens this page.
2. **Open your project and choose *Tools > AI assistant***. The studio saves the project, and the assistant opens in a console window of its own. For a new project choose *File > New project with AI*, also on the start page: that closes the project that is open, after asking to save it.
3. **Say what you want**, in your own words and language.

A new project gets a name from the assistant. It is saved in the folder new projects are kept in ([The files](LfsUIStudio.md#the-files)) and opened in the studio as soon as there is something to see.

## What to ask for
- "Add a menu that shows my best laps."
- "Make this button wider." It knows what you have selected in the designer, and which line or text in the script.
- "Why does the test fail?"
- "The menu looks crowded. Look at it and make it clearer."
- "Tell each driver in the chat when they beat their best lap, in their own language."
- "Try it in LFS: set up a race with three AI drivers on Blackwood, and look whether the lap times are shown."
- "I have no idea yet. Suggest something useful for my server."

Say how it should look or behave when that matters to you. What it cannot judge is how it feels to drive with it: that remains yours to try.

## While it works
- **You see everything at once.** The studio shows each change without a question, and a run in LFS goes on with the new script. Checks, tests and their results are in the messages for you too.
- **The project is read only for you meanwhile**, so that you do not both change it. A bar at the top says so. What you had not saved is saved first.
- **Take over with a click on the bar**, after a question. Going to another project or closing this one does the same. You can edit again at once, and the assistant changes nothing until you tell it to go on.
- **It sees** the project as you have it open, and your screens as pictures, as LFS shows them. Its model must be able to see pictures: OpenCode's free one cannot.
- **It waits** while the studio shows a dialog, runs a test or is paused in the debugger.

It works for one project: the one it was started on, or opened itself.

## In Live for Speed
The test shows most faults without LFS. For the rest the assistant can go into LFS itself.

**With your project**, through the studio, it can:

- run it in the LFS on this computer, which is started when it is not running, or on any other server of your [list](LfsUIRunner.md#connection-settings-serverini), a rented one too
- type the project's commands, click its buttons and type in them, as you would
- see what the project shows there, and take pictures of the LFS window on this computer

**Around your project** it can use LFS by itself, with the script `lfs.ps1` beside the programs:

- give LFS's own commands: choose a track, add AI drivers, start a race
- click in LFS's menus and press keys
- drive an AI driver's car round the track, past the others, so that there are laps and contacts to try your project with

Good to know:

- **Your mouse and your own car stay yours.** An LFS started for the assistant stays behind the window you work in, until you go to it. It drives AI drivers' cars only, unless you ask for more.
- **Your records stay as they are.** The assistant's run works on a copy of the project's data, which is deleted afterwards. Say so when you want to keep what it saves: it then asks for a run on the data itself. A run of your own, with F9, always is one.
- **The server you have chosen stays yours too**: after the assistant's run the studio is back on it.
- **Other people may be on a server.** In host mode every player there sees the project, and with your admin password LFS takes every command, `/kick` and `/ban` too. Say so when something must not happen. A project can send commands as well: look at what it does first.
- **Pictures of LFS** show the chat and the players' names. They go to the assistant's maker, as all it reads. The studio's messages tell of each one it takes through the studio.

## What asks you first
| What it is going to do | Who asks you |
|---|---|
| Change the project, or run a command on your computer | The assistant, unless it is in [*Auto mode*](#auto-mode) |
| Check, test, look at your screens | Nobody |
| Open another project, or show a change, when changes of yours would be lost | The studio |
| Run the project in LFS, use it there, take pictures of LFS | The studio, the first time for each project and server, with its address, whether it is in host mode, and whether the run is on a copy of your data |
| Start LFS | The studio, each time |
| Close LFS | Nobody, when it was started for the assistant. One you started yourself stays open, also once you have taken over |
| Use LFS's own commands and menus by itself | The assistant, unless it is in *Auto mode*. It is told to ask you once before the first command on a server where others may be: the studio cannot make sure of that |

What you allowed for a server counts until you close the assistant or take over. The studio asks again when that server's address or mode has changed, and before the first run on your real data.

## Sessions
- **It goes on where you left off.** *Tools > AI assistant* continues the assistant's last session on this project. While its window is open, it comes to the front.
- **Start afresh** with the assistant's own command in its window, `/new` in most. It still knows the project and its guide. Do that after an update of LfsUI too: an old session goes by what it was told then.
- **Close the window whenever you like.** The sessions are kept. It closes with LfsUI Studio, also while it works.
- **One assistant runs at a time.** One that is open for another project is closed first, after a question.
- **A folder has one last session.** When that was on another project, a new one begins. For an older one use the assistant's own list (`/resume` in Claude Code and Codex). OpenCode takes the last one of the whole git repository, when the folder is in one.

If the assistant has deleted the session since, it may say that there is none, or begin a new one by itself.

## Choosing the assistant
*Tools > Options...*, page *AI assistant*, lists those installed. The first one is used until you choose. When yours is not installed any more, the studio asks before it starts another.

### Auto mode
Off at first. With it Claude Code, Antigravity and OpenCode change files and run commands without asking you. It counts from the next start of the assistant.

It is grey for the others: Codex never asks, for GitHub Copilot type `/permissions assisted` in its window, and a command of your own has the mode you write into it. What it means for each is in the next section.

### A command of your own
*Own command* takes a command line, for another assistant or other settings. It must give the assistant the studio's tools, with `{tools}` or `{pipe}`:

| Placeholder | Stands for |
|---|---|
| `{prompt}` | The first instruction. Put it in double quotes |
| `{project}` | The project's file, without its folder |
| `{folder}` | The project's folder, where the assistant starts |
| `{app}` | LfsUI Studio's folder, with the guide and the examples |
| `{tools}` | A file with the settings of the studio's tools (an MCP server), as Claude Code and Copilot read them |
| `{pipe}` | For other assistants: the tools' MCP server is the command `LfsUIStudio.exe mcp={pipe}` |

It is always started as it is written, so it does not continue a session by itself. When its program is not found the studio asks before it starts it. A line of several commands (`&`) is not looked at.

## What it can reach
That depends on the assistant and its command line, not on LfsUI Studio. "The two folders" are the project's and LfsUI Studio's.

| Assistant | As it is at first | In auto mode |
|---|---|---|
| Claude Code | Its file tools work in the two folders only. It asks before it changes a file, or runs a command that could change something | A check of Claude's decides in your place. A command is not held to the two folders |
| Codex | Changes files and runs commands in the two folders without asking; Windows refuses it changes elsewhere. It can read other files | The same |
| Antigravity | Commands run in its sandbox, which reaches the two folders and no network. It asks before it changes a file and before anything outside the sandbox | Changes the project's files without asking, reads files anywhere, can add new ones elsewhere, and decides itself which safe commands may leave the sandbox |
| GitHub Copilot | Asks before it changes a file or runs a command | By `/permissions assisted` in its window |
| OpenCode | Asks before it changes a file, runs a command or reads the guide in LfsUI Studio's folder | Does everything without asking, anywhere on the computer: it has no check and no sandbox |

- **Keep projects in a folder of their own**: everything else in it is open to the assistant too.
- **Trust the project's folder** when it asks at first, not the one above it. The studio's tools work all the same.
- **A sandbox may keep it out of LFS.** What it does there through the studio works all the same.
- **Claude Code**: Shift+Tab in its window switches the mode. Your own settings and MCP servers of it are not used.
- **Antigravity**: auto mode needs a personal account, and a Windows with the sandbox (Windows 11 24H2, updated in August 2026 or later). Elsewhere it asks, without the sandbox before every command. The studio's tools are entered in its settings at the first start (in `.gemini` of your user folder) and stay there as the server `lfsui`, which shows as not connected without LfsUI Studio. `agy mcp remove lfsui` takes it out.
- **OpenCode**: until you connect a provider of yours it uses its own free service, which gets your project's text.

## Without the studio
You can also start an assistant yourself in LfsUI Studio's folder. It finds the guide for assistants there, [AGENTS.md](AGENTS.md): most read a file of that name by themselves, otherwise tell it to. For example:

> Write a project called `pitboard`: a HUD with my last lap, my best lap and the laps since my last pit stop, and a menu to reset them. Write its test and run it.

It tests with [LfsUI Runner Console](LfsUIRunnerCon.md#tests-and-tools) then. Without the studio's tools it sees your screens only as pictures its test makes, and nothing but the assistant itself asks you before a project runs in LFS.

## Converting a module of GIS Hub
[GIS Hub](https://gitlab.com/godot-insim/gis-hub) runs modules written in Godot. The assistant makes an LfsUI project of one: it reads what the module does and writes that anew, with screens you can change in the designer and a test. It has a guide for it ([FromGodot.md](FromGodot.md)), which also helps when you convert one by hand.

1. **Get the module's source**: its folder with the `.gd` and `.tscn` files, such as `modules\teleporter` of GIS Hub's own source. A module you have only as a `.pck` file is packed: ask its author for the source.
2. **Copy that folder** into the one new projects are saved in ([The files](LfsUIStudio.md#the-files)): `.projects` beside LfsUI Studio, or `LfsUI Projects` in your Documents. Not every assistant may read elsewhere.
3. **Choose *File > New project with AI*.**
4. **Ask for it**, with the folder's name: "Convert the module in the folder `mymodule`, by the guide FromGodot.md."
5. **Answer its questions.** It tells you what cannot come along: the module's page in GIS Hub's window, what needs a game engine (3D, particles, shaders), and files other than the project's own and those of LFS a script can read. It may ask for `InSim.txt`, LFS's description of its packets: copy it from the folder `docs` of LFS into the module's folder.
6. **Look at the result** as it appears in the studio: the screens (F12), the settings (*Project > Edit settings...*), and the test (*Run > Run test*).
7. **Try it in LFS** (F9). Only LFS shows whether places on a track are right, or whether it does what the module had it do.
8. **Take the copied folder away again.** The project does not need it.

A converted module is still its author's work: keep the licence the assistant puts into the project's readme when you pass it on. When a module has no licence, ask its author first.

The example project [teleporter](.projects/teleporter.md) was made from a module of GIS Hub; its readme lists what changed.

## Coming from LFSLapper
LFSLapper looks after a server by scripts of its own (`.lpr`). [What each does better](lfslapper-comparison.md) is worth a look before you change. Much of what the scripts do is ready here, so look at that first:

1. **What `LFSLapper.lpr` sets** is taken over by LfsUI Runner, *File > [Import from LFSLapper](LfsUIRunner.md#import-from-lfslapper)*. These (idle drivers, bad words, votes, tracks in turn, handicaps, entry by lap time, slow drivers, pit windows, speeding in the pit lane, controls) are settings of the projects [admin](.projects/admin.md), [laptimes](.projects/laptimes.md) and [drift](.projects/drift.md). [FromLapper.md](FromLapper.md#what-lfslapper-does-by-itself) has a table of them, and tells [what has no counterpart](FromLapper.md#what-has-no-counterpart): bans by IP address, mail and FTP.
2. **The lap records** come along with it, into [laptimes](.projects/laptimes.md#coming-from-lfslapper).
3. **Your own scripts** the assistant converts, in the steps for a module above: copy the `.lpr` files, with those they include, in the place of the module, and ask "Convert the script `myscript.lpr`, by the guide FromLapper.md."

**Try it first**: with [*Watch only*](LfsUIRunner.md#watch-only) LfsUI Runner runs your projects on the server beside LFSLapper and does nothing there. Its log tells what they would have done.

The scripts that come with LFSLapper are under the GNU GPL, version 3, and so is a project made from one.
