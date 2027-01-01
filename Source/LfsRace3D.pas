{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRace3D;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Messages, SysUtils, Classes, Controls, Graphics, Math, LfsTypes, LfsControls, LfsClock, LfsGdiP, LfsMath3D, LfsTrack,
  LfsRace, LfsCanvas, LfsRace3DModels, LfsRace3DRender;

type
  // Where the view's camera is:
  // rcChase      behind and above the followed car, turning with it
  // rcHelicopter high above the followed car, north up
  // rcTrackside  a TV camera beside the track ahead of the followed car, turning and zooming
  //              to keep it in the picture; it moves on once the car has passed
  // rcOrbit      the whole track (or every car) from above its middle
  // Dragging with the left button turns the camera around what it looks at (not rcTrackside),
  // the mouse wheel zooms, a double click returns to the camera's own place.
  TLfsRace3DCamera = (rcChase, rcHelicopter, rcTrackside, rcOrbit);

  // What a label shows, as LFS sent it: the label is made again only when this changes
  TLfsRace3DLabelKey = packed record
    Name: array[0..24] of AnsiChar; // the player's name (PName)
    Car: Cardinal; // the car name (CName), for the title
    Camera: Integer; // the camera, for the title; -1 a driver's name
  end;

  // A text as a texture: white with the text's coverage as alpha, tinted when drawn
  TLfsRace3DLabel = record
    Key: TLfsRace3DLabelKey;
    Made: boolean; // made for Key (Image nil: no text)
    Image: TLfsRace3DImage;
    Width, Height: Integer; // pixels of the text
    TexWidth, TexHeight: Integer;
  end;

  // A car as drawn in a frame: where it is now, moved on from its last position by its speed
  // and turn rate since that position came, and from where it was drawn before
  TLfsRace3DCar = record
    Player: PLfsDriver;
    Pos: TLfsVector3;
    Heading: Single; // radians, LFS convention (anticlockwise from world Y)
    Motion: Single; // radians, direction of motion
    Speed: Single; // m/s
    TurnRate: Single; // radians a second, anticlockwise
    World: TLfsMatrix; // from the dummy car's coordinates to the world, this frame (leaning)
  end;
  TLfsRace3DCarArray = array of TLfsRace3DCar;

  // How a car stands, besides where it is: nose up or down on a slope, leaning out of a corner
  TLfsRace3DStance = record
    Pitch: Single; // radians
    Lean: Single; // radians, the right side down
    Sample: TLfsVector3; // where the slope was last measured
    Sampled: boolean;
  end;

  // Where a car was drawn last, and when (LfsSeconds)
  TLfsRace3DShown = record
    Pos: TLfsVector3;
    Heading: Single;
    Time: Double;
  end;

  // 3D view of a race, lit by the sun under a sky, drawn by Direct3D 9 or OpenGL (Engine): the
  // track (asphalt between
  // the road edges, grass verges, kerbs in the corners and trees around the track of a path or,
  // without one, the roads learned from the cars) on a terrain following its heights, the cars
  // (one dummy car in each player's paint) with their shadows, the drivers' names and a title.
  // Linked to a race (Race), it follows FollowPLID (0: the car viewed in LFS) with its Camera.
  // Several views of one race show it from several cameras at once; each has its own device or
  // context. Where its engine is missing the view says so.
  TLfsRace3D = class(TLfsPanel, ILfsRaceView)
  private
    FRace: TLfsRace;
    FCamera: TLfsRace3DCamera;
    FFollowPLID: Byte;
    FShowNames: boolean;
    FShowTitle: boolean;
    FFrameRate: Word;
    FZoom: Single;
    FYaw, FPitch: Single; // degrees the user turned the camera (drag)
    FSkyColor, FHazeColor, FGroundColor, FRoadColor, FVergeColor, FLineColor: TColor;
    FOnCarClick: TLfsRaceDriverEvent;
    // Engine
    FEngine: TLfsRace3DEngine;
    FRenderer: TLfsRace3DRenderer;
    FFailed: boolean; // the engine cannot draw on this window
    FTextures: array[TLfsRace3DTexture] of TLfsRace3DImage;
    // Scene: the track (grass, asphalt, the rest), the ground, the marker and the
    // shadows of the frame, the sky, the dummy car's ball and its heading line; all of them in FMeshes
    FMeshes: TList;
    FGrassMesh, FRoadMesh, FPlainMesh, FGroundMesh, FMarkMesh, FShadowMesh,
      FSkyMesh, FCarMesh, FHeadingMesh: TLfsRace3DMesh;
    FSkyBuilt: boolean;
    FTerrain: TLfsRace3DTerrain;
    FTerrainBuild: TLfsRace3DTerrainBuild; // the next one, while it is made
    FSamples: TLfsVector3Array; // points of the track's surface, for the terrain
    FSampleCount: Integer;
    FTerrainBuilt: Cardinal; // GetTickCount of the last terrain built, 0 = none for this track
    FTerrainStale: boolean; // a car is under the terrain of the learned roads: built again soon
    FStances: array[Byte] of TLfsRace3DStance; // by PLID
    FShown: array[Byte] of TLfsRace3DShown; // by PLID
    // Track
    FTrackName: string;
    FTrackLoads: Cardinal;
    FRoadsBuilt: Cardinal; // GetTickCount of the last learned roads built
    FHasTrack: boolean;
    FTrackCenter: TLfsVector3;
    FTrackRadius: Single;
    FGroundZ: Single;

    FMinCarZ: Single;
    FHasCarZ: boolean;
    FCars: TLfsRace3DCarArray;
    FCarCount: Integer;
    FPoints: TLfsPointArray; // a learned road's points (BuildRoads)
    FNormals: TLfsPointArray;
    FHeightsZ: TLfsSingleArray; // heights of a learned road's points (BuildRoads)
    FKnown: TLfsBooleanArray; // whether they have one
    // Camera
    FEye: TLfsVector3;
    FViewProj: TLfsMatrix;
    FFrameTime: Double;
    FChaseYaw: Single;
    FChasePLID: Byte;
    FTvEye: TLfsVector3;
    FTvPLID: Byte;
    FTvSide: Integer;
    // Text
    FLabels: array[Byte] of TLfsRace3DLabel; // [0] the title, else by PLID
    FTextSurface: TLfsGPSurface;
    FTextFont: GpFont;
    FTextFormat: GpStringFormat;
    FTextBrush: GpBrush;
    // Mouse and frames
    FFrames: TLfsFrameTimer;
    FMouseDown, FDragged: boolean;
    FMouseStart, FMouseLast: TPoint;
    procedure SetRace(const Value: TLfsRace);
    procedure SetCamera(const Value: TLfsRace3DCamera);
    procedure SetFollowPLID(const Value: Byte);
    procedure SetShowNames(const Value: boolean);
    procedure SetShowTitle(const Value: boolean);
    procedure SetFrameRate(const Value: Word);
    procedure SetZoom(const Value: Single);
    procedure SetSkyColor(const Value: TColor);
    procedure SetHazeColor(const Value: TColor);
    procedure SkyColorChanged;
    procedure SetGroundColor(const Value: TColor);
    procedure SetRoadColor(const Value: TColor);
    procedure SetVergeColor(const Value: TColor);
    procedure SetLineColor(const Value: TColor);
    procedure SetEngine(const Value: TLfsRace3DEngine);
    procedure TrackColorChanged;
    procedure NextFrame(Sender: TObject);
    procedure UpdateFrames;
    function HasCars: boolean;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure CMColorChanged(var Message: TMessage); message CM_COLORCHANGED;
    // Engine
    function NewMesh(TexScale: Single = 0; Mottle: Single = 0): TLfsRace3DMesh;
    function RendererReady: boolean;
    procedure ReleaseRenderer;
    // Scene
    procedure CheckTrack;
    procedure BuildTrack;
    procedure BuildPath(Path: TLfsTrackPath);
    procedure PlantTrees(Path: TLfsTrackPath);
    procedure BuildRoads(Roads: TLfsTrackRoads);
    procedure AddSample(const P: TLfsVector3);
    procedure BuildTerrain(Wait: boolean);
    procedure TakeTerrain;
    procedure PrepareTerrain;
    procedure ColorGround;
    procedure CollectCars(const Time: Double);
    function DrivenOn(const Car: TLfsRace3DCar; const From: TLfsVector3; Run: Single): TLfsVector3;
    procedure MoveSmoothly(var Car: TLfsRace3DCar; const Time: Double);
    function Followed: Integer;
    function CarScale: Single;
    function CarMatrix(const Car: TLfsRace3DCar; Scale: Single): TLfsMatrix;
    function AboveCar(const Car: TLfsRace3DCar; Height: Single): TLfsVector3;
    procedure BuildFrame(Follow: Integer);
    procedure DrawSky(Radius: Single);
    procedure DrawShadows;
    procedure DrawVehicles;
    function PaintOf(const Car: TLfsRace3DCar): TColor;
    procedure PlaceCamera(Follow: Integer; Elapsed: Single; out At: TLfsVector3; out Fov: Single);
    function TracksideEye(const Car: TLfsRace3DCar): TLfsVector3;
    function OrbitDistance: Single;
    function CameraDistance: Single;
    function ScreenPoint(const P: TLfsVector3; out X, Y: Single): boolean;
    procedure Render;
    procedure PaintPlaceholder(const Text: string);
    // Text
    procedure ClearLabels;
    function ShowLabel(Slot: Byte; Player: PLfsDriver; Camera: Integer): boolean;
    function LabelText(Player: PLfsDriver; Camera: Integer): WideString;
    function MakeLabel(var L: TLfsRace3DLabel; const Text: WideString): boolean;
    procedure DrawLabel(Slot: Byte; X, Y: Single; Color: TColor);
    procedure DrawOverlay(Follow: Integer);
  protected
    procedure Paint; override;
    procedure DestroyWnd; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure UpdateData;
    // The camera back at its own place: no turn, no zoom
    procedure ResetCamera;
    // The car drawn nearest to a point of the control (within 24 pixels), nil if none
    function CarAt(X, Y: Integer): PLfsDriver;
    // The player the camera follows now (FollowPLID, the car viewed in LFS or the first car)
    function FollowedPlayer: PLfsDriver;
    // The mouse moved with the left button down since it went down: a drag, not a click
    property Dragged: boolean read FDragged;
  published
    property Race: TLfsRace read FRace write SetRace;
    // What draws the view; changing it makes the view's window again (a window's OpenGL pixel
    // format is set once)
    property Engine: TLfsRace3DEngine read FEngine write SetEngine default reDirect3D;
    property Camera: TLfsRace3DCamera read FCamera write SetCamera default rcChase;
    // The car to follow; 0 = the car viewed in LFS
    property FollowPLID: Byte read FFollowPLID write SetFollowPLID default 0;
    property ShowNames: boolean read FShowNames write SetShowNames default true;
    // Camera and followed driver (and vehicle) at the top left
    property ShowTitle: boolean read FShowTitle write SetShowTitle default true;
    // Frames a second while cars are on the track: the cars move on smoothly between the race's
    // updates. 0 = a frame only with every race update.
    property FrameRate: Word read FFrameRate write SetFrameRate default 60;
    property Zoom: Single read FZoom write SetZoom;
    // Overhead
    property SkyColor: TColor read FSkyColor write SetSkyColor default $00D2A05A;
    // The horizon, and what the distance fades into
    property HazeColor: TColor read FHazeColor write SetHazeColor default $00EBDCC8;
    property GroundColor: TColor read FGroundColor write SetGroundColor default $00468C5A;
    property RoadColor: TColor read FRoadColor write SetRoadColor default $00686464;
    // Between the road's edge and the track's outer limit
    property VergeColor: TColor read FVergeColor write SetVergeColor default $00509A6E;
    property LineColor: TColor read FLineColor write SetLineColor default $00F0F0F0;
    // A left click on a car (not at the end of a drag)
    property OnCarClick: TLfsRaceDriverEvent read FOnCarClick write FOnCarClick;
    // The ground while there is no picture: in the IDE, or without the engine
    property Color default clWindow;
    property ParentColor default false;
    property Align;
    property Anchors;
    property Constraints;
    property Font;
    property ParentFont;
    property Hint;
    property ParentShowHint;
    property ShowHint;
    property TabOrder;
    property TabStop default true;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
  end;

implementation

uses
  LfsRace3DD3D, LfsRace3DGL;

const
  Engines: array[TLfsRace3DEngine] of TLfsRace3DRendererClass = (TLfsRace3DD3DRenderer, TLfsRace3DGLRenderer);
  CameraNames: array[TLfsRace3DCamera] of string = ('Chase', 'Helicopter', 'TV', 'Orbit');
  // Paints, by PLID
  CarColors: array[0..11] of TColor = (
    $002E2ED8, $00C86414, $003CA028, $0000A0F0, $00A0329A, $00B4AA0A,
    $00EBEBEB, $00303030, $008C50E6, $0014BEA0, $00285A9A, $00E66450);
  MarkColor = $0000E6FF; // the followed car's marker and name
  KerbRed = $002828D2;
  KerbWhite = $00F0F0F0;
  CarGround = LfsCarGround;
  ShadowPull = 0.3; // metres a shadow is drawn nearer the camera than it lies (ShadowCorner)
  RoadsRebuildTime = 3000; // ms between two builds of the learned roads
  RoadsTurnTime = 100; // ms between those of two views
  EdgeLineWidth = 0.25; // metres
  KerbWidth = 1.1; // metres outside the road edge
  KerbCurvature = 1 / 140; // radians a metre: a tighter bend has kerbs
  TreeSpacing = 16; // metres of track between two places trees may stand
  GrassTile = 24; // metres the grass texture repeats after
  GrassMottle = 0.12; // the grass's lighter and darker patches, of its brightness either way

  AsphaltTile = 4; // metres the asphalt texture repeats after
  TerrainBelow = 0.35; // metres the ground lies under the track's surface
  TerrainMargin = 250; // metres of ground around the track
  TerrainRebuildTime = 15000; // ms between two terrains of the learned roads
  LabelReach = 400; // metres: farther names are not shown, except from above (helicopter, orbit)
  TvReach = 110; // metres: a car farther from the TV camera moves the camera on
  TvLead = 70; // metres ahead of the car the TV camera goes
  PickRadius = 24; // pixels
  LeanPerAccel = 0.01; // radians a car leans out of a corner per m/s2 it is pushed sideways (5.6 degrees a g)
  MaxLean = 0.12; // radians
  MaxAhead = 0.3; // seconds a car is moved on without a new position
  CatchUp = 8; // a second: how fast a car gets from where it was drawn to where a new position has it
  MaxCatchUp = 10; // metres: farther off it was put there (a reset, the pits), not driven
  Up: TLfsVector3 = (X: 0; Y: 0; Z: 1);

var
  RoadsTurn: Cardinal; // GetTickCount of the last learned roads built, of any view

// The angle A - B in -Pi..Pi
function AngleDiff(A, B: Single): Single;
begin
  Result := A - B;
  while Result > Pi do Result := Result - 2 * Pi;
  while Result < -Pi do Result := Result + 2 * Pi;
end;

// The front of a car heading H, and its right (LFS headings: anticlockwise from world Y)
function FrontOf(H: Single): TLfsVector3;
begin
  Result := LfsVec3(-Sin(H), Cos(H), 0);
end;

function RightOf(H: Single): TLfsVector3;
begin
  Result := LfsVec3(Cos(H), Sin(H), 0);
end;

// Where a car is, metres (its middle, CarGround above the road)
function CarPosition(Player: PLfsDriver): TLfsVector3;
begin
  Result := LfsVec3(LfsUnit(Player.Info.X), LfsUnit(Player.Info.Y), LfsUnit(Player.Info.Z));
end;

// Radians a second a car turns, anticlockwise (AngVel: 16384 = a turn a second)
function TurnRateOf(Player: PLfsDriver): Single;
begin
  Result := Player.Info.AngVel * (2 * Pi / 16384);
end;

// A point Side metres to the right of a path node (left is negative), Lift above it
function NodePoint(const N: TLfsTrackNode; Side, Lift: Single): TLfsVector3;
begin
  Result := LfsVec3(N.X + N.DirY * Side, N.Y - N.DirX * Side, N.Z + Lift);
end;

{ TLfsRace3D }

constructor TLfsRace3D.Create(AOwner: TComponent);
begin
  inherited;
  TabStop := true;
  FCamera := rcChase;
  FShowNames := true;
  FShowTitle := true;
  FFrameRate := 60;
  FZoom := 1;
  FSkyColor := $00D2A05A;
  FHazeColor := $00EBDCC8;
  FGroundColor := $00468C5A;
  FRoadColor := $00686464;
  FVergeColor := $00509A6E;
  FLineColor := $00F0F0F0;
  FMeshes := TList.Create;
  FGrassMesh := NewMesh(GrassTile, GrassMottle);
  FRoadMesh := NewMesh(AsphaltTile);
  FPlainMesh := NewMesh;
  FTerrain := TLfsRace3DTerrain.Create(GrassTile, GrassMottle); // empty until the first is built (BuildTerrain)
  FGroundMesh := NewMesh(GrassTile);
  FMarkMesh := NewMesh;
  FShadowMesh := NewMesh;
  FSkyMesh := NewMesh;
  FCarMesh := NewMesh;
  FHeadingMesh := NewMesh;
  LfsBuildDummyCar(FCarMesh, FHeadingMesh);
  FTextSurface := TLfsGPSurface.Create(SmoothingModeAntiAlias, TextRenderingHintAntiAlias);
  FTextFormat := LfsGPCreateTextFormat;
  GdipCreateSolidFill($FFFFFFFF, FTextBrush);
  FFrames := TLfsFrameTimer.Create(NextFrame);
  UpdateFrames;
  Width := 320;
  Height := 240;
end;

destructor TLfsRace3D.Destroy;
var
  i: Integer;
begin
  Race := nil;
  FFrames.Free;
  FreeAndNil(FTerrainBuild);
  ReleaseRenderer;
  for i := 0 to FMeshes.Count - 1 do
    TObject(FMeshes[i]).Free;
  FMeshes.Free;
  FTerrain.Free;
  FTextSurface.Free;
  if FTextFont <> nil then GdipDeleteFont(FTextFont);
  GdipDeleteStringFormat(FTextFormat);
  GdipDeleteBrush(FTextBrush);
  inherited;
end;

// A mesh of the view: freed with it, its buffer freed with the engine
function TLfsRace3D.NewMesh(TexScale: Single = 0; Mottle: Single = 0): TLfsRace3DMesh;
begin
  Result := TLfsRace3DMesh.Create(TexScale, Mottle);
  FMeshes.Add(Result);
end;

procedure TLfsRace3D.SetRace(const Value: TLfsRace);
begin
  TLfsRace.Link(Self, FRace, Value);
  FTrackName := #0; // built again from the new race
  Invalidate;
end;

procedure TLfsRace3D.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FRace) then
    FRace := nil;
