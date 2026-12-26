unit LfsUIDrawing;

{$INCLUDE .\LfsDefines.inc}

// The drawings of a script (draw): lines, areas, boxes, circles, arcs and texts, read from its JSON and painted on a
// canvas (TLfsCanvas; an area not on OpenGL's, which fills no polygons) as large as LFS's screen. A drawing's place is
// in the units of LFS's buttons (LfsUIScreenScale), so it stays beside them whatever the shape of the screen;
// inside it a unit is as long across as down, 1/200 of the screen's height, so that a circle is round.
// The user can put them elsewhere and size them with the mouse (TLfsUIDrawingsOverlay.Moving). Those whose names begin
// the same up to a dot ('dial.face', 'dial.needle') are a group, moved as one.

interface

uses
  SysUtils, Classes, Contnrs, Controls, Messages, Variants, Math, Types, Graphics, LfsTypes, LfsGdiP, LfsCanvas,
  LfsOverlay, LfsJs, LfsUI, LfsUISettings;

type
  TLfsUIShapeKind = (dsLine, dsArea, dsBox, dsCircle, dsArc, dsText, dsImage);

  TLfsUIShape = record
    Kind: TLfsUIShapeKind;
    Color: TColor;
    Opacity: Single;
    Thickness: Single; // of a line, an arc, and of the outline of a box or a circle: 0 for a filled one
    Smooth: boolean; // a line: a curve through its points
    Points: TLfsPointArray; // of a line, an area, an arc; the others: their place
    // Of a box, an image (0: as the picture's other side asks for); Height: a circle's radius, a text's size
    Width, Height: Single;
    Text: string; // an image's file
    Align: TLfsDrawTextAlignment;
  end;

  TLfsUIDrawing = class
  public
    Name: string;
    X, Y: Double; // in units of LFS's buttons
    Json: TLfsUtf8; // of the shapes, as the script gave it
    Shapes: array of TLfsUIShape;
    function Group: string;
  end;

  // Where the user has a group of drawings
  TLfsUIDrawingPlace = class
  private
    FAnchor: TLfsPoint; // the place of the group's first drawing, which the others are sized about
    FBounds: TLfsRect; // of what was painted last, in pixels, and whether there was anything
    FSeen: boolean;
    procedure Reach(X, Y, Around: Single);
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
    FFont: TFont;
    FFolder: string;
    FGiven: string; // where an image is that FFolder has not
    FOnProblem: TLfsUIDrawingProblem;
    function IndexOf(const Name: string): Integer;
    function PlaceOf(const Group: string): TLfsUIDrawingPlace;
    function Picture(const FileName: string): TLfsGPPicture;
    procedure Problem(const Text: string);
    procedure PaintDrawing(Drawing: TLfsUIDrawing; Canvas: TLfsCanvas; const Origin: TLfsPoint; Scale: Single;
      Place: TLfsUIDrawingPlace);
  public
    constructor Create;
    destructor Destroy; override;
    // The drawing Name: a new one, or another in the place of the one there is. Shapes: a JSON array of them, in the
    // code page of the process, Json the same in UTF-8. An exception for what is no shape, and the one there was stays
    procedure Draw(const Name: string; X, Y: Double; const Shapes: string; const Json: TLfsUtf8);
    // '': all of them
    procedure Remove(const Name: string);
    function Count: Integer;
    // [{ name, x, y, shapes }], as they were given
    function Json: TLfsUtf8;
    // Nothing drawn, no picture kept; the images and the user's places are Folder's from now on ('': none), an image that
    // is not there that of the folder Given
    procedure Start(const Folder: string; const Given: string = '');
    // The user's places, into their file in the folder
    procedure SavePlaces;
    // On a canvas of Width x Height pixels, LFS's whole screen
    procedure Paint(Canvas: TLfsCanvas; Width, Height: Integer);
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
    procedure DrawAll(Canvas: TLfsCanvas; Width, Height: Integer);
    procedure DrawFrames(Canvas: TLfsCanvas);
    procedure SetMoving(const Value: boolean);
    procedure CheckHeld;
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

implementation

