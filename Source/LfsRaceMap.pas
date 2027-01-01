{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRaceMap;


{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Forms, Controls, Graphics, Classes, Sysutils, Messages, Math,
  LfsTypes, LfsControls, LfsRace, LfsCanvas,
  LfsGdiPlusCanvas, LfsD2DCanvas, LfsGLCanvas, LfsTrack, LfsD2D;

type
  TLfsRaceMapCanvasType = (ctGDIPlus, ctDirect2D, ctOpenGL);

const
  LfsRaceMapCanvasClasses: array[TLfsRaceMapCanvasType] of TLfsCanvasClass =
  (TLfsGdiPlusCanvas, TLfsD2DCanvas, TLfsGLCanvas);
type
  TLfsRaceMapPointState = (mpsStationary, mpsMoving, mpsTracking);

  TLfsRaceMapPoint = record
    PLID: Byte;
    X, Y: single;
    Z: single; // height, metres (seen while the map is tilted)
    Heading: Word;
    Speed: Word;
    State: TLfsRaceMapPointState;
    Data: pointer;
  end;

  PLfsRaceMapPoint = ^TLfsRaceMapPoint;
  TLfsRaceMapPoints = array of TLfsRaceMapPoint;

  // How the cars are drawn (CarStyle)
  TLfsRaceMapCarStyle = (
    csPoint, // a disc (tilted a ball) in the state colour, a line where the car heads, the speed above it
    csTearDrop, // a teardrop (tilted a solid one) in the state colour pointing where the car heads, the speed above it
    csCustom); // only by OnCustomDraw (without a handler: none)

  // What the map does itself with the mouse (MouseActions); never at the end of a pan
  TLfsRaceMapMouseAction = (
    rmaViewOnClick, // left click on a car: LFS views it (IS_SCC through Race.Game)
    rmaFitOnDblClick, // double click: FitToWindow
    rmaCarHint); // hint over a car: '[PLID] ' and the player name without colour codes
  TLfsRaceMapMouseActions = set of TLfsRaceMapMouseAction;

  // The way of a car that the application has on the map (AddPath)
  TLfsRaceMapPath = record
    PLID: Byte;
    Name: string;
    Color: TColor;
    PenSize: Single;
    Points: TLfsPointArray;
    Heights: TLfsSingleArray;
  end;

  TLfsRaceMap = class;

  // World positions (metres) to the control in one step, made once for a paint (MakeView): the
  // flat map (turned, zoomed, panned) as an affine map, then the perspective of the tilt (none
  // at 0: the flat map is the control)
  TLfsRaceMapView = record
    AX, BX, CX, AY, BY, CY: Single; // flat X = AX x + BX y + CX, Y = AY x + BY y + CY
    MidX, MidY: Single; // the control's middle, which the flat map tilts about
    Focal, Near: Single; // pixels from the eye to the middle; the nearest depth drawn
    PivotZ, Lift: Single; // metres: the flat map's height; pixels a metre above it lifts a point
    TiltSin, TiltCos: Single;
    ShiftX, ShiftY: Single; // pixels the picture in perspective moves (the fit centres the map's shape)
  end;

  // One drawing the local canvas keeps (TLfsRaceMapLocalCanvas), its points from First on in the
  // kept points: a strip's Count left ones, then its right ones; a line's two; a text's one
  TLfsRaceMapKeptKind = (kkStrip, kkLine, kkText);
  TLfsRaceMapKeptDrawing = record
    Kind: TLfsRaceMapKeptKind;
    First, Count: Integer;
    Color: TColor;
    Size: Single; // a strip's opacity, a line's pen width
    Text: string;
    Font: TFont; // the canvas's own copy, used again by later paints
    Alignment: TLfsDrawTextAlignment;
  end;
  // A place whose drawings are kept: Count of them from First on; Depth pixels from the eye
  TLfsRaceMapKeptPlace = record
    Depth: Single;
    First, Count: Integer;
  end;

  // Drawing about a place of the map: a car (OnCustomDraw, CarStyle's shapes) or any world
  // position (TLfsRaceMap.LocalCanvas, while the map paints). A point (X, Y) is X pixels ahead
  // (where the car heads, or Heading) and Y to the left, pixels as the cars are drawn whatever
  // the zoom (tilted a nearer place's are larger, within limits), or the map's own
  // (LocalCanvas's OnGround). The map places what is drawn: turned with the place and the map,
  // and on a tilted map lying on it at the place's height in perspective (smaller farther away),
  // or standing on it as solids (SolidDrop, SolidCircle, SolidBox). Lines keep their pen width
  // and text stays upright, at its placed point. A Height is pixels above the place, seen as far
  // as the tilt shows it.
  // Solids of a tilted map cover each other by their depth, the cars' and the application's:
  // those of OnPaintWorld, and what is drawn after them at the same place (their text), are kept
  // until the cars are drawn, from the farthest to the nearest.
  TLfsRaceMapLocalCanvas = class
  private
    FMap: TLfsRaceMap;
    FCanvas: TLfsCanvas;
    FView: TLfsRaceMapView;
    FOrigin, FForward: TLfsPoint; // the place on the flat map; ahead there (unit, y down)
    FLift: Single; // pixels the place is above the flat map (shown when tilted)
    FSize: Single; // pixels of the flat map per pixel about the place
    FRelief: Single; // how far the solids are lit: 0 untilted (flat), 1 from SolidTiltSin on
    FTop, FBottom: Single; // the highest and lowest point of the control filled (TextAbove, TextBelow)
    FLeft, FRight: TLfsPointArray; // placed strips
    FDepth: Single; // pixels from the eye to the place
    FKeeping: boolean; // solids are kept (OnPaintWorld of a tilted map)
    FKept: boolean; // the place's drawings are kept, in FPlaces[FPlace]
    FPlaces: array of TLfsRaceMapKeptPlace; // the farthest first
    FPlaceCount, FPlace, FNextPlace: Integer;
    FDrawings: array of TLfsRaceMapKeptDrawing;
    FDrawingCount: Integer;
    FKeptPoints: TLfsPointArray;
    FKeptPointCount: Integer;
    procedure StartKeeping(Tilted: boolean);
    procedure KeepPlace;
    function KeepDrawing(Kind: TLfsRaceMapKeptKind; Count: Integer; Color: TColor; Size: Single): Integer;
    procedure KeepPoint(const P: TLfsPoint);
    procedure DrawKept(Depth: Single);
    procedure PutStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1);
    procedure PutLine(const A, B: TLfsPoint; PenSize: Single; Color: TColor);
    procedure PutText(const S: string; const At: TLfsPoint; Font: TFont; Alignment: TLfsDrawTextAlignment);
    function Prepare(const World: TLfsPoint; Z: Single; Heading: Word; OnGround: boolean): boolean;
    function PlaceScaled(const Local: TLfsPoint; Height: Single; var Scale: Single): TLfsPoint;
    function Lit(Color: TColor; Light: Single): TColor;
    procedure FillBase(const Center: TLfsPoint; Size, TipRatio: Single; Color: TColor; Opacity: Single = 1);
    procedure FillSeenDrop(const Center, Tip: TLfsPoint; Radius: Single; Color: TColor);
    function BeginSolid(const Center: TLfsPoint; Size, TipRatio, Outline: Single; Color, OutlineColor: TColor; Height: Single): boolean;
  public
    constructor Create(Map: TLfsRaceMap);
    destructor Destroy; override;
    // A point about the place to the control
    function Place(const Local: TLfsPoint; Height: Single = 0): TLfsPoint;
    // How far what is ahead of the place comes toward the eye (-1..1; 0 untilted): below 0 it is
    // behind a solid at the place, to be drawn before it
    function AheadToEye: Single;
    // The area between two lines, Left[i] across from Right[i] (TLfsCanvas.FillStrip),
    // Opacity (0..1) how much it covers what is under it
    procedure FillStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1);
    // A convex polygon
    procedure FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1);
    // A circle of Radius with a point TipRatio radii ahead of Center (a teardrop pointing ahead;
    // 1: the circle itself)
    procedure FillDrop(const Center: TLfsPoint; Radius, TipRatio: Single; Color: TColor; Opacity: Single = 1);
    procedure FillCircle(const Center: TLfsPoint; Radius: Single; Color: TColor; Opacity: Single = 1);
    // The line of a circle, PenSize wide about Radius
    procedure StrokeCircle(const Center: TLfsPoint; Radius, PenSize: Single; Color: TColor);
    // Solids: untilted the flat shape in Color with a line of OutlineColor Outline pixels wide
    // around it (0: none); tilted the shape in 3D, its underside Height above the map, lit from
    // the upper left, with its shadow when it stands on the map (Height 0).
    // A drop (FillDrop): a ball with a cone to its point ahead
    procedure SolidDrop(const Center: TLfsPoint; Radius, TipRatio, Outline: Single; Color, OutlineColor: TColor; Height: Single = 0);
    // A circle: a ball
    procedure SolidCircle(const Center: TLfsPoint; Radius, Outline: Single; Color, OutlineColor: TColor; Height: Single = 0);
    // A square, Half pixels from its middle to each side: a cube
    procedure SolidBox(const Center: TLfsPoint; Half, Outline: Single; Color, OutlineColor: TColor; Height: Single = 0);
    procedure Line(const A, B: TLfsPoint; PenSize: Single; Color: TColor; Height: Single = 0);
    procedure Text(const S: string; const At: TLfsPoint; Font: TFont; Alignment: TLfsDrawTextAlignment; Height: Single = 0);
    // Text centred over the place, its bottom two pixels above the highest point filled so far
    procedure TextAbove(const S: string; Font: TFont);
    // Text centred under the place, a pixel below the lowest point filled so far
    procedure TextBelow(const S: string; Font: TFont);
    property Map: TLfsRaceMap read FMap;
    // The map's canvas, for drawing in pixels of the control (Center: the place there)
    property Canvas: TLfsCanvas read FCanvas;
    function Center: TLfsPoint;
  end;

  // A left click on a car (not at the end of a pan)
  TLfsRaceMapPointEvent = procedure(Map: TLfsRaceMap; MapPoint: PLfsRaceMapPoint) of object;
  // A car of CarStyle csCustom, drawn on Car (about the car, placed by the map)
  TLfsRaceMapCustomDrawEvent = procedure(Map: TLfsRaceMap; Car: TLfsRaceMapLocalCanvas; const MapPoint: TLfsRaceMapPoint) of object;
  // Drawing of the application's own things in the world (TranslatePoint for screen positions,
  // Zoom pixels per metre), over the track and the traces, under the cars (tilted its solids are
  // among them: TLfsRaceMapLocalCanvas)
  TLfsRaceMapPaintEvent = procedure(Map: TLfsRaceMap; MapCanvas: TLfsCanvas) of object;
  // The map builds its world: ExtendWorldTo for the application's own positions
  TLfsRaceMapWorldEvent = procedure(Map: TLfsRaceMap) of object;
  // The application's object (incident, marker) at Point of the control (pixels): Found when
  // there is one, Hint its text ('' none), Area the part of the control where it stays the one
  // under the cursor (as it comes: Point alone)
  TLfsRaceMapObjectEvent = procedure(Map: TLfsRaceMap; const Point: TLfsPoint; var Found: boolean;
    var Hint: string; var Area: TRect) of object;

  TLfsRaceMap = class(TLfsPanel, ILfsRaceView)

  private
    FMapCanvasType: TLfsRaceMapCanvasType;
    FMapCanvasClass: TLfsCanvasClass;
    FMapCanvas: TLfsCanvas; // the canvas of the current or last paint (LiveCanvas or PlainCanvas)
    FLiveCanvas: TLfsCanvas; // CanvasType's, for live data
    FGround: TLfsKept; // PaintGround's, nil: not kept
    FGroundPainted: boolean; // once, as FView, the world and the track's loads were then
    FGroundView: TLfsRaceMapView;
    FGroundWorld: TLfsRect;
    FGroundLoads: Cardinal;
    FCarsOnly: boolean; // the cars alone are others: an Invalidate leaves the ground
    FPlainCanvas: TLfsCanvas; // GDI+ while there is none, for a canvas that draws on the window
    FWorld: TLfsRect;
    FPoints: TLfsRaceMapPoints;
    FBackgroundColor: TColor;
    FBoundsBackgroundColor: TColor;
    FBoundsColor: TColor;
    FScaleLineColor: TColor;
    FScaleFont: TFont;
    FScaleVisible: boolean;
    FPointFont: TFont;
    FPointRadius: Word;
    FPointColorMoving: TColor;
    FPointColorStationary: TColor;
    FPointColorTracking: TColor;
    FPointLineColor: TColor;
    FCaptionVisible: Boolean;
    FTracelineColor: TColor;
    FBoundsMargin: Word;
    FExtendPadding: Word;
    FTrackPadding: Byte;
    FZoom: single;
    FZoomUnit: single;
    FPanOffset: TLfsPoint;
    FShift: TLfsPoint; // tilted: pixels the picture in perspective moves (Fit centres the map's shape)
    FIsMouseDown: Boolean;
    FIsPanning: Boolean;
    FLastMousePos: TPoint;
    FAutoFitDisabled: Boolean;
    FFollowView: boolean;
    FFollowed: Byte; // the PLID of the car followed; 0: none yet
    FDraggedAway: boolean; // from the car followed
    FAtPlace: boolean; // it is where FitTo put it
    FFitPending: Boolean;
    FMinZoom: single;
    FMaxZoom: single;
    FRotationAngle: Single; // 0 to below 360
    FRotation: Word;
    FRotateStep: Word;
    FUpdateCount: Integer;
    FOnCustomDraw: TLfsRaceMapCustomDrawEvent;
    FOnPaintWorld: TLfsRaceMapPaintEvent;
    FOnBuildWorld: TLfsRaceMapWorldEvent;
    FOnObjectAt: TLfsRaceMapObjectEvent;
    FWorldEmpty: boolean; // the world holds nothing yet (ClearWorld): the first position makes it
    FScaleLineSize: Integer;
    FZoomEnabled: boolean;
    FShowTraces: boolean;
    FPaths: array of TLfsRaceMapPath;
    FShowTrack: boolean;
    FScreenPoints: TLfsPointArray; // ToScreen
    FScreenScales: TLfsSingleArray; // ToScreen: pixels of the view per pixel of the flat map
    FShown: TLfsBooleanArray; // ToScreen: points drawn (a known height, in front of the eye)
    FScreenWidths: TLfsSingleArray; // DrawWorldRoad
    FRunPoints: TLfsPointArray; // DrawRun
    FRunWidths: TLfsSingleArray; // DrawRun
    FWorldPoints: TLfsPointArray; // world points of a road or a trace being drawn
    FHeights: TLfsSingleArray; // their heights, metres, or the path nodes'
    FKnown: TLfsBooleanArray; // which of a road's points have a height
    FTilt: Single;
    FTiltSin, FTiltCos: single;
    FHeightScale: Word;
    FLowZ, FHighZ: single; // heights the world holds (the track, the cars)
    FHeightsEmpty: boolean;
    FTrackHeights: boolean; // they hold the track's, of the race's TrackLoads FHeightsLoads
    FHeightsLoads: Cardinal;
    FView: TLfsRaceMapView; // of the paint (Paint), for its many points
    FTurning: boolean; // the right button is down: dragging tilts and turns the map, a pan
    FTurnPos: TPoint;
    FTrackColor: TColor;
    FCarStyle: TLfsRaceMapCarStyle;
    FLocalCanvas: TLfsRaceMapLocalCanvas; // each car's (PaintPoints), LocalCanvas's
    FMouseActions: TLfsRaceMapMouseActions;
    FOnPointClick: TLfsRaceMapPointEvent;
    FHandCursor: boolean; // Cursor is crHandPoint over a clickable car or an object
    FCursorBefore: TCursor; // Cursor before it became the hand
    // WParam (buttons, keys) and LParam (position) of the last WM_MOUSEMOVE passed on; not Known
    // after the mouse left the control
    FLastMove: record
      Known: boolean;
      WParam: WPARAM;
      LParam: LPARAM;
    end;

    procedure SetBackgroundColor(const Value: TColor);
    procedure SetBoundsBackgroundColor(const Value: TColor);
    procedure SetBoundsColor(const Value: TColor);
    procedure SetScaleLineColor(const Value: TColor);
    procedure SetScaleLineSize(const Value: Integer);
    procedure SetScaleFont(const Value: TFont);
    procedure SetScaleVisible(const Value: boolean);
    procedure SetPointFont(const Value: TFont);
    procedure SetPointRadius(const Value: Word);
    procedure SetPointColorTracking(const Value: TColor);
    procedure SetPointLineColor(const Value: TColor);
    procedure SetPointColorMoving(const Value: TColor);
    procedure SetPointColorStationary(const Value: TColor);
    procedure SetCaptionVisible(const Value: Boolean);
    procedure SetZoom(const Value: single);
    procedure SetZoomUnit(const Value: single);
    procedure SetRace(const Value: TLfsRace);
    procedure SetRotation(const Value: Word);
    function GetRotationAngle: Word;
    procedure SetRotationAngle(const Value: Word);
    function GetPanOffset: TPoint;
    procedure SetRotateStep(const Value: Word);
    procedure TurnTo(Angle: Single);
    procedure StartDrag;
    procedure EndDrag(Button: TMouseButton);
    procedure SetBoundsMargin(const Value: Word);
    procedure SetTracelineColor(const Value: TColor);
    procedure SetShowTraces(const Value: boolean);
    procedure SetShowTrack(const Value: boolean);
    procedure SetTrackColor(const Value: TColor);
    procedure SetZoomEnabled(const Value: boolean);
    procedure SetCarStyle(const Value: TLfsRaceMapCarStyle);
    procedure SetMouseActions(const Value: TLfsRaceMapMouseActions);
    procedure SetHandCursor(Value: boolean);
    function CarHint(const MapPoint: TLfsRaceMapPoint): string;
    function ObjectAt(X, Y: Integer; out Hint: string; out Area: TRect): boolean;
    function OwnHints: boolean;
    function PointHitRadius: Single;
    procedure CMHintShow(var Message: TCMHintShow); message CM_HINTSHOW;
    procedure UpdateMinMaxZoom;
    function GetFitZoom: single;
    function GetClampedZoom(const Value: single): single;
    procedure ClearWorld;
    procedure ExtendWorld(X, Y, Padding: single);
    procedure ExtendWorldToTrack(const Track: TLfsRect);
    procedure BuildWorld(WithTrack: boolean);
    procedure Fit;
    procedure InvalidateEvent(Sender: TObject);
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
    procedure WMTimer(var Message: TWMTimer); message WM_TIMER;
    procedure ScheduleLiveCanvas;
    procedure MakeLiveCanvas;
    function GetHeadingLength: single;
    procedure SetCanvasType(const Value: TLfsRaceMapCanvasType);
    procedure SetUpFont(AFont: TFont; Size: Integer; Style: TFontStyles);
    function CreateFont(Size: Integer; Style: TFontStyles): TFont;
    procedure PaintScale;
    procedure PaintTrack;
    procedure PaintBounds;
    function MakeView(Zoom: Single; const Pan: TLfsPoint): TLfsRaceMapView;
    function PivotZ: Single;
    procedure ExtendHeights(Z: Single);
    procedure ExtendHeightsToTrack;
    function WorldCorners(const View: TLfsRaceMapView; var Corners: array of TLfsPoint): boolean;
    function ShapeBox(Zoom: Single; var Box: TLfsRect): boolean;
    function PointScreen(const View: TLfsRaceMapView; const MapPoint: TLfsRaceMapPoint; var P: TLfsPoint): boolean;
    function AreaAround(const P: TLfsPoint; Radius: Single): TRect;
    function GetTilt: Byte;
    procedure SetTilt(const Value: Byte);
    procedure TiltTo(Degrees: Single);
    procedure SetHeightScale(const Value: Word);
    function ToScreen(const Points: array of TLfsPoint; const Heights: array of Single; const Known: array of boolean; First, Count: Integer; Margin: Single): boolean;
    function NextRun(Count: Integer; var Start, First, Size: Integer): boolean;
    procedure DrawRun(First, Size, Count: Integer; PenSize: Single; Color: TColor; Smooth, Road: boolean);
    procedure DrawWorldPolyline(const Points: array of TLfsPoint; const Heights: array of Single; First, Count: Integer; PenSize: Single; Color: TColor; Smooth: boolean);
    procedure DrawWorldRoad(Roads: TLfsTrackRoads; const Line: TLfsTrackLine; First, Count: Integer; Color: TColor);
    procedure DrawWorldPieces(const Points: array of TLfsPoint; const Heights: array of Single; const Joined: array of boolean; Count: Integer; PenSize: Single; Color: TColor);
    procedure PaintTraces;
    procedure PaintPaths;
    procedure FollowCar;
    procedure PaintPoints;
    procedure DrawCar(const MapPoint: TLfsRaceMapPoint);
    procedure SortByDepth;
  protected
    FRace: TLfsRace;

    procedure WndProc(var Message: TMessage); override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
    procedure Resize; override;
    function GetBoundingRect: TLfsRect;
    procedure CalculateScale(var ScaleWidth, ScaleUnit: Single);
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    function PaintCanvas: TLfsCanvas;
    procedure PaintGround;
    procedure DropGround;
    procedure DestroyCanvas;
    property World: TLfsRect read FWorld;
    property Points: TLfsRaceMapPoints read FPoints;
    property HeadingLength: single read GetHeadingLength;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function GetStateColor(const State: TLfsRaceMapPointState): TColor;
    procedure AddPoint(PLID: Byte; X, Y: single; Heading: Longint; Speed: Word; State: TLfsRaceMapPointState; Z: single = 0);
    // The world extends to hold P (metres) with ExtendPadding around it, as it holds a car
    procedure ExtendWorldTo(const P: TLfsPoint);
    function PointFromScreenPoint(Point: TLfsPoint): PLfsRaceMapPoint;
    // Pixels between a world position (metres; at height Z, else the map's middle) and a point
    // of the control
    function ScreenDistance(const World, Point: TLfsPoint): Single; overload;
    function ScreenDistance(const World: TLfsPoint; Z: Single; const Point: TLfsPoint): Single; overload;
    // The pixels of the control within Radius of a world position (metres; at height Z, else
    // the map's middle)
    function ScreenArea(const World: TLfsPoint; Radius: Single): TRect; overload;
    function ScreenArea(const World: TLfsPoint; Z: Single; Radius: Single): TRect; overload;
    // The local canvas about World (metres) at height Z, Heading (as a car's, LFS degrees) ahead:
    // the application's own shapes lying on the map as the cars do (OnPaintWorld). Valid while
    // the map paints, until the next LocalCanvas. OnGround: its pixels are the map's, for areas
    // of the ground (metres times Zoom), not the cars'.
    function LocalCanvas(const World: TLfsPoint; Z: Single; Heading: Word = 0; OnGround: boolean = false): TLfsRaceMapLocalCanvas;
    procedure ResetBounds(ResetZoom: boolean; Repaint: boolean = false);
    procedure Clear(ResetBounds: boolean; Repaint: boolean = false);
    // A world position (metres) to a point of the control or back. A world position is at the
    // height of the map's middle (between the lowest and the highest of the track and the cars)
    // and back from the control it is where the point is at that height.
    function TranslatePoint(Point: TLfsPoint; WorldToScreen: boolean = true): TLfsPoint;
    // A world position at height Z (metres) to a point of the control; untilted TranslatePoint
    function TranslatePoint3D(const Point: TLfsPoint; Z: Single): TLfsPoint;
    // Turns the map by RotateStep degrees, or back to Rotation (Reset)
    procedure Rotate(Reset: boolean = false);
    // Degrees the map is turned now (clockwise, 0..359): Rotation, Rotate, a right button drag,
    // a double click (back to Rotation).
    // Setting it fits the map to the window again. A drag turns by fractions too: the nearest degree.
    property RotationAngle: Word read GetRotationAngle write SetRotationAngle;
    procedure FitToWindow(CheckAutoFit: boolean = false);
    // This part of the world (metres) in the middle, as large as it fits; it stays so until FitToWindow (a double click)
    procedure FitTo(const Area: TLfsRect);
    // The way a car drove: a line under the cars, over the traces, by world positions with their heights (metres). The car
    // itself is drawn in its colour, with Name above it (but for csCustom). A later one lies over an earlier one.
    // ClearPaths takes all of them away
    procedure AddPath(PLID: Byte; const Name: string; const Points: TLfsPointArray; const Heights: TLfsSingleArray;
      Color: TColor; PenSize: Single = 2);
    procedure ClearPaths;
    procedure ResetPan;
    function CanFitToWindow: boolean;
    procedure Invalidate; override;
    procedure BeginUpdate;
    procedure EndUpdate(Repaint: boolean = true);
    procedure UpdateData;
    procedure CreateRandomPoints(count: byte);
    procedure Assign(Map: TLfsRaceMap); reintroduce;

    property IsPanning: boolean read FIsPanning;
    property Zoom: single read FZoom;
    property PanOffset: TPoint read GetPanOffset;
    property Canvas;
  published
    property Align;
    property Anchors;
    // Shown on a right click (not at the end of a right button drag) and with the menu key
    property PopupMenu;
    property ShowHint;
    property Visible;
    // Drawn in the middle while the map has no cars (CaptionVisible, in Font)
    property Caption;
    property CaptionVisible: Boolean read FCaptionVisible write SetCaptionVisible default true;
    property Font;
    property ParentFont default false;
    property BackgroundColor: TColor read FBackgroundColor write SetBackgroundColor default clWindow;
    property BoundsBackgroundColor: TColor read FBoundsBackgroundColor write SetBoundsBackgroundColor default clWindow;
    property BoundsColor: TColor read FBoundsColor write SetBoundsColor default cl3DLight;
    property ScaleLineColor: TColor read FScaleLineColor write SetScaleLineColor default clWindowText;
    property ScaleFont: TFont read FScaleFont write SetScaleFont;
    property ScaleLineSize: Integer read FScaleLineSize write SetScaleLineSize default 50;
    property ScaleVisible: boolean read FScaleVisible write SetScaleVisible default true;
    property TracelineColor: TColor read FTracelineColor write SetTracelineColor default clFuchsia;
    // Metres around each car (and ExtendWorldTo position) the world holds; from its next growth
    property ExtendPadding: Word read FExtendPadding write FExtendPadding default 250;
    // The world holds the track (its path or the learned roads) grown about its centre: each
    // side this percent of the track's width (left, right) or height (top, bottom) further out
    property TrackPadding: Byte read FTrackPadding write FTrackPadding default 10;
    property BoundsMargin: Word read FBoundsMargin write SetBoundsMargin default 10;
    property PointFont: TFont read FPointFont write SetPointFont;
    property PointRadius: Word read FPointRadius write SetPointRadius default 6;
    property PointLineColor: TColor read FPointLineColor write SetPointLineColor default clBlack;
    property PointColorTracking: TColor read FPointColorTracking write SetPointColorTracking default clYellow;
    property PointColorMoving: TColor read FPointColorMoving write SetPointColorMoving default clLime;
    property PointColorStationary: TColor read FPointColorStationary write SetPointColorStationary default clRed;
    property ZoomUnit: single read FZoomUnit write SetZoomUnit;
    property ZoomEnabled: boolean read FZoomEnabled write SetZoomEnabled default true;
    property Race: TLfsRace read FRace write SetRace;
    // Degrees the map is turned (clockwise, 0..359): where it starts, and where Rotate(true) and
    // a cleared map return to
    property Rotation: Word read FRotation write SetRotation default 0;
    // Degrees each Rotate turns the map (1..359)
    property RotateStep: Word read FRotateStep write SetRotateStep default 90;
    // How the cars are drawn: csPoint, csTearDrop, or csCustom by OnCustomDraw
    property CarStyle: TLfsRaceMapCarStyle read FCarStyle write SetCarStyle default csPoint;
    // A hand cursor over the cars with rmaViewOnClick or OnPointClick, and over the objects of
    // OnObjectAt; rmaCarHint turns on ShowHint. OnMouseUp and OnDblClick are called first.
    property MouseActions: TLfsRaceMapMouseActions read FMouseActions write SetMouseActions default [];
    property ShowTraces: boolean read FShowTraces write SetShowTraces default true;
    // While it is zoomed or panned the map goes with the car in view (Race.ViewPLID), which stays in its middle part. Dragged
    // away it does no more until another car is in view, after FitTo not either, until the whole is fitted again
    property FollowView: boolean read FFollowView write FFollowView default false;
    // Track path of TLfsRace (road edges) or, without one, its learned roads, under the cars
    property ShowTrack: boolean read FShowTrack write SetShowTrack default true;
    property TrackColor: TColor read FTrackColor write SetTrackColor default $00C8C8C8;
    property OnClick;
    // Before PopupMenu shows (Handled: it does not); not at the end of a right button drag
    property OnContextPopup;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnPointClick: TLfsRaceMapPointEvent read FOnPointClick write FOnPointClick;
    // Draws each car while CarStyle is csCustom, about the car (Car places it)
    property OnCustomDraw: TLfsRaceMapCustomDrawEvent read FOnCustomDraw write FOnCustomDraw;
    property OnPaintWorld: TLfsRaceMapPaintEvent read FOnPaintWorld write FOnPaintWorld;
    // Whenever the map builds its world (every update): ExtendWorldTo for the
    // application's own positions (incidents, markers), so they are on the map as the cars are
    property OnBuildWorld: TLfsRaceMapWorldEvent read FOnBuildWorld write FOnBuildWorld;
    // The application's objects under the cursor: a hand over them (cars first) and their hint
    // (with ShowHint), as the cars have; their clicks are the application's (OnMouseUp)
    property OnObjectAt: TLfsRaceMapObjectEvent read FOnObjectAt write FOnObjectAt;
    property CanvasType: TLfsRaceMapCanvasType read FMapCanvasType write SetCanvasType default ctGDIPlus;
    // The map seen from Tilt degrees off straight down (0..89), in perspective, its track,
    // traces and cars lifted by their heights (HeightScale percent of them) as far as the tilt
    // shows them; 0 is the plain map. Dragging with the right button tilts (up and down) and
    // turns (left and right) the map, by fractions too (Tilt rounds them up: 0 is the plain map
    // only), a double click brings it back to 0 and Rotation.
    property Tilt: Byte read GetTilt write SetTilt default 0;
    property HeightScale: Word read FHeightScale write SetHeightScale default 200;
  end;

