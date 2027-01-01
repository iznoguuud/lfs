# Recordings

A run recorded, and shown again without LFS. Part of the [documentation](../DOCUMENTATION.md).


A program links these components in the Object Inspector:

| Component | What it does | Linked by |
|---|---|---|
| `TLfsGameRecorder` | Records what LFS sends into the file of the day, from `Start` to `Stop`, at any time: `Recording`, `Finish`, `Folder`, `FlushMinutes`, `KeepDays`, `Made`; with `AutoRecord` each connection, by itself | `Runner`, a `TLfsUIProjectRunner`, or `Game` alone |
| `TLfsGamePlayer` | Shows any moment of a recording: `Open`, `MoveTo`, `Playing`, `Speed`, `GoNext`, `GoPrevious`, `ShowMoment`, `Contact` with `Paths` and `ContactLink`, `ShowRace`, `GoNextRace`, `GoPreviousRace`, `Find`, `Kinds`, and the driver looked at (`Watched`) with the buttons on their screen (`Screen`) | Nothing: it is the `Game` of a `TLfsRace` |
| `TLfsTimeline` | A ruler with the time of day and the races, under it a row of marks for each kind in `Rows` (all at first), which share its height; goes where it is clicked. A click on a name switches `Kinds`. `Zoom`, `ZoomIn`, `ZoomOut`, `ZoomToFit`: a part of the time in view, by a bar under the rows. Empty hours are a narrow break. The rows are dark on a dark `Color` | `Player` |
| `TLfsMomentList` | The moments of `Kinds`, one below the other; the last one up to the time shown is selected. A virtual list box that draws its rows (`DrawItem`): what Windows scrolls or draws by itself is held back (`Hold`, `Release`) and painted in one go | `Player` |
| `TLfsScreenView` | The buttons the player `Watched` had on the screen: fitted, zoomed and panned as in the designer (`TLfsScreenControl`); `ZoomToButtons`, which a double click does | `Player` |

