unit LfsRadar;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, SysUtils, Classes, Controls, Graphics, LfsGdiP, LfsTypes, LfsRace;

type
  // Radar for the viewed car: the car in the middle of a ring of eight sectors, one per
  // direction (front at the top, clockwise); a sector lights up while another car is in
  // that direction: in ActiveColor for a car right there, fading with the distance of the
  // nearest car of the direction (TLfsRace.Distances) to a very faint ActiveColor at the radar's
  // reach (RadarReach; RadarFade of the way to ZoneColor). Linked to a race, it updates itself;
  // without one, set Distances or Directions. Drawn in the middle of the control, at its
  // sizes in pixels, or with AutoFit scaled to the control.
  TLfsRadar = class(TGraphicControl, ILfsRaceView)
  private
    FSurface: TLfsGPSurface;
    FRace: TLfsRace;
    FDistances: TLfsRaceDistances;
    FZoneColor: TColor;
    FActiveColor: TColor;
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
    procedure SetZoneColor(const Value: TColor);
    procedure SetActiveColor(const Value: TColor);
    procedure SetCarColor(const Value: TColor);
    procedure SetCarWidth(const Value: Integer);
    procedure SetCarLength(const Value: Integer);
    procedure SetZoneSize(const Value: Integer);
    procedure SetGap(const Value: Integer);
    procedure SetSectorGap(const Value: Integer);
    procedure SetAutoFit(const Value: Boolean);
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
  published
    property Race: TLfsRace read FRace write SetRace;
    property ZoneColor: TColor read FZoneColor write SetZoneColor default $00EBEBEB;
    // A car right beside; farther cars fade towards ZoneColor
    property ActiveColor: TColor read FActiveColor write SetActiveColor default $00008CFF;
    property CarColor: TColor read FCarColor write SetCarColor default clGray;
    property CarWidth: Integer read FCarWidth write SetCarWidth default 22;
    property CarLength: Integer read FCarLength write SetCarLength default 44;
    // Thickness of the ring
    property ZoneSize: Integer read FZoneSize write SetZoneSize default 18;
    // Space between the car and the ring
    property Gap: Integer read FGap write SetGap default 6;
    // Degrees between two sectors
    property SectorGap: Integer read FSectorGap write SetSectorGap default 4;
    // Scales the drawing with the control: the ring fills the smaller side, CarWidth,
    // CarLength, ZoneSize and Gap giving the proportions (their defaults are the pixels of a
    // 120 x 120 radar); off, they are pixels
    property AutoFit: Boolean read FAutoFit write SetAutoFit default False;
    property Align;
    property Anchors;
    property Color;
    property ParentColor;
    property Constraints;
    property Hint;
    property ParentShowHint;
    property ShowHint;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
  end;

implementation

const
  RadarFade = 0.85; // a car at the radar's reach: this much of the way from ActiveColor to ZoneColor
  RadarFill = 92 / 120; // the ring's diameter over the smaller side: the default 46 radius in 120 pixels
  RadarCarCorner = 8; // diameter of the car's rounded corners, in the units of CarWidth and CarLength

{ TLfsRadar }

constructor TLfsRadar.Create(AOwner: TComponent);
begin
  inherited;
  // Paints its whole area (background included) from a buffer: the parent does not
  // erase it first, which would flicker
  ControlStyle := ControlStyle + [csOpaque];
  FSurface := TLfsGPSurface.Create(SmoothingModeAntiAlias, TextRenderingHintSystemDefault);
  FZoneColor := $00EBEBEB;
  FActiveColor := $00008CFF;
  SetDirections([]);
  FCarColor := clGray;
  FCarWidth := 22;
  FCarLength := 44;
  FZoneSize := 18;
  FGap := 6;
  FSectorGap := 4;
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

// Distances of the cars around the viewed player
procedure TLfsRadar.UpdateData;
begin
  Distances := FRace.Distances(FRace.Player(FRace.ViewPLID));
end;

procedure TLfsRadar.SetDistances(const Value: TLfsRaceDistances);
begin
  if not CompareMem(@FDistances, @Value, SizeOf(FDistances)) then
    begin
      FDistances := Value;
      Invalidate;
    end;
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

procedure TLfsRadar.SetZoneColor(const Value: TColor);
begin
  if LfsChange(FZoneColor, Value) then Invalidate;
end;

procedure TLfsRadar.SetActiveColor(const Value: TColor);
begin
  if LfsChange(FActiveColor, Value) then Invalidate;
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

// Anti-aliased with GDI+ off screen, then copied to the screen in one go
procedure TLfsRadar.Paint;
var
  Graphics: GpGraphics;
  Brush: GpBrush;
  Path: GpPath;
  CenterX, CenterY, Inner, Outer, Start, Sweep, X, Y, R, Scale, CarW, CarL: Single;
  Dir: TLfsRaceDirection;

  // Fills the closed figure of the path's arcs, then deletes the path
  procedure FillPath(Color: TColor);
  begin
    GdipClosePathFigure(Path);
    GdipSetSolidFillColor(Brush, LfsGPColor(Color));
    GdipFillPath(Graphics, Brush, Path);
    GdipDeletePath(Path);
  end;

begin
  Graphics := FSurface.Graphics(Width, Height);
  GdipGraphicsClear(Graphics, LfsGPColor(Color));
  CenterX := Width / 2;
  CenterY := Height / 2;
  // AutoFit: the ring's diameter fills RadarFill of the smaller side, the car, gap and
  // ring keeping their proportions
  Inner := FCarLength / 2 + FGap;
  Outer := Inner + FZoneSize;
  if not FAutoFit then
    Scale := 1
  else
    begin
      if Width < Height then Scale := Width else Scale := Height;
      if Outer > 0 then Scale := Scale * RadarFill / (2 * Outer) else Scale := 0;
    end;
  Inner := Inner * Scale;
  Outer := Outer * Scale;
  CarW := FCarWidth * Scale;
  CarL := FCarLength * Scale;
  Sweep := 45 - FSectorGap;
  GdipCreateSolidFill(0, Brush);
  // Sector of each direction, centred on it: front at -90 degrees, clockwise
  for Dir := Low(TLfsRaceDirection) to High(TLfsRaceDirection) do
    begin
      Start := -90 + Ord(Dir) * 45 - Sweep / 2;
      GdipCreatePath(FillModeAlternate, Path);
      GdipAddPathArc(Path, CenterX - Outer, CenterY - Outer, 2 * Outer, 2 * Outer, Start, Sweep);
      GdipAddPathArc(Path, CenterX - Inner, CenterY - Inner, 2 * Inner, 2 * Inner, Start + Sweep, -Sweep);
      if FDistances[Dir] = RadarNoCar then
        FillPath(FZoneColor)
      else
        FillPath(LfsBlendColor(FActiveColor, FZoneColor, RadarFade * FDistances[Dir] / RadarReach));
    end;
  // The car: rounded rectangle
  X := CenterX - CarW / 2;
  Y := CenterY - CarL / 2;
  R := RadarCarCorner * Scale;
  GdipCreatePath(FillModeAlternate, Path);
  GdipAddPathArc(Path, X, Y, R, R, 180, 90);
  GdipAddPathArc(Path, X + CarW - R, Y, R, R, 270, 90);
  GdipAddPathArc(Path, X + CarW - R, Y + CarL - R, R, R, 0, 90);
  GdipAddPathArc(Path, X, Y + CarL - R, R, R, 90, 90);
  FillPath(FCarColor);
  GdipDeleteBrush(Brush);
  FSurface.CopyTo(Canvas.Handle);
end;

end.