implementation

// The left, top, right and bottom of the first Count points of the control (all: -1)
function PointsBox(const Points: array of TLfsPoint; Count: Integer = -1): TLfsRect;
var
  i: Integer;
begin
  if Count < 0 then Count := Length(Points);
  Result := LfsRect(Points[0].X, Points[0].Y, Points[0].X, Points[0].Y);
  for i := 1 to Count - 1 do
    begin
      Result.Left := Min(Result.Left, Points[i].X);
      Result.Right := Max(Result.Right, Points[i].X);
      Result.Top := Min(Result.Top, Points[i].Y);
      Result.Bottom := Max(Result.Bottom, Points[i].Y);
    end;
end;

// A world position (metres) on the flat map: turned, zoomed and panned (untilted the control)
function WorldToFlat(const View: TLfsRaceMapView; const World: TLfsPoint): TLfsPoint;
begin
  Result.X := View.AX * World.X + View.BX * World.Y + View.CX;
  Result.Y := View.AY * World.X + View.BY * World.Y + View.CY;
end;

// Pixels from the eye to a point of the flat map (at the tilt; heights do not change it)
function ViewDepth(const View: TLfsRaceMapView; const Flat: TLfsPoint): Single;
begin
  Result := View.Focal + (View.MidY - Flat.Y) * View.TiltSin;
