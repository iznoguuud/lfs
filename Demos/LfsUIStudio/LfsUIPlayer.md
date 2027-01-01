# LfsUI Player

Something went wrong on your server last night: a penalty for nothing, a vote that failed, a driver who says that he was hit. LfsUI Runner [recorded it](LfsUIRunner.md#recordings), when it was told to; LfsUI Player shows it to you again, as often as you like, without LFS.

You go to any moment, see where each car was and which menus and HUD a driver had before them, and read what everybody said and what your projects did.

- [Open a recording](#open-a-recording)
- [The window](#the-window)
- [Go to a moment](#go-to-a-moment)
- [The kinds of moments](#the-kinds-of-moments)
- [Look at a driver](#look-at-a-driver)
- [Who hit whom](#who-hit-whom)
- [Show a contact to somebody](#show-a-contact-to-somebody)
- [Zoom in the timeline](#zoom-in-the-timeline)
- [What a driver saw](#what-a-driver-saw)

## Open a recording

**No recording yet?** They are made by LfsUI Runner with *Run > Record* on, or by LfsUI Runner Console with `record=1` or its key S. It is off at first, so switch it on before the race you want to look at: [Recordings](LfsUIRunner.md#recordings).

Double click a recording, a `.lfsrec` file, or start LfsUI Player (its shortcut, or *Tools > LfsUI Player* in LfsUI Studio) and choose *File > Open recording* (Ctrl+O). It begins in the folder of the recordings, one for each server. *File > Reopen* and the arrow beside the button on the tool bar have the ten you opened last, wherever they are; *Clear recents* empties the list. *File > Open recordings folder* shows all recordings. Where they are is set in LfsUI Runner (*Tools > Options*, Recordings).

Three hours with 40 cars open in some two seconds. It opens at its last race. The title bar tells the server, the day and the time, the status bar which projects ran.

Today's file can be open while LfsUI Runner still writes it: what is added comes into the list and the timeline by itself, every minute.

A recording somebody else made works in the same way: it is that one file. One of another version of LfsUI may not be taken; then it says so.

## The window

| Part | Shows |
|---|---|
| *What happened*, at the left | The [moments](#the-kinds-of-moments), one below the other: who passed or hit whom, who typed or clicked what, who came and went |
| The race map | Where each car was at the time shown. The [mouse](#go-to-a-moment) tilts, turns and moves it |
| The driver's screen, beside the map | The menus and HUDs your projects showed to one driver at that time: [What a driver saw](#what-a-driver-saw) |
| The timeline, under the map | The recording from left to right, as in a video editor: the time of day and the races at the top, under them a mark for each moment. Hours in which nobody drove and nothing happened are only a narrow break. [Zoom in](#zoom-in-the-timeline) to see more of it. Drag the line over it to make it higher or lower |
| The status bar | The time shown, how far into the recording that is, how fast the time runs, the lap of the race, and how many cars |

All of them go together: wherever you go to a moment, the others follow.

Drag the lines between them to size them. To close a part, double click the line beside it, or drag it all the way, to either side: five dots stay at the edge, and a click there opens the part again. The window opens again where you closed it, with its parts as you left them.

The recording does not tell which project sent a message or a command, so those are marked *Projects*. The scripts' lines have the project's name, and a script's error is one of the *Errors*.

*Theme* on the title bar has the [themes](LfsUIStudio.md#theme) of the windows, each with its colours, and *Tinted panes*: one choice for LfsUI Studio, LfsUI Runner and LfsUI Player. *Themed message boxes*, on at first, is of LfsUI Player alone and works at once: without it they are in Windows' own colours. A theme comes with the next start; *Restart* starts the player again at once, with the recording that is open.

## Go to a moment

- **Click in the timeline**, or drag along it.
- **Click a row** in the list.
- **From race to race**: *Play > Previous race* and *Next race*. The cars are on the grid then.
- **Let the time run** with *Play* (Space). The double arrows on the tool bar, *Slower* and *Faster*, change the speed step by step, from a quarter to 300 times as fast. The status bar tells it, such as `10x`. Over hours without anybody it goes at once.

| Key | Does |
|---|---|
| Space | *Play* and *Pause* |
| Ctrl+Down, Ctrl+Up | *Slower*, *Faster* |
| Ctrl+Left, Ctrl+Right | The moment before, the next one, of those in the list |
| Ctrl+Shift+Left, Ctrl+Shift+Right | The race before, the next one |
| Left, Right | 10 seconds back, 10 seconds on |
| Ctrl+F | To the field over the list |
| Ctrl+L | *Copy link to contact* |
| Ctrl+O, F1 | *Open recording*, *Help* |

**To find something** type it into the field over the list: a driver, a command such as `/spec`, a word somebody said. List and timeline keep only what has it, and a driver of that name is [chosen](#look-at-a-driver). Esc empties the field.

**Too many marks?** A click on a name at the left of the timeline takes [its kind](#the-kinds-of-moments) away, another one brings it back.

On the map the wheel zooms, a drag moves it, the right button tilts and turns it, a double click fits it into its place again.

## The kinds of moments

Each has its row in the timeline, and a colour there and in the list:

| Row | Shows |
|---|---|
| *Race* | Races, qualifyings and practices as they begin, who finishes in which place, votes |
| *Laps* | Every lap with its time |
| *Places* | Who passes whom in a race, and for which place, once that has lasted a second. A car passed while it is in the pits is there too |
| *Pits* | Into the pit lane, what for, and out of it; stops, and how long they took |
| *Flags* | Who has the blue flag, and who is behind; who causes a yellow one |
| *Contacts* | Cars that touch, and objects that are hit |
| *Off track* | Cars that leave the road, hit a wall, are too fast in the pit lane or are reset |
| *Penalties* | LFS's penalties, kicks and bans, and the commands of your projects that give them |
| *Players* | Who comes and goes, joins the race, goes to the garage |
| *Messages* | The chat, and what your projects wrote to the players |
| *Commands* | What was typed as a command, and clicks on your projects' buttons |
| *Errors* | What went wrong in a script |
| *Scripts* | What your projects wrote to their log, such as why the steward gave points for a contact |
| *LFS* | What LFS wrote on its own console, such as what the server announces |

**_Off track_, _Scripts_ and _LFS_ are off at first**, as there are very many of them. A click on their name shows them, in the list too. The player remembers which kinds you show for the next time you start it. The field over the list finds only what is shown: to look for a line of a script click *Scripts* first.

**Rows you never need** go away in *Tools > Options*, Timeline: only the checked ones are in the timeline, and the others have more room. The moments of a row that is gone are not in the list either. Check it again and they are back. This is kept too.

## Look at a driver

The box on the tool bar has all who were there at that time, the AI drivers last. **Choose one there, or click a car on the map**:

- the car is yellow, with the line it drove;
- once you have zoomed in, the map goes along with the car. Drag the map away and it stays where you leave it; a double click shows the whole track again;
- beside the map is [what that driver saw](#what-a-driver-saw). AI drivers have no screen.

The list stays whole, as others have their part in what happens to a driver. For the lines of one driver alone type the name into the field over the list.

## Who hit whom

**Click a contact** in *What happened*. The time goes to 5 seconds before it and runs at half the speed until 3 seconds after it, and the map goes close to the place:

- each of the two cars has a colour and its driver's name; the line in that colour is the way it came and went;
- the other cars stay as they are, with their speed.

Click it again to see it once more. Ctrl+Right goes to the next contact when only contacts are in the list: click the other names at the left of the timeline away, or type `touch` into the field over the list. Wheel and drag bring the map closer, *Slower* on the tool bar makes it slower still.

Any other moment takes you back to the whole track. *Play* at the end of a contact goes on from there. An object that was hit is shown in the same way, with the one car.

The recording has the cars ten times a second. At 200 km/h that is a place every 5 metres, so it shows well who changed the line and not by how many centimetres they touched.

## Show a contact to somebody

A driver wants to see why they got a penalty, a league its steward's proof. Click the contact, choose *Play > Copy link to contact* (Ctrl+L, or the right mouse button in the list or on the map), and paste the link into Discord or wherever you like.

Whoever opens it sees the contact in their browser, on a phone too: both cars on their piece of road from 5 seconds before to 3 seconds after, where on the track it was (metres after the finish line, sector, bend), how fast each was and what the drivers did as they touched (throttle, brake, front wheels), slowly and as often as they like. They need neither LFS nor LfsUI, nor the recording.

- **All of it is in the link itself**, which is why it is long, some 300 to 1300 characters. Nothing is uploaded, and no server keeps it. In Discord write it as `[the contact](link)` to have only the words; that works in the messages of bots and webhooks.
- **It cannot be taken back.** Whoever has the link sees the names of the drivers in the contact, what they did as they touched, the track, the date and the time. LFS user names, the chat and the other drivers are not in it.
- **A link is only as true as whoever made it**: it can be written by hand like any other text. The recording is the proof.
- On an open track, such as South City's open one, the link has the cars without the road. The same when LFS is not on the computer you make it on.
- A later version of LfsUI may make links of another kind. The page then no longer shows the old ones, and says so.

## Zoom in the timeline

In a long evening the marks stand close together. The bar under the timeline is the whole recording, its darker part what you see of it:

| Do | To |
|---|---|
| Drag an end of the darker part | Zoom in and out |
| Drag its middle, or click beside it | Move along the recording |
| Double click the bar | See the whole recording again |
| Ctrl+wheel | Zoom in and out where the mouse is |
| Wheel | Move along |
| Plus, Minus, 0, after a click in the timeline | Zoom in and out at the time shown, see the whole recording |

The closest shows ten seconds. While the recording plays, the timeline turns the page as the time reaches its edge.

## What a driver saw

The picture beside the map shows the buttons of LFS that your projects had on a driver's screen at the time shown, as LFS drew them and in the driver's language. So you see what somebody means who says that a menu did not open.

- **Whose**: choose one of the players on the server in the box on the tool bar, or type the name into the field over the list: that driver's screen comes by itself. At first it is the one who got the most buttons.
- **How large**: the whole screen, in the shape of the room it has, which it fills; drag the line between the map and the screen for more room. A double click zooms to the buttons, another one shows the whole screen again.
- **Zoom and move**: as in the Screen designer of LfsUI Studio. Ctrl+wheel zooms, a drag moves the screen; Ctrl+Plus, Ctrl+Minus and Ctrl+0 (the whole screen) work after a click on it.
- *No menu or HUD*: your projects showed that driver nothing then. *Not on the server*: they had not come yet, or had gone. AI drivers have no screen.
- Without [host mode](LfsUIRunner.md#host-mode) your projects reach this computer's player alone, and only that screen has something on it.
- Not in it is what LFS itself shows, and what a script draws over LFS, such as the dials of `dash`: that is on this computer only and not in the recording.