end;

procedure TLfsRace3D.SetCamera(const Value: TLfsRace3DCamera);
begin
  if FCamera = Value then exit;
  FCamera := Value;
  ResetCamera;
end;

procedure TLfsRace3D.SetFollowPLID(const Value: Byte);
begin
  if LfsChange(FFollowPLID, Value) then Invalidate;
end;

procedure TLfsRace3D.SetShowNames(const Value: boolean);
begin
  if LfsChange(FShowNames, Value) then Invalidate;
end;

procedure TLfsRace3D.SetShowTitle(const Value: boolean);
begin
  if LfsChange(FShowTitle, Value) then Invalidate;
end;

procedure TLfsRace3D.SetFrameRate(const Value: Word);
begin
  FFrameRate := Value;
  UpdateFrames;
end;

procedure TLfsRace3D.SetZoom(const Value: Single);
begin
  if LfsChange(FZoom, EnsureRange(Value, 0.05, 20)) then Invalidate;
end;

procedure TLfsRace3D.SetSkyColor(const Value: TColor);
begin
  if LfsChange(FSkyColor, Value) then SkyColorChanged;
end;

procedure TLfsRace3D.SetHazeColor(const Value: TColor);
begin
  if LfsChange(FHazeColor, Value) then SkyColorChanged;