const
  ShapeNames: array[TLfsUIShapeKind] of string = ('line', 'area', 'box', 'circle', 'arc', 'text', 'image');
  // The colours of a shape by name; any other is '#rrggbb'
  ColorNames: array[0..9] of string = ('white', 'black', 'grey', 'red', 'green', 'yellow', 'blue', 'orange', 'violet',
    'cyan');
  ShapeColors: array[0..High(ColorNames)] of TColor = ($FFFFFF, $000000, $A0A0A0, $4040FF, $50D040, $40D8FF,
    $FF9040, $2090FF, $FF60C0, $FFE040);

  // As a message names them
  ShapeTitles: array[TLfsUIShapeKind] of string = ('a line', 'an area', 'a box', 'a circle', 'an arc', 'a text',
    'an image');

  // What a shape can have, first the Needed ones it must have
  ShapeFields: array[TLfsUIShapeKind] of record
    Names: string;
    Needed: Integer;
  end = (
    (Names: 'points,color,opacity,thickness,smooth'; Needed: 1),
    (Names: 'points,color,opacity'; Needed: 1),
    (Names: 'x,y,width,height,color,opacity,thickness'; Needed: 4),
    (Names: 'x,y,radius,color,opacity,thickness'; Needed: 3),
    (Names: 'x,y,radius,from,to,color,opacity,thickness'; Needed: 5),
    (Names: 'x,y,text,color,opacity,size,align'; Needed: 3),
    (Names: 'x,y,file,width,height,opacity'; Needed: 3));

  Fields: array[0..16] of string = ('shape', 'x', 'y', 'width', 'height', 'radius', 'from', 'to', 'points', 'color',
    'opacity', 'thickness', 'smooth', 'text', 'size', 'align', 'file');
  fShape = 0;
  fX = 1;
  fY = 2;
  fWidth = 3;
  fHeight = 4;
  fRadius = 5;
  fFrom = 6;
  fTo = 7;
  fPoints = 8;
  fColor = 9;
  fOpacity = 10;
  fThickness = 11;
  fSmooth = 12;
  fText = 13;
  fSize = 14;
  fAlign = 15;
  fFile = 16;

  Alignments: array[0..2] of string = ('left', 'center', 'right');
  AlignmentPlaces: array[0..2] of TLfsDrawTextAlignment = (dtaLeftMiddle, dtaCenter, dtaRightMiddle);

  Farthest = 1000; // units a place or a size can have
  MostShapes = 1000; // of a drawing
  MostPoints = 2000; // of a line or an area
  MostDrawings = 100; // of a project
  ArcStep = 4; // degrees between the points of an arc
  LineThickness = 0.5;
  TextSize = 5;
  TextFont = 'Tahoma';

  PlacesFile = 'drawings.ini'; // in the project's data folder
  LeastSize = 0.25;
  MostSize = 4;
  SizeStep = 1.1; // for a notch of the wheel

function DrawingFont: TFont;
begin
  Result := TFont.Create;
  Result.Name := TextFont;
  Result.Style := [fsBold];
end;

function ShapeColor(const Value: string): TColor;
var
  RGB, i: Integer;
begin
  i := LfsNameIndex(Value, ColorNames);
  if i >= 0 then
    begin
      Result := ShapeColors[i];
      exit;
    end;
  if (Length(Value) <> 7) or (Value[1] <> '#') or not TryStrToInt('$' + Copy(Value, 2, 6), RGB) then
    raise ELfsUI.CreateFmt('"%s" is no colour: white, red ... or "#ff8000"', [Value]);
  Result := (RGB and $FF) shl 16 or RGB and $FF00 or RGB shr 16;
end;

// A shape from its JSON; an exception for one that is none
procedure ReadShape(const Json: string; out Shape: TLfsUIShape);
var
  Given: TLfsJsValues;

  function Number(Field: Integer; Default: Double; Least: Double = -Farthest; Most: Double = Farthest): Double;
  begin
    Result := Default;
    if VarIsNull(Given[Field]) then exit;
    if VarType(Given[Field]) = varDouble then Result := Given[Field] else Result := NaN;
    if IsNan(Result) or (Result < Least) or (Result > Most) then
      raise ELfsUI.CreateFmt('%s is a number, %g to %g', [Fields[Field], Least, Most]);
  end;

  // The numbers of points, x and y in turn, so many of both at least
  procedure ReadPoints(Least: Integer);
  var
    Items: TStringList;
    i, Code: Integer;
    Value: Single;
  begin
    Items := TStringList.Create;
    try
      if not LfsJsItems(VarToStr(Given[fPoints]), Items) or Odd(Items.Count) or (Items.Count < 2 * Least) or
        (Items.Count > 2 * MostPoints) then
        raise ELfsUI.CreateFmt('points are an array of numbers, x and y in turn, %d to %d of both',
          [Least, MostPoints]);
      SetLength(Shape.Points, Items.Count div 2);
      for i := 0 to Items.Count - 1 do
        begin
          Val(Items[i], Value, Code);
          if (Code <> 0) or (Abs(Value) > Farthest) then
            raise ELfsUI.CreateFmt('points: %s is no number from -%d to %1:d', [Items[i], Farthest]);
          if Odd(i) then Shape.Points[i div 2].Y := Value else Shape.Points[i div 2].X := Value;
        end;
    finally
      Items.Free;
    end;
  end;

  // From and To in degrees clockwise, 0 up
  procedure MakeArc(const Middle: TLfsPoint; Radius, From, Upto: Double);
  var
    i, Steps: Integer;
    Angle: Extended;
  begin
    Steps := Max(1, Ceil(Abs(Upto - From) / ArcStep));
    SetLength(Shape.Points, Steps + 1);
    for i := 0 to Steps do
      begin
        Angle := DegToRad(From + (Upto - From) * i / Steps);
        Shape.Points[i] := LfsPoint(Middle.X + Radius * Sin(Angle), Middle.Y - Radius * Cos(Angle));
      end;
  end;

