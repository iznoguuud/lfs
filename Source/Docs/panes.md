# Panes (`TLfsSplitPanel`)

A panel split into panes by bars the mouse drags, in the IDE too. Each pane is a `TLfsSplitPanel`, which can be split again. It is linked to nothing. Part of the [documentation](../DOCUMENTATION.md).

| Member | What it does |
|---|---|
| `Split` | `lsVertical`: the panes side by side; `lsHorizontal`: one under the other. Changed, all panes begin with the same size |
| `BarWidth` | Of the bars between its panes (4) |
| `BorderWidth` | The margin round them all |
| `Align` | Of a pane: `alClient` takes the room the others leave. Without such a one, or with it closed, the last open pane does |
| `MinSize` | Of a pane (30): no bar makes it smaller |
| `AutoSnap` | Of a pane, on at first: a bar dragged so far that less than its `MinSize` is left closes it, on either side of the bar. A double click on a bar closes the pane it sizes, or opens it again |
| `Closed` | Of a pane: it has no size, a strip with dots is in its place. The last one open is not closed |
| `PaneSize` | Of a pane: its width or height as it was given, also while there is less room or it is closed. In a form file only for a closed one |
| `SplitPane(Direction)` | Halves a pane and gives the new one. What was in it is in the first half. Split the way the panel it is in is split, it gets a neighbour there; a panel split already gives nil |
| `RemovePane` | Frees a pane with what is in it. The last one left gives what it has to the panel, which is split no more |
| `Panes`, `Splitter` | Its panes in their order; the panel it is a pane of |

- In the IDE its right click menu has *Split Vertically*, *Split Horizontally* and *Delete Pane* (`TLfsSplitPanelEditor` of `LfsRegister`), and the left button drags a bar.
- A pane keeps the size it was given (its `Width` or `Height`, a drag) for when there is room for it again or it is opened. With too little room the panes beside the one that takes the rest give way first.
- A bar sizes the pane on its side away from the one that takes the rest. A hidden pane has no bar, and its room goes to that one.
- `BarWidth`, `MinSize` and `PaneSize` go with the DPI of the screen.
- The strip of a closed pane (`DrawStrip`) is twice as wide as a bar: five dots, under the mouse on a lighter ground, in shades of the panel's `Color`, so it fits any theme.
- A click on the strip opens the pane at the size it had, for which the pane beside it gives back room it took (`MakeRoom`); a drag from it opens it too. All of this works in the IDE as at run time: `WndProc` takes the cursor and a double click on a bar before the form designer, which keeps both.
- A bar is no control and nothing is drawn for it: it is the panel's own ground between two panes, in its `Color`.
- Against flicker all panes move in one go (`DeferWindowPos`), only what comes into view is painted (no `CS_HREDRAW`, `CS_VREDRAW`), and a drag goes by the screen's refreshes (`TLfsFrameTimer`), not by the mouse's moves.