end;

procedure TLfsRace3D.SkyColorChanged;
begin
  FSkyBuilt := false;
  Invalidate;
end;

// The VCL gives the brush the Color, but the picture has no ground of one colour, which a look could go on with in a
// frame round it
procedure TLfsRace3D.CMColorChanged(var Message: TMessage);
begin
  inherited;
  Brush.Style := bsClear;
end;

procedure TLfsRace3D.SetGroundColor(const Value: TColor);
begin
  if LfsChange(FGroundColor, Value) then
    begin
      if FTerrainBuild <> nil then TakeTerrain; // it is made in the old colour
      ColorGround;
      Invalidate;
    end;
end;

// The track is built again in the new colours
procedure TLfsRace3D.TrackColorChanged;
begin
  FTrackName := #0;
  Invalidate;
end;

procedure TLfsRace3D.SetRoadColor(const Value: TColor);
begin
  if LfsChange(FRoadColor, Value) then TrackColorChanged;
end;

procedure TLfsRace3D.SetVergeColor(const Value: TColor);
begin
  if LfsChange(FVergeColor, Value) then TrackColorChanged;
end;

procedure TLfsRace3D.SetLineColor(const Value: TColor);
begin
  if LfsChange(FLineColor, Value) then TrackColorChanged;
end;

procedure TLfsRace3D.ResetCamera;
begin
  FYaw := 0;
  FPitch := 0;
  FZoom := 1;
  FChasePLID := 0;
  FTvPLID := 0;
  Invalidate;
end;

procedure TLfsRace3D.UpdateFrames;
begin
  if csDesigning in ComponentState then FFrames.FrameRate := 0 else FFrames.FrameRate := FFrameRate;
end;

function TLfsRace3D.HasCars: boolean;
var
  Slot: Integer;
  Player: PLfsDriver;
begin
  Slot := 0;
  Result := Assigned(FRace) and FRace.NextReady(Slot, Player);
end;

// Frames only while there are cars to move on
procedure TLfsRace3D.NextFrame(Sender: TObject);
begin
  if HasCars then Invalidate;
end;

// The lowest car (the ground without a track), and the slope each car drives on: the rise over
// the last metre or more it drove, ahead of its nose (its nose up or down). Each car leans out of
// its corner by how hard it is pushed sideways (its speed times its turn rate, forwards; LFS
// sends no roll): body roll, not the road's banking, which the track does not tell.
procedure TLfsRace3D.UpdateData;
var
  Slot: Integer;
  Player: PLfsDriver;
  P, Front: TLfsVector3;
  Run, Rise, Heading, Sideways: Single;
begin
  CheckTrack;
  Slot := 0;
  while FRace.NextReady(Slot, Player) do
    begin
      P := CarPosition(Player);
      // Under the ground of the learned roads (its point not learned yet, or not built in)
      if (FRace.TrackPath.Count = 0) and FTerrain.Valid and (FTerrainBuild = nil) and (FTerrain.Height(P.X, P.Y) > P.Z - CarGround - 0.1) then
        FTerrainStale := true;
      if not FHasCarZ or (P.Z < FMinCarZ) then
        begin
          FMinCarZ := P.Z;
          FHasCarZ := true;
        end;
      Heading := LfsHeadingRad(Player.Info.Heading);
      with FStances[Player.PLID] do
        begin
          // A left turn (anticlockwise) leans the car to the right
          Sideways := LfsSpeedMS(Player.Info.Speed) * TurnRateOf(Player) * Cos(LfsHeadingRad(Player.Info.Direction) - Heading);
          Lean := Lean + (EnsureRange(Sideways * LeanPerAccel, -MaxLean, MaxLean) - Lean) * 0.5;
          Run := Hypot(P.X - Sample.X, P.Y - Sample.Y);
          if not Sampled or (Run > 20) then
            begin
              Sample := P;
              Sampled := true;
              Pitch := 0;
            end
          else if Run >= 1 then
            begin
              Rise := P.Z - Sample.Z;
              Front := FrontOf(Heading);
              if (P.X - Sample.X) * Front.X + (P.Y - Sample.Y) * Front.Y < 0 then
                Rise := -Rise; // driving backwards: the slope ahead of the nose is the other way
              Pitch := Pitch + (EnsureRange(ArcTan2(Rise, Run), -0.35, 0.35) - Pitch) * 0.5;
              Sample := P;
            end;
        end;
    end;
  // A frame between two of the screen's would only make them uneven
  if (FFrames.FrameRate = 0) or not HasCars then Invalidate;
end;

procedure TLfsRace3D.CMFontChanged(var Message: TMessage);
begin
  inherited;
  ClearLabels;
  if FTextFont <> nil then
    begin
      GdipDeleteFont(FTextFont);
      FTextFont := nil;
    end;
  Invalidate;
end;

// A new window needs a new engine
procedure TLfsRace3D.DestroyWnd;
begin
  ReleaseRenderer;
  inherited;
end;

procedure TLfsRace3D.SetEngine(const Value: TLfsRace3DEngine);
begin
  if FEngine = Value then exit;
  ReleaseRenderer;
  FEngine := Value;
  if HandleAllocated and not (csDesigning in ComponentState) then RecreateWnd;
  Invalidate;
end;

{ Engine }

// The engine, made on first use with the scene's textures; false where it cannot draw
function TLfsRace3D.RendererReady: boolean;
var
  Kind: TLfsRace3DTexture;