var
  Allowed: TStringList;
  Kind, i: Integer;
  Place: TLfsPoint;
begin
  Finalize(Shape);
  FillChar(Shape, SizeOf(Shape), 0);
  Given := LfsJsOptions(Json, Fields, 'a shape');
  Kind := LfsNameIndex(VarToStr(Given[fShape]), ShapeNames);
  if Kind < 0 then
    raise ELfsUI.CreateFmt('"%s" is no shape: %s', [VarToStr(Given[fShape]),
      LfsNameList(ShapeNames)]);
  Shape.Kind := TLfsUIShapeKind(Kind);
  Allowed := TStringList.Create;
  try
    Allowed.CommaText := ShapeFields[Shape.Kind].Names;
    for i := 1 to High(Fields) do
      if not VarIsNull(Given[i]) and (Allowed.IndexOf(Fields[i]) < 0) then
        raise ELfsUI.CreateFmt('%s has no %s, only %s', [ShapeTitles[Shape.Kind], Fields[i], Allowed.CommaText]);
    for i := 0 to ShapeFields[Shape.Kind].Needed - 1 do
      if VarIsNull(Given[LfsNameIndex(Allowed[i], Fields)]) then
        raise ELfsUI.CreateFmt('%s needs its %s', [ShapeTitles[Shape.Kind], Allowed[i]]);
  finally
    Allowed.Free;
  end;
  if VarIsNull(Given[fColor]) then Shape.Color := clWhite else Shape.Color := ShapeColor(VarToStr(Given[fColor]));
  Shape.Opacity := Number(fOpacity, 1, 0, 1);
  Place := LfsPoint(Number(fX, 0), Number(fY, 0));
  SetLength(Shape.Points, 1);
  Shape.Points[0] := Place;
  if Shape.Kind in [dsLine, dsArc] then Shape.Thickness := LineThickness;
  Shape.Thickness := Number(fThickness, Shape.Thickness, 0);
  case Shape.Kind of
    dsLine, dsArea:
      begin
        ReadPoints(iif(Shape.Kind = dsArea, 3, 2));
        Shape.Smooth := VarToStr(Given[fSmooth]) = VarToStr(true);
      end;
    dsBox:
      begin
        Shape.Width := Number(fWidth, 0, 0);
        Shape.Height := Number(fHeight, 0, 0);
      end;
    dsImage:
      begin
        Shape.Text := VarToStr(Given[fFile]);
        if not LfsPlainName(Shape.Text) then
          raise ELfsUI.CreateFmt('an image is given by its file''s name alone, not "%s"', [Shape.Text]);
        Shape.Width := Number(fWidth, 0, 0);
        Shape.Height := Number(fHeight, 0, 0);
        if Shape.Width + Shape.Height = 0 then raise ELfsUI.Create('an image needs its width or its height');
      end;
    dsCircle: Shape.Height := Number(fRadius, 0, 0);
    dsArc: MakeArc(Place, Number(fRadius, 0, 0), Number(fFrom, 0), Number(fTo, 0));
    dsText:
      begin
        Shape.Text := LfsColorless(LfsToText(VarToStr(Given[fText])));
        Shape.Height := Number(fSize, TextSize, 0);
        i := LfsNameIndex(VarToStr(Given[fAlign]), Alignments);
        if (i < 0) and not VarIsNull(Given[fAlign]) then raise ELfsUI.Create('align is left, center or right');
        Shape.Align := AlignmentPlaces[Max(i, 0)];
      end;
  end;
