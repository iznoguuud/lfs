{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRadar;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, SysUtils, Classes, Controls, Graphics, Math, LfsGdiP, LfsTypes, LfsControls, LfsRace;

type
  // How the cars around are shown
  TLfsRadarStyle = (
    rsPlaces, // each at its place on a round face with rings of metres, its direction lit on the rim
    rsBands); // by direction, in a ring of three bands round the car: the nearer a car is, the more of them are lit

  // What a radar paints with: fills shapes of points where it is placed. Curves are lines too short to be seen as such
  TLfsRadarPen = class
  private
    FGraphics: GpGraphics;
    FBrush: GpBrush;
    FPen: GpPen;
    FOrigin: TLfsPoint;
    FTurn: TLfsSinCos;
    FScaleX, FScaleY: Single;
    FPoints: array[0..127] of TLfsPoint;
    FCount: Integer;
    procedure Add(const Point: TLfsPoint);
    procedure Curve(const Control, Finish: TLfsPoint);
    procedure Mirror;
    procedure Fill(Color: TColor; const Opacity: Single);
  public
    // The pen of one painting, on a ground of Color
    constructor Create(Graphics: GpGraphics; Ground: TColor);
    destructor Destroy; override;
    // Shapes go to Origin from now on, turned clockwise by Turn degrees, at their own size
    procedure Place(const Origin: TLfsPoint; const Turn: Single);
    procedure Scale(const X, Y: Single);
    // By the points of its right half: the first one, then a curve's control point and its end each. A half that begins
    // in the middle (X 0) is one shape with its mirrored half, any other one is there on both sides
    procedure Shape(const Half: array of TLfsPoint; Color: TColor; const Opacity: Single);
    // An eighth of a ring at the top, its corners round, Space free between it and the next one
    procedure Sector(const Inner, Outer, Space: Single; Color: TColor);
    // Upright and at its size: filled unless Color is clNone
    procedure Circle(const Center: TLfsPoint; const Radius: Single; Color, LineColor: TColor);
    procedure Cross(const Center: TLfsPoint; const Radius: Single; LineColor: TColor);
  end;

  // Radar for the viewed car, which is in the middle, its front at the top: the cars within RadarReach metres, in
  // FarColor, MiddleColor or NearColor by their distance. Linked to a race, it updates itself; without one, set
  // Distances or Directions, for rsPlaces Cars too. In the IDE it shows some cars, as a sample of the Style and the
  // colours. Drawn in the middle of the control, at its sizes in pixels, or with AutoFit scaled to the control.
  TLfsRadar = class(TLfsPanel, ILfsRaceView)
  private
    FSurface: TLfsGPSurface;
    FRace: TLfsRace;
    FDistances: TLfsRaceDistances;
    FCars: TLfsRaceNearCars;
    FStyle: TLfsRadarStyle;
    FZoneColor: TColor;
    FFarColor: TColor;
    FMiddleColor: TColor;
    FNearColor: TColor;
    FCarColor: TColor;
    FCarWidth: Integer;
    FCarLength: Integer;
    FZoneSize: Integer;
    FGap: Integer;
    FSectorGap: Integer;
    FAutoFit: Boolean;
    procedure SetRace(const Value: TLfsRace);
    function GetDirections: TLfsRaceDirections;
    procedure SetDirections(const Value: TLfsRaceDirections);
    procedure SetDistances(const Value: TLfsRaceDistances);
    procedure SetCars(const Value: TLfsRaceNearCars);
    procedure SetStyle(const Value: TLfsRadarStyle);
    procedure SetZoneColor(const Value: TColor);
    procedure SetFarColor(const Value: TColor);
    procedure SetMiddleColor(const Value: TColor);
    procedure SetNearColor(const Value: TColor);
    procedure SetCarColor(const Value: TColor);
    procedure SetCarWidth(const Value: Integer);
    procedure SetCarLength(const Value: Integer);
    procedure SetZoneSize(const Value: Integer);
    procedure SetGap(const Value: Integer);
    procedure SetSectorGap(const Value: Integer);
    procedure SetAutoFit(const Value: Boolean);
    function LevelColor(Level: Integer): TColor;
    procedure PaintPlaces(Pen: TLfsRadarPen; const Center: TLfsPoint; const Outer, SectorSpace: Single);
    procedure PaintBands(Pen: TLfsRadarPen; const Center: TLfsPoint; const Outer, SectorSpace, Scale: Single);
    procedure PaintCar(Pen: TLfsRadarPen; const Size: Single; BodyColor: TColor; const Opacity: Single);
  protected
    procedure Paint; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure UpdateData;
    // Metres to the nearest car of each direction (RadarNoCar: none)
    property Distances: TLfsRaceDistances read FDistances write SetDistances;
    // The directions that have a car; set: each a car at the radar's reach
    property Directions: TLfsRaceDirections read GetDirections write SetDirections;
    // The cars rsPlaces shows
    property Cars: TLfsRaceNearCars read FCars write SetCars;
  published
    property Race: TLfsRace read FRace write SetRace;
    property Style: TLfsRadarStyle read FStyle write SetStyle default rsPlaces;
    // The ring where there is no car; rsPlaces has its face and its lines made of it
    property ZoneColor: TColor read FZoneColor write SetZoneColor default $00F3EFEC;
    // A car by its distance: beyond 12 metres, within them, and within 6
    property FarColor: TColor read FFarColor write SetFarColor default $003DC5FF;
    property MiddleColor: TColor read FMiddleColor write SetMiddleColor default $00008CFF;
    property NearColor: TColor read FNearColor write SetNearColor default $002B35E5;
    // The viewed car
    property CarColor: TColor read FCarColor write SetCarColor default $0063554B;
    // Its size with rsBands; rsPlaces has all cars to scale, in the proportion of the two
    property CarWidth: Integer read FCarWidth write SetCarWidth default 22;
    property CarLength: Integer read FCarLength write SetCarLength default 44;
    // Thickness of the ring. With Gap and half of CarLength it makes the radius, of rsPlaces too
    property ZoneSize: Integer read FZoneSize write SetZoneSize default 20;
    // Space between the car and the ring
    property Gap: Integer read FGap write SetGap default 8;
    // Degrees between two sectors, in the middle of the ring
    property SectorGap: Integer read FSectorGap write SetSectorGap default 6;
    // Scales the drawing with the control: the ring fills the smaller side, CarWidth,
    // CarLength, ZoneSize and Gap giving the proportions (their defaults are the pixels of a
    // 120 x 120 radar); off, they are pixels
    property AutoFit: Boolean read FAutoFit write SetAutoFit default False;
    property Align;
    property Anchors;
    property Color default clWindow;
    property ParentColor default false;
    property Constraints;
    property Hint;
    property ParentShowHint;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
  end;

implementation

const
  RadarNear = 6.0; // metres between the middles of two cars, each some 4.5 long
  RadarMiddle = 12.0;
  RadarFill = 0.94; // the diameter over the smaller side, with AutoFit
  RadarRing = 5.0; // metres from one ring of rsPlaces to the next
  RadarRim = 0.07; // the thickness of its rim over its radius
  RadarCar = 4.8; // metres, the length of its cars
  RadarFade = 3.0; // metres before RadarReach on which a car comes up, instead of being there at once
  RadarBands = 3; // of rsBands, as many as DistanceLevel has
  RadarBandSpace = 0.28; // between two bands, over the thickness of one

  // The car seen from above, its middle at 0, 0: the halves for TLfsRadarPen.Shape
  CarShapeWidth = 22;
  CarShapeLength = 44;
  CarBody: array[0..12] of TLfsPoint = ((X: 0; Y: -22.3), (X: 3; Y: -22.3), (X: 6; Y: -21.5), (X: 9.6; Y: -20),
    (X: 9.8; Y: -14), (X: 9.6; Y: -8.5), (X: 9.4; Y: -3), (X: 9.7; Y: 5), (X: 10; Y: 13), (X: 10; Y: 20), (X: 7; Y: 21.3),
    (X: 3.5; Y: 21.9), (X: 0; Y: 21.9));
  CarWindscreen: array[0..6] of TLfsPoint = ((X: 0; Y: -8.6), (X: 3.7; Y: -8.6), (X: 7.4; Y: -6.6), (X: 6.7; Y: -3.8),
    (X: 6; Y: -1), (X: 3; Y: -1.9), (X: 0; Y: -1.9));
  CarSideWindow: array[0..6] of TLfsPoint = ((X: 8; Y: -3.6), (X: 7.45; Y: -1.8), (X: 6.9; Y: 0), (X: 6.9; Y: 4.9),
    (X: 6.9; Y: 9.8), (X: 7.45; Y: 11.4), (X: 8; Y: 13));
  CarBackWindow: array[0..6] of TLfsPoint = ((X: 0; Y: 12.2), (X: 3; Y: 12.2), (X: 6; Y: 11.4), (X: 6.5; Y: 13.5),
    (X: 7; Y: 15.6), (X: 3.5; Y: 16.8), (X: 0; Y: 16.8));
  CarFrontWheel: array[0..4] of TLfsPoint = ((X: 8.4; Y: -15), (X: 11.4; Y: -15), (X: 11.4; Y: -11), (X: 11.4; Y: -7),
    (X: 8.4; Y: -7));
  CarBackWheel: array[0..4] of TLfsPoint = ((X: 8.4; Y: 8), (X: 11.4; Y: 8), (X: 11.4; Y: 12), (X: 11.4; Y: 16),
    (X: 8.4; Y: 16));

  // What a radar shows in the IDE
  SampleDistances: TLfsRaceDistances = (RadarNoCar, 8.7, RadarNoCar, RadarNoCar, 14.5, RadarNoCar, 2.9, RadarNoCar);
  SampleCars: array[0..2] of TLfsRaceNearCar = ((Side: 3.4; Ahead: 8; Turn: 4), (Side: 0.4; Ahead: -14.5; Turn: -2),
    (Side: -2.9; Ahead: 0.4; Turn: 1));

{ TLfsRadarPen }

constructor TLfsRadarPen.Create(Graphics: GpGraphics; Ground: TColor);
begin
  inherited Create;
  FGraphics := Graphics;
  GdipGraphicsClear(FGraphics, LfsGPColor(Ground));
  GdipCreateSolidFill(0, FBrush);
  GdipCreatePen1(0, 1, UnitWorld, FPen);
end;

destructor TLfsRadarPen.Destroy;
begin
  GdipDeletePen(FPen);
  GdipDeleteBrush(FBrush);
  inherited;
end;

procedure TLfsRadarPen.Place(const Origin: TLfsPoint; const Turn: Single);
begin
  FOrigin := Origin;
  SinCos(Turn * Pi / 180, FTurn.sin, FTurn.cos);
  Scale(1, 1);
end;

procedure TLfsRadarPen.Scale(const X, Y: Single);
begin
  FScaleX := X;
  FScaleY := Y;
end;

procedure TLfsRadarPen.Add(const Point: TLfsPoint);
begin
  FPoints[FCount] := Point;
  Inc(FCount);
end;

// From the last point
procedure TLfsRadarPen.Curve(const Control, Finish: TLfsPoint);
const
  Steps = 5;
var
  Start: TLfsPoint;
  i: Integer;
begin
  Start := FPoints[FCount - 1];
  for i := 1 to Steps do
    Add(LfsLerp(LfsLerp(Start, Control, i / Steps), LfsLerp(Control, Finish, i / Steps), i / Steps));
end;

// A half that begins in the middle gets its other half, any other one goes to the other side
procedure TLfsRadarPen.Mirror;
var
  i: Integer;
begin
  if FPoints[0].X = 0 then
    for i := FCount - 1 downto 0 do Add(LfsPoint(-FPoints[i].X, FPoints[i].Y))
  else
    for i := 0 to FCount - 1 do FPoints[i].X := -FPoints[i].X;
end;

procedure TLfsRadarPen.Fill(Color: TColor; const Opacity: Single);
var
  Placed: array[0..High(FPoints)] of TLfsPoint;
  X, Y: Single;
  i: Integer;
begin
  for i := 0 to FCount - 1 do
    begin
      X := FPoints[i].X * FScaleX;
      Y := FPoints[i].Y * FScaleY;
      Placed[i] := LfsPoint(FOrigin.X + X * FTurn.cos - Y * FTurn.sin, FOrigin.Y + X * FTurn.sin + Y * FTurn.cos);
    end;
  GdipSetSolidFillColor(FBrush, LfsGPColor(Color, Opacity));
  GdipFillPolygon(FGraphics, FBrush, @Placed, FCount, FillModeWinding);
end;

procedure TLfsRadarPen.Shape(const Half: array of TLfsPoint; Color: TColor; const Opacity: Single);
var
  i: Integer;
begin
  FCount := 0;
  Add(Half[0]);
  for i := 1 to High(Half) div 2 do Curve(Half[2 * i - 1], Half[2 * i]);
  if Half[0].X <> 0 then Fill(Color, Opacity);
  Mirror;
  Fill(Color, Opacity);
end;

procedure TLfsRadarPen.Sector(const Inner, Outer, Space: Single; Color: TColor);
const
  Steps = 10;
var
  Corner: Single;
  i: Integer;

  // The angle of the sector's side at Radius, from its middle
  function Side(const Radius: Single): Single;
  begin
    Result := Max(0, Pi / 8 - Space / 2 / Max(Radius, 0.01));
  end;

  // The angle at which the arc of Radius ends and its corner begins
  function Bend(const Radius: Single): Single;
  begin
    Result := Max(0, Side(Radius) - Corner / Max(Radius, 0.01));
  end;

  function At(const Radius, Angle: Single): TLfsPoint;
  begin
    Result := LfsPoint(Radius * Sin(Angle), -Radius * Cos(Angle));
  end;

begin
  if (Inner < 0) or (Outer - Inner < 0.1) then exit;
  Corner := (Outer - Inner) * 0.35;
  FCount := 0;
  for i := 0 to Steps do Add(At(Outer, Bend(Outer) * i / Steps));
  Curve(At(Outer, Side(Outer)), At(Outer - Corner, Side(Outer - Corner)));
  Add(At(Inner + Corner, Side(Inner + Corner)));
  Curve(At(Inner, Side(Inner)), At(Inner, Bend(Inner)));
  for i := Steps - 1 downto 0 do Add(At(Inner, Bend(Inner) * i / Steps));
  Mirror;
  Fill(Color, 1);
end;

procedure TLfsRadarPen.Circle(const Center: TLfsPoint; const Radius: Single; Color, LineColor: TColor);
begin
  if Color <> clNone then
    begin
      GdipSetSolidFillColor(FBrush, LfsGPColor(Color));
      GdipFillEllipse(FGraphics, FBrush, Center.X - Radius, Center.Y - Radius, 2 * Radius, 2 * Radius);
    end;
  GdipSetPenColor(FPen, LfsGPColor(LineColor));
  GdipDrawEllipse(FGraphics, FPen, Center.X - Radius, Center.Y - Radius, 2 * Radius, 2 * Radius);
end;

procedure TLfsRadarPen.Cross(const Center: TLfsPoint; const Radius: Single; LineColor: TColor);
begin
  GdipSetPenColor(FPen, LfsGPColor(LineColor));
  GdipDrawLine(FGraphics, FPen, Center.X - Radius, Center.Y, Center.X + Radius, Center.Y);
  GdipDrawLine(FGraphics, FPen, Center.X, Center.Y - Radius, Center.X, Center.Y + Radius);
end;

{ TLfsRadar }

constructor TLfsRadar.Create(AOwner: TComponent);
begin
  inherited;
  FSurface := TLfsGPSurface.Create(SmoothingModeAntiAlias, TextRenderingHintSystemDefault);
  FZoneColor := $00F3EFEC;
  FFarColor := $003DC5FF;
  FMiddleColor := $00008CFF;
  FNearColor := $002B35E5;
  FCarColor := $0063554B;
  FCarWidth := 22;
  FCarLength := 44;
  FZoneSize := 20;
  FGap := 8;
  FSectorGap := 6;
  if csDesigning in ComponentState then
    begin
      FDistances := SampleDistances;
      SetLength(FCars, Length(SampleCars));
      Move(SampleCars, FCars[0], SizeOf(SampleCars));
    end
  else
    SetDirections([]);
  Width := 120;
  Height := 120;
end;

destructor TLfsRadar.Destroy;
begin
  Race := nil;
  FSurface.Free;
  inherited;
end;

procedure TLfsRadar.SetRace(const Value: TLfsRace);
begin
  TLfsRace.Link(Self, FRace, Value);
end;

procedure TLfsRadar.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FRace) then
    FRace := nil;
