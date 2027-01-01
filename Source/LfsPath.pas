{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsPath;

{$INCLUDE .\LfsDefines.inc}

// Outlines of lines and curves for a canvas to fill or to draw (TLfsD2DCanvas): made of points, boxes, circles and
// arcs, or read from the path data of an SVG file ('M0 0L10 0Z'). Y runs down the screen, angles clockwise. And the
// transforms that move, turn and size what is drawn.

interface

uses
  SysUtils, Math, LfsTypes;

type
  ELfsPath = class(Exception);

  // X * M11 + Y * M21 + DX across, X * M12 + Y * M22 + DY down: the memory of a D2D1_MATRIX_3X2_F
  TLfsTransform = packed record
    M11, M12, M21, M22, DX, DY: Single;
  end;

  TLfsPathStep = (psMove, psLine, psCurve, psClose);

  // Steps of one kind behind each other: Count points of moves or lines, or curves of three points each (cubic Bezier
  // curves: two control points and the end)
  TLfsPathRun = record
    Step: TLfsPathStep;
    Count: Integer;
  end;

  TLfsPath = class
  private
    FRuns: array of TLfsPathRun;
    FRunCount, FPointCount: Integer;
    FPoints: TLfsPointArray;
    FStart: TLfsPoint; // of the outline drawn now
    FOpen: boolean; // there is one, not closed
    function GetRun(Index: Integer): TLfsPathRun;
    procedure Put(Step: TLfsPathStep; First: Pointer; Count: Integer);
    procedure NeedStart;
    procedure Turn(const Middle: TLfsPoint; RadiusX, RadiusY, Tilt, From, Sweep: Double);
    procedure ArcTo(const From, Upto: TLfsPoint; RadiusX, RadiusY, Tilt: Double; Large, Clockwise: boolean);
  public
    procedure Clear;
    procedure MoveTo(const P: TLfsPoint);
    procedure LineTo(const P: TLfsPoint);
    procedure CurveTo(const Control1, Control2, P: TLfsPoint);
    procedure Close;
    // Points[0..Count-1], Smooth: a curve through them (Catmull-Rom)
    procedure AddLines(const Points: array of TLfsPoint; Count: Integer; Smooth, Closed: boolean);
    // Part of a circle, degrees clockwise from the top
    procedure AddArc(const Middle: TLfsPoint; Radius, From, Upto: Double);
    procedure AddCircle(const Middle: TLfsPoint; Radius: Double);
    // Corner: the radius of its corners, 0 for sharp ones
    procedure AddBox(X, Y, Width, Height, Corner: Double);
    // The path data of SVG, all its commands; an exception for what is none
    procedure AddSvg(const Data: string);
    procedure Transform(const T: TLfsTransform);
    // A rectangle around its points, those of the curves' controls too; false without any
    function Bounds(out Rect: TLfsRect): boolean;
    property RunCount: Integer read FRunCount;
    property Runs[Index: Integer]: TLfsPathRun read GetRun;
    // The points of all runs, one after the other
    property Points: TLfsPointArray read FPoints;
    property PointCount: Integer read FPointCount;
  end;

const
  LfsNoTransform: TLfsTransform = (M11: 1; M12: 0; M21: 0; M22: 1; DX: 0; DY: 0);

// Sized about 0, 0, then turned about it (degrees clockwise), then moved by X, Y
function LfsTransform(X, Y: Double; Rotate: Double = 0; Scale: Double = 1): TLfsTransform;
// First, then Next
function LfsTransforms(const First, Next: TLfsTransform): TLfsTransform;
function LfsTransformed(const P: TLfsPoint; const T: TLfsTransform): TLfsPoint; overload;
// The rectangle around the transformed one
function LfsTransformed(const Rect: TLfsRect; const T: TLfsTransform): TLfsRect; overload;
// The rectangle around both
function LfsUnitedRect(const A, B: TLfsRect): TLfsRect;

// The control points of the curve from P1 to P2 of a line through P0, P1, P2 and P3 (Catmull-Rom as a Bezier curve)
procedure LfsSplineControls(const P0, P1, P2, P3: TLfsPoint; out C1, C2: TLfsPoint);

implementation

function LfsTransform(X, Y, Rotate, Scale: Double): TLfsTransform;
var
  S, C: Extended;
begin
  SinCos(DegToRad(Rotate), S, C);
  Result.M11 := Scale * C;
  Result.M12 := Scale * S;
  Result.M21 := -Scale * S;
  Result.M22 := Scale * C;
  Result.DX := X;
  Result.DY := Y;
end;

function LfsTransforms(const First, Next: TLfsTransform): TLfsTransform;
begin
  Result.M11 := First.M11 * Next.M11 + First.M12 * Next.M21;
  Result.M12 := First.M11 * Next.M12 + First.M12 * Next.M22;
  Result.M21 := First.M21 * Next.M11 + First.M22 * Next.M21;
  Result.M22 := First.M21 * Next.M12 + First.M22 * Next.M22;
  Result.DX := First.DX * Next.M11 + First.DY * Next.M21 + Next.DX;
  Result.DY := First.DX * Next.M12 + First.DY * Next.M22 + Next.DY;
end;

function LfsTransformed(const P: TLfsPoint; const T: TLfsTransform): TLfsPoint;
begin
  Result := LfsPoint(P.X * T.M11 + P.Y * T.M21 + T.DX, P.X * T.M12 + P.Y * T.M22 + T.DY);
end;

function LfsUnitedRect(const A, B: TLfsRect): TLfsRect;
begin
  Result := LfsRect(Min(A.Left, B.Left), Min(A.Top, B.Top), Max(A.Right, B.Right), Max(A.Bottom, B.Bottom));
end;

function LfsTransformed(const Rect: TLfsRect; const T: TLfsTransform): TLfsRect;
var
  Corners: array[0..3] of TLfsPoint;
  i: Integer;
begin
  Corners[0] := Rect.TopLeft;
  Corners[1] := LfsPoint(Rect.Right, Rect.Top);
  Corners[2] := Rect.BottomRight;
  Corners[3] := LfsPoint(Rect.Left, Rect.Bottom);
  for i := 0 to High(Corners) do
    begin
      Corners[i] := LfsTransformed(Corners[i], T);
      if i = 0 then Result.TopLeft := Corners[0];
      if i = 0 then Result.BottomRight := Corners[0];
      Result := LfsUnitedRect(Result, LfsRect(Corners[i].X, Corners[i].Y, Corners[i].X, Corners[i].Y));
    end;
end;

procedure LfsSplineControls(const P0, P1, P2, P3: TLfsPoint; out C1, C2: TLfsPoint);
begin
  C1 := LfsPoint(P1.X + (P2.X - P0.X) / 6, P1.Y + (P2.Y - P0.Y) / 6);
  C2 := LfsPoint(P2.X - (P3.X - P1.X) / 6, P2.Y - (P3.Y - P1.Y) / 6);
end;

{ TLfsPath }

procedure TLfsPath.Clear;
begin
  FRunCount := 0;
  FPointCount := 0;
  FOpen := false;
end;

function TLfsPath.GetRun(Index: Integer): TLfsPathRun;
begin
  Result := FRuns[Index];
end;

// A step with its Count points from First on, one more of the last run when that is of its kind
procedure TLfsPath.Put(Step: TLfsPathStep; First: Pointer; Count: Integer);
begin
  if Count > 0 then
    begin
      if FPointCount + Count > Length(FPoints) then SetLength(FPoints, 2 * FPointCount + Count);
      Move(First^, FPoints[FPointCount], Count * SizeOf(TLfsPoint));
      Inc(FPointCount, Count);
    end;
  if Step = psCurve then Count := Count div 3;
  if (FRunCount > 0) and (FRuns[FRunCount - 1].Step = Step) and (Step in [psLine, psCurve]) then
    Inc(FRuns[FRunCount - 1].Count, Count)
  else
    begin
      if FRunCount = Length(FRuns) then SetLength(FRuns, 2 * FRunCount + 4);
      FRuns[FRunCount].Step := Step;
      FRuns[FRunCount].Count := Count;
      Inc(FRunCount);
    end;
end;

// What goes on behind a closed outline begins where that one did
procedure TLfsPath.NeedStart;
begin
  if not FOpen then MoveTo(FStart);
end;

procedure TLfsPath.MoveTo(const P: TLfsPoint);
begin
  FStart := P;
  FOpen := true;
  Put(psMove, @P, 1);
end;

procedure TLfsPath.LineTo(const P: TLfsPoint);
begin
  NeedStart;
  Put(psLine, @P, 1);
end;

procedure TLfsPath.CurveTo(const Control1, Control2, P: TLfsPoint);
var
  Curve: array[0..2] of TLfsPoint;
begin
  NeedStart;
  Curve[0] := Control1;
  Curve[1] := Control2;
  Curve[2] := P;
  Put(psCurve, @Curve, Length(Curve));
end;

procedure TLfsPath.Close;
begin
  if FOpen then Put(psClose, nil, 0);
  FOpen := false;
end;

procedure TLfsPath.AddLines(const Points: array of TLfsPoint; Count: Integer; Smooth, Closed: boolean);
var
  i: Integer;
  C1, C2: TLfsPoint;
begin
  if Count < 2 then exit;
  MoveTo(Points[0]);
  if Smooth and (Count > 2) then
    for i := 0 to Count - 2 do
      begin
        LfsSplineControls(Points[Max(i - 1, 0)], Points[i], Points[i + 1], Points[Min(i + 2, Count - 1)], C1, C2);
        CurveTo(C1, C2, Points[i + 1]);
      end
  else
    Put(psLine, @Points[1], Count - 1);
  if Closed then Close;
end;

// Along an ellipse from the angle From by Sweep, both radians clockwise from its right end, the ellipse turned by Tilt;
// it goes on from its beginning. A curve for a quarter at most
procedure TLfsPath.Turn(const Middle: TLfsPoint; RadiusX, RadiusY, Tilt, From, Sweep: Double);
var
  i, Pieces: Integer;
  Step, Reach: Double;
  SinTilt, CosTilt: Extended;
  Last, Next, LastWay, NextWay: TLfsPoint;

  function Tilted(X, Y: Double): TLfsPoint;
  begin
    Result := LfsPoint(X * CosTilt - Y * SinTilt, X * SinTilt + Y * CosTilt);
  end;

  // The place at an angle, and the way the ellipse goes there
  procedure At(Angle: Double; out Place, Way: TLfsPoint);
  var
    S, C: Extended;
  begin
    SinCos(Angle, S, C);
    Place := Tilted(RadiusX * C, RadiusY * S);
    Place.X := Place.X + Middle.X;
    Place.Y := Place.Y + Middle.Y;
    Way := Tilted(-RadiusX * S, RadiusY * C);
  end;

begin
  SinCos(Tilt, SinTilt, CosTilt);
  Pieces := Max(1, Ceil(Abs(Sweep) / (Pi / 2) - 1E-6));
  Step := Sweep / Pieces;
  Reach := 4 / 3 * Tan(Step / 4);
  At(From, Last, LastWay);
  for i := 1 to Pieces do
    begin
      At(From + i * Step, Next, NextWay);
      CurveTo(LfsPoint(Last.X + Reach * LastWay.X, Last.Y + Reach * LastWay.Y),
        LfsPoint(Next.X - Reach * NextWay.X, Next.Y - Reach * NextWay.Y), Next);
      Last := Next;
      LastWay := NextWay;
    end;
end;

procedure TLfsPath.AddArc(const Middle: TLfsPoint; Radius, From, Upto: Double);
var
  Start: Double;
begin
  Start := DegToRad(From - 90);
  MoveTo(LfsPoint(Middle.X + Radius * Cos(Start), Middle.Y + Radius * Sin(Start)));
  Turn(Middle, Radius, Radius, 0, Start, DegToRad(Upto - From));
end;

procedure TLfsPath.AddCircle(const Middle: TLfsPoint; Radius: Double);
begin
  AddArc(Middle, Radius, 0, 360);
  Close;
end;

procedure TLfsPath.AddBox(X, Y, Width, Height, Corner: Double);
begin
  Corner := Min(Corner, Min(Width, Height) / 2);
  if Corner <= 0 then
    begin
      AddLines([LfsPoint(X, Y), LfsPoint(X + Width, Y), LfsPoint(X + Width, Y + Height), LfsPoint(X, Y + Height)], 4,
        false, true);
      exit;
    end;
  MoveTo(LfsPoint(X + Corner, Y));
  LineTo(LfsPoint(X + Width - Corner, Y));
  Turn(LfsPoint(X + Width - Corner, Y + Corner), Corner, Corner, 0, -Pi / 2, Pi / 2);
  LineTo(LfsPoint(X + Width, Y + Height - Corner));
  Turn(LfsPoint(X + Width - Corner, Y + Height - Corner), Corner, Corner, 0, 0, Pi / 2);
  LineTo(LfsPoint(X + Corner, Y + Height));
  Turn(LfsPoint(X + Corner, Y + Height - Corner), Corner, Corner, 0, Pi / 2, Pi / 2);
  LineTo(LfsPoint(X, Y + Corner));
  Turn(LfsPoint(X + Corner, Y + Corner), Corner, Corner, 0, Pi, Pi / 2);
  Close;
end;

// An SVG arc: From and Upto on an ellipse whose middle is worked out as in SVG's own notes (F.6.5); one too small to
// reach is made larger
procedure TLfsPath.ArcTo(const From, Upto: TLfsPoint; RadiusX, RadiusY, Tilt: Double; Large, Clockwise: boolean);
var
  S, C: Extended;
  X, Y, Grow, Part, MiddleX, MiddleY, Start, Sweep: Double;
begin
  RadiusX := Abs(RadiusX);
  RadiusY := Abs(RadiusY);
  if (From.X = Upto.X) and (From.Y = Upto.Y) then exit;
  if (RadiusX = 0) or (RadiusY = 0) then
    begin
      LineTo(Upto);
      exit;
    end;
  Tilt := DegToRad(Tilt);
  SinCos(Tilt, S, C);
  X := (C * (From.X - Upto.X) + S * (From.Y - Upto.Y)) / 2;
  Y := (C * (From.Y - Upto.Y) - S * (From.X - Upto.X)) / 2;
  Grow := Sqr(X / RadiusX) + Sqr(Y / RadiusY);
  if Grow > 1 then
    begin
      RadiusX := RadiusX * Sqrt(Grow);
      RadiusY := RadiusY * Sqrt(Grow);
      Grow := 1;
    end;
  Part := Sqrt(Max(0, 1 / Grow - 1));
  if Large = Clockwise then Part := -Part;
  MiddleX := Part * RadiusX * Y / RadiusY;
  MiddleY := -Part * RadiusY * X / RadiusX;
  Start := ArcTan2((Y - MiddleY) / RadiusY, (X - MiddleX) / RadiusX);
  Sweep := ArcTan2((-Y - MiddleY) / RadiusY, (-X - MiddleX) / RadiusX) - Start;
  if Clockwise and (Sweep < 0) then Sweep := Sweep + 2 * Pi;
  if not Clockwise and (Sweep > 0) then Sweep := Sweep - 2 * Pi;
  Turn(LfsPoint(C * MiddleX - S * MiddleY + (From.X + Upto.X) / 2, S * MiddleX + C * MiddleY + (From.Y + Upto.Y) / 2),
    RadiusX, RadiusY, Tilt, Start, Sweep);
end;

procedure TLfsPath.AddSvg(const Data: string);
const
  Blanks = [' ', ',', #9, #10, #13];
  Digits = ['0'..'9'];
var
  At: Integer;
  Command, Kind, LastKind: Char; // Kind: the command as a capital
  Here, Start, Control, C1, C2, P: TLfsPoint; // Control: the last curve's second one
  RadiusX, RadiusY, Tilt: Double;
  Large, Clockwise: boolean;

  procedure Skip;
  begin
    while (At <= Length(Data)) and LfsCharIn(Data[At], Blanks) do
      Inc(At);
  end;

  function Next(const Chars: TSysCharSet): boolean;
  begin
    Result := (At <= Length(Data)) and LfsCharIn(Data[At], Chars);
  end;

  procedure Wrong(const Wanted: string);
  begin
    raise ELfsPath.CreateFmt('%s is missing at character %d of the path, "%s"', [Wanted, At, Copy(Data, At, 10)]);
  end;

  function Number: Double;
  var
    From, Code: Integer;
  begin
    Skip;
    From := At;
    if Next(['+', '-']) then Inc(At);
    while Next(Digits) do Inc(At);
    if Next(['.']) then Inc(At);
    while Next(Digits) do Inc(At);
    if Next(['e', 'E']) and (At > From) then
      begin
        Inc(At);
        if Next(['+', '-']) then Inc(At);
        while Next(Digits) do Inc(At);
      end;
    Val(Copy(Data, From, At - From), Result, Code);
    if Code = 0 then exit;
    At := From;
    Wrong('a number');
  end;

  // 0 or 1, the next number right behind it at times
  function Flag: boolean;
  begin
    Skip;
    if not Next(['0', '1']) then Wrong('0 or 1');
    Result := Data[At] = '1';
    Inc(At);
  end;

  // A number across or down, from Here on for a small letter
  function Across: Double;
  begin
    Result := Number;
    if Command <> Kind then Result := Result + Here.X;
  end;

  function Down: Double;
  begin
    Result := Number;
    if Command <> Kind then Result := Result + Here.Y;
  end;

  function Place: TLfsPoint;
  begin
    Result.X := Across;
    Result.Y := Down;
  end;

  // The control point of a curve that goes on smoothly from one of Kinds
  function Mirrored(const Kinds: TSysCharSet): TLfsPoint;
  begin
    if LfsCharIn(LastKind, Kinds) then Result := LfsPoint(2 * Here.X - Control.X, 2 * Here.Y - Control.Y)
    else Result := Here;
  end;

  // A curve with one control point as one with two
  procedure Quadratic(const Middle, Upto: TLfsPoint);
  begin
    CurveTo(LfsPoint((Here.X + 2 * Middle.X) / 3, (Here.Y + 2 * Middle.Y) / 3),
      LfsPoint((Upto.X + 2 * Middle.X) / 3, (Upto.Y + 2 * Middle.Y) / 3), Upto);
    Control := Middle;
  end;

begin
  At := 1;
  Command := #0;
  LastKind := #0;
  Here := LfsPoint(0, 0);
  Start := Here;
  Control := Here;
  repeat
    Skip;
    if At > Length(Data) then break;
    if LfsCharIn(Data[At], ['A'..'Z', 'a'..'z']) then
      begin
        Command := Data[At];
        if not LfsCharIn(Command, ['M', 'm', 'L', 'l', 'H', 'h', 'V', 'v', 'C', 'c', 'S', 's', 'Q', 'q', 'T', 't', 'A',
          'a', 'Z', 'z']) then Wrong('a command, M L H V C S Q T A or Z,');
        if (LastKind = #0) and not LfsCharIn(Command, ['M', 'm']) then Wrong('M');
        Inc(At);
      end
    // Numbers without a letter: the same again, a line behind a move
    else if LfsCharIn(Command, [#0, 'Z', 'z']) then Wrong('a command, M L H V C S Q T A or Z,')
    else if Command = 'M' then Command := 'L'
    else if Command = 'm' then Command := 'l';
    Kind := UpCase(Command);
    P := Here;
    case Kind of
      'M':
        begin
          P := Place;
          Start := P;
          MoveTo(P);
        end;
      'L': P := Place;
      'H': P.X := Across;
      'V': P.Y := Down;
      'C', 'S':
        begin
          if Kind = 'C' then C1 := Place else C1 := Mirrored(['C', 'S']);
          C2 := Place;
          P := Place;
          CurveTo(C1, C2, P);
          Control := C2;
        end;
      'Q', 'T':
        begin
          if Kind = 'Q' then C1 := Place else C1 := Mirrored(['Q', 'T']);
          P := Place;
          Quadratic(C1, P);
        end;
      'A':
        begin
          RadiusX := Number;
          RadiusY := Number;
          Tilt := Number;
          Large := Flag;
          Clockwise := Flag;
          P := Place;
          ArcTo(Here, P, RadiusX, RadiusY, Tilt, Large, Clockwise);
        end;
      'Z':
        begin
          Close;
          P := Start;
        end;
    end;
    if LfsCharIn(Kind, ['L', 'H', 'V']) then LineTo(P);
    Here := P;
    LastKind := Kind;
  until false;
end;

procedure TLfsPath.Transform(const T: TLfsTransform);
var
  i: Integer;
begin
  for i := 0 to FPointCount - 1 do
    FPoints[i] := LfsTransformed(FPoints[i], T);
  FStart := LfsTransformed(FStart, T);
end;

function TLfsPath.Bounds(out Rect: TLfsRect): boolean;
var
  i: Integer;
begin
  Result := FPointCount > 0;
  if not Result then exit;
  Rect.TopLeft := FPoints[0];
  Rect.BottomRight := FPoints[0];
  for i := 1 to FPointCount - 1 do
    with FPoints[i] do
      begin
        if X < Rect.Left then Rect.Left := X;
        if X > Rect.Right then Rect.Right := X;
        if Y < Rect.Top then Rect.Top := Y;
        if Y > Rect.Bottom then Rect.Bottom := Y;
      end;
end;

end.