begin
  Result := false;
  if FFailed then exit;
  if FRenderer = nil then
    begin
      FRenderer := Engines[FEngine].Create(Handle);
      if not FRenderer.Start then
        begin
          FreeAndNil(FRenderer);
          FFailed := true;
          exit;
        end;
      for Kind := Low(TLfsRace3DTexture) to High(TLfsRace3DTexture) do
        FTextures[Kind] := FRenderer.NewImage(LfsTextureLevels(Kind), true);
    end;
  Result := true;
end;

// What the engine made goes before it
procedure TLfsRace3D.ReleaseRenderer;
var
  Kind: TLfsRace3DTexture;
  i: Integer;
begin
  ClearLabels;
  if (FTerrainBuild <> nil) and FTerrainBuild.Done then TakeTerrain; // it can have buffers already
  FTerrain.ReleaseBuffers;
  for i := 0 to FMeshes.Count - 1 do
    TLfsRace3DMesh(FMeshes[i]).ReleaseBuffer;
  for Kind := Low(TLfsRace3DTexture) to High(TLfsRace3DTexture) do
    FreeAndNil(FTextures[Kind]);
  FreeAndNil(FRenderer);
  FFailed := false;
end;

{ Scene }

// The track is built again when the race's track changes or loads, and the learned roads
// (no path) every RoadsRebuildTime while they are learned, the views of a program in turns
procedure TLfsRace3D.CheckTrack;
begin
  if FRace = nil then exit;
  if (FRace.Track <> FTrackName) or (FRace.TrackLoads <> FTrackLoads) then
    begin
      FTerrainBuilt := 0;
      if FRace.Track <> FTrackName then
        begin
          FHasCarZ := false;
          FTvPLID := 0;
        end;
      FTrackName := FRace.Track;
      FTrackLoads := FRace.TrackLoads;
      BuildTrack;
    end
  else if (FRace.TrackPath.Count = 0) and (FRace.TrackRoads.LineCount > 0)
    and (GetTickCount - FRoadsBuilt >= RoadsRebuildTime) and (GetTickCount - RoadsTurn >= RoadsTurnTime) then
    BuildTrack;
end;

procedure TLfsRace3D.BuildTrack;
var
  Bounds: TLfsRect;
begin
  FGrassMesh.Clear;
  FRoadMesh.Clear;
  FPlainMesh.Clear;
  FSampleCount := 0;
  FHasTrack := false;
  if FRace = nil then exit;
  if FRace.TrackPath.Count > 0 then
    BuildPath(FRace.TrackPath)
  else
    BuildRoads(FRace.TrackRoads);
  FHasTrack := FRace.TrackBounds(Bounds);
  if FHasTrack then
    begin
      FTrackCenter.X := (Bounds.Left + Bounds.Right) / 2;
      FTrackCenter.Y := (Bounds.Top + Bounds.Bottom) / 2;
      FTrackRadius := Hypot(Bounds.Right - Bounds.Left, Bounds.Top - Bounds.Bottom) / 2;
    end;
end;

// Every continuous piece of the path: asphalt between the road edges (in bands a node long,
// alternately a little lighter: the eye sees the speed), grass verges out to the outer limits;
// in the bends (tighter than KerbCurvature) red and white kerbs along both edges, elsewhere a
// white line. The terrain under it and the trees around it.
procedure TLfsRace3D.BuildPath(Path: TLfsTrackPath);
var
  i: Integer;
  A, B: TLfsTrackNode;
  MinZ, MaxZ, Turn, Step: Single;
  Road, Verge, Line, Kerb: TLfsArgb;

  procedure Band(Mesh: TLfsRace3DMesh; WA0, WA1, WB0, WB1, Lift: Single; Color: TLfsArgb);
  begin
    Mesh.AddQuad(NodePoint(A, WA0, Lift), NodePoint(A, WA1, Lift), NodePoint(B, WB1, Lift), NodePoint(B, WB0, Lift), Color, Up);
  end;

begin
  Verge := LfsArgbOf(FVergeColor);
  Line := LfsArgbOf(FLineColor);
  MinZ := 0;
  MaxZ := 0;
  for i := 0 to Path.Count - 1 do
    begin
      B := Path.Nodes[i];
      if (i = 0) or (B.Z < MinZ) then MinZ := B.Z;
      if (i = 0) or (B.Z > MaxZ) then MaxZ := B.Z;
      // The surface across the node, for the terrain
      AddSample(NodePoint(B, B.OuterLeft, 0));
      AddSample(NodePoint(B, B.RoadLeft, 0));
      AddSample(NodePoint(B, 0, 0));
      AddSample(NodePoint(B, B.RoadRight, 0));
      AddSample(NodePoint(B, B.OuterRight, 0));
      if not Path.Connected(i) then continue;
      A := Path.Nodes[i - 1];
      Road := LfsArgbOf(FRoadColor, 1 + 0.05 * Ord(Odd(i div 2)));
      Band(FRoadMesh, A.RoadLeft, A.RoadRight, B.RoadLeft, B.RoadRight, 0, Road);
      Band(FGrassMesh, A.OuterLeft, A.RoadLeft, B.OuterLeft, B.RoadLeft, 0, Verge);
      Band(FGrassMesh, A.RoadRight, A.OuterRight, B.RoadRight, B.OuterRight, 0, Verge);
      Step := Max(0.1, Hypot(B.X - A.X, B.Y - A.Y));
      Turn := Abs(ArcTan2(A.DirX * B.DirY - A.DirY * B.DirX, A.DirX * B.DirX + A.DirY * B.DirY)) / Step;
      if Turn > KerbCurvature then
        begin
          if Odd(i) then Kerb := LfsArgbOf(KerbRed) else Kerb := LfsArgbOf(KerbWhite);
          Band(FPlainMesh, A.RoadLeft - KerbWidth, A.RoadLeft, B.RoadLeft - KerbWidth, B.RoadLeft, 0.04, Kerb);
          Band(FPlainMesh, A.RoadRight, A.RoadRight + KerbWidth, B.RoadRight, B.RoadRight + KerbWidth, 0.04, Kerb);
        end
      else
        begin
          Band(FPlainMesh, A.RoadLeft, A.RoadLeft + EdgeLineWidth, B.RoadLeft, B.RoadLeft + EdgeLineWidth, 0.03, Line);
          Band(FPlainMesh, A.RoadRight - EdgeLineWidth, A.RoadRight, B.RoadRight - EdgeLineWidth, B.RoadRight, 0.03, Line);
        end;
    end;
  FGroundZ := MinZ - 1.5;
  FTrackCenter.Z := (MinZ + MaxZ) / 2;
  BuildTerrain(true); // the trees stand on it
  PlantTrees(Path);
end;

// Trees beside the track: every TreeSpacing metres along it, on either side (or none), between
// 8 and 40 m outside the outer limit, on the terrain, but not on or near another part of the
// track. The same trees every time: the chances come from a fixed sequence.
procedure TLfsRace3D.PlantTrees(Path: TLfsTrackPath);
var
  i, j, Side: Integer;
  N, M: TLfsTrackNode;
  Along, Off: Single;
  P: TLfsVector3;
  Seed: Cardinal;
  Clear: boolean;

  function Chance: Single;
  begin
    Seed := Seed * 1664525 + 1013904223;
    Result := (Seed shr 8) / (1 shl 24);
  end;

begin
  Seed := 12345;
  Along := 0;
  for i := 1 to Path.Count - 1 do
    begin
      if not Path.Connected(i) then continue;
      N := Path.Nodes[i];
      M := Path.Nodes[i - 1];
      Along := Along + Hypot(N.X - M.X, N.Y - M.Y);
      if Along < TreeSpacing then continue;
      Along := 0;
      for Side := -1 to 1 do
        begin
          if (Side = 0) or (Chance > 0.7) then continue;
          Off := 8 + Chance * 32;
          if Side < 0 then
            P := NodePoint(N, N.OuterLeft - Off, -0.3)
          else
            P := NodePoint(N, N.OuterRight + Off, -0.3);
          if FTerrain.Valid then P.Z := FTerrain.Height(P.X, P.Y);
          Clear := true;
          for j := 0 to Path.Count - 1 do
            begin
              M := Path.Nodes[j];
              if Sqr(P.X - M.X) + Sqr(P.Y - M.Y) < Sqr(Max(Abs(M.OuterLeft), Abs(M.OuterRight)) + 6) then
                begin
                  Clear := false;
                  break;
                end;
            end;
          if Clear then
            LfsBuildTree(FPlainMesh, P, 7 + Chance * 8, i + Side);
        end;
    end;
end;