end;

// A point of the flat map, Lift pixels above it, to the control (P): the flat map lies at the
// height PivotZ, tilted about the control's middle away from the eye, in perspective; a height
// lifts the point up the control as far as the tilt shows it (Lift x the tilt's sine) and does
// not bring it nearer the eye, so that untilted the flat map is the control, heights or not.
// Scale: pixels of the control per pixel of the flat map there (1 untilted). False for a point
// too near the eye, or behind it, to be drawn.
function FlatToView(const View: TLfsRaceMapView; const Flat: TLfsPoint; Lift: Single; var P: TLfsPoint; var Scale: Single): boolean;
var
  X, Y, Depth: Single;
begin
  X := Flat.X - View.MidX;
  Y := View.MidY - Flat.Y; // up the flat map: away from the eye
  Depth := ViewDepth(View, Flat);
  Result := Depth > View.Near;
  Scale := View.Focal / Max(Depth, View.Near);
  P.X := View.MidX + X * Scale + View.ShiftX;
  P.Y := View.MidY - (Y * View.TiltCos + Lift * View.TiltSin) * Scale + View.ShiftY;
end;

// Pixels a height Z (metres) is above the flat map
function LiftOf(const View: TLfsRaceMapView; Z: Single): Single;
begin
  Result := (Z - View.PivotZ) * View.Lift;
end;

// A world position (metres) at height Z to the control (P), Z lifting it Lift pixels a metre
// above the flat map; Scale and the result as FlatToView's
function ViewPoint(const View: TLfsRaceMapView; const World: TLfsPoint; Z: Single; var P: TLfsPoint; var Scale: Single): boolean;
begin
  Result := FlatToView(View, WorldToFlat(View, World), LiftOf(View, Z), P, Scale);
end;

// Pixels of the flat map per pixel of a car, or anything drawn as the cars are, at Flat: on the
// control it is larger the nearer it is, as the perspective has it about the middle of the view
// but never SizeLimit times larger or smaller, which it nears smoothly: zoomed in, the depths
// spread far beyond that (1 untilted)
function MarkerSize(const View: TLfsRaceMapView; const Flat: TLfsPoint): Single;
const
  SizeLimit = 1.6;
var
  Scale: Single;
begin
  Scale := View.Focal / Max(ViewDepth(View, Flat), View.Near);
  Result := Power(SizeLimit, Tanh(LogN(SizeLimit, Scale))) / Scale;
end;
const
  CarOutline = 1.2; // pixels of a car's outline
  // The solids' light comes from the left of the control, LightAcross to every LightDown down
  // onto the map (a unit vector)
  LightAcross = 0.4472;
  LightDown = 0.8944;
  SolidTiltSin = 0.26; // the tilt's sine (15 degrees) at which the solids are fully lit

{ TLfsRaceMapLocalCanvas }

constructor TLfsRaceMapLocalCanvas.Create(Map: TLfsRaceMap);
begin
  inherited Create;
  FMap := Map;
end;

destructor TLfsRaceMapLocalCanvas.Destroy;
var
  i: Integer;
begin
  for i := 0 to High(FDrawings) do
    FDrawings[i].Font.Free;
  inherited;
end;

// Nothing kept yet; from now on (Tilted) the places with a solid are
procedure TLfsRaceMapLocalCanvas.StartKeeping(Tilted: boolean);
begin
  FKeeping := Tilted;
  FKept := false;
  FPlaceCount := 0;
  FNextPlace := 0;
  FDrawingCount := 0;
  FKeptPointCount := 0;
end;

// What is drawn at the place from now on is kept, behind the places as far or farther
procedure TLfsRaceMapLocalCanvas.KeepPlace;
begin
  if FPlaceCount = Length(FPlaces) then
    SetLength(FPlaces, LfsGrowCapacity(FPlaceCount, FPlaceCount + 1, 64));
  FPlace := FPlaceCount;
  while (FPlace > 0) and (FPlaces[FPlace - 1].Depth < FDepth) do
    begin
      FPlaces[FPlace] := FPlaces[FPlace - 1];
      Dec(FPlace);
    end;
  FPlaces[FPlace].Depth := FDepth;
  FPlaces[FPlace].First := FDrawingCount;
  FPlaces[FPlace].Count := 0;
  Inc(FPlaceCount);
  FKept := true;
end;

// A new drawing of the place (its index); its points follow (KeepPoint)
function TLfsRaceMapLocalCanvas.KeepDrawing(Kind: TLfsRaceMapKeptKind; Count: Integer; Color: TColor; Size: Single): Integer;
begin
  if FDrawingCount = Length(FDrawings) then
    SetLength(FDrawings, LfsGrowCapacity(FDrawingCount, FDrawingCount + 1, 256));
  Result := FDrawingCount;
  FDrawings[Result].Kind := Kind;
  FDrawings[Result].First := FKeptPointCount;
  FDrawings[Result].Count := Count;
  FDrawings[Result].Color := Color;
  FDrawings[Result].Size := Size;
  Inc(FDrawingCount);
  Inc(FPlaces[FPlace].Count);
end;

procedure TLfsRaceMapLocalCanvas.KeepPoint(const P: TLfsPoint);
begin
  LfsReserve(FKeptPoints, FKeptPointCount + 1);
  FKeptPoints[FKeptPointCount] := P;
  Inc(FKeptPointCount);
end;

// Draws the kept places at Depth or farther not drawn yet; those too near the eye, or behind it,
// are left out
procedure TLfsRaceMapLocalCanvas.DrawKept(Depth: Single);
var
  i, k: Integer;
begin
  while (FNextPlace < FPlaceCount) and (FPlaces[FNextPlace].Depth >= Depth) do
    begin
      if FPlaces[FNextPlace].Depth > FView.Near then
        for i := FPlaces[FNextPlace].First to FPlaces[FNextPlace].First + FPlaces[FNextPlace].Count - 1 do
          with FDrawings[i] do
            case Kind of
              kkStrip:
                begin
                  LfsReserve(FLeft, Count);
                  LfsReserve(FRight, Count);
                  for k := 0 to Count - 1 do
                    begin
                      FLeft[k] := FKeptPoints[First + k];
                      FRight[k] := FKeptPoints[First + Count + k];
                    end;
                  FCanvas.FillStrip(FLeft, FRight, Count, Color, Size);
                end;
              kkLine: FCanvas.DrawLine(FKeptPoints[First], FKeptPoints[First + 1], Size, Color, false);
              kkText: FCanvas.DrawText(Text, FKeptPoints[First], Font, clNone, Alignment, false);
            end;
      Inc(FNextPlace);
    end;
end;

// All that is drawn about a place, its points placed: drawn on the map's canvas, or kept with the
// place. A strip's highest and lowest point count for TextAbove and TextBelow
procedure TLfsRaceMapLocalCanvas.PutStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
var
  i: Integer;
begin
  for i := 0 to Count - 1 do
    begin
      FTop := Min(FTop, Min(Left[i].Y, Right[i].Y));
      FBottom := Max(FBottom, Max(Left[i].Y, Right[i].Y));
    end;
  if not FKept then
    FCanvas.FillStrip(Left, Right, Count, Color, Opacity)
  else
    begin
      KeepDrawing(kkStrip, Count, Color, Opacity);
      for i := 0 to Count - 1 do
        KeepPoint(Left[i]);
      for i := 0 to Count - 1 do
        KeepPoint(Right[i]);
    end;
end;

procedure TLfsRaceMapLocalCanvas.PutLine(const A, B: TLfsPoint; PenSize: Single; Color: TColor);
begin
  if not FKept then
    FCanvas.DrawLine(A, B, PenSize, Color, false)
  else
    begin
      KeepDrawing(kkLine, 2, Color, PenSize);
      KeepPoint(A);
      KeepPoint(B);
    end;
end;

procedure TLfsRaceMapLocalCanvas.PutText(const S: string; const At: TLfsPoint; Font: TFont; Alignment: TLfsDrawTextAlignment);
var
  i: Integer;
begin
  if not FKept then
    FCanvas.DrawText(S, At, Font, clNone, Alignment, false)
  else
    begin
      i := KeepDrawing(kkText, 1, clNone, 0);
      KeepPoint(At);
      FDrawings[i].Text := S;
      FDrawings[i].Alignment := Alignment;
      if FDrawings[i].Font = nil then FDrawings[i].Font := TFont.Create;
      FDrawings[i].Font.Assign(Font);
    end;
end;

// Of an angle within a turn either way; whole degrees from the table
function SinCosOf(Degrees: Single): TLfsSinCos;
begin
  if Frac(Degrees) = 0 then
    Result := LfsSinCosLookup[Trunc(Degrees)]
  else
    begin
      Result.sin := Sin(DegToRad(Degrees));
      Result.cos := Cos(DegToRad(Degrees));
    end;
end;

// World (metres) at height Z in the view the map is painted in, on the flat map; Heading (as a
// car's) turned with the map. False for a place too near the eye, or behind it, to be drawn at
function TLfsRaceMapLocalCanvas.Prepare(const World: TLfsPoint; Z: Single; Heading: Word; OnGround: boolean): boolean;
var
  Ahead: TLfsSinCos;
begin
  FCanvas := FMap.FMapCanvas;
  FView := FMap.FView;
  FOrigin := WorldToFlat(FView, World);
  FLift := LiftOf(FView, Z);
  if OnGround then FSize := 1 else FSize := MarkerSize(FView, FOrigin);
  Ahead := SinCosOf((Heading + 90) mod 360 - FMap.FRotationAngle);
  FForward := LfsPoint(Ahead.cos, -Ahead.sin);
  FRelief := Min(FView.TiltSin / SolidTiltSin, 1);
  FTop := MaxSingle;
  FBottom := -MaxSingle;
  FKept := false;
  FDepth := ViewDepth(FView, FOrigin);
  Result := FDepth > FView.Near;
end;
// Ahead along FForward, to the left across it (y down: (Forward.Y, -Forward.X)); untilted the
// flat map is the control. Scale: pixels of the control per pixel about the place there
function TLfsRaceMapLocalCanvas.PlaceScaled(const Local: TLfsPoint; Height: Single; var Scale: Single): TLfsPoint;
begin
  FlatToView(FView, LfsPoint(
    FOrigin.X + (FForward.X * Local.X + FForward.Y * Local.Y) * FSize,
    FOrigin.Y + (FForward.Y * Local.X - FForward.X * Local.Y) * FSize), FLift + Height * FSize, Result, Scale);
  Scale := Scale * FSize;
end;

function TLfsRaceMapLocalCanvas.Place(const Local: TLfsPoint; Height: Single): TLfsPoint;
var
  Scale: Single;
begin
  Result := PlaceScaled(Local, Height, Scale);
end;

// Down the flat map is toward the eye
function TLfsRaceMapLocalCanvas.AheadToEye: Single;
begin
  Result := FForward.Y * FView.TiltSin;
end;


function TLfsRaceMapLocalCanvas.Center: TLfsPoint;
begin
  Result := Place(LfsPoint(0, 0));
end;

procedure TLfsRaceMapLocalCanvas.FillStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
var
  i: Integer;
begin
  LfsReserve(FLeft, Count);
  LfsReserve(FRight, Count);
  for i := 0 to Count - 1 do
    begin
      FLeft[i] := Place(Left[i]);
      FRight[i] := Place(Right[i]);
    end;
  PutStrip(FLeft, FRight, Count, Color, Opacity);
end;

// As a strip: its points from the first on across from those from the last back
procedure TLfsRaceMapLocalCanvas.FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
var
  i, Half: Integer;
begin
  if Count < 3 then exit;
  Half := (Count + 1) div 2;
  LfsReserve(FLeft, Half);
  LfsReserve(FRight, Half);
  for i := 0 to Half - 1 do
    begin
      FLeft[i] := Place(Points[i]);
      FRight[i] := Place(Points[Count - 1 - i]);
    end;
  PutStrip(FLeft, FRight, Half, Color, Opacity);
end;

// The outline of a drop (LfsDropOutline) about Center, its point along Ahead (unit)
procedure DropAbout(const Center, Ahead: TLfsPoint; Radius, TipRatio: Single; var Left, Right: TLfsDropSide);

  procedure Move(var P: TLfsPoint);
  begin
    P := LfsPoint(Center.X + Ahead.X * P.X - Ahead.Y * P.Y, Center.Y + Ahead.Y * P.X + Ahead.X * P.Y);
  end;

var
  i: Integer;
begin
  LfsDropOutline(Radius, TipRatio, Left, Right);
  for i := 0 to High(Left) do
    begin
      Move(Left[i]);
      Move(Right[i]);
    end;
end;

