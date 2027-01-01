{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsMath3D;

// 3D maths of the 3D race view (TLfsRace3D), whichever engine draws it: vectors, 4x4 matrices of
// row vectors (a point is transformed as v * M; the same memory is OpenGL's column-major matrix
// of the same transform, so both engines take it as it is) and ARGB vertex colours. Right-handed:
// world X east, Y north, Z up; the camera looks down its own -Z.

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Graphics, Math;

type
  TLfsVector3 = record
    X, Y, Z: Single;
  end;
  TLfsVector3Array = array of TLfsVector3;

  TLfsMatrix = array[0..3, 0..3] of Single;
  PLfsMatrix = ^TLfsMatrix;

  // A colour as the vertices hold it: alpha, red, green, blue from the high byte down
  TLfsArgb = Cardinal;

  // The depth a projection maps ZNear to ZFar onto: Direct3D's 0 to 1, OpenGL's -1 to 1
  TLfsClipDepth = (cdZeroToOne, cdMinusOneToOne);

function LfsVec3(X, Y, Z: Single): TLfsVector3;
function LfsVecAdd(const A, B: TLfsVector3): TLfsVector3;
function LfsVecSub(const A, B: TLfsVector3): TLfsVector3;
function LfsVecScale(const A: TLfsVector3; S: Single): TLfsVector3;
function LfsVecDot(const A, B: TLfsVector3): Single;
function LfsVecCross(const A, B: TLfsVector3): TLfsVector3;
function LfsVecLength(const A: TLfsVector3): Single;
function LfsVecNormalize(const A: TLfsVector3): TLfsVector3;
// Each coordinate the smaller or the larger of the two (bounding boxes)
function LfsVecMin(const A, B: TLfsVector3): TLfsVector3;
function LfsVecMax(const A, B: TLfsVector3): TLfsVector3;
// The box of Points[0..Count-1] (Count at least 1)
procedure LfsVecBounds(const Points: array of TLfsVector3; Count: Integer; out Lo, Hi: TLfsVector3);

// The view from Eye towards At, Up as near up as it can be
function LfsMatLookAt(const Eye, At, Up: TLfsVector3): TLfsMatrix;
// A perspective of a vertical field of view FovY (radians), ZNear to ZFar onto Depth
function LfsMatPerspective(FovY, Aspect, ZNear, ZFar: Single; Depth: TLfsClipDepth = cdZeroToOne): TLfsMatrix;
// A then B
function LfsMatMultiply(const A, B: TLfsMatrix): TLfsMatrix;
function LfsMatIdentity: TLfsMatrix;
function LfsMatScaling(X, Y, Z: Single): TLfsMatrix;
function LfsMatTranslation(X, Y, Z: Single): TLfsMatrix;
// Rotations by Angle radians about the axis
function LfsMatRotationX(Angle: Single): TLfsMatrix;
function LfsMatRotationY(Angle: Single): TLfsMatrix;
function LfsMatRotationZ(Angle: Single): TLfsMatrix;
// P * M in homogeneous coordinates: X, Y, Z of the result and its W
function LfsMatTransform(const P: TLfsVector3; const M: TLfsMatrix; out W: Single): TLfsVector3;

// A colour as ARGB, its channels times Shade (lighter above 1), Opacity its alpha
function LfsArgbOf(Color: TColor; Shade: Single = 1; Opacity: Single = 1): TLfsArgb;
// An ARGB colour's red, green and blue times Shade (lighter above 1), its alpha kept
function LfsArgbShade(Color: TLfsArgb; Shade: Single): TLfsArgb;

implementation

function LfsVec3(X, Y, Z: Single): TLfsVector3;
begin
  Result.X := X;
  Result.Y := Y;
  Result.Z := Z;
end;

function LfsVecAdd(const A, B: TLfsVector3): TLfsVector3;
begin
  Result := LfsVec3(A.X + B.X, A.Y + B.Y, A.Z + B.Z);
end;

function LfsVecSub(const A, B: TLfsVector3): TLfsVector3;
begin
  Result := LfsVec3(A.X - B.X, A.Y - B.Y, A.Z - B.Z);
end;

function LfsVecScale(const A: TLfsVector3; S: Single): TLfsVector3;
begin
  Result := LfsVec3(A.X * S, A.Y * S, A.Z * S);
end;

function LfsVecDot(const A, B: TLfsVector3): Single;
begin
  Result := A.X * B.X + A.Y * B.Y + A.Z * B.Z;
end;

function LfsVecCross(const A, B: TLfsVector3): TLfsVector3;
begin
  Result := LfsVec3(A.Y * B.Z - A.Z * B.Y, A.Z * B.X - A.X * B.Z, A.X * B.Y - A.Y * B.X);
end;

function LfsVecLength(const A: TLfsVector3): Single;
begin
  Result := Sqrt(LfsVecDot(A, A));
end;

function LfsVecNormalize(const A: TLfsVector3): TLfsVector3;
var
  Len: Single;
begin
  Len := LfsVecLength(A);
  if Len > 0 then
    Result := LfsVecScale(A, 1 / Len)
  else
    Result := A;
end;

function LfsVecMin(const A, B: TLfsVector3): TLfsVector3;
begin
  Result := LfsVec3(Min(A.X, B.X), Min(A.Y, B.Y), Min(A.Z, B.Z));
end;

function LfsVecMax(const A, B: TLfsVector3): TLfsVector3;
begin
  Result := LfsVec3(Max(A.X, B.X), Max(A.Y, B.Y), Max(A.Z, B.Z));
end;

procedure LfsVecBounds(const Points: array of TLfsVector3; Count: Integer; out Lo, Hi: TLfsVector3);
var
  i: Integer;
begin
  Lo := Points[0];
  Hi := Lo;
  for i := 1 to Count - 1 do
    begin
      Lo := LfsVecMin(Lo, Points[i]);
      Hi := LfsVecMax(Hi, Points[i]);
    end;
end;

function LfsMatLookAt(const Eye, At, Up: TLfsVector3): TLfsMatrix;
var
  XAxis, YAxis, ZAxis: TLfsVector3;
begin
  ZAxis := LfsVecNormalize(LfsVecSub(Eye, At));
  XAxis := LfsVecNormalize(LfsVecCross(Up, ZAxis));
  YAxis := LfsVecCross(ZAxis, XAxis);
  Result[0, 0] := XAxis.X; Result[0, 1] := YAxis.X; Result[0, 2] := ZAxis.X; Result[0, 3] := 0;
  Result[1, 0] := XAxis.Y; Result[1, 1] := YAxis.Y; Result[1, 2] := ZAxis.Y; Result[1, 3] := 0;
  Result[2, 0] := XAxis.Z; Result[2, 1] := YAxis.Z; Result[2, 2] := ZAxis.Z; Result[2, 3] := 0;
  Result[3, 0] := -LfsVecDot(XAxis, Eye);
  Result[3, 1] := -LfsVecDot(YAxis, Eye);
  Result[3, 2] := -LfsVecDot(ZAxis, Eye);
  Result[3, 3] := 1;
end;

function LfsMatPerspective(FovY, Aspect, ZNear, ZFar: Single; Depth: TLfsClipDepth): TLfsMatrix;
var
  YScale: Single;
begin
  FillChar(Result, SizeOf(Result), 0);
  YScale := Cot(FovY / 2);
  Result[0, 0] := YScale / Aspect;
  Result[1, 1] := YScale;
  Result[2, 3] := -1;
  if Depth = cdZeroToOne then
    begin
      Result[2, 2] := ZFar / (ZNear - ZFar);
      Result[3, 2] := ZNear * ZFar / (ZNear - ZFar);
    end
  else
    begin
      Result[2, 2] := (ZFar + ZNear) / (ZNear - ZFar);
      Result[3, 2] := 2 * ZNear * ZFar / (ZNear - ZFar);
    end;
end;

function LfsMatMultiply(const A, B: TLfsMatrix): TLfsMatrix;
var
  i, j: Integer;
begin
  for i := 0 to 3 do
    for j := 0 to 3 do
      Result[i, j] := A[i, 0] * B[0, j] + A[i, 1] * B[1, j] + A[i, 2] * B[2, j] + A[i, 3] * B[3, j];
end;

function LfsMatIdentity: TLfsMatrix;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result[0, 0] := 1;
  Result[1, 1] := 1;
  Result[2, 2] := 1;
  Result[3, 3] := 1;
end;

function LfsMatScaling(X, Y, Z: Single): TLfsMatrix;
begin
  Result := LfsMatIdentity;
  Result[0, 0] := X;
  Result[1, 1] := Y;
  Result[2, 2] := Z;
end;

function LfsMatTranslation(X, Y, Z: Single): TLfsMatrix;
begin
  Result := LfsMatIdentity;
  Result[3, 0] := X;
  Result[3, 1] := Y;
  Result[3, 2] := Z;
end;

function LfsMatRotationX(Angle: Single): TLfsMatrix;
begin
  Result := LfsMatIdentity;
  Result[1, 1] := Cos(Angle);
  Result[1, 2] := Sin(Angle);
  Result[2, 1] := -Sin(Angle);
  Result[2, 2] := Cos(Angle);
end;

function LfsMatRotationY(Angle: Single): TLfsMatrix;
begin
  Result := LfsMatIdentity;
  Result[0, 0] := Cos(Angle);
  Result[0, 2] := -Sin(Angle);
  Result[2, 0] := Sin(Angle);
  Result[2, 2] := Cos(Angle);
end;

function LfsMatRotationZ(Angle: Single): TLfsMatrix;
begin
  Result := LfsMatIdentity;
  Result[0, 0] := Cos(Angle);
  Result[0, 1] := Sin(Angle);
  Result[1, 0] := -Sin(Angle);
  Result[1, 1] := Cos(Angle);
end;

function LfsMatTransform(const P: TLfsVector3; const M: TLfsMatrix; out W: Single): TLfsVector3;
begin
  Result.X := P.X * M[0, 0] + P.Y * M[1, 0] + P.Z * M[2, 0] + M[3, 0];
  Result.Y := P.X * M[0, 1] + P.Y * M[1, 1] + P.Z * M[2, 1] + M[3, 1];
  Result.Z := P.X * M[0, 2] + P.Y * M[1, 2] + P.Z * M[2, 2] + M[3, 2];
  W := P.X * M[0, 3] + P.Y * M[1, 3] + P.Z * M[2, 3] + M[3, 3];
end;

function LfsArgbOf(Color: TColor; Shade: Single = 1; Opacity: Single = 1): TLfsArgb;
begin
  Color := ColorToRGB(Color);
  Result := LfsArgbShade((Cardinal(Round(EnsureRange(Opacity, 0, 1) * 255)) shl 24) or
    (Cardinal(GetRValue(Color)) shl 16) or (Cardinal(GetGValue(Color)) shl 8) or GetBValue(Color), Shade);
end;

function LfsArgbShade(Color: TLfsArgb; Shade: Single): TLfsArgb;
var
  Shift: Integer;
begin
  if Shade = 1 then
    begin
      Result := Color;
      exit;
    end;
  Result := Color and $FF000000;
  for Shift := 0 to 2 do
    Result := Result or (Cardinal(Min(255, Round(((Color shr (Shift * 8)) and $FF) * Max(0, Shade)))) shl (Shift * 8));
end;

end.