end;

{ TLfsUIDrawing }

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

// Something was painted at X, Y and so far around it
procedure TLfsUIDrawingPlace.Reach(X, Y, Around: Single);
begin
  if not FSeen then
    FBounds := LfsRect(X - Around, Y - Around, X + Around, Y + Around)
  else
    FBounds := LfsRect(Min(FBounds.Left, X - Around), Min(FBounds.Top, Y - Around), Max(FBounds.Right, X + Around),
      Max(FBounds.Bottom, Y + Around));
  FSeen := true;
end;

{ TLfsUIDrawings }

constructor TLfsUIDrawings.Create;
begin
  inherited;
  FItems := TObjectList.Create;
  FPlaces := TObjectList.Create;
  FPictures := TStringList.Create;
  FFont := DrawingFont;
end;

destructor TLfsUIDrawings.Destroy;
begin
  Start('');
  FFont.Free;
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

function TLfsUIDrawings.IndexOf(const Name: string): Integer;
begin
  Result := FItems.Count - 1;
  while (Result >= 0) and (TLfsUIDrawing(FItems[Result]).Name <> Name) do
    Dec(Result);
end;

procedure TLfsUIDrawings.Draw(const Name: string; X, Y: Double; const Shapes: string; const Json: TLfsUtf8);
var
  Drawing: TLfsUIDrawing;
  Items: TStringList;
  i, At: Integer;
begin
  // A name is that of a line in the file of the places
  if (Trim(Name) = '') or (Pos('=', Name) > 0) or (LfsLineBreaks(Name) > 0) then
    raise ELfsUI.Create('draw: a drawing needs a name, one line without =');
  if IsNan(X + Y) or (Abs(X) > Farthest) or (Abs(Y) > Farthest) then
    raise ELfsUI.CreateFmt('draw: x and y are places on the screen, 0 to %d', [LfsUIScreenUnits]);
  At := IndexOf(Name);
  if (At < 0) and (FItems.Count >= MostDrawings) then
    raise ELfsUI.CreateFmt('draw: a project has %d drawings at most', [MostDrawings]);
  Items := TStringList.Create;
  Drawing := TLfsUIDrawing.Create;
  try
    if not LfsJsItems(Shapes, Items) then
      raise ELfsUI.Create('draw: the shapes are an array: [{ shape: "line", ... }]');
    if Items.Count > MostShapes then
      raise ELfsUI.CreateFmt('draw: a drawing has %d shapes at most, not %d', [MostShapes, Items.Count]);
    Drawing.Name := Name;
    Drawing.X := X;
    Drawing.Y := Y;
    Drawing.Json := Json;
    SetLength(Drawing.Shapes, Items.Count);
    for i := 0 to Items.Count - 1 do
      try
        ReadShape(Items[i], Drawing.Shapes[i]);
      except
        on E: Exception do raise ELfsUI.CreateFmt('draw: shape %d: %s', [i, E.Message]);
      end;
    if At < 0 then FItems.Add(Drawing) else FItems[At] := Drawing;
    Drawing := nil;
  finally
    Drawing.Free;
    Items.Free;
  end;
end;

procedure TLfsUIDrawings.Remove(const Name: string);
var
  At: Integer;
begin
  if Name = '' then FItems.Clear;
  At := IndexOf(Name);
  if At >= 0 then FItems.Delete(At);
end;

function TLfsUIDrawings.Count: Integer;
begin
  Result := FItems.Count;
end;

function TLfsUIDrawings.Json: TLfsUtf8;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FItems.Count - 1 do
    with TLfsUIDrawing(FItems[i]) do
      begin
        if i > 0 then Result := Result + ',';
        Result := Result + '{"name":' + LfsJsQuoted(Name) + ',"x":' + TLfsUtf8(LfsJsNumber(X)) + ',"y":' +
          TLfsUtf8(LfsJsNumber(Y)) + ',"shapes":' + Json + '}';
      end;
  Result := '[' + Result + ']';
end;

procedure TLfsUIDrawings.PaintDrawing(Drawing: TLfsUIDrawing; Canvas: TLfsCanvas; const Origin: TLfsPoint;
  Scale: Single; Place: TLfsUIDrawingPlace);
var
  i, k: Integer;
  Pixels: TLfsPointArray; // the shape's points
  Pen, Fill: TColor;
  Area: TLfsRect;
  Image: TLfsGPPicture;
  Size: TLfsSize;