// The learned roads as wide as cars drive on them, with a line along both edges, on the ground
// under the cars that drove there (TLfsTrackRoads.StretchHeights, CarGround lower): drawn where
// its points have heights, the rest left out until cars drive there.
// The terrain follows every point cars drove with a height, roads or not (a car park, off the
// road), the road edges and where the cars are now (a stretch not learned yet); it is built again
// now and then, and with the next roads once a car is under it.
procedure TLfsRace3D.BuildRoads(Roads: TLfsTrackRoads);
var
  i, j, k, First, Size, Slot: Integer;
  Player: PLfsDriver;
  Line: TLfsTrackLine;
  Base, Z: Single;
  Road, Edge: TLfsArgb;
  L0, R0, L1, R1, EL0, ER0, EL1, ER1: TLfsVector3;

  // Left and right edge of point j of the stretch, Inset metres inside the road, Lift above it
  procedure Edges(j: Integer; Inset, Lift: Single; out L, R: TLfsVector3);
  var
    Half: Single;
  begin
    Half := Roads.Width(Line, First + j) / 2 - Inset;
    L := LfsVec3(FPoints[j].X + FNormals[j].X * Half, FPoints[j].Y + FNormals[j].Y * Half, FHeightsZ[j] + Lift);
    R := LfsVec3(FPoints[j].X - FNormals[j].X * Half, FPoints[j].Y - FNormals[j].Y * Half, FHeightsZ[j] + Lift);
  end;

begin
  FRoadsBuilt := GetTickCount;
  RoadsTurn := FRoadsBuilt;
  if FHasCarZ then Base := FMinCarZ - CarGround else Base := 0;
  Road := LfsArgbOf(FRoadColor);
  Edge := LfsArgbOf(FLineColor);
  for i := 0 to Roads.LineCount - 1 do
    begin
      Line := Roads.Lines[i];
      // Where cars drove, for the terrain
      for j := 0 to Line.Count - 1 do
        if Roads.Height(Line, j, Z) then
          AddSample(LfsVec3(Line.Points[j].X, Line.Points[j].Y, Z - CarGround));
      k := 0;
      while Roads.NextStretch(Line, k, First, Size) do
        begin
          LfsReserve(FPoints, Size);
          for j := 0 to Size - 1 do
            FPoints[j] := Line.Points[First + j];
          if not TLfsCanvas.MiterNormals(FPoints, Size, FNormals)
            or not Roads.StretchHeights(Line, First, Size, FHeightsZ, FKnown) then continue;
          for j := 0 to Size - 1 do
            begin
              if not FKnown[j] then continue;
              FHeightsZ[j] := FHeightsZ[j] - CarGround;
              // The road's edges, for the terrain
              Edges(j, 0, 0, L1, R1);
              AddSample(L1);
              AddSample(R1);
              if (j > 0) and FKnown[j - 1] then
                begin
                  FRoadMesh.AddQuad(L0, R0, R1, L1, Road, Up);
                  Edges(j - 1, EdgeLineWidth, 0.03, EL0, ER0);
                  Edges(j, EdgeLineWidth, 0.03, EL1, ER1);
                  FPlainMesh.AddQuad(LfsVecAdd(L0, LfsVec3(0, 0, 0.03)), EL0, EL1, LfsVecAdd(L1, LfsVec3(0, 0, 0.03)), Edge, Up);
                  FPlainMesh.AddQuad(LfsVecAdd(R0, LfsVec3(0, 0, 0.03)), ER0, ER1, LfsVecAdd(R1, LfsVec3(0, 0, 0.03)), Edge, Up);
                end;
              L0 := L1;
              R0 := R1;
            end;
        end;
    end;
  Slot := 0;
  while FRace.NextReady(Slot, Player) do
    AddSample(LfsVecSub(CarPosition(Player), LfsVec3(0, 0, CarGround)));
  FTrackCenter.Z := Base;
  if FTerrainBuilt = 0 then
    begin
      FGroundZ := Base - 0.5; // without a terrain
      BuildTerrain(true);
    end
  else if (FTerrainBuild = nil) and (FTerrainStale or (GetTickCount - FTerrainBuilt >= TerrainRebuildTime)) then
    BuildTerrain(false);
end;

procedure TLfsRace3D.AddSample(const P: TLfsVector3);
begin
  if FSampleCount >= Length(FSamples) then
    SetLength(FSamples, LfsGrowCapacity(Length(FSamples), FSampleCount + 1, 1024));
  FSamples[FSampleCount] := P;
  Inc(FSampleCount);
end;

// The terrain's meshes in GroundColor
procedure TLfsRace3D.ColorGround;
begin
  FTerrain.BuildMeshes(LfsArgbOf(FGroundColor));
end;

// The ground following the track's surface (FSamples): made at once (Wait), or in the background and taken by a later
// frame (PrepareTerrain)
procedure TLfsRace3D.BuildTerrain(Wait: boolean);
begin
  FTerrainBuilt := GetTickCount;
  if FTerrainBuilt = 0 then FTerrainBuilt := 1;
  FTerrainStale := false;
  FreeAndNil(FTerrainBuild);
  FTerrainBuild := TLfsRace3DTerrainBuild.Create(FSamples, FSampleCount, TerrainMargin, TerrainBelow, GrassTile,
    GrassMottle, LfsArgbOf(FGroundColor));
  if Wait then TakeTerrain;
end;

// The terrain made in the place of the one before, the plain beyond it at its rim
procedure TLfsRace3D.TakeTerrain;
begin
  FTerrain.Free;
  FTerrain := FTerrainBuild.Take;
  FreeAndNil(FTerrainBuild);
  if FTerrain.Valid then
    FGroundZ := FTerrain.FarZ - 0.05;
end;

// From a place Run metres on as Car drives: along its direction of motion, climbing or dropping with the
// slope under its nose (its pitch; backwards the other way)
function TLfsRace3D.DrivenOn(const Car: TLfsRace3DCar; const From: TLfsVector3; Run: Single): TLfsVector3;
begin
  Result := LfsVecAdd(From, LfsVecScale(FrontOf(Car.Motion), Run));
  Result.Z := Result.Z + Run * Tan(FStances[Car.Player.PLID].Pitch) * Cos(Car.Motion - Car.Heading);
end;

// The terrain made in the background, once the engine has its buffers: it makes one a frame, all at once would hold
// the picture up
procedure TLfsRace3D.PrepareTerrain;
var
  i: Integer;
begin
  if (FTerrainBuild = nil) or not FTerrainBuild.Done then exit;
  for i := 0 to LfsRace3DTerrainPieces - 1 do
    if FRenderer.Prepare(FTerrainBuild.Terrain.Meshes[i]) then exit;
  TakeTerrain;
end;

// The ready cars at Time, each moved on from its last position (FrameRate > 0)
procedure TLfsRace3D.CollectCars(const Time: Double);
var
  Slot: Integer;
  Player: PLfsDriver;
  Car: ^TLfsRace3DCar;
  T: Single;
begin
  FCarCount := 0;
  if FRace = nil then exit;
  Slot := 0;
  while FRace.NextReady(Slot, Player) do
    begin
      if FCarCount >= Length(FCars) then
        SetLength(FCars, LfsGrowCapacity(Length(FCars), FCarCount + 1, 16));
      Car := @FCars[FCarCount];
      Car.Player := Player;
      Car.Speed := LfsSpeedMS(Player.Info.Speed);
      Car.Motion := LfsHeadingRad(Player.Info.Direction);
      Car.TurnRate := TurnRateOf(Player);
      Car.Heading := LfsHeadingRad(Player.Info.Heading);
      // A frame's time can be a little before the position came
      if FFrameRate > 0 then T := EnsureRange(Time - Player.InfoTime, -0.05, MaxAhead) else T := 0;
      Car.Pos := DrivenOn(Car^, CarPosition(Player), Car.Speed * T);
      Car.Heading := Car.Heading + Car.TurnRate * T;
      if FFrameRate > 0 then MoveSmoothly(Car^, Time);
      Inc(FCarCount);
    end;
end;

// The car driven on from where it was drawn last, that place drawn towards the one its last position gives: positions come
// a little early or late, and each would move it by a jerk
procedure TLfsRace3D.MoveSmoothly(var Car: TLfsRace3DCar; const Time: Double);
var
  Shown: ^TLfsRace3DShown;
  Step, Run, Keep: Single;
  Off: TLfsVector3;