procedure TLfsRaceMapLocalCanvas.FillDrop(const Center: TLfsPoint; Radius, TipRatio: Single; Color: TColor; Opacity: Single);
var
  Left, Right: TLfsDropSide;
begin
  DropAbout(Center, LfsPoint(1, 0), Radius, TipRatio, Left, Right);
  FillStrip(Left, Right, Length(Left), Color, Opacity);
end;

procedure TLfsRaceMapLocalCanvas.FillCircle(const Center: TLfsPoint; Radius: Single; Color: TColor; Opacity: Single);
begin
  FillDrop(Center, Radius, 1, Color, Opacity);
end;

// The strip between the circle's outer and inner edge, all the way round
procedure TLfsRaceMapLocalCanvas.StrokeCircle(const Center: TLfsPoint; Radius, PenSize: Single; Color: TColor);
const
  Steps = 2 * LfsDropSteps;
var
  Outer, Inner: array[0..Steps] of TLfsPoint;
  i: Integer;
  A, C, S: Single;
begin
  for i := 0 to Steps do
    begin
      A := 2 * Pi * i / Steps;
      C := Cos(A);
      S := Sin(A);
      Outer[i] := LfsPoint(Center.X + C * (Radius + PenSize / 2), Center.Y + S * (Radius + PenSize / 2));
      Inner[i] := LfsPoint(Center.X + C * Max(Radius - PenSize / 2, 0), Center.Y + S * Max(Radius - PenSize / 2, 0));
    end;
  FillStrip(Outer, Inner, Steps + 1, Color);
end;

// Color with Light on it (-1 black, 0 as it is, 1 white), as far as the tilt brings the relief in
function TLfsRaceMapLocalCanvas.Lit(Color: TColor; Light: Single): TColor;
begin
  if Light < 0 then
    Result := LfsBlendColor(Color, clBlack, -Light * FRelief)
  else
    Result := LfsBlendColor(Color, clWhite, Light * FRelief);
end;

const
  SquareBase = 0; // FillBase's TipRatio of a box
  // A square's corners, half its side from its middle, anticlockwise from above
  SquareCorners: array[0..3] of TLfsPoint = ((X: -1; Y: -1), (X: 1; Y: -1), (X: 1; Y: 1), (X: -1; Y: 1));

function SquareCorner(const Center: TLfsPoint; Half: Single; Index: Integer): TLfsPoint;
begin
  Result := LfsPoint(Center.X + SquareCorners[Index].X * Half, Center.Y + SquareCorners[Index].Y * Half);
end;

// What a solid stands on, flat on the map: a drop of radius Size, or a box's square, Size pixels
// from its middle to each side (SquareBase)
procedure TLfsRaceMapLocalCanvas.FillBase(const Center: TLfsPoint; Size, TipRatio: Single; Color: TColor; Opacity: Single);
begin
  if TipRatio = SquareBase then
    FillPolygon([SquareCorner(Center, Size, 0), SquareCorner(Center, Size, 1),
      SquareCorner(Center, Size, 2), SquareCorner(Center, Size, 3)], 4, Color, Opacity)
  else
    FillDrop(Center, Size, TipRatio, Color, Opacity);
end;

// Untilted the whole solid, flat (false); tilted its shadow, darker toward its middle (true: the
// solid itself is to be drawn)
function TLfsRaceMapLocalCanvas.BeginSolid(const Center: TLfsPoint; Size, TipRatio, Outline: Single; Color, OutlineColor: TColor; Height: Single): boolean;
const
  Layers = 3;
  LayerOpacity = 0.12;
var
  Shift: Single;
  At: TLfsPoint;
  i: Integer;
begin
  Result := FView.TiltSin > 0;
  if FKeeping and not FKept then KeepPlace;
  if not Result then
    begin
      if Outline > 0 then
        FillBase(Center, Size + Outline, TipRatio, OutlineColor);
      FillBase(Center, Size, TipRatio, Color);
    end
  else if Height = 0 then
    begin
      // Where the light through its middle, Size above the map, falls: right on the flat map
      Shift := Size * LightAcross / LightDown;
      At := LfsPoint(Center.X + FForward.X * Shift, Center.Y + FForward.Y * Shift);
      for i := 0 to Layers - 1 do
        FillBase(At, Size * (1.2 - 0.2 * i), TipRatio, clBlack, LayerOpacity * FRelief);
    end;
end;

// A ball of Radius about Center with a cone to Tip (from Center), pixels of the control, as it
// is seen: a drop, the ball alone when it hides the point or the point is before it
procedure TLfsRaceMapLocalCanvas.FillSeenDrop(const Center, Tip: TLfsPoint; Radius: Single; Color: TColor);
var
  Left, Right: TLfsDropSide;
  Ahead: TLfsPoint;
  Len: Single;
begin
  Len := Hypot(Tip.X, Tip.Y);
  if Len > Radius then
    Ahead := LfsPoint(Tip.X / Len, Tip.Y / Len)
  else
    Ahead := LfsPoint(1, 0);
  DropAbout(Center, Ahead, Radius, Max(Len / Radius, 1), Left, Right);
  PutStrip(Left, Right, Length(Left), Color);
end;

// Lit by drops one in the other, shrinking to the brightest point: from the shade at the rim
// through Color to the highlight
procedure TLfsRaceMapLocalCanvas.SolidDrop(const Center: TLfsPoint; Radius, TipRatio, Outline: Single; Color, OutlineColor: TColor; Height: Single);
const
  Shadow = 0.45;
  Highlight = 0.75;
  MinSteps = 4;
  MaxSteps = 12;
var
  Middle, Tip, Bright: TLfsPoint;
  Scale, R, Grow, Len, T, Light: Single;
  i, Steps: Integer;
begin
  if (Radius <= 0) or not BeginSolid(Center, Radius, TipRatio, Outline, Color, OutlineColor, Height) then exit;
  Middle := PlaceScaled(Center, Height + Radius, Scale);
  R := Radius * Scale;
  Tip := LfsPoint(FForward.X * TipRatio * R, FForward.Y * FView.TiltCos * TipRatio * R);
  if Outline > 0 then
    begin
      Grow := (Radius + Outline) / Radius;
      FillSeenDrop(Middle, LfsPoint(Tip.X * Grow, Tip.Y * Grow), R * Grow, OutlineColor);
    end;
  // From the middle: halfway between the light and the eye; a cone coming toward the eye is
  // brightest nearer its point
  Len := Sqrt(2 + 2 * LightDown * FView.TiltCos);
  Bright := LfsPoint(-LightAcross / Len * R, -LightDown * FView.TiltSin / Len * R);
  if TipRatio > 1 then
    Bright := LfsLerp(Bright, Tip, Max(AheadToEye, 0) / 2);
  Steps := EnsureRange(Round(R), MinSteps, MaxSteps);
  for i := 0 to Steps - 1 do
    begin
      T := i / Steps;
      Light := 2 * (i + 0.5) / Steps - 1;
      if Light < 0 then
        Light := Light * Shadow
      else
        Light := Sqr(Light) * Highlight;
      FillSeenDrop(LfsPoint(Middle.X + Bright.X * T, Middle.Y + Bright.Y * T),
        LfsPoint(Tip.X * (1 - T), Tip.Y * (1 - T)), R * (1 - T), Lit(Color, Light));
    end;
end;

procedure TLfsRaceMapLocalCanvas.SolidCircle(const Center: TLfsPoint; Radius, Outline: Single; Color, OutlineColor: TColor; Height: Single);
begin
  SolidDrop(Center, Radius, 1, Outline, Color, OutlineColor, Height);
end;

procedure TLfsRaceMapLocalCanvas.SolidBox(const Center: TLfsPoint; Half, Outline: Single; Color, OutlineColor: TColor; Height: Single);
const
  // The way each side from a corner (SquareCorners) to the next faces
  Sides: array[0..3] of TLfsPoint = ((X: 0; Y: -1), (X: 1; Y: 0), (X: 0; Y: 1), (X: -1; Y: 0));
  TopLight = 0.25;
  SideLight = -0.3; // of a side facing the eye, SideTurn more or less facing the light or away
  SideTurn = 0.2;

  // The faces seen of the box grown by Grow, in Color, lit as far as Shade says (0: not, 1)
  procedure Faces(Grow: Single; Color: TColor; Shade: Single);
  var
    Top, Bottom: array[0..3] of TLfsPoint;
    Corner: TLfsPoint;
    i, Next: Integer;
  begin
    for i := 0 to 3 do
      begin
        Corner := SquareCorner(Center, Half + Grow, i);
        Bottom[i] := Place(Corner, Height - Grow);
        Top[i] := Place(Corner, Height + 2 * Half + Grow);
      end;
    for i := 0 to 3 do
      begin
        // Seen: the side runs to the right
        Next := (i + 1) mod 4;
        if Bottom[Next].X > Bottom[i].X then
          PutStrip([Top[i], Bottom[i]], [Top[Next], Bottom[Next]], 2,
            Lit(Color, Shade * (SideLight - SideTurn * (FForward.X * Sides[i].X + FForward.Y * Sides[i].Y))));
      end;
    PutStrip([Top[0], Top[1]], [Top[3], Top[2]], 2, Lit(Color, Shade * TopLight));
  end;

begin
  if (Half <= 0) or not BeginSolid(Center, Half, SquareBase, Outline, Color, OutlineColor, Height) then exit;
  if Outline > 0 then
    Faces(Outline, OutlineColor, 0);
  Faces(0, Color, 1);
end;
procedure TLfsRaceMapLocalCanvas.Line(const A, B: TLfsPoint; PenSize: Single; Color: TColor; Height: Single);
begin
  PutLine(Place(A, Height), Place(B, Height), PenSize, Color);
end;

procedure TLfsRaceMapLocalCanvas.Text(const S: string; const At: TLfsPoint; Font: TFont; Alignment: TLfsDrawTextAlignment; Height: Single);
begin
  PutText(S, Place(At, Height), Font, Alignment);
end;

procedure TLfsRaceMapLocalCanvas.TextAbove(const S: string; Font: TFont);
begin
  PutText(S, LfsPoint(Center.X, FTop - 2), Font, dtaBottomCenter);
end;

procedure TLfsRaceMapLocalCanvas.TextBelow(const S: string; Font: TFont);
begin
  PutText(S, LfsPoint(Center.X, FBottom + 1), Font, dtaTopCenter);
end;

// A point of the control to the flat map (before the perspective; untilted the point itself)
// at the height PivotZ; above the horizon as near to it as can be
function ViewToFlat(const View: TLfsRaceMapView; const P: TLfsPoint): TLfsPoint;
var
  X, Y, Down: Single;
begin
  X := P.X - View.ShiftX - View.MidX;
  Y := View.MidY - (P.Y - View.ShiftY);
  Down := Max(View.Focal * View.TiltCos - Y * View.TiltSin, View.Focal / 100);
  Y := Y * View.Focal / Down;
  X := X * (View.Focal + Y * View.TiltSin) / View.Focal;
  Result := LfsPoint(View.MidX + X, View.MidY - Y);
end;

// A point of the control to the world (metres) at the height PivotZ: ViewPoint backwards
function ViewToWorld(const View: TLfsRaceMapView; P: TLfsPoint): TLfsPoint;
var
  Det: Single;
begin
  P := ViewToFlat(View, P);
  Det := View.AX * View.BY - View.BX * View.AY;
  if Det = 0 then
    begin
      Result := LfsPoint(0, 0); // no zoom yet
      exit;
    end;
  P.X := P.X - View.CX;
  P.Y := P.Y - View.CY;
  Result.X := (View.BY * P.X - View.BX * P.Y) / Det;
  Result.Y := (View.AX * P.Y - View.AY * P.X) / Det;
end;

var
  // U+00B0 in the process code page: B0 under Windows-1252, C2 B0 under a UTF-8 manifest
  DegreeSign: string;

{ TLfsRaceMap }

constructor TLfsRaceMap.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMapCanvasClass := LfsRaceMapCanvasClasses[FMapCanvasType];
  Caption := 'RACEMAP';
  FCaptionVisible := true;
  SetUpFont(Font, 16, [fsBold]);
  SetBackgroundColor(clWindow);
  FBoundsBackgroundColor := clWindow;
  FBoundsColor := cl3DLight;
  FScaleFont := CreateFont(8, []);
  FScaleLineColor := clWindowText;
  FScaleLineSize := 50;
  FScaleVisible := true;
  FPointRadius := 6;
  FShowTraces := true;
  FShowTrack := true;
  FTrackColor := $00C8C8C8;
  FBoundsMargin := 10;
  FExtendPadding := 250;
  FTrackPadding := 10;
  FPointFont := CreateFont(6, [fsBold]);
  FPointLineColor := clBlack;
  FPointColorTracking := clYellow;
  FPointColorMoving := clLime;
  FPointColorStationary := clRed;
  FTracelineColor := clFuchsia;
  FHeightScale := 200;
  SetTilt(0);
  Width := 350;
  Height := 350;
  FRotateStep := 90;
  FZoomEnabled := true;
  FZoomUnit := 1.1;
  FMinZoom := 0.1;
  FMaxZoom := 10.0;
  FZoom := 1;
  FLocalCanvas := TLfsRaceMapLocalCanvas.Create(Self);
  Clear(true);
end;

destructor TLfsRaceMap.Destroy;
begin
  Race := nil;
  FScaleFont.Free;
  FPointFont.Free;
  FLocalCanvas.Free;
  DestroyCanvas;
  inherited;
end;

procedure TLfsRaceMap.SetUpFont(AFont: TFont; Size: Integer; Style: TFontStyles);
begin
  AFont.Name := 'Arial';
  AFont.Size := Size;
  AFont.Style := Style;
end;

function TLfsRaceMap.CreateFont(Size: Integer; Style: TFontStyles): TFont;
begin
  Result := TFont.Create;
  SetUpFont(Result, Size, Style);
  Result.OnChange := InvalidateEvent;
end;

// Color follows it, for a look that paints a frame round the map
procedure TLfsRaceMap.SetBackgroundColor(const Value: TColor);
begin
  if not LfsChange(FBackgroundColor, Value) then exit;
  Color := Value;
  Invalidate;
end;

