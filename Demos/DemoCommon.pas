unit DemoCommon;

{$INCLUDE ..\Source\LfsDefines.inc}

// Small pieces of user interface that the demo forms share

interface

uses
  Windows, SysUtils, Classes, Graphics, CommCtrl, ComCtrls, StdCtrls, LfsTypes, LfsRaceMap;

// The map's title while it shows no cars: CONNECTED or DISCONNECTED
procedure ShowConnected(Map: TLfsRaceMap; Connected: boolean);
// The car style drop-down of a demo's header (a csDropDownList combo box) for Maps: its items
// are the styles (Point, Teardrop, and Custom when the first map has an OnCustomDraw handler),
// the first map's style chosen; a choice sets every map's CarStyle.
procedure LinkCarStyles(Box: TComboBox; const Maps: array of TLfsRaceMap);
// A new item with an empty cell for every column after the first (the caption)
function AddListItem(ListView: TListView): TListItem;
// A cell of a list item (Index -1: the caption), written only when its text changes, so the
// list view redraws only what changed
procedure SetCell(Item: TListItem; Index: Integer; const Text: string);
// Selects, focuses and scrolls to the item holding Data; false when there is none
function SelectListItem(ListView: TListView; Data: Pointer): boolean;
// Custom drawing of a list row: true while it is drawn plain (neither selected nor under the
// mouse), the only state in which a row takes its own colours
function PlainRow(State: TCustomDrawState): boolean;
// The row of the car viewed in LFS: black on yellow
procedure MarkViewedRow(Canvas: TCanvas);
// Scrolls the list so that Item is in the middle of its visible rows, without selecting it
procedure ListViewScrollTo(ListView: TListView; item: TListItem);
// Error message box of a window
procedure ShowError(Owner: HWND; const Text: string);
// The sort arrow on the header of Column (ascending: up), none on the other columns
procedure ShowSortArrow(ListView: TListView; Column: Integer; Ascending: boolean);
// A click on the header of Column: the same column again reverses the order, another one
// sorts ascending; the arrow follows and the list sorts (its OnCompare)
procedure SortByColumn(ListView: TListView; Column: Integer; var SortColumn: Integer; var Ascending: boolean);

implementation

procedure ShowConnected(Map: TLfsRaceMap; Connected: boolean);
begin
  if Connected then
    Map.Caption := 'CONNECTED'
  else
    Map.Caption := 'DISCONNECTED';
end;

type
  // The handlers of LinkCarStyles, owned by the combo box (freed with it)
  TCarStyleBox = class(TComponent)
  private
    FMaps: array of TLfsRaceMap;
    procedure Change(Sender: TObject);
  end;

const
  CarStyleNames: array[TLfsRaceMapCarStyle] of string = ('Point', 'Teardrop', 'Custom');

procedure LinkCarStyles(Box: TComboBox; const Maps: array of TLfsRaceMap);
var
  Handlers: TCarStyleBox;
  Style: TLfsRaceMapCarStyle;
  i: Integer;
begin
  Handlers := TCarStyleBox.Create(Box);
  SetLength(Handlers.FMaps, Length(Maps));
  for i := 0 to High(Maps) do
    Handlers.FMaps[i] := Maps[i];
  Box.Items.Clear;
  for Style := Low(TLfsRaceMapCarStyle) to High(TLfsRaceMapCarStyle) do
    if (Style <> csCustom) or Assigned(Maps[0].OnCustomDraw) then
      Box.Items.Add(CarStyleNames[Style]);
  Box.ItemIndex := Ord(Maps[0].CarStyle);
  Box.OnChange := Handlers.Change;
end;

procedure TCarStyleBox.Change(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to High(FMaps) do
    FMaps[i].CarStyle := TLfsRaceMapCarStyle(TComboBox(Sender).ItemIndex);
end;

function AddListItem(ListView: TListView): TListItem;
var
  i: Integer;
begin
  Result := ListView.Items.Add;
  for i := 1 to ListView.Columns.Count - 1 do
    Result.SubItems.Add('');
end;

procedure SetCell(Item: TListItem; Index: Integer; const Text: string);
begin
  if Index < 0 then
    begin
      if Item.Caption <> Text then Item.Caption := Text;
    end
  else if Item.SubItems[Index] <> Text then
    Item.SubItems[Index] := Text;
end;

function SelectListItem(ListView: TListView; Data: Pointer): boolean;
var
  Item: TListItem;
begin
  Item := nil;
  if Assigned(Data) then
    Item := ListView.FindData(0, Data, true, false);
  Result := Assigned(Item);
  if not Result then exit;
  Item.Selected := true;
  Item.Focused := true;
  Item.MakeVisible(false);
end;

function PlainRow(State: TCustomDrawState): boolean;
begin
  Result := not ((cdsSelected in State) or (cdsHot in State));
end;

procedure MarkViewedRow(Canvas: TCanvas);
begin
  Canvas.Brush.Color := $0000EAEA;
  Canvas.Font.Color := clBlack;
end;

procedure ListViewScrollTo(ListView: TListView; item: TListItem);
var
  Index: Integer;
begin
  if item = nil then exit;
  item.MakeVisible(false); // Ensure the item is visible without changing selection
  index := ListView.TopItem.Index + (ListView.VisibleRowCount div 2); // Calculate middle of visible area
  if item.Index <> index then index := item.Index + (item.Index - index); // Adjust index if item is not in the middle
  if (index < 0) then index := 0; // Ensure index is not negative
  if (index >= ListView.Items.Count) then index := ListView.Items.Count - 1; // Ensure index is not beyond list bounds
  ListView.Items[index].MakeVisible(false); // Scroll to the calculated index
end;

procedure ShowError(Owner: HWND; const Text: string);
begin
  MessageBox(Owner, PChar(Text), nil, MB_ICONERROR);
end;

procedure ShowSortArrow(ListView: TListView; Column: Integer; Ascending: boolean);
const
  HDF_SORTUP = $0400;
  HDF_SORTDOWN = $0200;
var
  Header: HWND;
  Item: THDItem;
  i: Integer;
begin
  Header := ListView_GetHeader(ListView.Handle);
  for i := 0 to ListView.Columns.Count - 1 do
    begin
      ZeroMemory(@Item, SizeOf(Item));
      Item.Mask := HDI_FORMAT;
      Header_GetItem(Header, i, Item);
      Item.Fmt := Item.Fmt and not (HDF_SORTUP or HDF_SORTDOWN);
      if i = Column then
        if Ascending then
          Item.Fmt := Item.Fmt or HDF_SORTUP
        else
          Item.Fmt := Item.Fmt or HDF_SORTDOWN;
      Header_SetItem(Header, i, Item);
    end;
end;

procedure SortByColumn(ListView: TListView; Column: Integer; var SortColumn: Integer; var Ascending: boolean);
begin
  if Column = SortColumn then
    Ascending := not Ascending
  else
    Ascending := true;
  SortColumn := Column;
  ShowSortArrow(ListView, SortColumn, Ascending);
  ListView.AlphaSort;
end;

end.