end;

// The cars around the viewed player; in the IDE the sample stays
procedure TLfsRadar.UpdateData;
var
  Viewed: PLfsDriver;
begin
  if csDesigning in ComponentState then exit;
  Viewed := FRace.Player(FRace.ViewPLID);
  Distances := FRace.Distances(Viewed);
  Cars := FRace.NearCars(Viewed);
end;

procedure TLfsRadar.SetDistances(const Value: TLfsRaceDistances);
begin
  if not CompareMem(@FDistances, @Value, SizeOf(FDistances)) then
    begin
      FDistances := Value;
      Invalidate;
    end;
end;

procedure TLfsRadar.SetCars(const Value: TLfsRaceNearCars);
begin
  if (Length(Value) = Length(FCars)) and
    CompareMem(Pointer(Value), Pointer(FCars), Length(Value) * SizeOf(TLfsRaceNearCar)) then exit;
  FCars := Copy(Value);
  if FStyle = rsPlaces then Invalidate;
end;

function TLfsRadar.GetDirections: TLfsRaceDirections;
begin
  Result := TLfsRace.DistancesToDirections(FDistances);
end;

procedure TLfsRadar.SetDirections(const Value: TLfsRaceDirections);
var
  Value2: TLfsRaceDistances;
  Dir: TLfsRaceDirection;