procedure TLfsRaceMap.SetBoundsBackgroundColor(const Value: TColor);
begin
  if LfsChange(FBoundsBackgroundColor, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetBoundsColor(const Value: TColor);
begin
  if LfsChange(FBoundsColor, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetScaleLineColor(const Value: TColor);
begin
  if LfsChange(FScaleLineColor, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetScaleLineSize(const Value: Integer);
begin
  if (Value > 0) and LfsChange(FScaleLineSize, Value) then
    begin
      UpdateMinMaxZoom; // the maximum zoom depends on the scale line size
      Invalidate;
    end;
end;

procedure TLfsRaceMap.SetScaleFont(const Value: TFont);
begin
  FScaleFont.Assign(Value); // OnChange repaints
end;

procedure TLfsRaceMap.SetScaleVisible(const Value: boolean);
begin
  if LfsChange(FScaleVisible, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetShowTrack(const Value: boolean);
begin
  if LfsChange(FShowTrack, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetTrackColor(const Value: TColor);
begin
  if LfsChange(FTrackColor, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetShowTraces(const Value: boolean);
begin
  if LfsChange(FShowTraces, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetPointFont(const Value: TFont);
begin
  FPointFont.Assign(Value); // OnChange repaints
end;

procedure TLfsRaceMap.SetPointRadius(const Value: Word);
begin
  if LfsChange(FPointRadius, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetPointColorTracking(const Value: TColor);
begin
  if LfsChange(FPointColorTracking, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetPointLineColor(const Value: TColor);
begin
  if LfsChange(FPointLineColor, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetPointColorStationary(const Value: TColor);
begin
  if LfsChange(FPointColorStationary, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetPointColorMoving(const Value: TColor);
begin
  if LfsChange(FPointColorMoving, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetCaptionVisible(const Value: Boolean);
begin
  if LfsChange(FCaptionVisible, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetZoomUnit(const Value: single);
begin
  FZoomUnit := Max(1.01, Min(2.0, Value));
end;

procedure TLfsRaceMap.SetRotation(const Value: Word);
begin
  if LfsChange(FRotation, Word(Value mod 360)) then
    SetRotationAngle(FRotation);
end;

procedure TLfsRaceMap.SetRotateStep(const Value: Word);
begin
  FRotateStep := EnsureRange(Value, 1, 359);
end;

// The map turned to Angle degrees (any: to 0 to below 360), the zoom kept: a panned map about what
// is in the middle of the control (the place of the world nearest to it), any other about its own
// middle, where it stays fitted
procedure TLfsRaceMap.TurnTo(Angle: Single);
var
  View: TLfsRaceMapView;
  Pivot, Before, After: TLfsPoint;
begin
  View := MakeView(FZoom, FPanOffset);
  Pivot := ViewToWorld(View, LfsPoint(View.MidX, View.MidY));
  Pivot.X := EnsureRange(Pivot.X, Min(FWorld.Left, FWorld.Right), Max(FWorld.Left, FWorld.Right));
  Pivot.Y := EnsureRange(Pivot.Y, Min(FWorld.Top, FWorld.Bottom), Max(FWorld.Top, FWorld.Bottom));
  Before := WorldToFlat(View, Pivot);
  FRotationAngle := Angle - 360 * Floor(Angle / 360);
  if FRotationAngle >= 360 then FRotationAngle := 0; // a little below 0, rounded
  if (FPanOffset.X <> 0) or (FPanOffset.Y <> 0) then
    begin
      After := WorldToFlat(MakeView(FZoom, FPanOffset), Pivot);
      FPanOffset := LfsPoint(FPanOffset.X + Before.X - After.X, FPanOffset.Y + Before.Y - After.Y);
    end;
  Invalidate;
end;

function TLfsRaceMap.GetRotationAngle: Word;
begin
  Result := Round(FRotationAngle) mod 360;
end;

function TLfsRaceMap.GetPanOffset: TPoint;
begin
  Result := LfsPointToPoint(FPanOffset);
end;

// The fit zoom depends on the rotation, so a rotated map with points is refitted
procedure TLfsRaceMap.SetRotationAngle(const Value: Word);
begin
  TurnTo(Value);
  if Length(FPoints) > 0 then FitToWindow;
end;

procedure TLfsRaceMap.SetTilt(const Value: Byte);
begin
  TiltTo(Value);
end;

function TLfsRaceMap.GetTilt: Byte;
begin
  Result := Ceil(FTilt);
end;

procedure TLfsRaceMap.TiltTo(Degrees: Single);
const
  MaxTilt = 89; // at 90 the flat map would be seen edge on, a line
begin
  FTilt := EnsureRange(Degrees, 0, MaxTilt);
  FTiltSin := SinCosOf(FTilt).sin;
  FTiltCos := SinCosOf(FTilt).cos;
  Invalidate;
end;

procedure TLfsRaceMap.SetHeightScale(const Value: Word);
begin
  if LfsChange(FHeightScale, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetTracelineColor(const Value: TColor);
begin
  if LfsChange(FTracelineColor, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetBoundsMargin(const Value: Word);
begin
  if LfsChange(FBoundsMargin, Value) then Invalidate;
end;

procedure TLfsRaceMap.SetCanvasType(const Value: TLfsRaceMapCanvasType);
begin
  if (Value <> FMapCanvasType) then
    begin
      FMapCanvasType := Value;
      FMapCanvasClass := LfsRaceMapCanvasClasses[FMapCanvasType];
      Perform(CM_RECREATEWND, 0, 0);
    end;
end;

procedure TLfsRaceMap.SetRace(const Value: TLfsRace);
begin
  TLfsRace.Link(Self, FRace, Value);
end;

procedure TLfsRaceMap.SetZoomEnabled(const Value: boolean);
begin
  if LfsChange(FZoomEnabled, Value) then
    if not FZoomEnabled then
      FitToWindow
    else
      Invalidate;
end;

function TLfsRaceMap.GetClampedZoom(const Value: single): single;
begin
  Result := Max(FMinZoom, Min(FMaxZoom, Value));
end;

procedure TLfsRaceMap.SetZoom(const Value: single);
begin
  UpdateMinMaxZoom;
  if LfsChange(FZoom, GetClampedZoom(Value)) then Invalidate;
end;

// Around the world's four corners on the control (turned at any angle, in perspective)
function TLfsRaceMap.GetBoundingRect: TLfsRect;
var
  Corners: array[0..3] of TLfsPoint;
begin
  WorldCorners(MakeView(FZoom, FPanOffset), Corners);
  Result := PointsBox(Corners);
end;

// The world's corners in a view, around it (at the height of the map's middle); false when one
// is too near the eye, or behind it
function TLfsRaceMap.WorldCorners(const View: TLfsRaceMapView; var Corners: array of TLfsPoint): boolean;
var
  Scale: Single;
begin
  Result := ViewPoint(View, FWorld.TopLeft, View.PivotZ, Corners[0], Scale);
  Result := ViewPoint(View, LfsPoint(FWorld.Right, FWorld.Top), View.PivotZ, Corners[1], Scale) and Result;
  Result := ViewPoint(View, FWorld.BottomRight, View.PivotZ, Corners[2], Scale) and Result;
  Result := ViewPoint(View, LfsPoint(FWorld.Left, FWorld.Bottom), View.PivotZ, Corners[3], Scale) and Result;
end;

// The box of the world's corners on the control at Zoom, without pan and shift; false when a
// corner is too near the eye, or behind it
function TLfsRaceMap.ShapeBox(Zoom: Single; var Box: TLfsRect): boolean;
var
  View: TLfsRaceMapView;
  Corners: array[0..3] of TLfsPoint;
begin
  View := MakeView(Zoom, LfsPoint(0, 0));
  View.ShiftX := 0;
  View.ShiftY := 0;
  Result := WorldCorners(View, Corners);
  Box := PointsBox(Corners);
end;

procedure TLfsRaceMap.InvalidateEvent(Sender: TObject);
begin
  Invalidate;
end;

procedure TLfsRaceMap.UpdateData;
var
  Slot: Integer;
  PlayerCount: integer;
  PointState: TLfsRaceMapPointState;
  Player: PLfsDriver;
  CarPos: TLfsPoint;
begin
  PlayerCount := 0;
  BeginUpdate;
  FCarsOnly := true;
  try
    Clear(false);
    Slot := 0;
    while FRace.NextReady(Slot, Player) do
      begin
        inc(PlayerCount);
        if (Player.PLID = FRace.ViewPLID) then
          PointState := mpsTracking
        else if LfsMoving(Player.Info) then
          PointState := mpsMoving
        else
          PointState := mpsStationary;
        CarPos := LfsCarPoint(Player.Info);
        AddPoint(Player.PLID,
          CarPos.X,
          CarPos.Y,
          LfsAngle(Player.Info.Heading),
          LfsSpeed(Player.Info.Speed),
          PointState,
          LfsUnit(Player.Info.Z));
      end;
    // The world holds the track as it grows and the application's positions too, not only the cars
    if PlayerCount > 0 then
      begin
        BuildWorld(FShowTrack);
        FollowCar;
      end
    else
      Clear(true);
  finally
    EndUpdate;
    FCarsOnly := false;
  end;
end;

// A car that is out of the map, or another one, comes to its middle, else it is only kept off the edges
procedure TLfsRaceMap.FollowCar;
const
  Edge = 0.25; // of the control's width and height
var
  Place: TLfsPoint;
  Margin: Single;
  Another: boolean;
  i: Integer;

  function Off(At, Size: Single): Single;
  begin
    Result := EnsureRange(At, Size * Margin, Size * (1 - Margin)) - At;
  end;

begin
  if not FFollowView or (FRace.ViewPLID = 0) then exit;
  Another := FRace.ViewPLID <> FFollowed;
  FFollowed := FRace.ViewPLID;
  if Another then FDraggedAway := false;
  if not FAutoFitDisabled or FDraggedAway or FAtPlace then exit;
  for i := 0 to High(FPoints) do
    if FPoints[i].PLID = FFollowed then
      begin
        if not PointScreen(MakeView(FZoom, FPanOffset), FPoints[i], Place) then exit;
        Margin := Edge;
        if Another or (Place.X < 0) or (Place.Y < 0) or (Place.X > ClientWidth) or (Place.Y > ClientHeight) then Margin := 0.5;
        FPanOffset := LfsPoint(FPanOffset.X + Off(Place.X, ClientWidth), FPanOffset.Y + Off(Place.Y, ClientHeight));
        exit;
      end;
end;

procedure TLfsRaceMap.CreateWnd;
begin
  inherited;
  ScheduleLiveCanvas; // a new window (another canvas type) while the map shows live data
end;

procedure TLfsRaceMap.DestroyWnd;
begin
  DestroyCanvas;
  inherited;
end;

const
  LiveCanvasTimer = 1;

// A canvas that draws on the window (Direct2D, OpenGL) is made with a timer, not in a paint: a
// render target or context made inside a paint loses its first frame (the window stays black
// until the next paint). Timer messages come after every pending paint, so the rest of the form
// paints first and is not held up while the canvas is made; until then the map shows its caption.
procedure TLfsRaceMap.ScheduleLiveCanvas;
begin
  if FMapCanvasClass.DrawsOnWindow and (FLiveCanvas = nil) and (Length(FPoints) > 0)
    and HandleAllocated and not (csDesigning in ComponentState) then
    SetTimer(Handle, LiveCanvasTimer, 1, nil);
end;

procedure TLfsRaceMap.WMTimer(var Message: TWMTimer);
begin
  if Message.TimerID <> LiveCanvasTimer then
    begin
      inherited;
      exit;
    end;
  KillTimer(Handle, LiveCanvasTimer);
  if (FLiveCanvas = nil) and (Length(FPoints) > 0) then
    begin
      MakeLiveCanvas;
      Invalidate;
    end;
end;

// The canvas of CanvasType; where Direct2D is missing (Windows XP) GDI+
procedure TLfsRaceMap.MakeLiveCanvas;
begin
  if (FMapCanvasClass = TLfsD2DCanvas) and not LfsD2DAvailable then
    FLiveCanvas := TLfsGdiPlusCanvas.Create(self)
  else
    FLiveCanvas := FMapCanvasClass.Create(self);
end;

procedure TLfsRaceMap.Paint;
begin
  FMapCanvas := PaintCanvas;
  FMapCanvas.BeginPaint(Canvas);
  if Length(FPoints) = 0 then FMapCanvas.Clear(FBackgroundColor);
  if Length(FPoints) > 0 then
    begin
      FView := MakeView(FZoom, FPanOffset);
      PaintGround;
      if ScaleVisible then PaintScale;
      if ShowTraces then PaintTraces;
      PaintPaths;
      FLocalCanvas.StartKeeping(FTilt > 0);
      if Assigned(FOnPaintWorld) then FOnPaintWorld(Self, FMapCanvas);
      FLocalCanvas.FKeeping := false;
      PaintPoints;
    end
  else if CaptionVisible then
    FMapCanvas.DrawText(Caption, LfsPoint(ClientWidth / 2, ClientHeight / 2), Font, clNone, dtaCenter, true);
  FMapCanvas.EndPaint(Canvas);
end;

// What is under the cars and stays as it is while they drive: the ground, the bounds and the track. It is painted
// once and kept as a picture (not by OpenGL), from the second paint of the same view on: while the map is moved or zoomed
// each view is painted once only. Learned roads grow, so they are painted each time
procedure TLfsRaceMap.PaintGround;

  procedure Draw;
  begin
    FMapCanvas.Clear(FBackgroundColor);
    PaintBounds;
    if ShowTrack then PaintTrack;
  end;

var
  Loads: Cardinal;
begin
  if Assigned(FRace) then Loads := FRace.TrackLoads else Loads := 0;
  if (Loads <> FGroundLoads) or not CompareMem(@FView, @FGroundView, SizeOf(FView)) or
    not CompareMem(@FWorld, @FGroundWorld, SizeOf(FWorld)) then DropGround;
  if not ShowTrack or (FRace = nil) or (FRace.TrackPath.Count = 0) then
    begin
      Draw;
      exit;
    end;
  if Assigned(FGround) and FMapCanvas.DrawKept(FGround) then exit;
  FreeAndNil(FGround);
  if FGroundPainted and FMapCanvas.BeginKept(LfsRect(0, 0, ClientWidth, ClientHeight)) then
    begin
      Draw;
      FGround := FMapCanvas.EndKept;
      if Assigned(FGround) and FMapCanvas.DrawKept(FGround) then exit;
    end;
  Draw;
  FGroundPainted := true;
  FGroundView := FView;
  FGroundWorld := FWorld;
  FGroundLoads := Loads;
end;

procedure TLfsRaceMap.DropGround;
begin
  FreeAndNil(FGround);
  FGroundPainted := false;
end;
// The world's rectangle (pixel snapped while it is upright and flat); turned at another angle
// or in perspective the four sided shape it becomes
procedure TLfsRaceMap.PaintBounds;
var
  Fill: TColor;
  Corners: array[0..4] of TLfsPoint;
begin
  Fill := iif(BoundsBackgroundColor = BackgroundColor, clNone, BoundsBackgroundColor);
  WorldCorners(FView, Corners);
  if (FTilt = 0) and (Frac(FRotationAngle / 90) = 0) then
    begin
      FMapCanvas.DrawRectangle(PointsBox(Corners, 4), 1, BoundsColor, Fill, true);
      exit;
    end;
  Corners[4] := Corners[0];
  if Fill <> clNone then
    FMapCanvas.FillStrip([Corners[0], Corners[1]], [Corners[3], Corners[2]], 2, Fill);
  FMapCanvas.DrawPolyline(Corners, 5, 1, BoundsColor, false);
end;

// Road edges of the race's track path or, without one, the roads learned from the cars
// (not where cars went off the road or rarely go), as smooth lines
procedure TLfsRaceMap.PaintTrack;
var
  Path: TLfsTrackPath;
  Roads: TLfsTrackRoads;
  Line: TLfsTrackLine;
  Side: TLfsTrackSide;
  i, k, First, Size: Integer;
begin
  if not Assigned(FRace) then exit;
  Path := FRace.TrackPath;
  if Path.Count > 0 then
    begin
      // Both road edges of every continuous piece, tilted at the heights of their nodes
      if FTilt > 0 then
        begin
          LfsReserve(FHeights, Path.Count);
          for i := 0 to Path.Count - 1 do
            FHeights[i] := Path.Nodes[i].Z;
        end;
      for Side := tsLeft to tsRight do
        DrawWorldPieces(Path.Edges[Side], FHeights, Path.Joined, Path.Count, 1, FTrackColor);
      exit;
    end;
  // Learned roads, as wide as cars drive on them
  Roads := FRace.TrackRoads;
  for i := 0 to Roads.LineCount - 1 do
    begin
      Line := Roads.Lines[i];
      k := 0;
      while Roads.NextStretch(Line, k, First, Size) do
        DrawWorldRoad(Roads, Line, First, Size, FTrackColor);
    end;
end;

// Smooth world polylines of the runs of Points where Joined[i] (point i continues the
// line from point i - 1)
procedure TLfsRaceMap.DrawWorldPieces(const Points: array of TLfsPoint; const Heights: array of Single; const Joined: array of boolean; Count: Integer; PenSize: Single; Color: TColor);
var
  i, First: Integer;
begin
  First := 0;
  for i := 1 to Count do
    if (i = Count) or not Joined[i] then
      begin
        if i - First >= 2 then
          DrawWorldPolyline(Points, Heights, First, i - First, PenSize, Color, true);
        First := i;
      end;
end;

procedure TLfsRaceMap.PaintScale;
var
  ScaleWidth, ScaleUnit: Single;
  Text: string;
  TextSize: TLfsSize;
  LineY: Integer;
begin
  CalculateScale(ScaleWidth, ScaleUnit);
  // The distance, the rotation and, tilted, the tilt
  Text := Format('%.0fm %d', [ScaleUnit, RotationAngle]) + DegreeSign;
  if FTilt > 0 then Text := Text + Format(' %d', [Tilt]) + DegreeSign;
  TextSize := FMapCanvas.DrawText(Text, LfsPoint(17, ClientHeight - 10), ScaleFont, clNone, dtaLeftBottom, true);
  LineY := ClientHeight - Round(TextSize.Height) - 10 - 3;
  FMapCanvas.DrawLine(LfsPoint(15, LineY), LfsPoint(15 + Round(ScaleWidth), LineY), 1, ScaleLineColor, true);
end;

// World points (metres) Points[First..First + Count - 1] as control points in FScreenPoints,
// tilted at Heights[First + i] (none: the map's middle) where Known[First + i] (none: all);
// FShown[i] where point i is drawn (a known height, in front of the eye). False when they are
// entirely outside the control (Margin pixels around the points included).
function TLfsRaceMap.ToScreen(const Points: array of TLfsPoint; const Heights: array of Single; const Known: array of boolean; First, Count: Integer; Margin: Single): boolean;
var
  i: Integer;
  Box: TLfsRect;
  Z: Single;
  WithHeights: boolean;
begin
  Result := false;
  if Count < 2 then exit;
  LfsReserve(FScreenPoints, Count);
  LfsReserve(FScreenScales, Count);
  LfsReserve(FShown, Count);
  // Untilted heights change nothing (FlatToView): not read
  WithHeights := (FView.TiltSin > 0) and (Length(Heights) > 0);
  Z := FView.PivotZ;
  for i := 0 to Count - 1 do
    begin
      if WithHeights then Z := Heights[First + i];
      FShown[i] := ViewPoint(FView, Points[First + i], Z, FScreenPoints[i], FScreenScales[i])
        and ((Length(Known) = 0) or Known[First + i]);
    end;
  Box := PointsBox(FScreenPoints, Count);
  Result := not ((Box.Right < -Margin) or (Box.Left > ClientWidth + Margin) or (Box.Bottom < -Margin) or (Box.Top > ClientHeight + Margin));
end;

// Next run of at least two points drawn (FShown) of the Count of ToScreen from Start on:
// points First..First + Size - 1 (Start moves past it); false when there is none
function TLfsRaceMap.NextRun(Count: Integer; var Start, First, Size: Integer): boolean;
begin
  Result := false;
  while Start < Count do
    begin
      while (Start < Count) and not FShown[Start] do
        Inc(Start);
      First := Start;
      while (Start < Count) and FShown[Start] do
        Inc(Start);
      Size := Start - First;
      if Size >= 2 then
        begin
          Result := true;
          exit;
        end;
    end;
end;

// Points First..First + Size - 1 of the Count of ToScreen as a line, or (Road) a road
// FScreenWidths wide; all of them as they are, a run copied
procedure TLfsRaceMap.DrawRun(First, Size, Count: Integer; PenSize: Single; Color: TColor; Smooth, Road: boolean);
var
  i: Integer;
begin
  if Size < Count then
    begin
      LfsReserve(FRunPoints, Size);
      LfsReserve(FRunWidths, Size);
      for i := 0 to Size - 1 do
        begin
          FRunPoints[i] := FScreenPoints[First + i];
          if Road then FRunWidths[i] := FScreenWidths[First + i];
        end;
      if Road then
        FMapCanvas.DrawRoad(FRunPoints, FRunWidths, Size, Color)
      else
        FMapCanvas.DrawPolyline(FRunPoints, Size, PenSize, Color, Smooth);
    end
  else if Road then
    FMapCanvas.DrawRoad(FScreenPoints, FScreenWidths, Count, Color)
  else
    FMapCanvas.DrawPolyline(FScreenPoints, Count, PenSize, Color, Smooth);
end;

procedure TLfsRaceMap.DrawWorldPolyline(const Points: array of TLfsPoint; const Heights: array of Single; First, Count: Integer; PenSize: Single; Color: TColor; Smooth: boolean);
var
  k, RunFirst, Size: Integer;
begin
  if not ToScreen(Points, Heights, [], First, Count, PenSize) then exit;
  k := 0;
  while NextRun(Count, k, RunFirst, Size) do
    DrawRun(RunFirst, Size, Count, PenSize, Color, Smooth, false);
end;

// Points First..First + Count - 1 of a learned road, filled as wide as the road is there;
// tilted where they have heights (TLfsTrackRoads.StretchHeights; a road without any at the
// map's middle), the width in perspective
procedure TLfsRaceMap.DrawWorldRoad(Roads: TLfsTrackRoads; const Line: TLfsTrackLine; First, Count: Integer; Color: TColor);
var
  i, k, RunFirst, Size: Integer;
  Widest: Single;
begin
  LfsReserve(FScreenWidths, Count);
  Widest := 0;
  for i := 0 to Count - 1 do
    begin
      FScreenWidths[i] := Roads.Width(Line, First + i) * FZoom;
      Widest := Max(Widest, FScreenWidths[i]);
    end;
  if (FTilt > 0) and Roads.StretchHeights(Line, First, Count, FHeights, FKnown) then
    begin
      // Heights and flags of the stretch from 0: its points too
      LfsReserve(FWorldPoints, Count);
      for i := 0 to Count - 1 do
        FWorldPoints[i] := Line.Points[First + i];
      if not ToScreen(FWorldPoints, FHeights, FKnown, 0, Count, Widest * 4) then exit;
    end
  else if not ToScreen(Line.Points, [], [], First, Count, Widest * 4) then
    exit;
  for i := 0 to Count - 1 do
    FScreenWidths[i] := Max(1, FScreenWidths[i] * FScreenScales[i]);
  k := 0;
  while NextRun(Count, k, RunFirst, Size) do
    DrawRun(RunFirst, Size, Count, 0, Color, true, true);
end;

// Trace of the viewed player: its ring buffer from the oldest point, then its current position
procedure TLfsRaceMap.PaintTraces;
var
  i, Slot: integer;
  Player: PLfsDriver;
  Traces: PLfsDriverTraces;
begin
  if not Assigned(FRace) then exit;
  Player := FRace.Player(FRace.ViewPLID);
  if not TLfsRace.Ready(Player) or (Player.Traces.Count <= 1) then exit;
  Traces := @Player.Traces;
  LfsReserve(FWorldPoints, Traces.Count + 1);
  LfsReserve(FHeights, Traces.Count + 1);
  for i := 0 to Traces.Count - 1 do
    begin
      Slot := (Traces.Head + i) mod Traces.Limit;
      FWorldPoints[i] := LfsPoint(Traces.Points[Slot]);
      FHeights[i] := Traces.Heights[Slot];
    end;
  FWorldPoints[Traces.Count] := LfsCarPoint(Player.Info);
  FHeights[Traces.Count] := LfsUnit(Player.Info.Z);
  DrawWorldPolyline(FWorldPoints, FHeights, 0, Traces.Count + 1, 1, TracelineColor, false);
end;

procedure TLfsRaceMap.PaintPaths;
var
  i: Integer;
begin
  for i := 0 to High(FPaths) do
    with FPaths[i] do
      if Length(Points) > 1 then DrawWorldPolyline(Points, Heights, 0, Length(Points), PenSize, Color, false);
end;

procedure TLfsRaceMap.AddPath(PLID: Byte; const Name: string; const Points: TLfsPointArray; const Heights: TLfsSingleArray;
  Color: TColor; PenSize: Single);
var
  Path: TLfsRaceMapPath;
begin
  Path.PLID := PLID;
  Path.Name := Name;
  Path.Color := Color;
  Path.PenSize := PenSize;
  Path.Points := Points;
  Path.Heights := Heights;
  SetLength(FPaths, Length(FPaths) + 1);
  FPaths[High(FPaths)] := Path;
  Invalidate;
end;

procedure TLfsRaceMap.ClearPaths;
begin
  if FPaths = nil then exit;
  FPaths := nil;
  Invalidate;
end;

// Every car on the local canvas (FLocalCanvas): CarStyle's shape, or the application's
// (OnCustomDraw), its label with it. Tilted the farthest first, so that nearer cars cover
// farther ones and their labels, the application's solids (OnPaintWorld) among them by their
// depth; untilted the tracked car last, on top of the others.
procedure TLfsRaceMap.PaintPoints;
var
  i, j: integer;
  TempPoint: TLfsRaceMapPoint;
  InFront: boolean;
begin
  if FTilt > 0 then
    SortByDepth
  else
    for i := 0 to High(FPoints) - 1 do
      if FPoints[i].State = mpsTracking then
        begin
          TempPoint := FPoints[i];
          for j := i to High(FPoints) - 1 do
            FPoints[j] := FPoints[j + 1];
          FPoints[High(FPoints)] := TempPoint;
          break;
        end;
  for i := 0 to High(FPoints) do
    begin
      InFront := FLocalCanvas.Prepare(LfsPoint(FPoints[i].X, FPoints[i].Y), FPoints[i].Z, FPoints[i].Heading, false);
      FLocalCanvas.DrawKept(FLocalCanvas.FDepth);
      if not InFront then continue;
      if FCarStyle <> csCustom then
        DrawCar(FPoints[i])
      else if Assigned(FOnCustomDraw) then
        FOnCustomDraw(Self, FLocalCanvas, FPoints[i]);
    end;
  FLocalCanvas.DrawKept(-MaxSingle);
end;

// CarStyle's shape in the state colour, or its path's, outlined in the point line colour, the speed of a moving
// car above it, after the path's name: csTearDrop a teardrop pointing where the car heads; csPoint a disc of
// PointRadius with a line from its rim to HeadingLength from its middle where the car heads.
// Tilted both are solid: a ball with a cone, a ball
procedure TLfsRaceMap.DrawCar(const MapPoint: TLfsRaceMapPoint);
var
  Origin: TLfsPoint;
  Radius: Single;
  Color: TColor;
  Text: string;
  i: Integer;

  // At the height of the ball's middle
  procedure HeadingLine;
  begin
    FLocalCanvas.Line(LfsPoint(Radius + 0.5, 0), LfsPoint(HeadingLength, 0), 1, PointLineColor, Radius);
  end;

begin
  Origin := LfsPoint(0, 0);
  Radius := PointRadius;
  Color := GetStateColor(MapPoint.State);
  if MapPoint.Speed > 0 then Text := IntToStr(MapPoint.Speed);
  for i := 0 to High(FPaths) do
    if FPaths[i].PLID = MapPoint.PLID then
      begin
        Color := FPaths[i].Color;
        Text := Trim(FPaths[i].Name + ' ' + Text);
      end;
  if FCarStyle = csTearDrop then
    FLocalCanvas.SolidDrop(Origin, Radius, LfsTearDropTip, CarOutline, Color, PointLineColor)
  else
    begin
      // The disc's outline is a pixel wide, half of it outside the radius
      if FLocalCanvas.AheadToEye <= 0 then HeadingLine;
      FLocalCanvas.SolidCircle(Origin, Radius - 0.5, 1, Color, PointLineColor);
      if FLocalCanvas.AheadToEye > 0 then HeadingLine;
    end;
  if Text <> '' then FLocalCanvas.TextAbove(Text, PointFont);
end;

// The points from the farthest from the eye to the nearest (tilted), so that nearer cars cover
// farther ones; their depths in FHeights for the sort
procedure TLfsRaceMap.SortByDepth;
var
  i, j: Integer;
  Point: TLfsRaceMapPoint;
  Depth: Single;
begin
  LfsReserve(FHeights, Length(FPoints));
  for i := 0 to High(FPoints) do
    FHeights[i] := ViewDepth(FView, WorldToFlat(FView, LfsPoint(FPoints[i].X, FPoints[i].Y)));
  for i := 1 to High(FPoints) do
    begin
      Point := FPoints[i];
      Depth := FHeights[i];
      j := i - 1;
      while (j >= 0) and (FHeights[j] < Depth) do
        begin
          FPoints[j + 1] := FPoints[j];
          FHeights[j + 1] := FHeights[j];
          Dec(j);
        end;
      FPoints[j + 1] := Point;
      FHeights[j + 1] := Depth;
    end;
end;

procedure TLfsRaceMap.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
    begin
      FIsMouseDown := True;
      FLastMousePos := Point(X, Y);
    end
  else if Button = mbRight then
    begin
      // The VCL captures the left button only: the right one's release outside the control
      // comes here too
      MouseCapture := true;
      FTurning := true;
      FTurnPos := Point(X, Y);
    end;
end;

// Windows sends WM_MOUSEMOVE again at the same position when windows change around a still
// cursor (another control redrawn with WM_SETREDRAW, a window shown, hidden or moved). The VCL
// starts the hint pause again with each, so no hint would show while windows change often
// (lists refreshed with every update): only moves of the mouse are passed on.
procedure TLfsRaceMap.WndProc(var Message: TMessage);
begin
  case Message.Msg of
    WM_MOUSEMOVE:
      begin
        if FLastMove.Known and (FLastMove.WParam = Message.WParam) and (FLastMove.LParam = Message.LParam) then
          exit;
        FLastMove.Known := true;
        FLastMove.WParam := Message.WParam;
        FLastMove.LParam := Message.LParam;
      end;
    CM_MOUSELEAVE:
      FLastMove.Known := false;
  end;
  inherited;
end;

procedure TLfsRaceMap.MouseMove(Shift: TShiftState; X, Y: Integer);
const
  PixelsPerDegree = 2;
var
  DeltaX, DeltaY: Integer;
  ObjectHint: string;
  Area: TRect;
begin
  inherited;
  // A drag whose button is up (its release went elsewhere) ends here, not when the cursor
  // comes back with no button held
  if FIsMouseDown and not (ssLeft in Shift) then EndDrag(mbLeft);
  if FTurning and not (ssRight in Shift) then EndDrag(mbRight);
  if FTurning then
    begin
      // Right: the map turns clockwise; up: toward the horizon. It starts after a degree, so
      // that a right click may move a little.
      DeltaX := X - FTurnPos.X;
      DeltaY := FTurnPos.Y - Y;
      if FIsPanning or (Abs(DeltaX) >= PixelsPerDegree) or (Abs(DeltaY) >= PixelsPerDegree) then
        begin
          StartDrag;
          FTurnPos := Point(X, Y);
          if DeltaX <> 0 then TurnTo(FRotationAngle - DeltaX / PixelsPerDegree);
          if DeltaY <> 0 then TiltTo(FTilt + DeltaY / PixelsPerDegree);
        end;
    end;
  if FIsMouseDown then
    begin
      DeltaX := X - FLastMousePos.X;
      DeltaY := Y - FLastMousePos.Y;
      if FZoomEnabled and (Length(FPoints) > 0) and ((DeltaX <> 0) or (DeltaY <> 0)) then
        begin
          FPanOffset.X := FPanOffset.X + DeltaX;
          FPanOffset.Y := FPanOffset.Y + DeltaY;
          FDraggedAway := true;
          FLastMousePos := Point(X, Y);
          Screen.Cursor := crSizeAll;
          StartDrag;
          if (FMapCanvas = nil) or FMapCanvas.CanInvalidate then Invalidate;
        end;
    end;
  SetHandCursor(not FIsPanning and ((((rmaViewOnClick in FMouseActions) or Assigned(FOnPointClick))
    and Assigned(PointFromScreenPoint(LfsPoint(X, Y)))) or ObjectAt(X, Y, ObjectHint, Area)));
end;

// A pan or a turn under way: no click at its end, no hints during it, no automatic fit
procedure TLfsRaceMap.StartDrag;
begin
  if not FIsPanning and OwnHints then
    Application.CancelHint;
  FIsPanning := true;
  FAutoFitDisabled := true;
end;

// The pan (left) or the turn (right) of Button ends: the pan's cursor and IsPanning go, and the
// mouse is free once no button drags
procedure TLfsRaceMap.EndDrag(Button: TMouseButton);
begin
  if Button = mbLeft then
    FIsMouseDown := false
  else
    FTurning := false;
  if FIsPanning then
    begin
      Screen.Cursor := crDefault;
      FIsPanning := false;
      Invalidate; // the last pan step may have been throttled
    end;
  if MouseCapture and not FIsMouseDown and not FTurning then
    MouseCapture := false;
end;

// OnMouseUp (inherited) still sees IsPanning of a pan that ends here; the map's own actions
// are for clicks only
procedure TLfsRaceMap.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Panned: boolean;
  MapPoint: PLfsRaceMapPoint;
  PLID: Byte;
begin
  Panned := FIsPanning;
  inherited;
  if (Button = mbLeft) or ((Button = mbRight) and FTurning) then
    EndDrag(Button);
  if Panned then exit;
  if Button = mbLeft then
    begin
      MapPoint := PointFromScreenPoint(LfsPoint(X, Y));
      if MapPoint = nil then exit;
      PLID := MapPoint.PLID; // OnPointClick may change the points
      if Assigned(FOnPointClick) then FOnPointClick(Self, MapPoint);
      if (rmaViewOnClick in FMouseActions) and Assigned(FRace) and Assigned(FRace.Game) and FRace.Game.Active then
        FRace.Game.Commands.ViewCar(PLID);
    end;
end;

// The angle straightens to the nearest quarter turn first (zoom and pan kept), so OnDblClick
// and the fit see it
procedure TLfsRaceMap.DblClick;
begin
  TurnTo(FRotation);
  SetTilt(0);
  inherited;
  if rmaFitOnDblClick in FMouseActions then FitToWindow;
end;

// WM_CONTEXTMENU comes while the right button's release is handled, before MouseUp ends the
// drag: a drag that turned or tilted the map is still IsPanning, and ends without the menu
procedure TLfsRaceMap.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
begin
  if FIsPanning then
    Handled := true
  else
    inherited;
end;

procedure TLfsRaceMap.SetMouseActions(const Value: TLfsRaceMapMouseActions);
begin
  FMouseActions := Value;
  if rmaCarHint in Value then ShowHint := true;
end;

// The hand over a car that a click does something with or an object, the cursor before it elsewhere
procedure TLfsRaceMap.SetHandCursor(Value: boolean);
begin
  if Value = FHandCursor then exit;
  FHandCursor := Value;
  if Value then
    begin
      FCursorBefore := Cursor;
      Cursor := crHandPoint;
    end
  else
    Cursor := FCursorBefore;
end;

function TLfsRaceMap.CarHint(const MapPoint: TLfsRaceMapPoint): string;
var
  Player: PLfsDriver;
begin
  Result := '[' + IntToStr(MapPoint.PLID) + ']';
  if Assigned(FRace) then
    begin
      Player := FRace.Player(MapPoint.PLID);
      if Assigned(Player) then
        Result := Result + ' ' + LfsColorless(LfsStr(Player.PName));
    end;
end;

// The application's object at X, Y of the control (OnObjectAt), its hint and area
function TLfsRaceMap.ObjectAt(X, Y: Integer; out Hint: string; out Area: TRect): boolean;
begin
  Result := false;
  Hint := '';
  Area := Rect(X, Y, X + 1, Y + 1);
  if Assigned(FOnObjectAt) then
    FOnObjectAt(Self, LfsPoint(X, Y), Result, Hint, Area);
end;

// The map gives hints of its own: of the cars (rmaCarHint) or of the objects (OnObjectAt)
function TLfsRaceMap.OwnHints: boolean;
begin
  Result := (rmaCarHint in FMouseActions) or Assigned(FOnObjectAt);
end;

// The hint of the car (rmaCarHint) or else the object under the cursor, for as long as the
// cursor stays on it. Elsewhere the control's own hint; without one, the next mouse move looks
// again.
procedure TLfsRaceMap.CMHintShow(var Message: TCMHintShow);
var
  MapPoint: PLfsRaceMapPoint;
  ObjectHint: string;
  P: TLfsPoint;
  Area: TRect;
begin
  inherited;
  if not OwnHints then exit;
  if FIsPanning then
    begin
      Message.Result := 1; // no hint
      exit;
    end;
  with Message.HintInfo^ do
    begin
      MapPoint := nil;
      if rmaCarHint in FMouseActions then
        MapPoint := PointFromScreenPoint(LfsPoint(CursorPos.X, CursorPos.Y));
      if Assigned(MapPoint) then
        begin
          HintStr := CarHint(MapPoint^);
          if PointScreen(MakeView(FZoom, FPanOffset), MapPoint^, P) then
            CursorRect := AreaAround(P, PointHitRadius);
        end
      else if ObjectAt(CursorPos.X, CursorPos.Y, ObjectHint, Area) and (ObjectHint <> '') then
        begin
          HintStr := ObjectHint;
          CursorRect := Area;
        end
      else if HintStr = '' then
        CursorRect := Rect(CursorPos.X, CursorPos.Y, CursorPos.X + 1, CursorPos.Y + 1);
    end;
end;

// A world that holds nothing yet: the first position it extends to makes it
procedure TLfsRaceMap.ClearWorld;
begin
  FWorld := LfsRect(0, 0, 0, 0);
  FWorldEmpty := true;
  FHeightsEmpty := true;
  FTrackHeights := false;
end;

procedure TLfsRaceMap.ExtendHeights(Z: Single);
begin
  if FHeightsEmpty then
    begin
      FLowZ := Z;
      FHighZ := Z;
      FHeightsEmpty := false;
    end
  else if Z < FLowZ then
    FLowZ := Z
  else if Z > FHighZ then
    FHighZ := Z;
end;

// The heights of the track: its path's nodes, or the learned roads' points that have one; once
// a track load (TLfsRace.TrackLoads) while the heights are kept (ClearWorld starts them again).
// Roads learned later get their heights from cars, which extend the heights themselves.
procedure TLfsRaceMap.ExtendHeightsToTrack;
var
  Path: TLfsTrackPath;
  Roads: TLfsTrackRoads;
  Line: TLfsTrackLine;
  i, j: Integer;
  Z: Single;
begin
  if FTrackHeights and (FHeightsLoads = FRace.TrackLoads) then exit;
  FTrackHeights := true;
  FHeightsLoads := FRace.TrackLoads;
  Path := FRace.TrackPath;
  for i := 0 to Path.Count - 1 do
    ExtendHeights(Path.Nodes[i].Z);
  if Path.Count > 0 then exit;
  Roads := FRace.TrackRoads;
  for i := 0 to Roads.LineCount - 1 do
    begin
      Line := Roads.Lines[i];
      for j := 0 to Line.Count - 1 do
        if Roads.Height(Line, j, Z) then ExtendHeights(Z);
    end;
end;

// The height in the middle of the world's (0 without any): the plane the view tilts about
function TLfsRaceMap.PivotZ: Single;
begin
  if FHeightsEmpty then
    Result := 0
  else
    Result := (FLowZ + FHighZ) / 2;
end;

// The world extends to hold X, Y with Padding around; an empty world starts there, without the
// zoom limits (fitted after the points). The pan is from the world's middle: a view that was zoomed or panned keeps its
// place as that moves
procedure TLfsRaceMap.ExtendWorld(X, Y, Padding: single);
var
  Was: TLfsRect;
  Keep: boolean;
  Right, Up: Single; // metres the middle moved
  View: TLfsRaceMapView;
begin
  Was := FWorld;
  Keep := FAutoFitDisabled and not FWorldEmpty;
  if not LfsExtendRect(FWorld, X, Y, FWorldEmpty, Padding) then exit;
  UpdateMinMaxZoom;
  if not Keep then exit;
  Right := (FWorld.Left + FWorld.Right - Was.Left - Was.Right) / 2;
  Up := (FWorld.Top + FWorld.Bottom - Was.Top - Was.Bottom) / 2;
  View := MakeView(FZoom, FPanOffset);
  FPanOffset := LfsPoint(FPanOffset.X + View.AX * Right + View.BX * Up, FPanOffset.Y + View.AY * Right + View.BY * Up);
end;

// The world extends to hold the track grown about its centre by TrackPadding (in the middle, its
// proportions kept); an empty world starts from it
procedure TLfsRaceMap.ExtendWorldToTrack(const Track: TLfsRect);
var
  Padded: TLfsRect;
begin
  Padded := LfsGrowRect(Track, FTrackPadding / 100);
  ExtendWorld(Padded.Left, Padded.Top, 0);
  ExtendWorld(Padded.Right, Padded.Bottom, 0);
end;

procedure TLfsRaceMap.ExtendWorldTo(const P: TLfsPoint);
begin
  ExtendWorld(P.X, P.Y, FExtendPadding);
end;

// Everything the world holds: the track (WithTrack), the cars and the application's positions
// (OnBuildWorld). The track first: an empty world starts from it.
procedure TLfsRaceMap.BuildWorld(WithTrack: boolean);
var
  Track: TLfsRect;
  i: Integer;
begin
  if WithTrack and Assigned(FRace) and FRace.TrackBounds(Track) then
    begin
      ExtendWorldToTrack(Track);
      ExtendHeightsToTrack;
    end;
  for i := 0 to High(FPoints) do
    begin
      ExtendWorldTo(LfsPoint(FPoints[i].X, FPoints[i].Y));
      ExtendHeights(FPoints[i].Z);
    end;
  if Assigned(FOnBuildWorld) then
    FOnBuildWorld(Self);
end;

procedure TLfsRaceMap.AddPoint(PLID: Byte; X, Y: single; Heading: Longint; Speed: Word; State: TLfsRaceMapPointState; Z: single);
var
  Point: PLfsRaceMapPoint;
begin
  SetLength(FPoints, Length(FPoints) + 1);
  Point := @FPoints[High(FPoints)];
  Point.PLID := PLID;
  Point.X := X;
  Point.Y := Y;
  Point.Z := Z;
  ExtendHeights(Z);
  Point.Heading := Heading;
  Point.State := State;
  Point.Speed := Speed;
  Point.Data := nil;
  ExtendWorldTo(LfsPoint(X, Y));
  // Inside BeginUpdate/EndUpdate the map is fitted once, at EndUpdate
  if FUpdateCount > 0 then
    FFitPending := true
  else
    FitToWindow(true);
  ScheduleLiveCanvas;
end;

function TLfsRaceMap.PointFromScreenPoint(Point: TLfsPoint): PLfsRaceMapPoint;
var
  i: integer;
  View: TLfsRaceMapView;
  P: TLfsPoint;
begin
  View := MakeView(FZoom, FPanOffset);
  for i := 0 to High(FPoints) do
    if PointScreen(View, FPoints[i], P) and (LfsDistance(P, Point) <= PointHitRadius) then
      begin
        result := @FPoints[i];
        exit;
      end;
  result := nil;
end;

// Pixels from the position of a car within which the mouse is on it
function TLfsRaceMap.PointHitRadius: Single;
begin
  Result := FPointRadius + 1;
end;

function TLfsRaceMap.ScreenArea(const World: TLfsPoint; Radius: Single): TRect;
begin
  Result := ScreenArea(World, PivotZ, Radius);
end;

function TLfsRaceMap.ScreenArea(const World: TLfsPoint; Z: Single; Radius: Single): TRect;
begin
  Result := AreaAround(TranslatePoint3D(World, Z), Radius);
end;

function TLfsRaceMap.LocalCanvas(const World: TLfsPoint; Z: Single; Heading: Word; OnGround: boolean): TLfsRaceMapLocalCanvas;
begin
  FLocalCanvas.Prepare(World, Z, Heading, OnGround);
  Result := FLocalCanvas;
end;

// The pixels of the control within Radius of a point of it
function TLfsRaceMap.AreaAround(const P: TLfsPoint; Radius: Single): TRect;
var
  C: TPoint;
  R: Integer;
begin
  C := LfsPointToPoint(P);
  R := Ceil(Radius);
  Result := Rect(C.X - R, C.Y - R, C.X + R + 1, C.Y + R + 1);
end;

// Where a car is on the control (P) in View: the middle of its solid, PointRadius above
// the map at its height (untilted the place itself). False for a car not drawn (Prepare)
function TLfsRaceMap.PointScreen(const View: TLfsRaceMapView; const MapPoint: TLfsRaceMapPoint; var P: TLfsPoint): boolean;
var
  Flat: TLfsPoint;
  Scale: Single;
begin
  Flat := WorldToFlat(View, LfsPoint(MapPoint.X, MapPoint.Y));
  Result := FlatToView(View, Flat, LiftOf(View, MapPoint.Z) + FPointRadius * MarkerSize(View, Flat), P, Scale);
end;

function TLfsRaceMap.ScreenDistance(const World, Point: TLfsPoint): Single;
begin
  Result := ScreenDistance(World, PivotZ, Point);
end;

function TLfsRaceMap.ScreenDistance(const World: TLfsPoint; Z: Single; const Point: TLfsPoint): Single;
begin
  Result := LfsDistance(Point, TranslatePoint3D(World, Z));
end;

procedure TLfsRaceMap.ResetBounds(ResetZoom: boolean; Repaint: boolean);
begin
  ClearWorld;
  FFitPending := false;
  if ResetZoom then
    begin
      FAutoFitDisabled := false;
      ResetPan;
      FRotationAngle := FRotation;
      FZoom := 0;
    end;
  if Repaint then Invalidate;
end;

procedure TLfsRaceMap.Clear(ResetBounds: boolean; Repaint: boolean);
begin
  SetLength(FPoints, 0);
  if (ResetBounds) then Self.ResetBounds(true);
  if (Repaint) then Invalidate;
end;

procedure TLfsRaceMap.Rotate(Reset: boolean);
begin
  if (Length(FPoints) = 0) then exit;
  if Reset then
    SetRotationAngle(FRotation)
  else
    SetRotationAngle(RotationAngle + FRotateStep);
end;

function TLfsRaceMap.TranslatePoint(Point: TLfsPoint; WorldToScreen: boolean = true): TLfsPoint;
begin
  if WorldToScreen then
    Result := TranslatePoint3D(Point, PivotZ)
  else
    Result := ViewToWorld(MakeView(FZoom, FPanOffset), Point);
end;

function TLfsRaceMap.TranslatePoint3D(const Point: TLfsPoint; Z: Single): TLfsPoint;
var
  Scale: Single;
begin
  ViewPoint(MakeView(FZoom, FPanOffset), Point, Z, Result, Scale);
end;

// The view of the map now (turned by RotationAngle), at Zoom panned by Pan: the turn about the
// world's centre, the zoom and the pan as one affine map; the eye as far before the control's
// middle as the control is wide or high (a lens of about 50 degrees)
function TLfsRaceMap.MakeView(Zoom: Single; const Pan: TLfsPoint): TLfsRaceMapView;
var
  CenterX, CenterY: Single;
  Turn: TLfsSinCos;
begin
  CenterX := (FWorld.Left + FWorld.Right) / 2;
  CenterY := (FWorld.Top + FWorld.Bottom) / 2;
  Turn := SinCosOf(FRotationAngle);
  Result.AX := Zoom * Turn.cos;
  Result.BX := Zoom * Turn.sin;
  Result.AY := Zoom * Turn.sin;
  Result.BY := -Zoom * Turn.cos;
  Result.MidX := ClientWidth / 2;
  Result.MidY := ClientHeight / 2;
  Result.CX := Result.MidX + Pan.X - Result.AX * CenterX - Result.BX * CenterY;
  Result.CY := Result.MidY + Pan.Y - Result.AY * CenterX - Result.BY * CenterY;
  Result.Focal := Max(1, Max(ClientWidth, ClientHeight));
  Result.Near := Result.Focal / 10;
  Result.PivotZ := PivotZ;
  Result.Lift := Zoom * FHeightScale / 100;
  Result.TiltSin := FTiltSin;
  Result.TiltCos := FTiltCos;
  Result.ShiftX := FShift.X;
  Result.ShiftY := FShift.Y;
end;

// The zoom that fits the world in the control: its turned corners flat within the margins.
// Tilted the largest zoom whose shape in perspective (lopsided when tilted and turned) fits within
// them once centred (Fit), every corner before the eye: from the flat fit doubled while it
// fits, then halved between the two (the shape only grows with the zoom)
function TLfsRaceMap.GetFitZoom: single;
var
  View: TLfsRaceMapView;
  Corners: array[0..3] of TLfsPoint;
  Box: TLfsRect;
  Step: Integer;
  Fitting, Over, Middle: Single;

  function Fits(Zoom: Single): boolean;
  var
    Shape: TLfsRect;
  begin
    Result := ShapeBox(Zoom, Shape)
      and (Shape.Right - Shape.Left <= ClientWidth - FBoundsMargin * 2)
      and (Shape.Bottom - Shape.Top <= ClientHeight - FBoundsMargin * 2);
  end;

begin
  // Untilted and unshifted: the flat map
  View := MakeView(1, LfsPoint(0, 0));
  View.TiltSin := 0;
  View.TiltCos := 1;
  View.ShiftX := 0;
  View.ShiftY := 0;
  WorldCorners(View, Corners);
  Box := PointsBox(Corners);
  result := Min(
    (ClientWidth - FBoundsMargin * 2) / Max(Box.Right - Box.Left, 1),
    (ClientHeight - FBoundsMargin * 2) / Max(Box.Bottom - Box.Top, 1));
  if (FTilt = 0) or (result <= 0) then exit;
  Fitting := 0;
  Over := result;
  for Step := 1 to 20 do
    if Fits(Over) then
      begin
        Fitting := Over;
        Over := Over * 2;
      end
    else
      break;
  for Step := 1 to 30 do
    begin
      Middle := (Fitting + Over) / 2;
      if Fits(Middle) then Fitting := Middle else Over := Middle;
    end;
  if Fitting > 0 then result := Fitting else result := Over;
end;

procedure TLfsRaceMap.UpdateMinMaxZoom;
begin
  FMinZoom := GetFitZoom;
  FMaxZoom := FScaleLineSize / 2.5;
end;

// CheckAutoFit: the automatic fit, unless the view was zoomed or panned; otherwise asked for
procedure TLfsRaceMap.FitToWindow(CheckAutoFit: boolean);
begin
  if CheckAutoFit and FAutoFitDisabled then exit;
  Fit;
end;

// Tilted the shape in perspective moves to the middle of the control
procedure TLfsRaceMap.Fit;
var
  Box: TLfsRect;
begin
  FAutoFitDisabled := false;
  FDraggedAway := false;
  FAtPlace := false;
  SetZoom(GetFitZoom);
  ResetPan;
  if (FTilt > 0) and ShapeBox(FZoom, Box) then
    FShift := LfsPoint(ClientWidth / 2 - (Box.Left + Box.Right) / 2, ClientHeight / 2 - (Box.Top + Box.Bottom) / 2);
  Invalidate; // the pan may have changed even if the zoom did not
end;

// By its corners as the map is turned; tilted it is nearly in the middle
procedure TLfsRaceMap.FitTo(const Area: TLfsRect);
var
  View: TLfsRaceMapView;
  Corners: array[0..3] of TLfsPoint;
  Box: TLfsRect;
begin
  FAutoFitDisabled := true;
  FAtPlace := true;
  FShift := LfsPoint(0, 0);
  View := MakeView(1, LfsPoint(0, 0));
  Corners[0] := WorldToFlat(View, Area.TopLeft);
  Corners[1] := WorldToFlat(View, LfsPoint(Area.Right, Area.Top));
  Corners[2] := WorldToFlat(View, Area.BottomRight);
  Corners[3] := WorldToFlat(View, LfsPoint(Area.Left, Area.Bottom));
  Box := PointsBox(Corners);
  SetZoom(Min(ClientWidth / Max(Box.Right - Box.Left, 1), ClientHeight / Max(Box.Bottom - Box.Top, 1)));
  FPanOffset.X := (View.MidX - (Box.Left + Box.Right) / 2) * FZoom;
  FPanOffset.Y := (View.MidY - (Box.Top + Box.Bottom) / 2) * FZoom;
  Invalidate;
end;

function TLfsRaceMap.CanFitToWindow: boolean;
begin
  result := not ((FZoom = GetClampedZoom(GetFitZoom)) and (FPanOffset.X = 0) and (FPanOffset.Y = 0));
end;

procedure TLfsRaceMap.ResetPan;
begin
  FPanOffset := LfsPoint(0, 0);
  FShift := LfsPoint(0, 0);
end;

// The zoom about the cursor: the flat map's point under it (Flat = Mid + Pan + Zoom * the turned
// world from its centre) stays, at any angle
procedure TLfsRaceMap.WMMouseWheel(var Message: TWMMouseWheel);
var
  CursorPoint, Flat: TLfsPoint;
  View: TLfsRaceMapView;
  OldZoom, Ratio: Single;
begin
  CursorPoint := LfsPoint(ScreenToClient(SmallPointToPoint(Message.Pos)));
  if FZoomEnabled and (FZoom > 0) and PtInRect(LfsRectToRect(GetBoundingRect), LfsPointToPoint(CursorPoint)) then
    begin
      FAutoFitDisabled := true;
      View := MakeView(FZoom, FPanOffset);
      Flat := ViewToFlat(View, CursorPoint);
      OldZoom := FZoom;
      if Message.WheelDelta > 0 then
        SetZoom(FZoom * FZoomUnit)
      else
        SetZoom(FZoom / FZoomUnit);
      Ratio := FZoom / OldZoom;
      FPanOffset.X := Round(Flat.X - View.MidX - Ratio * (Flat.X - View.MidX - FPanOffset.X));
      FPanOffset.Y := Round(Flat.Y - View.MidY - Ratio * (Flat.Y - View.MidY - FPanOffset.Y));
      Invalidate;
      Message.Result := 1;
    end
  else
    inherited;
end;

procedure TLfsRaceMap.Invalidate;
begin
  if not FCarsOnly then DropGround;
  if FUpdateCount = 0 then inherited Invalidate;
end;

procedure TLfsRaceMap.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TLfsRaceMap.EndUpdate(Repaint: boolean);
begin
  if FUpdateCount > 0 then Dec(FUpdateCount);
  if FUpdateCount > 0 then exit;
  if FFitPending then
    begin
      FFitPending := false;
      FitToWindow(true);
    end;
  if Repaint then Invalidate;
end;

procedure TLfsRaceMap.Assign(Map: TLfsRaceMap);
begin
  Clear(true);
  FWorld := Map.World;
  FWorldEmpty := Map.FWorldEmpty;
  FLowZ := Map.FLowZ;
  FHighZ := Map.FHighZ;
  FHeightsEmpty := Map.FHeightsEmpty;
  FPoints := Copy(Map.Points); // own copy: painting reorders the points
  FPanOffset := Map.FPanOffset;
  FShift := Map.FShift;
  SetZoom(Map.Zoom);
  Invalidate;
  ScheduleLiveCanvas;
end;

procedure TLfsRaceMap.Resize;
begin
  inherited;
  FitToWindow;
  if Assigned(FLiveCanvas) then FLiveCanvas.Resize;
  if Assigned(FPlainCanvas) then FPlainCanvas.Resize;
end;

procedure TLfsRaceMap.CreateRandomPoints(count: byte);
var
  i, z: integer;
  state: TLfsRaceMapPointState;
begin
  Clear(true);
  z := 100 * (Random(50) + 1);
  BeginUpdate;
  try
    for i := 1 to count do
      begin
        state := TLfsRaceMapPointState(iif(i = 1, Byte(mpsTracking), Random(2)));
        AddPoint(i, Random(z * (random(2) + 1)) * (2 * Random(2) - 1), Random(z * (random(2) + 1)) * (2 * Random(2) - 1), Random(360), iif(state = mpsStationary, 0, Random(300)), state);
      end;
  finally
    EndUpdate;
  end;
end;

function TLfsRaceMap.GetHeadingLength: single;
begin
  result := FPointRadius * LfsHeadingTip;
end;

function TLfsRaceMap.GetStateColor(const State: TLfsRaceMapPointState): TColor;
begin
  result := clNone;
  case State of
    mpsTracking: result := PointColorTracking;
    mpsMoving: result := PointColorMoving;
    mpsStationary: result := PointColorStationary;
  end;
end;

// Whole metres covered by ScaleLineSize pixels, and their width in pixels
procedure TLfsRaceMap.CalculateScale(var ScaleWidth, ScaleUnit: Single);
begin
  if FZoom > 0 then
    ScaleUnit := Max(1, Trunc(FScaleLineSize / FZoom))
  else
    ScaleUnit := 0;
  ScaleWidth := ScaleUnit * FZoom;
end;

// The canvas of a paint: CanvasType's. A canvas that draws on the window itself (OpenGL,
// Direct2D) is made by ScheduleLiveCanvas once the map has points (AddPoint, Assign), never in a designer;
// until then GDI+ paints (the caption) in the paint's DC, so the window gets no pixel
// format or render target before it shows a race. Once made, that canvas paints everything, the
// caption too: painting in the DC between its frames would leave its next frame black on the screen.
// The other canvases are made at their first paint.
function TLfsRaceMap.PaintCanvas: TLfsCanvas;
begin
  if FMapCanvasClass.DrawsOnWindow and (FLiveCanvas = nil) then
    begin
      if FPlainCanvas = nil then
        FPlainCanvas := TLfsGdiPlusCanvas.Create(self);
      Result := FPlainCanvas;
      exit;
    end;
  if FLiveCanvas = nil then
    MakeLiveCanvas;
  Result := FLiveCanvas;
end;

// Both go with the window: the OpenGL context and the Direct2D render target belong to it
procedure TLfsRaceMap.DestroyCanvas;
begin
  FMapCanvas := nil;
  DropGround;
  FreeAndNil(FLiveCanvas);
  FreeAndNil(FPlainCanvas);
end;

procedure TLfsRaceMap.SetCarStyle(const Value: TLfsRaceMapCarStyle);
begin
  if Value <> FCarStyle then
    begin
      FCarStyle := Value;
      Invalidate;
    end;
end;

procedure TLfsRaceMap.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FRace) then
    FRace := nil;
end;

initialization
  // In the process code page, at run time: the compiler would fold a constant conversion
  // with its own code page
  DegreeSign := LfsFromWide(WideChar($00B0));
end.