begin
  Shown := @FShown[Car.Player.PLID];
  Step := Max(0, Time - Shown.Time);
  if Time - Car.Player.InfoTime < MaxAhead then Run := Car.Speed * Step else Run := 0;
  Off := LfsVecSub(DrivenOn(Car, Shown.Pos, Run), Car.Pos);
  if (Step < MaxAhead) and (LfsVecLength(Off) < MaxCatchUp) then
    begin
      Keep := Exp(-Step * CatchUp);
      Car.Pos := LfsVecAdd(Car.Pos, LfsVecScale(Off, Keep));
      Car.Heading := Car.Heading + AngleDiff(Shown.Heading + Car.TurnRate * Step, Car.Heading) * Keep;
    end;
  Shown.Pos := Car.Pos;
  Shown.Heading := Car.Heading;
  Shown.Time := Max(Time, Shown.Time);
end;

// Index in FCars of the car the camera follows: FollowPLID, the car viewed in LFS, or the
// first car; -1 without cars
function TLfsRace3D.Followed: Integer;
var
  PLID: Byte;
begin
  PLID := FFollowPLID;
  if (PLID = 0) and Assigned(FRace) then PLID := FRace.ViewPLID;
  for Result := 0 to FCarCount - 1 do
    if FCars[Result].Player.PLID = PLID then exit;
  if FCarCount > 0 then Result := 0 else Result := -1;
end;

function TLfsRace3D.FollowedPlayer: PLfsDriver;
var
  i: Integer;
begin
  CollectCars(FFrames.Time);
  i := Followed;
  if i >= 0 then Result := FCars[i].Player else Result := nil;
end;

// Cars drawn larger from far above, to be seen
function TLfsRace3D.CarScale: Single;
begin
  if FCamera in [rcHelicopter, rcOrbit] then
    Result := Max(1, CameraDistance / 250)
  else
    Result := 1;
end;

// From the car's ground to the world: scaled, pitched with the slope, turned to its heading, on
// the road under its position. The car leans on it (World); its shadow lies on it.
function TLfsRace3D.CarMatrix(const Car: TLfsRace3DCar; Scale: Single): TLfsMatrix;
begin
  Result := LfsMatScaling(Scale, Scale, Scale);
  Result := LfsMatMultiply(Result, LfsMatRotationX(FStances[Car.Player.PLID].Pitch));
  Result := LfsMatMultiply(Result, LfsMatRotationZ(Car.Heading));
  Result := LfsMatMultiply(Result, LfsMatTranslation(Car.Pos.X, Car.Pos.Y, Car.Pos.Z - CarGround));
end;

// The point Height metres above the car's ground, both as large as the cars are drawn
function TLfsRace3D.AboveCar(const Car: TLfsRace3DCar; Height: Single): TLfsVector3;
begin
  Result := LfsVecAdd(Car.Pos, LfsVec3(0, 0, Height * CarScale - CarGround));
end;

// What changes with every frame: the plain under the terrain (fading into the haze), every
// car's place in the world, the shadows (soft dark patches a little larger than the vehicles,
// on the slope under them, not leaning with them; all in one mesh) and the marker over the
// followed car (not in the chase view). A shadow lies on the car's own ground, which the road
// under it only roughly follows (its heights are learned, or a path's between nodes): each
// corner is pulled ShadowPull metres towards the eye along its line of sight, the same place on
// the screen but in front of a road that is a little higher. The cars, drawn after, still hide it.
procedure TLfsRace3D.BuildFrame(Follow: Integer);
const
  GroundReach = 6000;
var
  i: Integer;
  C, Top, Tip, F, R: TLfsVector3;
  Z, Scale, Half, W: Single;
  Ground, Mark, Shadow: TLfsArgb;
  M: TLfsMatrix;

  function Corner(X, Y: Single): TLfsVector3;
  var
    Sight: TLfsVector3;
    Dist: Single;
  begin
    Result := LfsMatTransform(LfsVec3(X, Y, 0.05), M, W);
    Sight := LfsVecSub(Result, FEye);
    Dist := LfsVecLength(Sight);
    if Dist > 2 * ShadowPull * Scale then
      Result := LfsVecAdd(FEye, LfsVecScale(Sight, 1 - ShadowPull * Scale / Dist));
  end;

begin
  FGroundMesh.Clear;
  if FHasTrack then
    begin
      C := FTrackCenter;
      Z := FGroundZ;
    end
  else
    begin
      C := FEye;
      if FHasCarZ then Z := FMinCarZ - CarGround - 0.5 else Z := FEye.Z - 50;
    end;
  Ground := LfsArgbOf(FGroundColor);
  FGroundMesh.AddQuad(
    LfsVec3(C.X - GroundReach, C.Y - GroundReach, Z), LfsVec3(C.X + GroundReach, C.Y - GroundReach, Z),
    LfsVec3(C.X + GroundReach, C.Y + GroundReach, Z), LfsVec3(C.X - GroundReach, C.Y + GroundReach, Z), Ground, Up);
  Scale := CarScale;
  FShadowMesh.Clear;
  Shadow := LfsArgbOf(clBlack, 1, 0.7);
  Half := LfsDummyCarRadius + 0.35;
  for i := 0 to FCarCount - 1 do
    with FCars[i] do
      begin
        M := CarMatrix(FCars[i], Scale);
        World := LfsMatMultiply(LfsMatRotationY(FStances[Player.PLID].Lean), M);
        FShadowMesh.AddTexturedQuad(Corner(-Half, -Half), Corner(Half, -Half), Corner(Half, Half), Corner(-Half, Half), Shadow);
      end;
  FMarkMesh.Clear;
  if (Follow < 0) or (FCamera = rcChase) then exit;
  // An arrow head above the car, pointing down at it
  with FCars[Follow] do
    begin
      Tip := LfsVecAdd(Pos, LfsVec3(0, 0, Scale * 2.0));
      Top := LfsVecAdd(Pos, LfsVec3(0, 0, Scale * 3.2));
      F := LfsVecScale(FrontOf(Heading), Scale * 0.8);
      R := LfsVecScale(RightOf(Heading), Scale * 0.8);
    end;
  Mark := LfsArgbOf(MarkColor);
  FMarkMesh.AddTriangle(LfsVecAdd(Top, F), LfsVecSub(Top, F), Tip, Mark, Up);
  FMarkMesh.AddTriangle(LfsVecAdd(Top, R), LfsVecSub(Top, R), Tip, LfsArgbOf(MarkColor, 0.8), Up);
end;

// The dome around the eye, behind everything: no depth, no haze, unlit
procedure TLfsRace3D.DrawSky(Radius: Single);
begin
  if not FSkyBuilt then
    begin
      FSkyMesh.Clear;
      LfsBuildSky(FSkyMesh, FHazeColor, FSkyColor);
      FSkyBuilt := true;
    end;
  FRenderer.SetDepth(false, false);
  FRenderer.SetFogOn(false);
  FRenderer.SetSurface(sfUnlit);
  FRenderer.UseImage(nil);
  FRenderer.SetWorld(LfsMatMultiply(LfsMatScaling(Radius, Radius, Radius), LfsMatTranslation(FEye.X, FEye.Y, FEye.Z)));
  FRenderer.DrawMesh(FSkyMesh);
  FRenderer.SetDepth(true, true);
  FRenderer.SetFogOn(true);
end;

// All the shadows at once: translucent, unlit, not hiding what is drawn after them
procedure TLfsRace3D.DrawShadows;
begin
  FRenderer.SetSurface(sfUnlit);
  FRenderer.UseImage(FTextures[rtShadow]);
  FRenderer.SetWorld(LfsMatIdentity);
  FRenderer.SetBlend(true);
  FRenderer.SetDepth(true, false);
  FRenderer.DrawMesh(FShadowMesh);
  FRenderer.SetDepth(true, true);
  FRenderer.SetBlend(false);
end;

// A player's paint, by PLID
function TLfsRace3D.PaintOf(const Car: TLfsRace3DCar): TColor;
begin
  Result := CarColors[Car.Player.PLID mod Length(CarColors)];
end;

// Every car: the dummy car's ball in its player's paint, then the heading lines, in their own colours
procedure TLfsRace3D.DrawVehicles;
var
  i: Integer;
begin
  FRenderer.UseImage(nil);
  FRenderer.SetSurface(sfPaint);
  for i := 0 to FCarCount - 1 do
    begin
      FRenderer.SetPaint(PaintOf(FCars[i]));
      FRenderer.SetWorld(FCars[i].World);
      FRenderer.DrawMesh(FCarMesh);
    end;
  FRenderer.SetSurface(sfWorld);
  for i := 0 to FCarCount - 1 do
    begin
      FRenderer.SetWorld(FCars[i].World);
      FRenderer.DrawMesh(FHeadingMesh);
    end;
end;

function TLfsRace3D.OrbitDistance: Single;
begin
  Result := Max(150, FTrackRadius * 2.2) * FZoom;
end;