begin
  for i := 0 to High(Drawing.Shapes) do
    with Drawing.Shapes[i] do
      begin
        LfsReserve(Pixels, Length(Points));
        for k := 0 to High(Points) do
          begin
            Pixels[k] := LfsPoint(Origin.X + Points[k].X * Scale, Origin.Y + Points[k].Y * Scale);
            if Kind <> dsText then Place.Reach(Pixels[k].X, Pixels[k].Y, Thickness * Scale / 2);
          end;
        Canvas.Opacity := Opacity;
        // A box or a circle has an outline of its thickness, or is filled without one
        Pen := clNone;
        Fill := clNone;
        if Thickness > 0 then Pen := Color else Fill := Color;
        case Kind of
          dsLine, dsArc:
            if Thickness > 0 then
              Canvas.DrawPolyline(Pixels, Length(Points), Thickness * Scale, Color, Smooth);
          dsArea: Canvas.FillPolygon(Pixels, Length(Points), Color);
          dsBox, dsImage:
            begin
              Area := LfsRect(Pixels[0].X, Pixels[0].Y, Pixels[0].X + Width * Scale, Pixels[0].Y + Height * Scale);
              Image := nil;
              if Kind = dsImage then Image := Picture(Text);
              if Assigned(Image) and (Width = 0) then
                Area.Right := Area.Left + Height * Scale * Image.Width / Image.Height
              else if Assigned(Image) and (Height = 0) then
                Area.Bottom := Area.Top + Width * Scale * Image.Height / Image.Width;
              if Kind = dsBox then Canvas.DrawRectangle(Area, Thickness * Scale, Pen, Fill, false);
              if Assigned(Image) then Canvas.DrawPicture(Image, Area);
              Place.Reach(Area.Right, Area.Bottom, Thickness * Scale / 2);
            end;
          dsCircle:
            begin
              Canvas.DrawEllipse(Pixels[0], Height * Scale, Height * Scale, Thickness * Scale, Pen, Fill, false);
              Place.Reach(Pixels[0].X, Pixels[0].Y, (Height + Thickness / 2) * Scale);
            end;
          dsText:
            if Text <> '' then
              begin
                FFont.Height := -Max(1, Round(Height * Scale));
                FFont.Color := Color;
                Size := Canvas.DrawText(Text, Pixels[0], FFont, clNone, Align, false);
                if Align = dtaRightMiddle then Pixels[0].X := Pixels[0].X - Size.Width
                else if Align = dtaCenter then Pixels[0].X := Pixels[0].X - Size.Width / 2;
                Place.Reach(Pixels[0].X, Pixels[0].Y - Size.Height / 2, 0);
                Place.Reach(Pixels[0].X + Size.Width, Pixels[0].Y + Size.Height / 2, 0);
              end;
        end;
      end;
  Canvas.Opacity := 1;
end;

procedure TLfsUIDrawings.Paint(Canvas: TLfsCanvas; Width, Height: Integer);
var
  ScaleX, ScaleY, OffsetX: Double;
  Drawing: TLfsUIDrawing;
  Place: TLfsUIDrawingPlace;
  i: Integer;
begin
  LfsUIScreenScale(Width, Height, ScaleX, ScaleY, OffsetX);
  for i := 0 to FPlaces.Count - 1 do
    TLfsUIDrawingPlace(FPlaces[i]).FSeen := false;
  for i := 0 to FItems.Count - 1 do
    begin
      Drawing := TLfsUIDrawing(FItems[i]);
      Place := PlaceOf(Drawing.Group);
      if not Place.FSeen then Place.FAnchor := LfsPoint(Drawing.X, Drawing.Y);
      with Place do
        PaintDrawing(Drawing, Canvas, LfsPoint(
          OffsetX + (FAnchor.X + (Drawing.X - FAnchor.X) * Size + DX) * ScaleX,
          (FAnchor.Y + (Drawing.Y - FAnchor.Y) * Size + DY) * ScaleY), ScaleY * Size, Place);
    end;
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

procedure TLfsUIDrawingsOverlay.DrawAll(Canvas: TLfsCanvas; Width, Height: Integer);
var
  i: Integer;
begin
  for i := 0 to FLists.Count - 1 do
    begin
      TLfsUIDrawings(FLists[i]).Paint(Canvas, Width, Height);
      TLfsUIDrawings(FLists[i]).DropPlaces;
    end;
  CheckHeld;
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
  Font := DrawingFont;
  try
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

end.