begin
  for Dir := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    if Dir in Value then Value2[Dir] := RadarReach else Value2[Dir] := RadarNoCar;
  Distances := Value2;
end;

procedure TLfsRadar.SetStyle(const Value: TLfsRadarStyle);
begin
  if Value <> FStyle then
    begin
      FStyle := Value;
      Invalidate;
    end;
end;

procedure TLfsRadar.SetZoneColor(const Value: TColor);
begin
  if LfsChange(FZoneColor, Value) then Invalidate;
end;

procedure TLfsRadar.SetFarColor(const Value: TColor);
begin
  if LfsChange(FFarColor, Value) then Invalidate;
end;

procedure TLfsRadar.SetMiddleColor(const Value: TColor);
begin
  if LfsChange(FMiddleColor, Value) then Invalidate;
end;

procedure TLfsRadar.SetNearColor(const Value: TColor);
begin
  if LfsChange(FNearColor, Value) then Invalidate;
end;

procedure TLfsRadar.SetCarColor(const Value: TColor);
begin
  if LfsChange(FCarColor, Value) then Invalidate;
end;

procedure TLfsRadar.SetCarWidth(const Value: Integer);
begin
  if LfsChange(FCarWidth, Value) then Invalidate;
end;

procedure TLfsRadar.SetCarLength(const Value: Integer);
begin
  if LfsChange(FCarLength, Value) then Invalidate;