function TLfsRace3D.CameraDistance: Single;
begin
  case FCamera of
    rcChase: Result := 9 * FZoom;
    rcHelicopter: Result := 110 * FZoom;
    rcOrbit: Result := OrbitDistance;
  else
    Result := 0;
  end;
end;

// The TV camera: kept while the car is near it; else placed ahead of the car beside the track
// (outside the outer limit of the path node nearest to that point, sides taking turns) or,
// without a path, beside where the car goes
function TLfsRace3D.TracksideEye(const Car: TLfsRace3DCar): TLfsVector3;
var
  Dir, Lead: TLfsVector3;
  Path: TLfsTrackPath;
  i, Best: Integer;
  D, BestD: Single;
  N: TLfsTrackNode;
begin
  if (FTvPLID = Car.Player.PLID) and
    (Hypot(FTvEye.X - Car.Pos.X, FTvEye.Y - Car.Pos.Y) <= TvReach) then
    begin
      Result := FTvEye;
      exit;
    end;
  if Car.Speed > 1 then Dir := FrontOf(Car.Motion) else Dir := FrontOf(Car.Heading);
  Lead := LfsVecAdd(Car.Pos, LfsVecScale(Dir, TvLead));
  FTvSide := 1 - FTvSide;
  Path := FRace.TrackPath;
  Best := -1;
  BestD := 0;
  for i := 0 to Path.Count - 1 do
    begin
      N := Path.Nodes[i];
      D := Sqr(N.X - Lead.X) + Sqr(N.Y - Lead.Y);
      if (Best < 0) or (D < BestD) then
        begin
          Best := i;
          BestD := D;
        end;
    end;
  if Best >= 0 then
    begin
      N := Path.Nodes[Best];
      if FTvSide = 0 then
        FTvEye := NodePoint(N, N.OuterRight + 5, 4.5)
      else
        FTvEye := NodePoint(N, N.OuterLeft - 5, 4.5);
    end
  else
    begin
      FTvEye := LfsVecAdd(Lead, LfsVecScale(RightOf(ArcTan2(-Dir.X, Dir.Y)), 14 * (2 * FTvSide - 1)));
      FTvEye.Z := Car.Pos.Z + 4.5;
    end;
  FTvPLID := Car.Player.PLID;
  Result := FTvEye;
end;

// FEye, the point looked at and the vertical field of view (radians) of the camera
procedure TLfsRace3D.PlaceCamera(Follow: Integer; Elapsed: Single; out At: TLfsVector3; out Fov: Single);
var
  Car: TLfsRace3DCar;
  BaseYaw, Pitch, Yaw, Dist: Single;
  i: Integer;
  Lo, Hi: TLfsVector3;
  Mode: TLfsRace3DCamera;
begin
  Mode := FCamera;
  if Follow < 0 then Mode := rcOrbit;
  Fov := DegToRad(50);
  if Mode = rcTrackside then
    begin
      Car := FCars[Follow];
      FEye := TracksideEye(Car);
      At := LfsVecAdd(Car.Pos, LfsVec3(0, 0, 0.3));
      // Zoomed to keep the car about the same size: a 14 m tall picture where the car is
      Fov := EnsureRange(2 * ArcTan(7 / Max(1, LfsVecLength(LfsVecSub(At, FEye)))) * FZoom, DegToRad(3), DegToRad(60));
      exit;
    end;
  BaseYaw := 0;
  case Mode of
    rcChase:
      begin
        Car := FCars[Follow];
        // The camera swings after the car's heading, not with every twitch of it
        if FChasePLID <> Car.Player.PLID then
          begin
            FChaseYaw := Car.Heading;
            FChasePLID := Car.Player.PLID;
          end
        else
          FChaseYaw := FChaseYaw + AngleDiff(Car.Heading, FChaseYaw) * (1 - Exp(-Elapsed * 5));
        At := LfsVecAdd(Car.Pos, LfsVec3(0, 0, 0.6));
        BaseYaw := FChaseYaw;
        Pitch := 12;
        Fov := DegToRad(60);
      end;
    rcHelicopter:
      begin
        At := FCars[Follow].Pos;
        Pitch := 60;
        Fov := DegToRad(45);
      end;
  else // rcOrbit, or no car to follow
    begin
      if FHasTrack then
        At := FTrackCenter
      else if FCarCount > 0 then
        begin
          // The middle of the cars, as far as they spread
          Lo := FCars[0].Pos;
          Hi := Lo;
          for i := 1 to FCarCount - 1 do
            begin
              Lo := LfsVecMin(Lo, FCars[i].Pos);
              Hi := LfsVecMax(Hi, FCars[i].Pos);
            end;
          At := LfsVecScale(LfsVecAdd(Lo, Hi), 0.5);
          FTrackRadius := Max(100, LfsVecLength(LfsVecSub(Hi, Lo)) / 2);
        end
      else
        At := LfsVec3(0, 0, 0);
      Pitch := 50;
    end;
  end;
  Yaw := BaseYaw + DegToRad(FYaw);
  Pitch := DegToRad(EnsureRange(Pitch + FPitch, 3, 88));
  if Mode = FCamera then Dist := CameraDistance else Dist := OrbitDistance;
  FEye := LfsVecAdd(At, LfsVec3(Dist * Cos(Pitch) * Sin(Yaw), -Dist * Cos(Pitch) * Cos(Yaw), Dist * Sin(Pitch)));
end;

// Pixels of the control of a world point; false behind the camera
function TLfsRace3D.ScreenPoint(const P: TLfsVector3; out X, Y: Single): boolean;
var
  Clip: TLfsVector3;
  W: Single;
begin
  Clip := LfsMatTransform(P, FViewProj, W);
  Result := W > 0.1;
  if not Result then exit;
  X := (Clip.X / W * 0.5 + 0.5) * ClientWidth;
  Y := (0.5 - Clip.Y / W * 0.5) * ClientHeight;
end;

// By the middle of its ball
function TLfsRace3D.CarAt(X, Y: Integer): PLfsDriver;
var
  i: Integer;
  SX, SY, D, Best: Single;
begin
  Result := nil;
  Best := PickRadius;
  for i := 0 to FCarCount - 1 do
    if ScreenPoint(AboveCar(FCars[i], LfsDummyCarRadius), SX, SY) then
      begin
        D := Hypot(SX - X, SY - Y);
        if D <= Best then
          begin
            Best := D;
            Result := FCars[i].Player;
          end;
      end;
end;

// Sky, ground, terrain and track (lit; grass and asphalt textured), shadows, vehicles, marker,
// then the names and the title over it all
procedure TLfsRace3D.Render;
var
  Time: Double;
  Elapsed, Dist, FogStart, ZNear, ZFar: Single;
  Follow: Integer;
  At: TLfsVector3;
  Fov: Single;
  View: TLfsMatrix;
  Aspect: Single;
  i: Integer;
begin
  CheckTrack;
  PrepareTerrain;
  Time := FFrames.Time;
  Elapsed := EnsureRange(Time - FFrameTime, 0, 0.25);
  FFrameTime := Time;
  CollectCars(Time);
  Follow := Followed;
  PlaceCamera(Follow, Elapsed, At, Fov);
  Dist := LfsVecLength(LfsVecSub(At, FEye));
  View := LfsMatLookAt(FEye, At, Up);
  ZNear := Max(0.3, Dist / 400);
  ZFar := Max(5000, Dist * 6);
  Aspect := Max(1, ClientWidth) / Max(1, ClientHeight);
  FViewProj := LfsMatMultiply(View, LfsMatPerspective(Fov, Aspect, ZNear, ZFar));
  BuildFrame(Follow);
  if not FRenderer.BeginFrame(Max(1, ClientWidth), Max(1, ClientHeight), FHazeColor) then exit;
  // Haze: the distance fades into the horizon's colour
  FogStart := Dist + 300;
  FRenderer.SetFog(FHazeColor, FogStart, FogStart + 2500);
  FRenderer.SetCamera(View, Fov, Aspect, ZNear, ZFar);
  DrawSky(ZFar * 0.9);
  FRenderer.SetSurface(sfWorld);
  FRenderer.SetWorld(LfsMatIdentity);
  FRenderer.UseImage(FTextures[rtGrass]);
  FRenderer.DrawMesh(FGroundMesh);
  for i := 0 to LfsRace3DTerrainPieces - 1 do
    FRenderer.DrawMesh(FTerrain.Meshes[i]);
  FRenderer.DrawMesh(FGrassMesh);
  FRenderer.UseImage(FTextures[rtAsphalt]);
  FRenderer.DrawMesh(FRoadMesh);
  FRenderer.UseImage(nil);
  FRenderer.DrawMesh(FPlainMesh);
  DrawShadows;
  DrawVehicles;
  FRenderer.SetSurface(sfUnlit);
  FRenderer.SetWorld(LfsMatIdentity);
  FRenderer.UseImage(nil);
  FRenderer.DrawMesh(FMarkMesh);
  DrawOverlay(Follow);
  FRenderer.EndFrame;