`TLfsGamePlayer` is a game ([Games and followers](game.md#games-and-followers-tlfsbasegame-ilfsgamefollower)), active while a recording is open: a `TLfsRace` whose `Game` it is, and a race map on that, show the recording as they show LFS. So do several races. One linked meanwhile has its cars from the next jump on.

**The recording** (`LfsUIRecording`)
- `TLfsGameRecorder` follows its `Runner`, or its `Game` alone, from when it is linked. `Start` can come at any time; `Stop` or the end of the connection (`OnEnds` of the writer) ends the recording. With `AutoRecord` it begins with the first packet of each connection, or at once when it is set in one; taken back it ends. Linked to one that is connected already it asks LFS who is there.
- **What is there** (`TLfsUIRecordingState`) is kept up all the time: the connection, the last `IS_STA`, the players, the cars, the buttons on the screens (`TLfsShownButtons`), the projects' names. A recording begins with it (`rkState`), as answers to requests, so that nobody seems to come then.
- `KeepDays` is seen to at each `Start` (`DropOld`), not only as a day's file begins.
- The recordings of every program go into the folder `.recordings` beside it (`LfsUIRecordingsFolder`), unless `Folder` names another; `LfsUIRecordingsIn(Folder)` makes either whole. There is a file for each day in a folder of the server, `2026-12-28.lfsrec`: all recordings of the day go into it, one behind the other. A program that finds it written by another one takes `2026-12-28 (2)`.
- **What is in it**, each with its moment (`LfsClockMoment`): packets of InSim, OutGauge and OutSim, lines typed at the program, projects that come, are switched or read again; what the projects do: the packets sent, the scripts' lines and errors.
- **At the real connection**, not at each project's. So a recording is of all the projects of the run.
- **How often**: cars (all packets of an update or none), OutGauge and OutSim ten times a second at most (`IsDue`), however often LFS sends them.
- `TLfsUIRecordingWriter` writes it: a `TLfsTap` of the runner's `Game`, also as that is another or gone meanwhile (`FollowGame`), which the runner tells the rest (`TLfsUIShared.Note`).
- **A project's number** (`TLfsUIProjectRun.Number`) is its own while it is in the list, wherever it stands: a recording names it so.
- **It can come from anybody**: numbers that cannot be are refused (`LfsUIRecordingDamaged`). A folder of LFS on another computer is left out (`LfsUIReadConnection`): only to look there would log in to it.
- **Not in it**: the admin password and IP addresses (`IS_NCI`).
- `LfsUIRecordingFormat` is another one when the file is written otherwise: an older recording is refused then.
- **The cars** of `IS_MCI` are nearly all of a recording. `TLfsUICarColumns` writes what each does otherwise than foretold from its last two updates, a column for each byte of a car, which zlib packs to some 40 % of the packets as they are.
- **The time** of a recording is the time of day (UTC) as it began, and goes on by the ticks: Windows' time set meanwhile does not turn it back. With the first record of another day the next file begins.
- **`OnNeedFile`** of the writer asks for a file: at the connection, on another day, and again every `FlushMinutes` while none could be made. The log tells that once.
- **`KeepDays`** has the oldest files deleted as a day's begins (`DropOld`): by the days there are, not by the calendar, and only files with a name the recorder gives (`DayOf`). 0, the component's own value, keeps all.
- **Added to a file** (`StartFile`) it begins with a head and what is there. A last block that a program could not write to its end is cut off before (`WholeSize`).
- **Each block stands alone**, so a jump reads from any of them. `TLfsUIRecording.Next` gives the packets that were taken as LFS sent them, byte for byte.
- **Blocks** packed with zlib, of four seconds or 256 KB, collect in memory (`FPending`). Every `FlushMinutes` (1) and at the end a thread of its own (`TFlush`) writes them, so that a slow disk holds nothing up; it tells a window as it is done. A program ended from outside loses what was not written yet.
- The file is made, with its head and what is there, by `Start` itself: an exception when it cannot. What cannot be written later is told once (`OnLog`), stays in memory and goes with the next flush; the file is put back to where it was before. `Finish` waits for the thread.

**The player** (`LfsGamePlayer`)
- No script runs: the recording has all that LFS sent and all that the projects did.
- `Open` reads the file once and makes `Moments` (of the kinds `TLfsMomentKind`, `LfsMomentNames`), `Races` and `Gaps`. The names of drivers and buttons are followed meanwhile.
- **A file still written** is read on every two seconds (`LookForMore`) by a reader of its own that stays at the end (`FReader`). The views are told (`pcGrown`) and stay where they are.
- **A gap** (`FindGaps`) is five minutes or more without a car on the track and without a moment. `Playing` goes over it; the timeline squeezes it (`Squeeze`): its places are At's without what the gaps lose (`PlaceOf`, `AtOf`).
- **A contact** (`ShowMoment`) is looked at from 5 s before to 3 s after it (`LfsContactBefore`, `LfsContactAfter`) at half the speed. `Paths` has where its cars were, read for it alone (`ReadPaths`).
- **When a contact was**: LFS tells of it some half a second later. All goes by `ContactAt`, when the car that drove farther was at the place LFS gives for it (`LfsContactTime`): one that stands is there all the time.
- **A contact as an address** (`ContactLink`, `LfsUIIncidentLink` of `LfsUIIncident`): what happened, the ways, heights and headings of its cars ten times a second, what the drivers did as they touched, where on the lap it was (metres, sector) and the road beside them, packed behind the `#`. The format is told at the top of that unit; the page at `LfsIncidentPage` reads it, so a change goes into both, with another `IncidentFormat`.
- A car's way in it ends where the car was away or put somewhere else (`MostApart`, `MostMoved`). The road comes from the track's path (`TLfsTrackPath`), without that of a bridge over it; an open track has none.
- **Around a contact** `GoNext` goes from the contact, not from the time shown. Any time beyond, or playing on from its end, leaves it, with the speed there was, and stands still if it did. The views are told once the new time is there (`DropContact`).
- **A race** is shown from a second after its start (`ShowRace`): LFS takes the cars away with the start and tells of those on the grid then.
- **A step on** gives the followers the packets between, as one batch. **A jump** goes to the last block of the file three seconds before (`TLfsUIRecording.Mark`, `ReturnTo`), gives the packets that stay in force (`FStanding`: connections, players since the last race start, the last track) and those from there on.
- Before a jump, and where a connection of the recording begins or ends, `StartAnew` has whatever follows the player forget who was there.
- A race start itself is not given again at a jump: the race would tell its views of no car, and a map forget its zoom. The last blocks stay unpacked (`TLfsUIRecording`).
- **Many moments** (`LfsManyMoments`): cars beside the road and resets (`mkOffTrack`: `IS_HLV`, `IS_CRS`), what the scripts wrote to the log (`mkScript`) and LFS on its own console (`mkLfs`, `MSO_SYSTEM`). `Kinds` leaves them out at first. They end no gap.
- **Who passes whom** (`mkPass`, `TLfsPlaceWatch`) is told by no packet: it comes from the places in `IS_MCI`, in a race alone (`IsRace`). Two cars that change places are a pass once that has held for a second (`PassHolds`), told at the time it began, so it goes in before moments that came meanwhile (`Add`).
- A car that is seen first, leaves, goes to the garage or has finished (`IS_FIN`) passes nobody. The first 3 s of a race are left out (`PlacesFrom`): LFS puts the cars on the grid then.
- **The same again** within 3 s, a flag, a violation, a contact of the same cars, is no moment (`IsAgain`, by `TLfsRepeats`).
- **The driver looked at** (`Watched`) has the car in view, by the connection or, an AI driver, by the car (`WatchedIn`). `Find` chooses one whose name has the text.
- `Find` and `Kinds` choose `ShownMoments`. The car in view: the followers get the last `IS_STA` again with that car in it (`ViewFound`). A view is an `ILfsPlayerView`, told of each change.
- **The screen of a player** (`Watched`, by the name; `Screen`): `Open` keeps every packet about buttons in one block of memory (`FButtonLog`), one that takes them away where a connection comes, goes or clears them. `ShowScreen` goes on in it, or from its beginning after a step back or for another player, and takes those of the one connection.
- **On a guest's computer** connection 0 is the host elsewhere, but buttons for 0 are on the guest's own screen: it is the connection LFS calls not remote (`FindGuest`, `AtScreen`).
- **Who was there**: a `TLfsPlayerStay` for each time somebody was on the server (`FStays`) or a car on the track (`FCars`), with every name they had. So one who took another name is found under both.
- `TLfsShownButtons` (`LfsUI`) knows which buttons are on whose screen by a program's packets, for the player and the LFS Emulator. `LfsDrawButtons` draws them.
- 20 minutes with 40 cars open in 0.2 s; the slowest of 41 jumps took 3 ms.
- **A drag in the timeline** goes by the screen's refreshes (`TLfsFrameTimer`, `DragOn`), not by the mouse's moves, and paints all that follows the time (`LfsPaintWindows`): Windows paints only when no message waits.
- **The timeline's view** (`FFrom`, `FLong`, set by `SetView` alone) follows the time shown: a page further while it plays, to the middle after a jump, along the edge in a drag (`Follow`). `LfsZoomStep` and `LfsZoomKey` (`LfsTypes`) are `TLfsScreenControl`'s too.
- Give a race that follows it the `UpdateInterval` 0: a step is one batch of packets.
- **Tracks** are read from the `LfsFolder` of the player, else from the one the recording names when this computer has it, else as for a `TLfsGame`.