end;

procedure TLfsRadar.SetZoneSize(const Value: Integer);
begin
  if LfsChange(FZoneSize, Value) then Invalidate;
end;

procedure TLfsRadar.SetGap(const Value: Integer);
begin
  if LfsChange(FGap, Value) then Invalidate;
end;

procedure TLfsRadar.SetSectorGap(const Value: Integer);
begin
  if LfsChange(FSectorGap, Value) then Invalidate;
end;

procedure TLfsRadar.SetAutoFit(const Value: Boolean);
begin
  if LfsChange(FAutoFit, Value) then Invalidate;
end;

// 1 to 3, the higher the nearer the car is: the bands lit
function DistanceLevel(const Distance: Single): Integer;
begin
  if Distance <= RadarNear then
    Result := 3
  else if Distance <= RadarMiddle then
    Result := 2
  else
    Result := 1;
end;

function TLfsRadar.LevelColor(Level: Integer): TColor;
begin
  case Level of
    3: Result := FNearColor;
    2: Result := FMiddleColor;
  else
    Result := FFarColor;
  end;
end;

// A round face with a ring every RadarRing metres, the cars on it at their places, and on its rim their directions
procedure TLfsRadar.PaintPlaces(Pen: TLfsRadarPen; const Center: TLfsPoint; const Outer, SectorSpace: Single);
var
  Dir: TLfsRaceDirection;
  Rim, Metre, Size, Ring, Distance: Single;
  LineColor: TColor;
  i: Integer;