end;

procedure TLfsRace3D.PaintPlaceholder(const Text: string);
var
  R: TRect;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Font := Font;
  R := ClientRect;
  DrawText(Canvas.Handle, PChar(Text), -1, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
end;

procedure TLfsRace3D.Paint;
begin
  if csDesigning in ComponentState then
    PaintPlaceholder(Name + ': ' + CameraNames[FCamera])
  else if RendererReady then
    Render
  else
    PaintPlaceholder(LfsRace3DEngineNames[FEngine] + ' is not available');
end;

{ Text }

procedure TLfsRace3D.ClearLabels;
var
  i: Integer;
begin
  for i := Low(FLabels) to High(FLabels) do
    begin
      FreeAndNil(FLabels[i].Image);
      FLabels[i].Made := false;
    end;
end;

// A driver's name (Camera -1) or the title: the camera, the followed driver and vehicle
function TLfsRace3D.LabelText(Player: PLfsDriver; Camera: Integer): WideString;
begin
  if Camera < 0 then
    Result := LfsColorlessWide(LfsStr(Player.PName))
  else
    begin
      Result := CameraNames[TLfsRace3DCamera(Camera)];
      if Player <> nil then
        Result := Result + ' - ' + LfsColorlessWide(LfsStr(Player.PName)) + ' (' + LfsCarName(Player.CName) + ')'
      else if TLfsRace3DCamera(Camera) <> rcOrbit then
        Result := Result + ' - no car';
    end;
end;

// The label of a slot for a driver's name (Camera -1) or the title: made again only when what
// it shows changed (compared as LFS sent it, without decoding the text); false without text
function TLfsRace3D.ShowLabel(Slot: Byte; Player: PLfsDriver; Camera: Integer): boolean;
var
  Key: TLfsRace3DLabelKey;
begin
  FillChar(Key, SizeOf(Key), 0);
  if Player <> nil then
    begin
      Move(Player.PName, Key.Name, SizeOf(Key.Name));
      if Camera >= 0 then Move(Player.CName, Key.Car, SizeOf(Key.Car));
    end;
  Key.Camera := Camera;
  if not FLabels[Slot].Made or not CompareMem(@Key, @FLabels[Slot].Key, SizeOf(Key)) then
      begin
        MakeLabel(FLabels[Slot], LabelText(Player, Camera));
        FLabels[Slot].Key := Key;
        FLabels[Slot].Made := true;
      end;
  Result := FLabels[Slot].Image <> nil;
end;

// The text in the control's font (GDI+, anti-aliased) into an image of white with the text's
// coverage as alpha
function TLfsRace3D.MakeLabel(var L: TLfsRace3DLabel; const Text: WideString): boolean;
var
  Graphics: GpGraphics;
  Origin, Box: TGPRectF;
  Levels: TLfsRace3DLevels;
  Src: PAnsiChar;
  W, H, TW, TH, X, Y: Integer;
  A: Cardinal;
begin
  Result := false;
  FreeAndNil(L.Image);
  if Text = '' then exit;
  if FTextFont = nil then FTextFont := LfsGPCreateFontOf(Font);
  if FTextFont = nil then exit;
  Graphics := FTextSurface.Graphics(1, 1);
  FillChar(Origin, SizeOf(Origin), 0);
  FillChar(Box, SizeOf(Box), 0);
  GdipMeasureString(Graphics, PWideChar(Text), Length(Text), FTextFont, @Origin, FTextFormat, @Box, nil, nil);
  W := Ceil(Box.Width) + 2;
  H := Ceil(Box.Height) + 2;
  Graphics := FTextSurface.Graphics(W, H);
  GdipGraphicsClear(Graphics, 0);
  Box.X := 1;
  Box.Y := 1;
  GdipDrawString(Graphics, PWideChar(Text), Length(Text), FTextFont, @Box, FTextFormat, FTextBrush);
  Src := FTextSurface.Pixels;
  TW := LfsPowerOfTwo(W);
  TH := LfsPowerOfTwo(H);
  SetLength(Levels, 1);
  Levels[0].Width := TW;
  Levels[0].Height := TH;
  SetLength(Levels[0].Pixels, TW * TH);
  for Y := 0 to TH - 1 do
    for X := 0 to TW - 1 do
      begin
        if (X < W) and (Y < H) then
          A := PByte(Src + (Y * W + X) * 4 + 3)^ // alpha of the premultiplied BGRA pixel
        else
          A := 0;
        Levels[0].Pixels[Y * TW + X] := (A shl 24) or $00FFFFFF;
      end;
  L.Image := FRenderer.NewImage(Levels, false);
  if L.Image = nil then exit;
  L.Width := W;
  L.Height := H;
  L.TexWidth := TW;
  L.TexHeight := TH;
  Result := true;
end;

// A label at X, Y (top left, whole pixels) on a translucent dark plate
procedure TLfsRace3D.DrawLabel(Slot: Byte; X, Y: Single; Color: TColor);
begin
  with FLabels[Slot] do
    begin
      if Image = nil then exit;
      X := Round(X);
      Y := Round(Y);
      FRenderer.UseImage(nil);
      FRenderer.DrawScreenQuad(X - 3, Y - 1, X + Width + 3, Y + Height + 1, LfsArgbOf(clBlack, 1, 0.45), 0, 0);
      FRenderer.UseImage(Image);
      FRenderer.DrawScreenQuad(X, Y, X + TexWidth, Y + TexHeight, LfsArgbOf(Color), 1, 1);
    end;
end;

// The names above the cars and the title (with the followed vehicle), over the scene; the text
// at whole pixels, as it is in its texture. The world's states are restored after it.
procedure TLfsRace3D.DrawOverlay(Follow: Integer);
var
  i: Integer;
  X, Y: Single;
  FarNames: boolean;
  Followed: PLfsDriver;
begin
  FRenderer.BeginOverlay;
  if FShowNames then
    begin
      FarNames := FCamera in [rcHelicopter, rcOrbit];
      for i := 0 to FCarCount - 1 do
        with FCars[i] do
          begin
            if (i = Follow) and (FCamera = rcChase) then continue;
            if not FarNames and (LfsVecLength(LfsVecSub(Pos, FEye)) > LabelReach) then continue;
            if not ScreenPoint(AboveCar(FCars[i], 2 * LfsDummyCarRadius + 0.5), X, Y) then continue;
            if not ShowLabel(Player.PLID, Player, -1) then continue;
            DrawLabel(Player.PLID, X - FLabels[Player.PLID].Width / 2, Y - FLabels[Player.PLID].Height - 4,
              TColor(iif(i = Follow, MarkColor, clWhite)));
          end;
    end;
  if FShowTitle then
    begin
      if Follow >= 0 then Followed := FCars[Follow].Player else Followed := nil;
      if ShowLabel(0, Followed, Ord(FCamera)) then
        DrawLabel(0, 8, 6, clWhite);
    end;
  FRenderer.EndOverlay;
end;

{ Mouse }

procedure TLfsRace3D.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    begin
      FMouseDown := true;
      FDragged := false;
      FMouseStart := Point(X, Y);
      FMouseLast := FMouseStart;
    end;
  inherited;
end;

procedure TLfsRace3D.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  if FMouseDown and (ssLeft in Shift) then
    begin
      if not FDragged and (Abs(X - FMouseStart.X) + Abs(Y - FMouseStart.Y) > 3) then
        FDragged := true;
      if FDragged and (FCamera <> rcTrackside) then
        begin
          FYaw := FYaw - (X - FMouseLast.X) * 0.4;
          FPitch := EnsureRange(FPitch + (Y - FMouseLast.Y) * 0.3, -90, 90);
          Invalidate;
        end;
      FMouseLast := Point(X, Y);
    end;
  inherited;
end;

procedure TLfsRace3D.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Player: PLfsDriver;
begin
  inherited;
  if (Button = mbLeft) and FMouseDown then
    begin
      FMouseDown := false;
      if not FDragged and Assigned(FOnCarClick) then
        begin
          Player := CarAt(X, Y);
          if Player <> nil then FOnCarClick(Self, Player);
        end;
      FDragged := false;
    end;
end;

procedure TLfsRace3D.DblClick;
begin
  ResetCamera;
  inherited;
end;

function TLfsRace3D.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then exit;
  Zoom := FZoom * Power(0.9, WheelDelta / WHEEL_DELTA);
  Result := true;
end;

end.
