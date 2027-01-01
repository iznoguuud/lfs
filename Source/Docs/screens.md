# Buttons and screens

LFS's buttons, the layouts made of them and their designer, and the project that holds the screens. Part of the [documentation](../DOCUMENTATION.md).

- [Buttons](#buttons-lfsui)
  - [A button](#a-button-tlfsbutton)
  - [Sending](#sending)
  - [Managed buttons](#managed-buttons)
  - [Events](#events)
  - [XML layouts](#xml-layouts)
  - [Helpers for components](#helpers-for-components)
- [Designing layouts](#designing-layouts)
  - [The layout](#the-layout-tlfsuilayout)
  - [The design surface](#the-design-surface-tlfsuidesigner)
  - [The inspector](#the-inspector-tlfsuiinspector)
  - [The tree](#the-tree-tlfsuitreeview)
  - [LFS's letters](#lfss-letters-lfsletters)
- [Project](#project-tlfsuiproject)
  - [Screens](#screens-tlfsuiscreen)
  - [Actions](#actions)
  - [Checks](#checks)
  - [The project file](#the-project-file-lfsproj)
  - [Who is told of a change](#who-is-told-of-a-change)

## Buttons (LfsUI)

`TLfsUI` covers InSim's button protocol (`IS_BTN`, `IS_BTC`, `IS_BTT`, `IS_BFN`). It can keep the buttons it shows ("managed" buttons), show them again and pass clicks to each one's own handler. The LfsUIDemo demo shows every feature.

UCID 0 is the local computer, 255 every connection. A program that is no host control system should set `AF_ISF_LOCAL`: its buttons are local, and SHIFT+B hides them instead of SHIFT+I. `TLfsGame.Host` is that flag turned round: `True` for a host control program.

`ELfsUI` is raised for a ClickID above 239, `Send` on a button that is not managed, and an XML handler the owner does not have.

### A button (`TLfsButton`)
- **Packet fields**: `ClickID` (0 to 239), `Left`, `Top`, `Width`, `Height` (0 to 200), `Style` (`ISB_` flags), `TypeIn`, `Inst`, `ReqI` (default 1, comes back in clicks), `Text`.
- **The same, one by one**: `Color` (`bcLightGrey`, `bcTitle`, `bcUnselected`, `bcSelected`, `bcOk`, `bcCancel`, `bcText`, `bcUnavailable`), `Align`, `Clickable`, `Light`, `Dark`, `MaxChars` (to type in, at most 95), `InitText` (the dialog starts with the text), `AlwaysOn` (on every screen of LFS).
- `Caption` is the type-in dialog's. Caption and text share 240 bytes.
- `Tag` and `Data` are the program's. `Assign` copies the packet fields, texts and `Tag`.
- A managed button also has `UI`, `UCID`, `OnClick`, `OnType`, `Send`, `SendText` and `Delete`.

### Sending
| Method | Does |
|---|---|
| `CreateButton(...)`, `SendBTN(Button, UCID)` | Sends a button that is not kept; with `FreeOnSend` it is freed then |
| `SendText(ClickID, Text, UCID)` | Changes only the text. Use it to answer a typed text |
| `DeleteButton`, `DeleteButtons`, `ClearButtons` | Deletes one, a run of ClickIDs, or all of this program |
| `SendBFN` | The raw packet; the managed buttons it deletes are freed too |
| `HideButtons(UCID)`, `RequestButtons(UCID)` | Takes them off the screen, as SHIFT+B does, and brings them back |

### Managed buttons
- `Add(UCID, ClickID, ...)` keeps a button and returns it unsent: set it up, then `Send`. It replaces the one with that ClickID on that connection.
- `Find(UCID, ClickID)`, `FreeClickID(UCID, First)` (-1 when all are used), `Buttons[]`, `ButtonCount`, `SendButtons(UCID)`.
- They are freed when deleted, replaced, when their connection leaves, and on a disconnect. Look them up with `Find`; do not keep references.
- `AutoRestore` (default true) shows them again after SHIFT+B or SHIFT+I, after a reconnect, and on a new connection.

### Events
- `OnClick(Sender, UCID, ClickID, CFlags, ReqI)`: a click, with `ISB_LMB`, `ISB_RMB`, `ISB_CTRL`, `ISB_SHIFT` (`LfsClickFlagsText` as text).
- `OnType(Sender, UCID, ClickID, Text, ReqI)`: Enter in a type-in dialog. Such a button sends no click.
- `OnClear`, `OnRequest`: the user hid the buttons, or asked for them again.
- `OnEvent`: clicks and texts alike.
- The managed button's own handler runs first. A handler may delete its own button.

### XML layouts
`SendUI(Xml, Args, UCID, Managed)` sends every `<element>`, at any depth. Positions and sizes are in half units (0 to 400).

- **Attributes**: `id`, `left`, `top`, `width`, `height`, `text`, `bstyle`, `typein`, `caption`, `inst`, `reqi`, `tag`.
- **Applied over them**: `color` (a name such as `title`, `ok`, `cancel`, or 0 to 7), `align` (`left`, `center`, `right`), and `click`, `light`, `dark`, `inittext`, `alwayson` (`1`, `true` or `yes`).
- **Placeholders**: `{name}` in `text` and `caption` is filled from `Args` (name, value pairs).
- **Handlers**: with `Managed`, `onclick` and `ontype` name published methods of the component's owner (`TLfsButtonClickEvent`, `TLfsButtonTypeEvent`).
- **LfsUI Studio's own**: `type`, `anchors` and a `<group>` around elements; `SendUI` passes over them and sends a group's elements as any others.
- `TLfsButton.ReadXML` and `WriteXML` read and write one button's attributes.

```xml
<layout>
  <element id="100" left="230" top="80" width="160" height="80" dark="1"/>
  <element id="101" left="236" top="84" width="148" height="16" color="title" text="{title}"/>
  <element id="103" left="236" top="118" width="148" height="14" dark="1" click="1" color="text"
    caption="A message for the log" typein="60" text="Click to type" ontype="LayoutTyped"/>
  <element id="105" left="312" top="138" width="72" height="16" dark="1" click="1" color="cancel"
    text="Close" onclick="LayoutCloseClick"/>
</layout>
```

A layout sent from Delphi:

```pascal
// {title} is replaced; with Managed the buttons call the form's CloseClick
LfsUI1.SendUI(LoadedXml, ['title', 'Hello'], 0, true);
```

The files are plain XML, readable elsewhere too. A C# example that prints the elements with their nesting:

```csharp
using System;
using System.Xml.Linq;
using System.Collections.Generic;

class Program
{
    static void Main(string[] args)
    {
        PrintElements(XElement.Load(args[0]).Elements("element"), "");
    }

    static string Attr(XElement element, string name, string missing = "")
    {
        return (string)element.Attribute(name) ?? missing;
    }

    static void PrintElements(IEnumerable<XElement> elements, string indent)
    {
        foreach (var element in elements)
        {
            // Half units: LFS units are these divided by 2
            Console.WriteLine($"{indent}{Attr(element, "type")} id: {Attr(element, "id")}, " +
                $"left: {Attr(element, "left")}, top: {Attr(element, "top")}, " +
                $"width: {Attr(element, "width")}, height: {Attr(element, "height")}, " +
                $"bstyle: {Attr(element, "bstyle")}, text: {Attr(element, "text")}, " +
                $"typein: {Attr(element, "typein", "0")}");
            PrintElements(element.Elements("element"), indent + "  ");
        }
    }
}
```

### Helpers for components
- `TLfsUIShown` keeps what LFS shows on one connection. `Show(UI, UCID, Buttons)` sends only what changed: deleted buttons, changed ones, or only a text.
- `TLfsUI.OnPacket` gives every packet of its `Game`, behind what the buttons do with it; the game's own `OnPacket` comes before.
- `LfsExpandPlaceholders`, `LfsOwnerMethod`, `LfsFindValue`, `LfsAttr`, `LfsNewXMLDocument`, `LfsXMLBytes`, `LfsSaveXMLDocument`, `LfsFreeClickID`, `LfsFileTitle`, `LfsTempFolder` and `LfsProgramFile` are shared by the LfsUI units.

## Designing layouts

Three palette components edit a `TLfsUIProject`: `TLfsUIDesigner`, `TLfsUIInspector` and `TLfsUITreeView`. Each links to it by `Project`, as data controls do to a dataset. They show the layout of its `Edited` screen, share its selection and follow every change, with no code on the form. With the project's `ReadOnly` they show and select, but change nothing; the program's own code still can.

```pascal
// Views over a project on a form (or set at design time)
LfsUIDesigner1.Project := LfsUIProject1;
LfsUIInspector1.Project := LfsUIProject1;
LfsUITreeView1.Project := LfsUIProject1;
LfsUIProjectRunner1.Runnable := LfsUIProject1;  // shows the screens in LFS while the runner is connected
LfsUIProject1.LoadFromFile('menu.lfsproj');
LfsUIProject1.Edited := LfsUIProject1.Screens.Find('Main');  // the views show its layout
LfsUIDesigner1.Tool := dtButton;  // the next drag adds a button
...
LfsUI1.SendUI(LfsUIDesigner1.Layout.ToXML, [], 0);
```

A view of your own descends from `TLfsUILayoutControl` (`LayoutChanged`, `SelectionChanged`), or holds a `TLfsUILayoutLink` whose `Source` is the project.

### The layout (`TLfsUILayout`)
It works without any view: for tools, tests, or a server that makes layouts.

- **Elements** (`TLfsUIElement`, a `TLfsButton`): `Kind` (panel, button, text), `Parent`, `Children`. ClickIDs are unique: `Add` and `Paste` take free ones.
- **Reserved**: the IDs of other layouts shown with this one. New elements leave them out, `SetID` refuses them, `Clashes` counts the elements that have one, `FreeClashes` gives them free ones as one change.
- **Changes** go between `BeginUpdate` and `EndUpdate`. The outermost `EndUpdate` records the undo step, tells the views, then calls `OnChange`.
- **Selection**: `Select`, `SelectList`, `Toggle`, `SelectAll`, `GetTopSelection`; `OnSelectionChange`.
- **Commands on it**, each an undo step: `DeleteSelection`, `BringSelectionToFront`, `SendSelectionToBack`, `AlignSelection(Horizontal, Vertical)`, `MoveElements`.
- **Anchors** (`akLeft`, `akTop`, `akRight`, `akBottom`) say what happens when the panel is resized: with both edges of an axis an element stretches, with neither it keeps its place in proportion. `Resize(R)` applies them inside; `SaveBounds` and `RestoreBounds` let a drag start afresh.
- **Clipboard and files**: `CopyToClipboard`, `CutToClipboard`, `PasteFromClipboard` (its own format, and as text), `LoadFromFile`, `SaveToFile`, `ToXML`, `Paste`, `ReadXML`, `WriteXML`, `Modified`.

### The design surface (`TLfsUIDesigner`)
It draws the layout as LFS does: the 200 x 200 units on a screen of `AspectRatio`, LFS's colours and text sizes, in LFS's own letters.

- **Tools** (`Tool`): `dtSelect`, `dtPanel`, `dtButton`, `dtText`, added by a drag or a click.
- **Mouse**: click, Shift+click and band selection; a drag moves, the handles resize; an element dropped in a panel becomes its child. A click on a group's element selects the group, a double click goes into it.
- **Keys**: arrows move by a unit, Shift+arrows resize.
- **Snapping**: to the grid (`SnapToGrid`, `GridSize`) and to other elements' edges, centres and text baselines (`SnapLines`, `SnapDistance`). Alt turns it off.
- **Zoom and pan**: Ctrl+wheel, Ctrl+Plus, Ctrl+Minus, Ctrl+0; `Zoom` (1 fits, up to 8). The middle button or Shift+drag pans; the cursor is `crSizeAll` meanwhile, and while Shift is held where a drag would pan.
- **Shown**: `ShowIDs`; clashing IDs in red; `SetBackgrounds(Layouts)` draws other layouts dimmed underneath; `Preview` shows it as LFS does, nothing edited.
- **Border**: the designer's and the inspector's is a panel's (`TLfsPanel`). The script editor's is always the line of one without `Ctl3D` (`LfsPaintFrame`).
- **A program's own theme**: with `LfsRowPainter` set the inspector's selected rows are painted by it (`LfsPaintSelection`). The views' frame is a panel's, so a theme for panels has theirs too. The studio sets it in a theme with `OwnControls` (`LfsUIStudio_frmDesigner`).
- **The screen itself** is `TLfsScreenControl`'s (`LfsUIDraw`), the base it shares with `TLfsScreenView`: `AspectRatio` (`arAuto`: the control's own shape, which it fills), `ScreenPadding` (pixels left free round it, 0), `Zoom`, panning, the scroll bars, the first three colours. A descendant draws what is on it (`DrawContent`) and over it (`PaintScene`), and tells which button pans (`PanButton`).
- **Its brush** has the colour at the control's edges, for a look that goes on with it inside a frame: `Color`, or `ScreenColor` while the screen covers all of the control (`UpdateGround`).
- **The units' ends**: a line at the left and at the right end of the 200 units, always but in a `Preview`: a screen wider than 16:9 has room beside them.
- **Colours**: `Color` (round the screen), `ScreenColor`, `ScreenBorderColor`, `GridColor`, `SelectionColor`, `GroupColor`, `GuideColor`.
- **Events**: `OnEdit` (a double click), `OnPointer` (the unit under the mouse).
- **Speed**: the scene is kept in a bitmap. `Invalidate` draws it again; hover, selection and bands only draw over a copy (`InvalidateOverlay`).

### The inspector (`TLfsUIInspector`)
- Properties in categories: Element, Position, Appearance, Behaviour, Events. With several elements a shared value is shown, `(mixed)` otherwise, and a value set goes to all, as one undo step.
- With no element selected it shows the screen's: Name, Kind, Command, Shown at start. Those are not undo steps; `OnScreenChange` tells them. A name or command another screen has is refused (`TLfsUIScreenItems.CheckSettings`).
- A row applies on Enter or when left; Esc takes the typing back. Long texts open in a dialog (Ctrl+Enter, `OnEditText`).
- `OnSuggest(Sender, Prop, Items)` fills the drop-downs of the handler rows (they scroll past eight). `Collapsed` are the categories folded.
- `OnHandler(Sender, Prop, Value)`: a double click on a handler row, or Ctrl+Enter; the `Value` it gives back is set. It comes by a posted message, after the click is done with.

### The tree (`TLfsUITreeView`)
- The project's screens, each with its elements under their panels. Selecting a node makes its screen the `Edited` one, then `OnScreenSelect`.
- `ScreenPopupMenu` and `ElementPopupMenu`; a right click selects the node first.
- Texts wider than the tree end with `...` and show whole in a tip. There is no horizontal scrolling.
- `Images` with an image index per kind; `OnScreenText` gives a screen's text; `UpdateItems` shows it all again.

### LFS's letters (`LfsLetters`)
The unit `LfsUILetters` links LFS's own letters into every program that uses the design surface (`LfsLetters.res`). LFS's developers allow it.

- They are known of codes 32 to 126. Any other (`ß`, Greek, Turkish) is drawn in a similar font, Bahnschrift or Arial, letter by letter (`HasLetter`).
- `Capture(UI)` takes them again from the LFS on this computer: it shows every character in a sheet of buttons for about a second and copies the window with and without them. What covers the sheet is missing, so capture in the car or spectating, not in a menu.
- `OnCaptured(Sender, Error, Accept)` tells the result; `Accept` false brings the old letters back.
- `SaveToFile` writes `LfsLetters.dat`, `SaveToResFile` `LfsLetters.res`. Programs built afterwards have them.
- `LfsTextAdvances` holds LFS's advance of each character. Without the letters the surface uses Bahnschrift or bold Arial.
- Each letter is resampled once per size it is drawn at, up to 64 sizes.

## Project (TLfsUIProject)

`TLfsUIProject` is a project as its file has it: screens made of layouts (menus that lead to one another, and overlays such as a HUD), the values they begin with, the script that drives them and its test. It runs nothing: a `TLfsUIProjectRunner` does ([Running projects](running.md)).

### Screens (`TLfsUIScreen`)
- `Kind`: `skMenu` (one at a time; another goes over it, and `Back` returns) or `skOverlay` (stays on with the menus).
- `Command` is the chat command that shows it. `AutoShow` shows it on connecting and to everyone who joins.
- `OverlayMove`, `0,8`, shows the overlays that far to the right and down, up to the screen's edges (`MoveOverlay`): for projects that run at once and have their HUDs at the same place. It is not saved.
- Its layout is the project's own, or a `.lfsui` file (`FileName`, `Reload`); `Source` gives it.
- `Screens.Find`, `FindCommand`, `AddNamed(Base)` (a free name), `AddLayoutFile(FileName)`.

### Actions
`onclick` and `ontype` hold actions separated by `;`, which `LfsUIActions` takes apart (`TLfsUIAction`):

| Action | Does |
|---|---|
| `goto:Name`, `back`, `close` | Shows a screen, goes back, closes the menus |
| `overlay:Name` | Switches an overlay |
| `set:name=value`, `set:name` | Sets a value, or the text typed |
| any other name | A function of the script |

### Checks
- `Check(Screen)` runs when a screen is shown: every action must name what there is, else `ELfsUIProject`. A function is looked for as it is called.

### The project file (`.lfsproj`)
- `<project>` with an `<about/>` when it says something of itself, a `<value name="" value=""/>` per value, a `<screen name="" kind="menu|overlay" command="" autoshow="1">` per screen holding its `<ui>` layout, a `<script>` and a `<test>` (CDATA), then `<debug>`.
- `About` has the attributes of `<about>` as name=value, whatever they are. `Allows` tells whether the script may give LFS commands or send packets, by `commands="true"` and `packets="true"` in it; a project without an `<about>` may do all. `TLfsUIProjectRun.HostCall` asks it for `sendCommand` and `sendPacket`.
- `<debug>` holds a `<script>` and a `<test>`, each with a `<breakpoint line="" enabled="0" condition=""/>` per breakpoint (`enabled` only when off, `condition` only when it has one) and a `<watch expression=""/>` per watch. None: no `<debug>`.
- A file is written by `LfsWriteFile` (`LfsTypes`): beside the old one first, then in its place, so it is whole at any moment. `SaveToFile` keeps the old one as its `Backup`, when that is given.
- `SaveCopy`, `LoadCopy`: a copy that leaves `FileName` and `Modified` alone, read again as the project of its file. `AsXML` is the file's text.
- `LoadFromFile`, `SaveToFile`, `LoadFromXML`, `Clear`; `FileName` is the file last loaded or saved. Set, on the form or in code, it is read at run time, and again each time the project begins to run (`ReadAtRun`); one loaded by `LoadFromFile` is run as it is.
- `ReadAbout` (a class method) gives the `About` of a file alone: under 1 ms instead of 15, as only the file's beginning is parsed.
- `ScriptMarks` and `TestMarks` (`TLfsUIDebugMarks`) are the breakpoints and watches of the two, for an editor.
- `Script` and `Test` are only kept here; `TLfsUIProjectRunner` runs the one, `TLfsUIProjectTester` the other.
- `GetPlaceholders(Names)` and `GetActionSuggestions(Typed, Items)` list what an editor offers; `ActionMethod(Actions)` is the function an element's actions call; `RenameReferences(Kind, Name, NewName, Count)` renames or counts what elements name, `GetReferences(Kind, Name)` lists it (`TLfsUIPlaces`); both go by `FollowReferences`.
- At design time a double click on the component opens its list of screens.

### Who is told of a change
`Follow` adds an `ILfsUIProjectsFollower`, such as a runner. It is told as the project comes, goes, gets another file, is switched, or takes another place, before and after it; and after a value or a layout was changed (`pcShown`, `Update`) or a screen deleted (`pcScreens`), so that what is shown follows.