begin
  LineColor := LfsBlendColor(FZoneColor, FCarColor, 0.1);
  Rim := Outer * RadarRim;
  Metre := (Outer - Rim) / RadarReach;
  Pen.Circle(Center, Outer, LfsBlendColor(Color, FZoneColor, 0.4), LineColor);
  Pen.Cross(Center, Outer, LineColor);
  Ring := RadarRing;
  while Ring < RadarReach do
    begin
      Pen.Circle(Center, Ring * Metre, clNone, LineColor);
      Ring := Ring + RadarRing;
    end;
  Size := RadarCar * Metre;
  for i := 0 to High(FCars) do
    begin
      Distance := Hypot(FCars[i].Side, FCars[i].Ahead);
      if Distance >= RadarReach then continue;
      Pen.Place(LfsPoint(Center.X + FCars[i].Side * Metre, Center.Y - FCars[i].Ahead * Metre), FCars[i].Turn);
      PaintCar(Pen, Size, LevelColor(DistanceLevel(Distance)), Min(1, (RadarReach - Distance) / RadarFade));
    end;
  for Dir := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    if FDistances[Dir] <> RadarNoCar then
      begin
        Pen.Place(Center, Ord(Dir) * 45);
        Pen.Sector(Outer - Rim, Outer, SectorSpace, LevelColor(DistanceLevel(FDistances[Dir])));
      end;
  Pen.Place(Center, 0);
  PaintCar(Pen, Size, FCarColor, 1);
