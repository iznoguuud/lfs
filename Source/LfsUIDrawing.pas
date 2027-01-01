{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIDrawing;

{$INCLUDE .\LfsDefines.inc}

// The drawings of a script (draw): lines, areas, boxes, circles, arcs, paths of SVG, texts, pictures and groups of them,
// read from its JSON and painted on a Direct2D canvas (TLfsD2DCanvas) as large as LFS's screen. A drawing's place is
// in the units of LFS's buttons (LfsUIScreenScale), so it stays beside them whatever the shape of the screen;
// inside it a unit is as long across as down, 1/200 of the screen's height, so that a circle is round.
// - A shape stays as it was read; what Direct2D needs of it is made as it is painted first and kept, so a drawing that
//   moves (moveDrawing) or stays while another one changes is painted without being read or built again.
// - The user can put them elsewhere and size them with the mouse (TLfsUIDrawingsOverlay.Moving). Those whose names begin
//   the same up to a dot ('dial.face', 'dial.needle') are a group, moved as one.

interface

uses
  Windows, SysUtils, Classes, Contnrs, Controls, Messages, Variants, Math, Types, Graphics, LfsTypes, LfsClock, LfsPath,
  LfsGdiP, LfsCanvas, LfsD2D, LfsD2DCanvas, LfsOverlay, LfsJs, LfsUI, LfsUILetters, LfsUIDraw,
  LfsUISettings;

type
  TLfsUIShapeKind = (dsLine, dsArea, dsBox, dsCircle, dsArc, dsText, dsImage, dsPath, dsGroup);

  // The picture of a file, nil for none
  TLfsUIPictureLookup = function(const FileName: string): TLfsGPPicture of object;

  TLfsUIShape = class
  private
    FKind: TLfsUIShapeKind;
    FPaint: TLfsPaint;
    FOpacity: Single;
    FThickness: Single; // of a line, and of the outline of an area: 0 for a filled one; of the outline round a text
    FDash: TLfsSingleArray;
    FEnds: TLfsLineEnds;
    FPath: TLfsPath; // nil for a text, an image and a group
    FEvenOdd: boolean;
    FPlace: TLfsTransform; // of a text, an image, a group: from their own coordinates to those round them
    FWidth, FHeight: Single; // of an image (0: as the picture's other side asks for); FHeight: a text's size
    FText: string; // an image's file
    FRuns: TLfsTextRuns; // a text
    FFont: string;
    FBold, FItalic: boolean;
    FAlign: Integer; // a text's, one of Alignments
    FOutline: TLfsPaint;
    FPart: TLfsRect; // of an image's picture, in its pixels
    FShapes: TObjectList; // of a group: TLfsUIShape
    FClip: TLfsUIShape; // of a group: it is seen inside of it alone
    // Made by Prepare
    FReady: boolean;
    FGeometry: ID2D1Geometry;
    FStyle: IUnknown; // of the line
    FLaidOut: TLfsD2DText;
    FArea: TLfsRect; // of a text or an image, in their own coordinates
    FPicture: TLfsGPPicture;
    FBounds: TLfsRect; // in the coordinates round it
    FSeen: boolean; // there is anything of it
    procedure Prepare(Pictures: TLfsUIPictureLookup);
    procedure Paint(Canvas: TLfsD2DCanvas; const T: TLfsTransform);
  public
    // Left: how many shapes a drawing can still have; Depth: how many groups it is in
    constructor Create(const Json: string; var Left: Integer; Depth: Integer);
    destructor Destroy; override;
  end;

  // Where a drawing is and how it is turned, sized and seen through
  TLfsUIDrawingValue = (dvX, dvY, dvRotate, dvScale, dvOpacity);

  TLfsUIDrawing = class
  private
    FMoves: array[TLfsUIDrawingValue] of record // on its way From the one value to the other since Start
      From, Upto, Start, Ms: Double;
      Ease: Integer; // one of Eases
    end;
    FShapes: TObjectList;
    FCount: Integer; // of the shapes, those in its groups too
    FKept: TLfsKept; // painted, for the next times: nil while it moves or was painted once only
    FPainted: TLfsTransform; // where it was painted last
    function GetValue(Which: TLfsUIDrawingValue; const Time: Double): Double;
  public
    Name: string;
    X, Y: Double; // where draw put it, in units of LFS's buttons
    Json: TLfsUtf8; // of the shapes, as the script gave it
    constructor Create(const Name: string; X, Y: Double);
    destructor Destroy; override;
    function Group: string;
    // To the new value in Ms from Time on
    procedure Move(Which: TLfsUIDrawingValue; const Upto, Time, Ms: Double; Ease: Integer);
    function Moving(const Time: Double): boolean;
    // At a time of LfsClockTicks
    property Values[Which: TLfsUIDrawingValue; const Time: Double]: Double read GetValue;
  end;

  // Where the user has a group of drawings
  TLfsUIDrawingPlace = class
  private
    FAnchor: TLfsPoint; // the place of the group's first drawing, which the others are sized about
    FBounds: TLfsRect; // of what was painted last, in pixels, and whether there was anything
    FSeen: boolean;
    procedure Reach(const Area: TLfsRect);
  public
    Group: string;
    DX, DY: Double; // units of LFS's buttons from where the script has it
    Size: Double; // 1: as the script draws it
    function Own: boolean; // where and as large as the script has it
    procedure Reset;
  end;

  TLfsUIDrawingProblem = procedure(const Text: string) of object;

  // The drawings of a project, a later one over an earlier
  TLfsUIDrawings = class
  private
    FItems: TObjectList;
    FPlaces: TObjectList; // of TLfsUIDrawingPlace, one for each group painted or kept in the file
    FPictures: TStringList; // the files of the images, each with its TLfsGPPicture, nil for one that cannot be read
    FScreen: TPoint; // the pixels of the paint that runs
    FKeptPixels: Double; // of the bitmaps kept, in the paint that runs
    FFolder: string;
    FGiven: string; // where an image is that FFolder has not
    FOnProblem: TLfsUIDrawingProblem;
    function Find(const Name: string; out At: Integer): TLfsUIDrawing;
    function PlaceOf(const Group: string): TLfsUIDrawingPlace;
    function Picture(const FileName: string): TLfsGPPicture;
    procedure Problem(const Text: string);
    procedure PaintDrawing(Drawing: TLfsUIDrawing; Canvas: TLfsD2DCanvas; const Origin: TLfsPoint; Scale: Single;
      Place: TLfsUIDrawingPlace; const Time: Double);
  public
    constructor Create;
    destructor Destroy; override;
    // The drawing Name: a new one, or another in the place of the one there is. Shapes: a JSON array of them, in the
    // code page of the process, Json the same in UTF-8. An exception for what is no shape, and the one there was stays
    procedure Draw(const Name: string; X, Y: Double; const Shapes: string; const Json: TLfsUtf8);
    // The drawing Name goes to a place, { x, y, rotate, scale, opacity } as JSON, in Ms; what is not named goes on as it
    // did. Ease: 'linear' ('' too), 'in', 'out' or 'inOut'. false when there is no such drawing
    function Move(const Name: string; const Place: Variant; const Ms: Double; const Ease: string): boolean;
    // Any of them is on its way at a time of LfsClockTicks
    function Moving(const Time: Double): boolean;
    // '': all of them
    procedure Remove(const Name: string);
    function Count: Integer;
    // [{ name, x, y, rotate, scale, opacity, shapes }]: where they are now, the shapes as they were given
    function Json: TLfsUtf8;
    // Nothing drawn, no picture kept; the images and the user's places are Folder's from now on ('': none), an image that
    // is not there that of the folder Given
    procedure Start(const Folder: string; const Given: string = '');
    // The user's places, into their file in the folder
    procedure SavePlaces;
    // On a canvas of Width x Height pixels, LFS's whole screen, as they are at a time of LfsClockTicks
    procedure Paint(Canvas: TLfsD2DCanvas; Width, Height: Integer; const Time: Double);
    // The user's places nobody needs any more: not painted last, and as the script has them
    procedure DropPlaces;
    // The group painted last at a pixel, nil for none
    function PlaceAt(X, Y: Integer): TLfsUIDrawingPlace;
    // A picture that cannot be read, told once, or places that cannot be kept
    property OnProblem: TLfsUIDrawingProblem read FOnProblem write FOnProblem;
  end;

  // The window over LFS with the drawings of every project that runs. While Moving the user drags them with the mouse,
  // sizes them with its wheel, has one back where the script draws it by a double click, and ends it by a right click.
  // Each change is kept at once
  TLfsUIDrawingsOverlay = class(TLfsOverlay)
  private
    FLists: TList; // of TLfsUIDrawings
    FMoving: boolean;
    FHeld: TLfsUIDrawingPlace; // dragged, and whose it is
    FHeldOf: TLfsUIDrawings;
    FMouse: TPoint; // where it was last
    procedure DrawAll(Canvas: TLfsD2DCanvas; Width, Height: Integer);
    procedure DrawFrames(Canvas: TLfsCanvas);
    procedure SetMoving(const Value: boolean);
    procedure CheckHeld;
    function AnyMoves(const Time: Double): boolean;
    procedure LetGo(Drawings: TLfsUIDrawings);
    function Find(X, Y: Integer; out Drawings: TLfsUIDrawings): TLfsUIDrawingPlace;
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
  protected
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Whose drawings are seen, the first ones lowest: Clear, Add each, then Refresh. The window is there while there is
    // one of them, seen while one has any drawing
    procedure Clear;
    procedure Add(Drawings: TLfsUIDrawings);
    procedure Refresh;
    property Moving: boolean read FMoving write SetMoving;
  end;

// A picture of LFS's screen as a player sees it, 1280 x 720 pixels, written to Png: Buttons (TLfsButton) and, unless nil,
// Drawings over them, where the user of this computer has them. An exception when it cannot be made
procedure LfsUIScreenPicture(Buttons: TList; Drawings: TLfsUIDrawings; Png: TStream);
// The LFS window of this computer as it is now, Drawings over it, at most 1280 pixels wide
procedure LfsUIWindowPicture(Drawings: TLfsUIDrawings; Png: TStream);

implementation

const
  ShapeNames: array[TLfsUIShapeKind] of string = ('line', 'area', 'box', 'circle', 'arc', 'text', 'image', 'path',
    'group');
  // The colours of a shape by name; any other is '#rrggbb', or '#rrggbbaa' for one that is see-through
  ColorNames: array[0..9] of string = ('white', 'black', 'grey', 'red', 'green', 'yellow', 'blue', 'orange', 'violet',
    'cyan');
  ShapeColors: array[0..High(ColorNames)] of TColor = ($FFFFFF, $000000, $A0A0A0, $4040FF, $50D040, $40D8FF,
    $FF9040, $2090FF, $FF60C0, $FFE040);

  // As a message names them
  ShapeTitles: array[TLfsUIShapeKind] of string = ('a line', 'an area', 'a box', 'a circle', 'an arc', 'a text',
    'an image', 'a path', 'a group');

  // What a shape can have, first the Needed ones it must have
  ShapeFields: array[TLfsUIShapeKind] of record
    Names: string;
    Needed: Integer;
  end = (
    (Names: 'points,color,opacity,thickness,smooth,dash,ends'; Needed: 1),
    (Names: 'points,color,opacity'; Needed: 1),
    (Names: 'x,y,width,height,color,opacity,thickness,corner,dash,rotate'; Needed: 4),
    (Names: 'x,y,radius,color,opacity,thickness,dash'; Needed: 3),
    (Names: 'x,y,radius,from,to,color,opacity,thickness,dash,ends'; Needed: 5),
    (Names: 'x,y,text,color,opacity,size,align,font,bold,italic,codes,outline,thickness,rotate'; Needed: 3),
    (Names: 'x,y,file,width,height,opacity,part,rotate'; Needed: 3),
    (Names: 'd,x,y,scale,rotate,color,opacity,thickness,dash,ends,evenOdd'; Needed: 1),
    (Names: 'shapes,x,y,scale,rotate,opacity,clip'; Needed: 1));

  Fields: array[0..31] of string = ('shape', 'x', 'y', 'width', 'height', 'radius', 'from', 'to', 'points', 'color',
    'opacity', 'thickness', 'smooth', 'text', 'size', 'align', 'file', 'dash', 'ends', 'corner', 'rotate', 'scale', 'd',
    'evenOdd', 'font', 'bold', 'italic', 'codes', 'outline', 'part', 'shapes', 'clip');
  sfShape = 0;
  sfX = 1;
  sfY = 2;
  sfWidth = 3;
  sfHeight = 4;
  sfRadius = 5;
  sfFrom = 6;
  sfTo = 7;
  sfPoints = 8;
  sfColor = 9;
  sfOpacity = 10;
  sfThickness = 11;
  sfSmooth = 12;
  sfText = 13;
  sfSize = 14;
  sfAlign = 15;
  sfFile = 16;
  sfDash = 17;
  sfEnds = 18;
  sfCorner = 19;
  sfRotate = 20;
  sfScale = 21;
  sfD = 22;
  sfEvenOdd = 23;
  sfFont = 24;
  sfBold = 25;
  sfItalic = 26;
  sfCodes = 27;
  sfOutline = 28;
  sfPart = 29;
  sfShapes = 30;
  sfClip = 31;

  // Of a color that is a gradient
  GradientFields: array[0..6] of string = ('from', 'to', 'x', 'y', 'radius', 'colors', 'at');
  gFrom = 0;
  gTo = 1;
  gX = 2;
  gY = 3;
  gRadius = 4;
  gColors = 5;
  gAt = 6;

  Alignments: array[0..2] of string = ('left', 'center', 'right'); // half the text's width further left each
  EndNames: array[TLfsLineEnds] of string = ('flat', 'round', 'square');
  ValueNames: array[TLfsUIDrawingValue] of string = ('x', 'y', 'rotate', 'scale', 'opacity');
  Eases: array[0..3] of string = ('linear', 'in', 'out', 'inOut');

  Farthest = 1000; // units a place or a size can have
  MostTurned = 1E6; // degrees
  MostScale = 100;
  MostShapes = 1000; // of a drawing, those in its groups too
  MostDepth = 8; // groups in each other
  MostPoints = 2000; // of a line, an area or a path
  MostColors = 16; // of a gradient
  MostDashes = 16;
  MostDrawings = 100; // of a project
  LineThickness = 0.5;
  TextSize = 5;
  TextFont = 'Tahoma';
  // A drawing of so many shapes that stays where it is becomes a bitmap, as those are together no larger than so many
  // times the screen
  LeastKept = 4;
  MostKept = 4;
  OutlineShare = 0.08; // of a text's size: the outline's thickness when none is given

  PlacesFile = 'drawings.ini'; // in the project's data folder
  LeastSize = 0.25;
  MostSize = 4;
  SizeStep = 1.1; // for a notch of the wheel

// One of the Values of an object, Names its fields: a number between two others
function GivenNumber(const Values: TLfsJsValues; const Names: array of string; Field: Integer; Default: Double;
  Least: Double = -Farthest; Most: Double = Farthest): Double;
begin
  Result := Default;
  if VarIsNull(Values[Field]) then exit;
  if VarType(Values[Field]) = varDouble then Result := Values[Field] else Result := NaN;
  if IsNan(Result) or (Result < Least) or (Result > Most) then
    raise ELfsUI.CreateFmt('%s is a number, %g to %g', [Names[Field], Least, Most]);
end;

function GivenFlag(const Values: TLfsJsValues; const Names: array of string; Field: Integer; Default: boolean): boolean;
begin
  Result := Default;
  if VarIsNull(Values[Field]) then exit;
  if VarType(Values[Field]) <> varBoolean then raise ELfsUI.CreateFmt('%s is true or false', [Names[Field]]);
  Result := Values[Field];
end;

// The index of one of Choices, 0 for none given
function GivenChoice(const Value: Variant; const Name: string; const Choices: array of string): Integer;
begin
  Result := 0;
  if VarIsNull(Value) then exit;
  Result := LfsNameIndex(VarToStr(Value), Choices);
  if Result < 0 then raise ELfsUI.CreateFmt('%s is one of %s', [Name, LfsNameList(Choices)]);
end;

// ... an array of numbers, as many as Least to Most; Wanted tells what they are. nil when it is not there
function GivenNumbers(const Value: Variant; const Name, Wanted: string; Least, Most: Integer;
  Lowest: Double = -Farthest; Highest: Double = Farthest): TLfsSingleArray;
var
  Items: TStringList;
  i, Code: Integer;
begin
  Result := nil;
  if VarIsNull(Value) then exit;
  Items := TStringList.Create;
  try
    if not LfsJsItems(VarToStr(Value), Items) or (Items.Count < Least) or (Items.Count > Most) then
      raise ELfsUI.CreateFmt('%s: an array of %s', [Name, Wanted]);
    SetLength(Result, Items.Count);
    for i := 0 to Items.Count - 1 do
      begin
        Val(Items[i], Result[i], Code);
        if (Code <> 0) or (Result[i] < Lowest) or (Result[i] > Highest) then
          raise ELfsUI.CreateFmt('%s: %s is no number from %g to %g', [Name, Items[i], Lowest, Highest]);
      end;
  finally
    Items.Free;
  end;
end;

// The points of a line, so many at least
function GivenPoints(const Value: Variant; Least: Integer): TLfsPointArray;
var
  Numbers: TLfsSingleArray;
  i: Integer;
begin
  Numbers := GivenNumbers(Value, Fields[sfPoints], Format('numbers, x and y in turn, %d to %d of both',
    [Least, MostPoints]), 2 * Least, 2 * MostPoints + 1);
  if Odd(Length(Numbers)) then raise ELfsUI.Create('points: an array of numbers, x and y in turn, so as many of both');
  SetLength(Result, Length(Numbers) div 2);
  for i := 0 to High(Result) do
    Result[i] := LfsPoint(Numbers[2 * i], Numbers[2 * i + 1]);
end;

function GivenPoint(const Value: Variant; const Name: string): TLfsPoint;
var
  Numbers: TLfsSingleArray;
begin
  Numbers := GivenNumbers(Value, Name, 'two numbers, x and y', 2, 2);
  Result := LfsPoint(Numbers[0], Numbers[1]);
end;

function ShapeColor(const Value: string): TLfsColorF;
var
  RGB, Alpha, i: Integer;
begin
  i := LfsNameIndex(Value, ColorNames);
  if i >= 0 then
    begin
      Result := LfsColorF(ShapeColors[i]);
      exit;
    end;
  Alpha := 255;
  if not (Length(Value) in [7, 9]) or (Value[1] <> '#') or not TryStrToInt('$' + Copy(Value, 2, 6), RGB) or
    ((Length(Value) = 9) and not TryStrToInt('$' + Copy(Value, 8, 2), Alpha)) then
    raise ELfsUI.CreateFmt('"%s" is no colour: white, red ... or "#ff8000"', [Value]);
  Result := LfsColorF(TColor((RGB and $FF) shl 16 or RGB and $FF00 or RGB shr 16), Alpha / 255);
end;

// A colour, white for none, or a gradient: { from, to, colors, at } along a line, { x, y, radius, colors, at } from a
// middle outwards
function GivenPaint(const Value: Variant): TLfsPaint;
var
  Given: TLfsJsValues;
  Colors: TStringList;
  i: Integer;
begin
  Finalize(Result);
  FillChar(Result, SizeOf(Result), 0);
  SetLength(Result.Colors, 1);
  Result.Colors[0] := LfsColorF(clWhite);
  if VarIsNull(Value) then exit;
  if Copy(VarToStr(Value), 1, 1) <> '{' then
    begin
      Result.Colors[0] := ShapeColor(VarToStr(Value));
      exit;
    end;
  Given := LfsJsOptions(Value, GradientFields, 'a gradient');
  Colors := TStringList.Create;
  try
    if not LfsJsItems(VarToStr(Given[gColors]), Colors) or (Colors.Count < 2) or (Colors.Count > MostColors) then
      raise ELfsUI.CreateFmt('a gradient needs its colors, an array of 2 to %d', [MostColors]);
    SetLength(Result.Colors, Colors.Count);
    for i := 0 to High(Result.Colors) do
      Result.Colors[i] := ShapeColor(VarToStr(LfsJsValue(Colors[i])));
  finally
    Colors.Free;
  end;
  Result.Stops := GivenNumbers(Given[gAt], GradientFields[gAt], 'as many numbers as there are colors, 0 to 1',
    Length(Result.Colors), Length(Result.Colors), 0, 1);
  if Result.Stops = nil then
    begin
      SetLength(Result.Stops, Length(Result.Colors));
      for i := 0 to High(Result.Stops) do
        Result.Stops[i] := i / High(Result.Stops);
    end;
  if not VarIsNull(Given[gRadius]) then
    begin
      Result.Kind := pkRadial;
      Result.From := LfsPoint(GivenNumber(Given, GradientFields, gX, 0), GivenNumber(Given, GradientFields, gY, 0));
      Result.Radius := GivenNumber(Given, GradientFields, gRadius, 0, 0);
    end
  else if VarIsNull(Given[gFrom]) or VarIsNull(Given[gTo]) then
    raise ELfsUI.Create('a gradient needs from and to, [x, y] each, or a radius')
  else
    begin
      Result.Kind := pkLinear;
      Result.From := GivenPoint(Given[gFrom], GradientFields[gFrom]);
      Result.Upto := GivenPoint(Given[gTo], GradientFields[gTo]);
    end;
end;

// A JSON array of shapes added to List
procedure ReadShapes(const Json: string; List: TObjectList; var Left: Integer; Depth: Integer);
var
  Items: TStringList;
  i: Integer;
begin
  Items := TStringList.Create;
  try
    if not LfsJsItems(Json, Items) then raise ELfsUI.Create('the shapes are an array: [{ shape: "line", ... }]');
    for i := 0 to Items.Count - 1 do
      begin
        Dec(Left);
        if Left < 0 then raise ELfsUI.CreateFmt('a drawing has %d shapes at most', [MostShapes]);
        try
          List.Add(TLfsUIShape.Create(Items[i], Left, Depth));
        except
          on E: Exception do raise ELfsUI.CreateFmt('shape %d: %s', [i, E.Message]);
        end;
      end;
  finally
    Items.Free;
  end;
end;

// The part of two rectangles that is in both; false for none
function Overlap(const A, B: TLfsRect; out Both: TLfsRect): boolean;
begin
  Both := LfsRect(Max(A.Left, B.Left), Max(A.Top, B.Top), Min(A.Right, B.Right), Min(A.Bottom, B.Bottom));
  Result := (Both.Right > Both.Left) and (Both.Bottom > Both.Top);
end;

{ TLfsUIShape }

constructor TLfsUIShape.Create(const Json: string; var Left: Integer; Depth: Integer);
var
  Given: TLfsJsValues;
  Allowed: TStringList;
  Points: TLfsPointArray;
  Numbers: TLfsSingleArray;
  Place: TLfsPoint;
  Kind, i: Integer;

  function Number(Field: Integer; Default: Double; Least: Double = -Farthest; Most: Double = Farthest): Double;
  begin
    Result := GivenNumber(Given, Fields, Field, Default, Least, Most);
  end;

  function Flag(Field: Integer; Default: boolean): boolean;
  begin
    Result := GivenFlag(Given, Fields, Field, Default);
  end;

begin
  inherited Create;
  Given := LfsJsOptions(Json, Fields, 'a shape');
  Kind := LfsNameIndex(VarToStr(Given[sfShape]), ShapeNames);
  if Kind < 0 then
    raise ELfsUI.CreateFmt('"%s" is no shape: %s', [VarToStr(Given[sfShape]), LfsNameList(ShapeNames)]);
  FKind := TLfsUIShapeKind(Kind);
  Allowed := TStringList.Create;
  try
    Allowed.CommaText := ShapeFields[FKind].Names;
    for i := 1 to High(Fields) do
      if not VarIsNull(Given[i]) and (Allowed.IndexOf(Fields[i]) < 0) then
        raise ELfsUI.CreateFmt('%s has no %s, only %s', [ShapeTitles[FKind], Fields[i], Allowed.CommaText]);
    for i := 0 to ShapeFields[FKind].Needed - 1 do
      if VarIsNull(Given[LfsNameIndex(Allowed[i], Fields)]) then
        raise ELfsUI.CreateFmt('%s needs its %s', [ShapeTitles[FKind], Allowed[i]]);
  finally
    Allowed.Free;
  end;
  FPaint := GivenPaint(Given[sfColor]);
  FOpacity := Number(sfOpacity, 1, 0, 1);
  Place := LfsPoint(Number(sfX, 0), Number(sfY, 0));
  FPlace := LfsTransform(Place.X, Place.Y, Number(sfRotate, 0, -MostTurned, MostTurned), Number(sfScale, 1, 0, MostScale));
  if FKind in [dsLine, dsArc] then FThickness := LineThickness;
  FThickness := Number(sfThickness, FThickness, 0);
  FDash := GivenNumbers(Given[sfDash], Fields[sfDash], 'lengths, a piece and a gap in turn', 1, MostDashes, 0.01);
  FEnds := TLfsLineEnds(GivenChoice(Given[sfEnds], Fields[sfEnds], EndNames));
  if FKind in [dsLine..dsArc, dsPath] then FPath := TLfsPath.Create;
  case FKind of
    dsLine, dsArea:
      begin
        Points := GivenPoints(Given[sfPoints], iif(FKind = dsArea, 3, 2));
        FPath.AddLines(Points, Length(Points), Flag(sfSmooth, false), FKind = dsArea);
      end;
    dsBox:
      begin
        // About its middle, which is where it is turned
        FWidth := Number(sfWidth, 0, 0);
        FHeight := Number(sfHeight, 0, 0);
        FPath.AddBox(-FWidth / 2, -FHeight / 2, FWidth, FHeight, Number(sfCorner, 0, 0));
        FPlace.DX := Place.X + FWidth / 2;
        FPlace.DY := Place.Y + FHeight / 2;
        FPath.Transform(FPlace);
      end;
    dsCircle: FPath.AddCircle(Place, Number(sfRadius, 0, 0));
    dsArc: FPath.AddArc(Place, Number(sfRadius, 0, 0), Number(sfFrom, 0), Number(sfTo, 0));
    dsPath:
      begin
        FPath.AddSvg(VarToStr(Given[sfD]));
        if FPath.PointCount > MostPoints then raise ELfsUI.CreateFmt('a path has %d points at most', [MostPoints]);
        FPath.Transform(FPlace);
        FEvenOdd := Flag(sfEvenOdd, false);
      end;
    dsImage:
      begin
        FText := VarToStr(Given[sfFile]);
        if not LfsPlainName(FText) then
          raise ELfsUI.CreateFmt('an image is given by its file''s name alone, not "%s"', [FText]);
        FWidth := Number(sfWidth, 0, 0);
        FHeight := Number(sfHeight, 0, 0);
        if FWidth + FHeight = 0 then raise ELfsUI.Create('an image needs its width or its height');
        Numbers := GivenNumbers(Given[sfPart], Fields[sfPart], 'the left, top, width and height of a part, in pixels', 4, 4,
          0, High(Word));
        if Assigned(Numbers) then
          FPart := LfsRect(Numbers[0], Numbers[1], Numbers[0] + Numbers[2], Numbers[1] + Numbers[3]);
        if Assigned(Numbers) and ((Numbers[2] <= 0) or (Numbers[3] <= 0)) then
          raise ELfsUI.Create('part: its width and height are more than 0');
      end;
    dsText:
      begin
        FText := LfsToText(VarToStr(Given[sfText]));
        if Flag(sfCodes, false) then
          FRuns := LfsTextRuns(FText)
        else
          begin
            SetLength(FRuns, 1);
            FRuns[0].Text := LfsColorlessWide(FText);
            FRuns[0].Color := -1;
          end;
        FHeight := Number(sfSize, TextSize, 0);
        FAlign := GivenChoice(Given[sfAlign], Fields[sfAlign], Alignments);
        FFont := TextFont;
        if not VarIsNull(Given[sfFont]) then FFont := VarToStr(Given[sfFont]);
        FBold := Flag(sfBold, true);
        FItalic := Flag(sfItalic, false);
        FOutline := GivenPaint(Given[sfOutline]);
        if VarIsNull(Given[sfOutline]) then FThickness := 0
        else if VarIsNull(Given[sfThickness]) then FThickness := OutlineShare * FHeight;
      end;
    dsGroup:
      begin
        if Depth >= MostDepth then raise ELfsUI.CreateFmt('groups are at most %d deep', [MostDepth]);
        FShapes := TObjectList.Create;
        ReadShapes(VarToStr(Given[sfShapes]), FShapes, Left, Depth + 1);
        if VarIsNull(Given[sfClip]) then exit;
        FClip := TLfsUIShape.Create(VarToStr(Given[sfClip]), Left, Depth + 1);
        if not (FClip.FKind in [dsArea, dsBox, dsCircle, dsPath]) then
          raise ELfsUI.Create('clip is a box, a circle, an area or a path');
      end;
  end;
end;

destructor TLfsUIShape.Destroy;
begin
  FLaidOut.Free;
  FClip.Free;
  FShapes.Free;
  FPath.Free;
  inherited;
end;

// What Direct2D needs of it, and how far it reaches: once, as it is painted first
procedure TLfsUIShape.Prepare(Pictures: TLfsUIPictureLookup);
var
  Part: TLfsSize;
  i: Integer;
begin
  if FReady then exit;
  FReady := true;
  case FKind of
    dsText:
      if FHeight > 0 then
        begin
          FLaidOut := TLfsD2DText.Create(FRuns, FFont, FHeight, FBold, FItalic);
          FArea.Left := -FLaidOut.Size.Width * FAlign / 2;
          FArea.Top := -FLaidOut.Size.Height / 2;
          FArea.Right := FArea.Left + FLaidOut.Size.Width;
          FArea.Bottom := -FArea.Top;
          FSeen := FLaidOut.Size.Width > 0;
        end;
    dsImage:
      begin
        FPicture := Pictures(FText);
        if Assigned(FPicture) then
          begin
            Part := LfsSize(FPicture.Width, FPicture.Height);
            if FPart.Right > FPart.Left then Part := LfsSize(FPart.Right - FPart.Left, FPart.Bottom - FPart.Top);
            if FWidth = 0 then FWidth := FHeight * Part.Width / Part.Height;
            if FHeight = 0 then FHeight := FWidth * Part.Height / Part.Width;
            // About its middle, which is where it is turned
            FArea := LfsRect(-FWidth / 2, -FHeight / 2, FWidth / 2, FHeight / 2);
            FPlace.DX := FPlace.DX + FWidth / 2;
            FPlace.DY := FPlace.DY + FHeight / 2;
            FSeen := true;
          end;
      end;
    dsGroup:
      begin
        for i := 0 to FShapes.Count - 1 do
          with TLfsUIShape(FShapes[i]) do
            begin
              Prepare(Pictures);
              if not FSeen then continue;
              if Self.FSeen then Self.FArea := LfsUnitedRect(Self.FArea, FBounds) else Self.FArea := FBounds;
              Self.FSeen := true;
            end;
        if Assigned(FClip) then
          begin
            FClip.Prepare(Pictures);
            FSeen := FSeen and FClip.FSeen and Overlap(FArea, FClip.FBounds, FArea);
          end;
      end;
  else
    FGeometry := LfsD2DGeometry(FPath, FEvenOdd);
    if FThickness > 0 then FStyle := LfsD2DStroke(FThickness, FDash, FEnds, FKind = dsBox);
    FSeen := FPath.Bounds(FBounds) and Assigned(FGeometry);
    FBounds := LfsRect(FBounds.Left - FThickness / 2, FBounds.Top - FThickness / 2, FBounds.Right + FThickness / 2,
      FBounds.Bottom + FThickness / 2);
  end;
  if FKind in [dsText, dsImage, dsGroup] then FBounds := LfsTransformed(FArea, FPlace);
end;

// T: from the coordinates round it to the canvas's
procedure TLfsUIShape.Paint(Canvas: TLfsD2DCanvas; const T: TLfsTransform);
var
  Own: TLfsTransform;
  Mask: ID2D1Geometry;
  Layer: boolean; // all of it is seen through as one
  i: Integer;
begin
  if not FSeen or (FOpacity = 0) then exit;
  if FKind in [dsText, dsImage, dsGroup] then Own := LfsTransforms(FPlace, T) else Own := T;
  Canvas.Transform := Own;
  Layer := ((FKind = dsGroup) or (FKind = dsText) and (FThickness > 0)) and (FOpacity < 1) or Assigned(FClip);
  if Assigned(FClip) then Mask := FClip.FGeometry;
  if Layer then Canvas.PushLayer(Mask, FOpacity) else Canvas.Opacity := FOpacity;
  try
    case FKind of
      dsText: Canvas.DrawLaidOut(FLaidOut, FArea.TopLeft, FPaint, FThickness, FOutline);
      dsImage: Canvas.DrawPicture(FPicture, FArea, FPart);
      dsGroup:
        for i := 0 to FShapes.Count - 1 do
          TLfsUIShape(FShapes[i]).Paint(Canvas, Own);
    else
      // An area has an outline of its thickness, or is filled without one; a line without one is nothing
      if FThickness > 0 then Canvas.StrokeShape(FGeometry, FPaint, FThickness, FStyle)
      else if not (FKind in [dsLine, dsArc]) then Canvas.FillShape(FGeometry, FPaint);
    end;
  finally
    if Layer then Canvas.PopLayer;
    Canvas.Opacity := 1;
  end;
end;

{ TLfsUIDrawing }

constructor TLfsUIDrawing.Create(const Name: string; X, Y: Double);
begin
  inherited Create;
  Self.Name := Name;
  Self.X := X;
  Self.Y := Y;
  FShapes := TObjectList.Create;
  FMoves[dvX].Upto := X;
  FMoves[dvY].Upto := Y;
  FMoves[dvScale].Upto := 1;
  FMoves[dvOpacity].Upto := 1;
end;

destructor TLfsUIDrawing.Destroy;
begin
  FKept.Free;
  FShapes.Free;
  inherited;
end;

procedure TLfsUIDrawing.Move(Which: TLfsUIDrawingValue; const Upto, Time, Ms: Double; Ease: Integer);
var
  Now: Double;
begin
  Now := Values[Which, Time];
  FMoves[Which].From := Now;
  FMoves[Which].Upto := Upto;
  FMoves[Which].Start := Time;
  FMoves[Which].Ms := Ms;
  FMoves[Which].Ease := Ease;
end;

function TLfsUIDrawing.GetValue(Which: TLfsUIDrawingValue; const Time: Double): Double;
var
  Share: Double;
begin
  with FMoves[Which] do
    begin
      Result := Upto;
      // At once: also for a frame whose time is before it
      if (Ms <= 0) or (Time >= Start + Ms) then exit;
      Share := Max(0, (Time - Start) / Ms);
      case Ease of
        1: Share := Sqr(Share);
        2: Share := 1 - Sqr(1 - Share);
        3: Share := Sqr(Share) * (3 - 2 * Share);
      end;
      Result := From + (Upto - From) * Share;
    end;
end;

function TLfsUIDrawing.Moving(const Time: Double): boolean;
var
  Which: TLfsUIDrawingValue;
begin
  Result := false;
  for Which := Low(FMoves) to High(FMoves) do
    with FMoves[Which] do
      if (Time < Start + Ms) and (From <> Upto) then Result := true;
end;

function TLfsUIDrawing.Group: string;
begin
  if Pos('.', Name) > 1 then Result := Copy(Name, 1, Pos('.', Name) - 1) else Result := Name;
end;

{ TLfsUIDrawingPlace }

function TLfsUIDrawingPlace.Own: boolean;
begin
  Result := (DX = 0) and (DY = 0) and (Size = 1);
end;

procedure TLfsUIDrawingPlace.Reset;
begin
  DX := 0;
  DY := 0;
  Size := 1;
end;

// Something was painted there
procedure TLfsUIDrawingPlace.Reach(const Area: TLfsRect);
begin
  if FSeen then FBounds := LfsUnitedRect(FBounds, Area) else FBounds := Area;
  FSeen := true;
end;

{ TLfsUIDrawings }

constructor TLfsUIDrawings.Create;
begin
  inherited;
  FItems := TObjectList.Create;
  FPlaces := TObjectList.Create;
  FPictures := TStringList.Create;
end;

destructor TLfsUIDrawings.Destroy;
begin
  Start('');
  FPictures.Free;
  FPlaces.Free;
  FItems.Free;
  inherited;
end;

procedure TLfsUIDrawings.Problem(const Text: string);
begin
  if Assigned(FOnProblem) then FOnProblem(Text);
end;

// The user's places are lines like dial=12.5,-3,1.25: units of LFS's buttons across and down, and the size
procedure TLfsUIDrawings.Start(const Folder, Given: string);
var
  Lines, Numbers: TStringList;
  Values: array[0..2] of Double;
  i, k, Code, Wrong: Integer;
begin
  FItems.Clear;
  FPlaces.Clear;
  for i := 0 to FPictures.Count - 1 do
    FPictures.Objects[i].Free;
  FPictures.Clear;
  FFolder := Folder;
  FGiven := Given;
  if Folder = '' then exit;
  Lines := TStringList.Create;
  Numbers := TStringList.Create;
  try
    Lines.Text := LfsFromWide(LfsFileText(Folder + PlacesFile));
    for i := 0 to Lines.Count - 1 do
      begin
        Numbers.CommaText := Lines.ValueFromIndex[i];
        if (Lines.Names[i] = '') or (Numbers.Count <> 3) then continue;
        Wrong := 0;
        for k := 0 to High(Values) do
          begin
            Val(Numbers[k], Values[k], Code);
            if (Code <> 0) or (Abs(Values[k]) > Farthest) then Inc(Wrong);
          end;
        if Wrong > 0 then continue;
        with PlaceOf(Lines.Names[i]) do
          begin
            DX := Values[0];
            DY := Values[1];
            Size := EnsureRange(Values[2], LeastSize, MostSize);
          end;
      end;
  finally
    Numbers.Free;
    Lines.Free;
  end;
end;

procedure TLfsUIDrawings.SavePlaces;
var
  Text: string;
  i: Integer;
begin
  if FFolder = '' then exit;
  Text := '';
  for i := 0 to FPlaces.Count - 1 do
    with TLfsUIDrawingPlace(FPlaces[i]) do
      if not Own then
        Text := Text + Format('%s=%s,%s,%s'#13#10, [Group, LfsJsNumber(DX), LfsJsNumber(DY), LfsJsNumber(Size)]);
  try
    LfsUISaveChoices(FFolder + PlacesFile, Text);
  except
    on E: Exception do Problem('The drawings'' places could not be kept: ' + E.Message);
  end;
end;

function TLfsUIDrawings.PlaceOf(const Group: string): TLfsUIDrawingPlace;
var
  i: Integer;
begin
  for i := 0 to FPlaces.Count - 1 do
    begin
      Result := TLfsUIDrawingPlace(FPlaces[i]);
      if Result.Group = Group then exit;
    end;
  Result := TLfsUIDrawingPlace.Create;
  Result.Group := Group;
  Result.Reset;
  FPlaces.Add(Result);
end;

procedure TLfsUIDrawings.DropPlaces;
var
  i: Integer;
begin
  for i := FPlaces.Count - 1 downto 0 do
    with TLfsUIDrawingPlace(FPlaces[i]) do
      if not FSeen and Own then FPlaces.Delete(i);
end;

function TLfsUIDrawings.PlaceAt(X, Y: Integer): TLfsUIDrawingPlace;
var
  i: Integer;
begin
  for i := FPlaces.Count - 1 downto 0 do
    begin
      Result := TLfsUIDrawingPlace(FPlaces[i]);
      if Result.FSeen and (X >= Result.FBounds.Left) and (X <= Result.FBounds.Right) and (Y >= Result.FBounds.Top) and
        (Y <= Result.FBounds.Bottom) then exit;
    end;
  Result := nil;
end;

// Read as it is painted first: a test, which paints nothing, needs no file
function TLfsUIDrawings.Picture(const FileName: string): TLfsGPPicture;
var
  FullName: string;
  At: Integer;
begin
  At := FPictures.IndexOf(FileName);
  if At < 0 then
    begin
      Result := nil;
      FullName := LfsFileInEither(FFolder, FGiven, FileName);
      try
        if (FFolder = '') or not FileExists(FullName) then raise Exception.Create('there is no such file');
        Result := TLfsGPPicture.Create(LfsToWide(FullName));
      except
        on E: Exception do Problem(Format('The image %s is not drawn: %s', [LfsToText(FullName), E.Message]));
      end;
      At := FPictures.AddObject(FileName, Result);
    end;
  Result := TLfsGPPicture(FPictures.Objects[At]);
end;

// The drawing Name, nil for none, and its index, -1
function TLfsUIDrawings.Find(const Name: string; out At: Integer): TLfsUIDrawing;
begin
  Result := nil;
  At := FItems.Count - 1;
  while (At >= 0) and (TLfsUIDrawing(FItems[At]).Name <> Name) do
    Dec(At);
  if At >= 0 then Result := TLfsUIDrawing(FItems[At]);
end;

procedure TLfsUIDrawings.Draw(const Name: string; X, Y: Double; const Shapes: string; const Json: TLfsUtf8);
var
  Drawing: TLfsUIDrawing;
  At, Left: Integer;
begin
  // A name is that of a line in the file of the places
  if (Trim(Name) = '') or (Pos('=', Name) > 0) or (LfsLineBreaks(Name) > 0) then
    raise ELfsUI.Create('draw: a drawing needs a name, one line without =');
  if IsNan(X + Y) or (Abs(X) > Farthest) or (Abs(Y) > Farthest) then
    raise ELfsUI.CreateFmt('draw: x and y are places on the screen, 0 to %d', [LfsUIScreenUnits]);
  Find(Name, At);
  if (At < 0) and (FItems.Count >= MostDrawings) then
    raise ELfsUI.CreateFmt('draw: a project has %d drawings at most', [MostDrawings]);
  Drawing := TLfsUIDrawing.Create(Name, X, Y);
  try
    Drawing.Json := Json;
    Left := MostShapes;
    ReadShapes(Shapes, Drawing.FShapes, Left, 0);
    Drawing.FCount := MostShapes - Left;
  except
    on E: Exception do
      begin
        Drawing.Free;
        raise ELfsUI.Create('draw: ' + E.Message);
      end;
  end;
  if At < 0 then FItems.Add(Drawing) else FItems[At] := Drawing;
end;

function TLfsUIDrawings.Move(const Name: string; const Place: Variant; const Ms: Double; const Ease: string): boolean;
const
  Lowest: array[TLfsUIDrawingValue] of Double = (-Farthest, -Farthest, -MostTurned, 0, 0);
  Highest: array[TLfsUIDrawingValue] of Double = (Farthest, Farthest, MostTurned, MostScale, 1);
var
  Drawing: TLfsUIDrawing;
  Given: TLfsJsValues;
  Which: TLfsUIDrawingValue;
  Numbers: array[TLfsUIDrawingValue] of Double;
  Time: Double;
  At, Way: Integer;
begin
  if Copy(VarToStr(Place), 1, 1) <> '{' then
    raise ELfsUI.Create('moveDrawing: where to is an object, { x, y, rotate, scale, opacity } or some of them');
  Given := LfsJsOptions(Place, ValueNames, 'moveDrawing');
  try
    Way := 0;
    if Ease <> '' then Way := GivenChoice(Ease, 'the way', Eases);
    for Which := Low(Which) to High(Which) do
      Numbers[Which] := GivenNumber(Given, ValueNames, Ord(Which), 0, Lowest[Which], Highest[Which]);
  except
    on E: Exception do raise ELfsUI.Create('moveDrawing: ' + E.Message);
  end;
  Drawing := Find(Name, At);
  Result := Assigned(Drawing);
  if not Result then exit;
  Time := LfsClockTicks;
  for Which := Low(Which) to High(Which) do
    if not VarIsNull(Given[Ord(Which)]) then Drawing.Move(Which, Numbers[Which], Time, Ms, Way);
end;

function TLfsUIDrawings.Moving(const Time: Double): boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to FItems.Count - 1 do
    if TLfsUIDrawing(FItems[i]).Moving(Time) then Result := true;
end;

procedure TLfsUIDrawings.Remove(const Name: string);
var
  At: Integer;
begin
  if Name = '' then FItems.Clear;
  Find(Name, At);
  if At >= 0 then FItems.Delete(At);
end;

function TLfsUIDrawings.Count: Integer;
begin
  Result := FItems.Count;
end;

function TLfsUIDrawings.Json: TLfsUtf8;
var
  Drawing: TLfsUIDrawing;
  Which: TLfsUIDrawingValue;
  Time: Double;
  i: Integer;
begin
  Result := '';
  Time := LfsClockTicks;
  for i := 0 to FItems.Count - 1 do
    begin
      Drawing := TLfsUIDrawing(FItems[i]);
      if i > 0 then Result := Result + ',';
      Result := Result + '{"name":' + LfsJsQuoted(Drawing.Name);
      for Which := Low(Which) to High(Which) do
        Result := Result + TLfsUtf8(Format(',"%s":%s', [ValueNames[Which], LfsJsNumber(Drawing.Values[Which, Time])]));
      Result := Result + ',"shapes":' + Drawing.Json + '}';
    end;
  Result := '[' + Result + ']';
end;

// Origin: the pixel of its place, Scale: pixels a unit. One that was there already at the last paint is kept as a bitmap:
// while another one moves it is painted 60 times a second
procedure TLfsUIDrawings.PaintDrawing(Drawing: TLfsUIDrawing; Canvas: TLfsD2DCanvas; const Origin: TLfsPoint;
  Scale: Single; Place: TLfsUIDrawingPlace; const Time: Double);
var
  T: TLfsTransform;
  Opacity, Pixels: Double;
  Area, Screen: TLfsRect;
  Seen, Stays, Layer: boolean;
  i: Integer;

  procedure PaintShapes;
  var
    i: Integer;
  begin
    for i := 0 to Drawing.FShapes.Count - 1 do
      TLfsUIShape(Drawing.FShapes[i]).Paint(Canvas, T);
  end;

begin
  T := LfsTransform(Origin.X, Origin.Y, Drawing.Values[dvRotate, Time], Scale * Drawing.Values[dvScale, Time]);
  Opacity := Drawing.Values[dvOpacity, Time];
  Seen := false;
  for i := 0 to Drawing.FShapes.Count - 1 do
    with TLfsUIShape(Drawing.FShapes[i]) do
      begin
        Prepare(Picture);
        if not FSeen then continue;
        if Seen then Area := LfsUnitedRect(Area, LfsTransformed(FBounds, T)) else Area := LfsTransformed(FBounds, T);
        Seen := true;
      end;
  if not Seen then exit;
  Place.Reach(Area);
  Stays := CompareMem(@T, @Drawing.FPainted, SizeOf(T));
  Drawing.FPainted := T;
  if not Stays then FreeAndNil(Drawing.FKept);
  if Opacity = 0 then exit;
  Screen := LfsRect(0, 0, FScreen.X, FScreen.Y);
  Pixels := (Area.Right - Area.Left) * (Area.Bottom - Area.Top);
  if Stays and (Drawing.FCount >= LeastKept) and Overlap(Area, Screen, Screen) and
    (FKeptPixels + Pixels <= MostKept * FScreen.X * FScreen.Y) then
    begin
      FKeptPixels := FKeptPixels + Pixels;
      Canvas.Opacity := Opacity;
      try
        if Assigned(Drawing.FKept) and Canvas.DrawKept(Drawing.FKept) then exit;
        FreeAndNil(Drawing.FKept);
        if Canvas.BeginKept(Area) then
          begin
            Canvas.Opacity := 1;
            PaintShapes;
            Drawing.FKept := Canvas.EndKept;
            Canvas.Opacity := Opacity;
            if Assigned(Drawing.FKept) and Canvas.DrawKept(Drawing.FKept) then exit;
          end;
      finally
        Canvas.Opacity := 1;
      end;
    end;
  Canvas.Transform := LfsNoTransform;
  Layer := Opacity < 1;
  if Layer then Canvas.PushLayer(nil, Opacity);
  try
    PaintShapes;
  finally
    if Layer then Canvas.PopLayer;
  end;
end;

procedure TLfsUIDrawings.Paint(Canvas: TLfsD2DCanvas; Width, Height: Integer; const Time: Double);
var
  ScaleX, ScaleY, OffsetX, X, Y: Double;
  Drawing: TLfsUIDrawing;
  Place: TLfsUIDrawingPlace;
  i: Integer;
begin
  LfsUIScreenScale(Width, Height, ScaleX, ScaleY, OffsetX);
  FScreen := Point(Width, Height);
  FKeptPixels := 0;
  for i := 0 to FPlaces.Count - 1 do
    TLfsUIDrawingPlace(FPlaces[i]).FSeen := false;
  for i := 0 to FItems.Count - 1 do
    begin
      Drawing := TLfsUIDrawing(FItems[i]);
      Place := PlaceOf(Drawing.Group);
      // The group's anchor stays while its first drawing moves
      if not Place.FSeen then Place.FAnchor := LfsPoint(Drawing.X, Drawing.Y);
      X := Drawing.Values[dvX, Time];
      Y := Drawing.Values[dvY, Time];
      with Place do
        PaintDrawing(Drawing, Canvas, LfsPoint(
          OffsetX + (FAnchor.X + (X - FAnchor.X) * Size + DX) * ScaleX,
          (FAnchor.Y + (Y - FAnchor.Y) * Size + DY) * ScaleY), ScaleY * Size, Place, Time);
    end;
  Canvas.Transform := LfsNoTransform;
end;

{ TLfsUIDrawingsOverlay }

constructor TLfsUIDrawingsOverlay.Create(AOwner: TComponent);
begin
  inherited;
  FLists := TList.Create;
  OnDraw := DrawAll;
end;

destructor TLfsUIDrawingsOverlay.Destroy;
begin
  FLists.Free;
  inherited;
end;

procedure TLfsUIDrawingsOverlay.Clear;
begin
  FLists.Clear;
end;

procedure TLfsUIDrawingsOverlay.Add(Drawings: TLfsUIDrawings);
begin
  FLists.Add(Drawings);
end;

function TLfsUIDrawingsOverlay.AnyMoves(const Time: Double): boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to FLists.Count - 1 do
    if TLfsUIDrawings(FLists[i]).Moving(Time) then Result := true;
end;

procedure TLfsUIDrawingsOverlay.Refresh;
var
  i: Integer;
  Any: boolean;
begin
  Any := false; // drawing
  for i := 0 to FLists.Count - 1 do
    if TLfsUIDrawings(FLists[i]).Count > 0 then Any := true;
  CheckHeld;
  Empty := not Any;
  Moves := AnyMoves(FrameTime);
  if FLists.Count = 0 then Moving := false;
  Active := FLists.Count > 0;
  Changed;
end;

// What is held can be gone with its project, with its script loaded again, or not be drawn any more
procedure TLfsUIDrawingsOverlay.CheckHeld;
begin
  if Assigned(FHeld) and ((FLists.IndexOf(FHeldOf) < 0) or (FHeldOf.FPlaces.IndexOf(FHeld) < 0)) then FHeld := nil;
end;

// The user is done with one of Drawings, held or not
procedure TLfsUIDrawingsOverlay.LetGo(Drawings: TLfsUIDrawings);
begin
  FHeld := nil;
  Drawings.SavePlaces;
  Changed;
end;

procedure TLfsUIDrawingsOverlay.SetMoving(const Value: boolean);
begin
  if Assigned(FHeld) then LetGo(FHeldOf);
  FMoving := Value;
  TakesMouse := Value;
  Changed;
end;

procedure TLfsUIDrawingsOverlay.DrawAll(Canvas: TLfsD2DCanvas; Width, Height: Integer);
var
  i: Integer;
  Time: Double;
begin
  Time := FrameTime;
  for i := 0 to FLists.Count - 1 do
    begin
      TLfsUIDrawings(FLists[i]).Paint(Canvas, Width, Height, Time);
      TLfsUIDrawings(FLists[i]).DropPlaces;
    end;
  CheckHeld;
  Moves := AnyMoves(Time); // seen at the end of its way too, as it is asked at the time painted
  if FMoving then DrawFrames(Canvas);
end;

// A frame round each group with its name, and what the mouse does
procedure TLfsUIDrawingsOverlay.DrawFrames(Canvas: TLfsCanvas);
const
  Hint = 'Drag a drawing to move it, turn the wheel to size it. Double click: as the project has it. ' +
    'Right click: done';
  Colors: array[boolean] of TColor = ($40D8FF, $FFFFFF); // the one that is held
  NameHeight = -13; // pixels
  HintHeight = -16;
var
  Font: TFont;
  Drawings: TLfsUIDrawings;
  Place: TLfsUIDrawingPlace;
  i, k: Integer;
begin
  Font := TFont.Create;
  try
    Font.Name := TextFont;
    Font.Style := [fsBold];
    for i := 0 to FLists.Count - 1 do
      begin
        Drawings := TLfsUIDrawings(FLists[i]);
        for k := 0 to Drawings.FPlaces.Count - 1 do
          begin
            Place := TLfsUIDrawingPlace(Drawings.FPlaces[k]);
            if not Place.FSeen then continue;
            Font.Color := Colors[Place = FHeld];
            Font.Height := NameHeight;
            Canvas.DrawRectangle(Place.FBounds, 2, Font.Color, clNone, false);
            Canvas.DrawText(LfsColorless(Place.Group), LfsPoint(Place.FBounds.Left, Place.FBounds.Top - 2), Font,
              clBlack, dtaLeftBottom, false);
          end;
      end;
    Font.Color := clWhite;
    Font.Height := HintHeight;
    Canvas.DrawText(Hint, LfsPoint(Width / 2, Height), Font, clBlack, dtaBottomCenter, false);
  finally
    Font.Free;
  end;
end;

function TLfsUIDrawingsOverlay.Find(X, Y: Integer; out Drawings: TLfsUIDrawings): TLfsUIDrawingPlace;
var
  i: Integer;
begin
  Result := nil;
  for i := FLists.Count - 1 downto 0 do
    begin
      Drawings := TLfsUIDrawings(FLists[i]);
      Result := Drawings.PlaceAt(X, Y);
      if Assigned(Result) then exit;
    end;
end;

procedure TLfsUIDrawingsOverlay.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if not FMoving then exit;
  if Button = mbRight then Moving := false;
  // The press of a double click comes after it: DblClick had the drawing back already
  if (Button <> mbLeft) or (ssDouble in Shift) then exit;
  FHeld := Find(X, Y, FHeldOf);
  FMouse := Point(X, Y);
  Changed;
end;

// The middle of what is held stays on the screen
procedure TLfsUIDrawingsOverlay.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  ScaleX, ScaleY, OffsetX: Double;
  Middle: TLfsPoint;
begin
  inherited;
  if FHeld = nil then exit;
  LfsUIScreenScale(Width, Height, ScaleX, ScaleY, OffsetX);
  if (ScaleX <= 0) or (ScaleY <= 0) then exit;
  with FHeld.FBounds do
    Middle := LfsPoint((Left + Right) / 2, (Top + Bottom) / 2);
  X := EnsureRange(X, FMouse.X - Round(Middle.X), FMouse.X + Width - Round(Middle.X));
  Y := EnsureRange(Y, FMouse.Y - Round(Middle.Y), FMouse.Y + Height - Round(Middle.Y));
  FHeld.DX := FHeld.DX + (X - FMouse.X) / ScaleX;
  FHeld.DY := FHeld.DY + (Y - FMouse.Y) / ScaleY;
  // Where it is painted next: another move can come before that
  FHeld.FBounds := LfsRect(FHeld.FBounds.Left + X - FMouse.X, FHeld.FBounds.Top + Y - FMouse.Y,
    FHeld.FBounds.Right + X - FMouse.X, FHeld.FBounds.Bottom + Y - FMouse.Y);
  FMouse := Point(X, Y);
  Changed;
end;

procedure TLfsUIDrawingsOverlay.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button = mbLeft) and Assigned(FHeld) then LetGo(FHeldOf);
end;

procedure TLfsUIDrawingsOverlay.DblClick;
var
  Place: TLfsUIDrawingPlace;
  Drawings: TLfsUIDrawings;
begin
  inherited;
  if not FMoving then exit;
  Place := Find(FMouse.X, FMouse.Y, Drawings);
  if Place = nil then exit;
  Place.Reset;
  LetGo(Drawings);
end;

procedure TLfsUIDrawingsOverlay.WMMouseWheel(var Message: TWMMouseWheel);
var
  Place: TLfsUIDrawingPlace;
  Drawings: TLfsUIDrawings;
  P: TPoint;
begin
  Message.Result := 1;
  if not FMoving then exit;
  P := ScreenToClient(Point(Message.XPos, Message.YPos));
  Place := Find(P.X, P.Y, Drawings);
  if Place = nil then exit;
  Place.Size := EnsureRange(Place.Size * Power(SizeStep, Message.WheelDelta / 120), LeastSize, MostSize);
  // A step back from a step forth is the script's own size again
  if Abs(Place.Size - 1) < 0.01 then Place.Size := 1;
  Drawings.SavePlaces;
  Changed;
end;

const
  PictureWidth = 1280;

function NewPicture(Height: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.Width := PictureWidth;
  Result.Height := Height;
end;

// Bitmap, a picture of LFS's screen, written to Png with Drawings over it
procedure SavePicture(Bitmap: TBitmap; Drawings: TLfsUIDrawings; Png: TStream);
var
  Canvas: TLfsD2DBitmapCanvas;
begin
  if Assigned(Drawings) and (Drawings.Count > 0) and LfsD2DAvailable then
    begin
      Canvas := TLfsD2DBitmapCanvas.CreateFor(Bitmap);
      try
        if Canvas.Lost then raise ELfsUI.Create('The drawings cannot be painted');
        Canvas.BeginPaint(nil);
        try
          Drawings.Paint(Canvas, Bitmap.Width, Bitmap.Height, LfsClockTicks);
        finally
          Canvas.EndPaint(nil);
        end;
      finally
        Canvas.Free;
      end;
    end;
  Bitmap.PixelFormat := pf24bit;
  if not LfsGPSavePng(Bitmap, Png) then raise ELfsUI.Create('The picture cannot be made');
end;

procedure LfsUIScreenPicture(Buttons: TList; Drawings: TLfsUIDrawings; Png: TStream);
var
  Bitmap: TBitmap;
begin
  Bitmap := NewPicture(PictureWidth * 9 div 16);
  try
    LfsDrawButtons(Bitmap, ar16x9, Buttons);
    SavePicture(Bitmap, Drawings, Png);
  finally
    Bitmap.Free;
  end;
end;

procedure LfsUIWindowPicture(Drawings: TLfsUIDrawings; Png: TStream);
var
  Whole, Bitmap: TBitmap;
begin
  Bitmap := nil;
  Whole := LfsCopyWindow;
  try
    if Whole.Width > PictureWidth then
      begin
        Bitmap := NewPicture(MulDiv(Whole.Height, PictureWidth, Whole.Width));
        SetStretchBltMode(Bitmap.Canvas.Handle, HALFTONE);
        SetBrushOrgEx(Bitmap.Canvas.Handle, 0, 0, nil);
        StretchBlt(Bitmap.Canvas.Handle, 0, 0, Bitmap.Width, Bitmap.Height, Whole.Canvas.Handle, 0, 0, Whole.Width,
          Whole.Height, SRCCOPY);
        SavePicture(Bitmap, Drawings, Png);
      end
    else
      SavePicture(Whole, Drawings, Png);
  finally
    Bitmap.Free;
    Whole.Free;
  end;
end;

end.