end;

// The car in a ring of bands, those of each direction lit from the outer one inwards
procedure TLfsRadar.PaintBands(Pen: TLfsRadarPen; const Center: TLfsPoint; const Outer, SectorSpace, Scale: Single);
var
  Dir: TLfsRaceDirection;
  Level, Band: Integer;
  Size, Edge: Single;
  BandColor: TColor;
begin
  Size := FZoneSize * Scale / (RadarBands + (RadarBands - 1) * RadarBandSpace);
  for Dir := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    begin
      Pen.Place(Center, Ord(Dir) * 45);
      if FDistances[Dir] = RadarNoCar then Level := 0 else Level := DistanceLevel(FDistances[Dir]);
      for Band := 1 to RadarBands do
        begin
          Edge := Outer - (Band - 1) * Size * (1 + RadarBandSpace);
          if Band <= Level then BandColor := LevelColor(Level) else BandColor := FZoneColor;
          Pen.Sector(Edge - Size, Edge, SectorSpace, BandColor);
        end;
    end;
  Pen.Place(Center, 0);
  PaintCar(Pen, FCarLength * Scale, FCarColor, 1);
end;

// A car seen from above where the pen is placed: Size long, its width as CarWidth is to CarLength
procedure TLfsRadar.PaintCar(Pen: TLfsRadarPen; const Size: Single; BodyColor: TColor; const Opacity: Single);
var
  Glass, Wheel: TColor;
begin
  if (FCarLength <= 0) or (FCarWidth <= 0) then exit;
  Glass := LfsBlendColor(BodyColor, clWhite, 0.75);
  Wheel := LfsBlendColor(BodyColor, clBlack, 0.45);
  Pen.Scale(Size * FCarWidth / FCarLength / CarShapeWidth, Size / CarShapeLength);
  Pen.Shape(CarFrontWheel, Wheel, Opacity);
  Pen.Shape(CarBackWheel, Wheel, Opacity);
  Pen.Shape(CarBody, BodyColor, Opacity);
  Pen.Shape(CarWindscreen, Glass, Opacity);
  Pen.Shape(CarSideWindow, Glass, Opacity);
  Pen.Shape(CarBackWindow, Glass, Opacity);
end;

// Anti-aliased with GDI+ off screen, then copied to the screen in one go
procedure TLfsRadar.Paint;
var
  Pen: TLfsRadarPen;
  Outer, Scale, SectorSpace: Single;
  Area: TRect; // without the border
  Center: TLfsPoint;
begin
  Area := ClientRect;
  Pen := TLfsRadarPen.Create(FSurface.Graphics(Area.Right, Area.Bottom), Color);
  try
    Center := LfsPoint(Area.Right / 2, Area.Bottom / 2);
    Outer := FCarLength / 2 + FGap + FZoneSize;
    if FAutoFit and (Outer > 0) then
      Scale := Min(Area.Right, Area.Bottom) * RadarFill / (2 * Outer)
    else
      Scale := 1;
    Outer := Outer * Scale;
    // As wide between two sectors on the inside as on the outside
    SectorSpace := FSectorGap * Pi / 180 * (Outer - FZoneSize * Scale / 2);
    if Outer > 0 then
      case FStyle of
        rsPlaces: PaintPlaces(Pen, Center, Outer, SectorSpace);
        rsBands: PaintBands(Pen, Center, Outer, SectorSpace, Scale);
      end;
  finally
    Pen.Free;
  end;
  FSurface.CopyTo(Canvas.Handle);
end;

end.
