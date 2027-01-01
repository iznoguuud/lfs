{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRace3DModels;

// The geometry of the 3D race view (TLfsRace3D): lit meshes, the terrain, the dummy car every
// player drives, trees, the sky and the procedural textures (grass, asphalt, shadow).

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, SysUtils, Classes, Graphics, Math, LfsTypes, LfsMath3D;

const
  // A mesh of this many vertices or more is kept by the engine that draws it (TLfsRace3DMesh.Buffer)
  LfsRace3DBufferedVertices = 300;
  // A terrain's mesh is in so many pieces, for an engine to make the buffer of one a frame
  LfsRace3DTerrainPieces = 16;

type
  // Position, normal, colour (ARGB) and texture coordinates
  TLfsRace3DVertex = packed record
    X, Y, Z: Single;
    NX, NY, NZ: Single;
    Color: TLfsArgb;
    U, V: Single;
  end;
  TLfsRace3DVertexArray = array of TLfsRace3DVertex;
  // How much of something holds at X, Y: 0..1
  TLfsRace3DWeight = function(X, Y: Single): Single of object;

  // Triangles with a colour and normals (flat or smooth), built on the CPU. With TexScale > 0
  // the vertices get texture coordinates from their X and Y: a texture repeated every TexScale
  // metres (the ground, the road); with Mottle > 0 their colours get lighter and darker patches
  // (up to Mottle of their brightness either way, times MottleFade where it is set) from a noise
  // over the world that never repeats, the same on every mesh where they meet. A large mesh is
  // kept by the engine that draws it (Buffer, made
  // on its first draw), freed when the mesh changes, with the mesh and by ReleaseBuffer (before the
  // engine goes).
  TLfsRace3DMesh = class
  private
    FVertices: TLfsRace3DVertexArray;
    FCount: Integer;
    FTexScale: Single;
    FMottle: Single;
    FMottleFade: TLfsRace3DWeight;
    FBuffer: TObject;
    procedure SetBuffer(const Value: TObject);
    procedure AddVertex(const P, N: TLfsVector3; Color: TLfsArgb; U, V: Single); overload;
    procedure AddVertex(const P, N: TLfsVector3; Color: TLfsArgb); overload;
  public
    constructor Create(TexScale: Single = 0; Mottle: Single = 0);
    destructor Destroy; override;
    procedure Clear;
    // The triangle A B C, its normal turned to the side Facing points to
    procedure AddTriangle(const A, B, C: TLfsVector3; Color: TLfsArgb; const Facing: TLfsVector3);
    // The same with a colour at each corner, blended across it
    procedure AddShadedTriangle(const A, B, C: TLfsVector3; ColorA, ColorB, ColorC: TLfsArgb; const Facing: TLfsVector3);
    // A triangle of a curved surface: a normal at each corner
    procedure AddSmoothTriangle(const A, B, C, NA, NB, NC: TLfsVector3; Color: TLfsArgb);
    // The quad A B C D (corners in order around it)
    procedure AddQuad(const A, B, C, D: TLfsVector3; Color: TLfsArgb; const Facing: TLfsVector3);
    // A quad facing up with the whole texture over it (U, V 0 at A, 1 at C)
    procedure AddTexturedQuad(const A, B, C, D: TLfsVector3; Color: TLfsArgb);
    // A smooth cylinder from A to B, radius RA at A and RB at B (a cone, a capsule's middle)
    procedure AddCylinder(const A, B: TLfsVector3; RA, RB: Single; Color: TLfsArgb; Segments: Integer = 12; Caps: boolean = true);
    // A smooth ball: Rings from its lowest point to its highest, twice as many segments around
    procedure AddBall(const Middle: TLfsVector3; Radius: Single; Color: TLfsArgb; Rings: Integer);
    procedure ReleaseBuffer;
    property Count: Integer read FCount;
    // Count of them are the mesh's
    property Vertices: TLfsRace3DVertexArray read FVertices;
    property Buffer: TObject read FBuffer write SetBuffer;
    property MottleFade: TLfsRace3DWeight read FMottleFade write FMottleFade;
  end;

  TLfsRace3DTexture = (rtGrass, rtAsphalt, rtShadow);

  // An image's pixels, ARGB, a row after the other from the top
  TLfsRace3DPixels = array of Cardinal;
  TLfsRace3DLevel = record
    Width, Height: Integer;
    Pixels: TLfsRace3DPixels;
  end;
  // An image and its smaller mipmap levels, each half the one before
  TLfsRace3DLevels = array of TLfsRace3DLevel;

  // The ground's height around a track: a grid of heights from samples of the track's surface
  // (points of its path or of the learned roads, with their heights). Where samples fall into one
  // grid point the lowest counts (a road under a bridge: the ground follows the road below);
  // between them the heights are filled in smoothly, coarse to fine; towards the edges of the grid
  // the ground eases down to FarZ, the level of the plain beyond. Every cell a sample falls in lies
  // at least Below metres under it, all of the cell (on a slope a sample's nearest grid point is
  // higher than the sample, and the ground between two samples rises towards it), so the track's
  // surface is never inside it.
  TLfsRace3DTerrain = class
  private
    FHeights: TLfsSingleArray;
    FCols, FRows: Integer;
    FX0, FY0, FCell: Single;
    FFarZ: Single;
    FFade: Single; // metres inside the grid's edge over which the ground eases down to FarZ
    FMeshes: array[0..LfsRace3DTerrainPieces - 1] of TLfsRace3DMesh;
    function GetMesh(Index: Integer): TLfsRace3DMesh;
    function At(Col, Row: Integer): Single;
    function CellAt(X, Y: Single; out Col, Row: Integer; out FX, FY: Single): boolean;
    procedure LowerTo(X, Y, Z: Single);
  public
    // TexScale, Mottle: its meshes', their patches fading out towards its rim (the plain beyond has none)
    constructor Create(TexScale, Mottle: Single);
    destructor Destroy; override;
    procedure Clear;
    // A grid over the samples' rectangle and Margin metres around it, at most MaxPoints points
    // each way
    procedure Build(const Samples: array of TLfsVector3; Count: Integer; Margin, Below: Single;
      MaxPoints: Integer = 180);
    // The ground's height at X, Y; FarZ outside the grid
    function Height(X, Y: Single): Single;
    // 1 inside the grid, easing to 0 at its edge (where the ground eases down to the plain)
    function Inside(X, Y: Single): Single;
    // The ground as smooth triangles in Color (the meshes' texture repeats over it), in Meshes
    procedure BuildMeshes(Color: TLfsArgb);
    procedure ReleaseBuffers;
    property Meshes[Index: Integer]: TLfsRace3DMesh read GetMesh;
    function Valid: boolean;
    property FarZ: Single read FFarZ;
  end;

  // A terrain and its meshes made in the background, from a copy of the samples: some 75 ms, in which a view goes on with
  // the ones before. Freed too soon it waits for its end.
  TLfsRace3DTerrainBuild = class(TThread)
  private
    FSamples: TLfsVector3Array;
    FMargin, FBelow: Single;
    FColor: TLfsArgb;
    FTerrain: TLfsRace3DTerrain;
    FDone: boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const Samples: TLfsVector3Array; Count: Integer; Margin, Below, TexScale, Mottle: Single;
      Color: TLfsArgb);
    destructor Destroy; override;
    // It is the caller's from now on; waits for it when not Done
    function Take: TLfsRace3DTerrain;
    property Done: boolean read FDone;
    property Terrain: TLfsRace3DTerrain read FTerrain; // once Done
  end;

const
  // The dummy car's ball, metres: as wide as a car. Its own coordinates have X right, Y forward,
  // Z up from the ground, the ball's middle over 0, 0
  LfsDummyCarRadius = 0.9;

// The dummy car every player drives, the race map's csPoint on a tilted map: Ball, a ball standing on
// the ground (drawn in the player's paint), and Line, a black line at the height of its middle from its
// rim to where the car heads (LfsHeadingTip) with a small white ball at its end
procedure LfsBuildDummyCar(Ball, Line: TLfsRace3DMesh);
// A tree standing at Base, Height tall: a trunk and two cones of leaves; Seed varies its shade
procedure LfsBuildTree(Mesh: TLfsRace3DMesh; const Base: TLfsVector3; Height: Single; Seed: Integer);
// A dome of radius 1 around 0, 0, 0: Horizon at the horizon (and below it), Zenith overhead
procedure LfsBuildSky(Mesh: TLfsRace3DMesh; Horizon, Zenith: TColor);
// A repeating texture with its mipmap levels down to a pixel: grass and asphalt are grey detail
// (around 0.9) that tints the vertex colours; the shadow is black, its alpha falling off from the
// middle to the edges
function LfsTextureLevels(Kind: TLfsRace3DTexture): TLfsRace3DLevels;

implementation

function Smoothstep(E0, E1, X: Single): Single;
begin
  if E1 = E0 then
    begin
      if X < E0 then Result := 0 else Result := 1;
      exit;
    end;
  Result := EnsureRange((X - E0) / (E1 - E0), 0, 1);
  Result := Result * Result * (3 - 2 * Result);
end;

// A unit vector at right angles to Axis
function Perpendicular(const Axis: TLfsVector3): TLfsVector3;
begin
  if Abs(Axis.Z) < 0.9 then
    Result := LfsVecNormalize(LfsVecCross(Axis, LfsVec3(0, 0, 1)))
  else
    Result := LfsVecNormalize(LfsVecCross(Axis, LfsVec3(1, 0, 0)));
end;

// The unit vector at an elevation over the horizon and an azimuth (radians)
function DirectionAt(Elevation, Azimuth: Single): TLfsVector3;
begin
  Result := LfsVec3(Cos(Elevation) * Cos(Azimuth), Cos(Elevation) * Sin(Azimuth), Sin(Elevation));
end;

// Hash of a lattice point: 0..1
function Lattice(X, Y, Seed: Integer): Single;
var
  H: Cardinal;
begin
  H := Cardinal(X) * 374761393 + Cardinal(Y) * 668265263 + Cardinal(Seed) * 2246822519;
  H := (H xor (H shr 13)) * 1274126177;
  H := H xor (H shr 16);
  Result := (H and $FFFF) / $FFFF;
end;

// Smooth value noise, 0..1, over a lattice of unit cells; Wrap > 0: repeating every Wrap cells
// (X, Y not negative)
function LatticeNoise(X, Y: Single; Seed, Wrap: Integer): Single;
var
  X0, Y0, X1, Y1: Integer;
  FX, FY: Single;
begin
  X0 := Floor(X);
  Y0 := Floor(Y);
  FX := X - X0;
  FY := Y - Y0;
  FX := FX * FX * (3 - 2 * FX);
  FY := FY * FY * (3 - 2 * FY);
  X1 := X0 + 1;
  Y1 := Y0 + 1;
  if Wrap > 0 then
    begin
      X0 := X0 mod Wrap;
      Y0 := Y0 mod Wrap;
      X1 := X1 mod Wrap;
      Y1 := Y1 mod Wrap;
    end;
  Result := (Lattice(X0, Y0, Seed) * (1 - FX) + Lattice(X1, Y0, Seed) * FX) * (1 - FY) +
    (Lattice(X0, Y1, Seed) * (1 - FX) + Lattice(X1, Y1, Seed) * FX) * FY;
end;

// Smooth value noise with a lattice of Cells cells across a texture (U, V 0..1), repeating at its
// edges
function Noise(U, V: Single; Cells, Seed: Integer): Single;
begin
  Result := LatticeNoise(U * Cells, V * Cells, Seed, Cells);
end;

// Light and dark patches over the world, -1..1: about 70 m across, with smaller ones of about
// 20 m in them; no repeats
function WorldMottle(X, Y: Single): Single;
begin
  Result := 2 * (0.65 * LatticeNoise(X / 70, Y / 70, 21, 0) + 0.35 * LatticeNoise(X / 20, Y / 20, 22, 0)) - 1;
end;

{ TLfsRace3DMesh }

constructor TLfsRace3DMesh.Create(TexScale: Single = 0; Mottle: Single = 0);
begin
  inherited Create;
  FTexScale := TexScale;
  FMottle := Mottle;
end;

destructor TLfsRace3DMesh.Destroy;
begin
  ReleaseBuffer;
  inherited;
end;

procedure TLfsRace3DMesh.Clear;
begin
  FCount := 0;
  ReleaseBuffer;
end;

procedure TLfsRace3DMesh.ReleaseBuffer;
begin
  FreeAndNil(FBuffer);
end;

procedure TLfsRace3DMesh.SetBuffer(const Value: TObject);
begin
  if FBuffer <> Value then FBuffer.Free;
  FBuffer := Value;
end;

// U, V: the texture coordinates; U below 0: from X and Y by TexScale (or none)
procedure TLfsRace3DMesh.AddVertex(const P, N: TLfsVector3; Color: TLfsArgb; U, V: Single);
var
  Vertex: ^TLfsRace3DVertex;
begin
  if FBuffer <> nil then ReleaseBuffer;
  if FCount >= Length(FVertices) then
    SetLength(FVertices, LfsGrowCapacity(Length(FVertices), FCount + 1, 1024));
  Vertex := @FVertices[FCount];
  Vertex.X := P.X;
  Vertex.Y := P.Y;
  Vertex.Z := P.Z;
  Vertex.NX := N.X;
  Vertex.NY := N.Y;
  Vertex.NZ := N.Z;
  Vertex.Color := Color;
  Vertex.U := U;
  Vertex.V := V;
  Inc(FCount);
end;

// The texture over X and Y every TexScale metres, else none; the world's patches
procedure TLfsRace3DMesh.AddVertex(const P, N: TLfsVector3; Color: TLfsArgb);
begin
  if FMottle > 0 then
    if Assigned(FMottleFade) then
      Color := LfsArgbShade(Color, 1 + FMottle * FMottleFade(P.X, P.Y) * WorldMottle(P.X, P.Y))
    else
      Color := LfsArgbShade(Color, 1 + FMottle * WorldMottle(P.X, P.Y));
  if FTexScale > 0 then
    AddVertex(P, N, Color, P.X / FTexScale, P.Y / FTexScale)
  else
    AddVertex(P, N, Color, 0, 0);
end;

procedure TLfsRace3DMesh.AddTexturedQuad(const A, B, C, D: TLfsVector3; Color: TLfsArgb);
const
  Upward: TLfsVector3 = (X: 0; Y: 0; Z: 1);
begin
  AddVertex(A, Upward, Color, 0, 0);
  AddVertex(B, Upward, Color, 1, 0);
  AddVertex(C, Upward, Color, 1, 1);
  AddVertex(A, Upward, Color, 0, 0);
  AddVertex(C, Upward, Color, 1, 1);
  AddVertex(D, Upward, Color, 0, 1);
end;

procedure TLfsRace3DMesh.AddTriangle(const A, B, C: TLfsVector3; Color: TLfsArgb; const Facing: TLfsVector3);
begin
  AddShadedTriangle(A, B, C, Color, Color, Color, Facing);
end;

procedure TLfsRace3DMesh.AddShadedTriangle(const A, B, C: TLfsVector3; ColorA, ColorB, ColorC: TLfsArgb; const Facing: TLfsVector3);
var
  N: TLfsVector3;
begin
  N := LfsVecNormalize(LfsVecCross(LfsVecSub(B, A), LfsVecSub(C, A)));
  if LfsVecDot(N, Facing) < 0 then N := LfsVecScale(N, -1);
  AddVertex(A, N, ColorA);
  AddVertex(B, N, ColorB);
  AddVertex(C, N, ColorC);
end;

procedure TLfsRace3DMesh.AddSmoothTriangle(const A, B, C, NA, NB, NC: TLfsVector3; Color: TLfsArgb);
begin
  AddVertex(A, NA, Color);
  AddVertex(B, NB, Color);
  AddVertex(C, NC, Color);
end;

procedure TLfsRace3DMesh.AddQuad(const A, B, C, D: TLfsVector3; Color: TLfsArgb; const Facing: TLfsVector3);
begin
  AddTriangle(A, B, C, Color, Facing);
  AddTriangle(A, C, D, Color, Facing);
end;

procedure TLfsRace3DMesh.AddCylinder(const A, B: TLfsVector3; RA, RB: Single; Color: TLfsArgb;
  Segments: Integer = 12; Caps: boolean = true);
var
  Axis, U, V, D0, D1, N0, N1, Slope: TLfsVector3;
  i: Integer;
  A0, A1, Len: Single;
begin
  Axis := LfsVecSub(B, A);
  Len := LfsVecLength(Axis);
  if Len = 0 then exit;
  Axis := LfsVecScale(Axis, 1 / Len);
  U := Perpendicular(Axis);
  V := LfsVecCross(Axis, U);
  // A cone's normals lean towards its narrow end
  Slope := LfsVecScale(Axis, (RA - RB) / Len);
  for i := 0 to Segments - 1 do
    begin
      A0 := 2 * Pi * i / Segments;
      A1 := 2 * Pi * (i + 1) / Segments;
      D0 := LfsVecAdd(LfsVecScale(U, Cos(A0)), LfsVecScale(V, Sin(A0)));
      D1 := LfsVecAdd(LfsVecScale(U, Cos(A1)), LfsVecScale(V, Sin(A1)));
      N0 := LfsVecNormalize(LfsVecAdd(D0, Slope));
      N1 := LfsVecNormalize(LfsVecAdd(D1, Slope));
      AddSmoothTriangle(LfsVecAdd(A, LfsVecScale(D0, RA)), LfsVecAdd(A, LfsVecScale(D1, RA)),
        LfsVecAdd(B, LfsVecScale(D1, RB)), N0, N1, N1, Color);
      AddSmoothTriangle(LfsVecAdd(A, LfsVecScale(D0, RA)), LfsVecAdd(B, LfsVecScale(D1, RB)),
        LfsVecAdd(B, LfsVecScale(D0, RB)), N0, N1, N0, Color);
      if Caps then
        begin
          AddTriangle(A, LfsVecAdd(A, LfsVecScale(D0, RA)), LfsVecAdd(A, LfsVecScale(D1, RA)), Color, LfsVecScale(Axis, -1));
          AddTriangle(B, LfsVecAdd(B, LfsVecScale(D0, RB)), LfsVecAdd(B, LfsVecScale(D1, RB)), Color, Axis);
        end;
    end;
end;

procedure TLfsRace3DMesh.AddBall(const Middle: TLfsVector3; Radius: Single; Color: TLfsArgb; Rings: Integer);
var
  N00, N01, N10, N11: TLfsVector3;
  i, k: Integer;

  function Normal(Ring, Segment: Integer): TLfsVector3;
  begin
    Result := DirectionAt(Pi * (Ring / Rings - 0.5), Pi * Segment / Rings);
  end;

  function Surface(const N: TLfsVector3): TLfsVector3;
  begin
    Result := LfsVecAdd(Middle, LfsVecScale(N, Radius));
  end;

begin
  for i := 0 to Rings - 1 do
    for k := 0 to 2 * Rings - 1 do
      begin
        N00 := Normal(i, k);
        N01 := Normal(i, k + 1);
        N10 := Normal(i + 1, k);
        N11 := Normal(i + 1, k + 1);
        AddSmoothTriangle(Surface(N00), Surface(N01), Surface(N11), N00, N01, N11, Color);
        AddSmoothTriangle(Surface(N00), Surface(N11), Surface(N10), N00, N11, N10, Color);
      end;
end;

{ TLfsRace3DTerrain }

constructor TLfsRace3DTerrain.Create(TexScale, Mottle: Single);
var
  i: Integer;
begin
  inherited Create;
  for i := 0 to High(FMeshes) do
    begin
      FMeshes[i] := TLfsRace3DMesh.Create(TexScale, Mottle);
      FMeshes[i].MottleFade := Inside;
    end;
end;

destructor TLfsRace3DTerrain.Destroy;
var
  i: Integer;
begin
  for i := 0 to High(FMeshes) do
    FMeshes[i].Free;
  inherited;
end;

function TLfsRace3DTerrain.GetMesh(Index: Integer): TLfsRace3DMesh;
begin
  Result := FMeshes[Index];
end;

procedure TLfsRace3DTerrain.ReleaseBuffers;
var
  i: Integer;
begin
  for i := 0 to High(FMeshes) do
    FMeshes[i].ReleaseBuffer;
end;

procedure TLfsRace3DTerrain.Clear;
begin
  SetLength(FHeights, 0);
  FCols := 0;
  FRows := 0;
end;

function TLfsRace3DTerrain.Valid: boolean;
begin
  Result := (FCols >= 2) and (FRows >= 2);
end;

function TLfsRace3DTerrain.At(Col, Row: Integer): Single;
begin
  Result := FHeights[EnsureRange(Row, 0, FRows - 1) * FCols + EnsureRange(Col, 0, FCols - 1)];
end;

// The unknown points of a grid filled in from the known ones: a grid of half the size holds the
// average of the known points under each of its points, is filled in the same way, and gives the
// unknown points of this grid (between its points); two rounds of averaging with their neighbours
// smooth them. Known points stay as they are.
procedure FillGrid(var Z: TLfsSingleArray; var Known: TLfsByteArray; Cols, Rows: Integer);
var
  CZ: TLfsSingleArray;
  CK: TLfsByteArray;
  CC, CR, x, y, i, j, n, Pass: Integer;
  Sum, FX, FY, H: Single;
  Any: boolean;

  function C(i, j: Integer): Single;
  begin
    Result := CZ[EnsureRange(j, 0, CR - 1) * CC + EnsureRange(i, 0, CC - 1)];
  end;

begin
  Any := false;
  Sum := 0;
  n := 0;
  for i := 0 to Cols * Rows - 1 do
    if Known[i] <> 0 then
      begin
        Any := true;
        Sum := Sum + Z[i];
        Inc(n);
      end;
  if not Any then exit;
  if (Cols <= 2) and (Rows <= 2) then
    begin
      for i := 0 to Cols * Rows - 1 do
        if Known[i] = 0 then Z[i] := Sum / n;
      exit;
    end;
  CC := (Cols + 1) div 2;
  CR := (Rows + 1) div 2;
  SetLength(CZ, CC * CR);
  SetLength(CK, CC * CR);
  for j := 0 to CR - 1 do
    for i := 0 to CC - 1 do
      begin
        Sum := 0;
        n := 0;
        for y := 2 * j to Min(2 * j + 1, Rows - 1) do
          for x := 2 * i to Min(2 * i + 1, Cols - 1) do
            if Known[y * Cols + x] <> 0 then
              begin
                Sum := Sum + Z[y * Cols + x];
                Inc(n);
              end;
        if n > 0 then
          begin
            CZ[j * CC + i] := Sum / n;
            CK[j * CC + i] := 1;
          end
        else
          CK[j * CC + i] := 0;
      end;
  FillGrid(CZ, CK, CC, CR);
  for y := 0 to Rows - 1 do
    for x := 0 to Cols - 1 do
      if Known[y * Cols + x] = 0 then
        begin
          FX := x / 2;
          FY := y / 2;
          i := Floor(FX);
          j := Floor(FY);
          FX := FX - i;
          FY := FY - j;
          Z[y * Cols + x] := (C(i, j) * (1 - FX) + C(i + 1, j) * FX) * (1 - FY) +
            (C(i, j + 1) * (1 - FX) + C(i + 1, j + 1) * FX) * FY;
        end;
  for Pass := 1 to 2 do
    for y := 0 to Rows - 1 do
      for x := 0 to Cols - 1 do
        if Known[y * Cols + x] = 0 then
          begin
            H := 0;
            n := 0;
            if x > 0 then begin H := H + Z[y * Cols + x - 1]; Inc(n); end;
            if x < Cols - 1 then begin H := H + Z[y * Cols + x + 1]; Inc(n); end;
            if y > 0 then begin H := H + Z[(y - 1) * Cols + x]; Inc(n); end;
            if y < Rows - 1 then begin H := H + Z[(y + 1) * Cols + x]; Inc(n); end;
            if n > 0 then Z[y * Cols + x] := H / n;
          end;
end;

procedure TLfsRace3DTerrain.Build(const Samples: array of TLfsVector3; Count: Integer; Margin, Below: Single;
  MaxPoints: Integer = 180);
var
  Known: TLfsByteArray;
  i, x, y, k: Integer;
  X0, Y0, X1, Y1, MinZ: Single;
  Lo, Hi: TLfsVector3;
begin
  Clear;
  if Count = 0 then exit;
  LfsVecBounds(Samples, Count, Lo, Hi);
  X0 := Lo.X - Margin;
  Y0 := Lo.Y - Margin;
  X1 := Hi.X + Margin;
  Y1 := Hi.Y + Margin;
  MinZ := Lo.Z;
  FCell := Max(4, Max(X1 - X0, Y1 - Y0) / (MaxPoints - 1));
  FCols := Ceil((X1 - X0) / FCell) + 1;
  FRows := Ceil((Y1 - Y0) / FCell) + 1;
  FX0 := X0;
  FY0 := Y0;
  FFarZ := MinZ - 0.5 - Below;
  SetLength(FHeights, FCols * FRows);
  SetLength(Known, FCols * FRows);
  for i := 0 to High(Known) do
    Known[i] := 0;
  // Each sample at its nearest grid point, the lowest one counting
  for i := 0 to Count - 1 do
    begin
      x := Round((Samples[i].X - FX0) / FCell);
      y := Round((Samples[i].Y - FY0) / FCell);
      k := y * FCols + x;
      if (Known[k] = 0) or (Samples[i].Z - Below < FHeights[k]) then
        FHeights[k] := Samples[i].Z - Below;
      Known[k] := 1;
    end;
  FillGrid(FHeights, Known, FCols, FRows);
  // The outer part of the margin eases down to the plain
  FFade := Margin * 0.8;
  for y := 0 to FRows - 1 do
    for x := 0 to FCols - 1 do
      FHeights[y * FCols + x] := FFarZ + (FHeights[y * FCols + x] - FFarZ) * Inside(FX0 + x * FCell, FY0 + y * FCell);
  for i := 0 to Count - 1 do
    LowerTo(Samples[i].X, Samples[i].Y, Samples[i].Z - Below);
end;

// The cell X, Y is in (its first column and row) and where in it (0..1 each way); false outside
// the grid
function TLfsRace3DTerrain.CellAt(X, Y: Single; out Col, Row: Integer; out FX, FY: Single): boolean;
begin
  FX := (X - FX0) / FCell;
  FY := (Y - FY0) / FCell;
  Result := Valid and (FX >= 0) and (FY >= 0) and (FX <= FCols - 1) and (FY <= FRows - 1);
  if not Result then exit;
  Col := Min(Floor(FX), FCols - 2);
  Row := Min(Floor(FY), FRows - 2);
  FX := FX - Col;
  FY := FY - Row;
end;

// The whole cell of X, Y no higher than Z: its corners at most Z (its triangles lie between them)
procedure TLfsRace3DTerrain.LowerTo(X, Y, Z: Single);
var
  Col, Row, k: Integer;
  FX, FY: Single;
begin
  if not CellAt(X, Y, Col, Row, FX, FY) then exit;
  k := Row * FCols + Col;
  FHeights[k] := Min(FHeights[k], Z);
  FHeights[k + 1] := Min(FHeights[k + 1], Z);
  FHeights[k + FCols] := Min(FHeights[k + FCols], Z);
  FHeights[k + FCols + 1] := Min(FHeights[k + FCols + 1], Z);
end;

function TLfsRace3DTerrain.Inside(X, Y: Single): Single;
begin
  if not Valid then
    Result := 0
  else
    Result := Smoothstep(0, FFade, Min(Min(X - FX0, FX0 + (FCols - 1) * FCell - X),
      Min(Y - FY0, FY0 + (FRows - 1) * FCell - Y)));
end;

// On the triangles the mesh draws (BuildMesh: each cell cut from its first corner to the
// opposite one), so that what stands on the ground stands on what is seen
function TLfsRace3DTerrain.Height(X, Y: Single): Single;
var
  FX, FY: Single;
  i, j: Integer;
begin
  Result := FFarZ;
  if not CellAt(X, Y, i, j, FX, FY) then exit;
  if FX >= FY then
    Result := At(i, j) + FX * (At(i + 1, j) - At(i, j)) + FY * (At(i + 1, j + 1) - At(i + 1, j))
  else
    Result := At(i, j) + FY * (At(i, j + 1) - At(i, j)) + FX * (At(i + 1, j + 1) - At(i, j + 1));
end;

// Every grid point and its normal (from the slopes to its neighbours each way) once, then two
// triangles a cell; the rows of cells shared out among the meshes
procedure TLfsRace3DTerrain.BuildMeshes(Color: TLfsArgb);
var
  x, y, k: Integer;
  Mesh: TLfsRace3DMesh;
  P, N: TLfsVector3Array;
begin
  for k := 0 to High(FMeshes) do
    FMeshes[k].Clear;
  if not Valid then exit;
  SetLength(P, FCols * FRows);
  SetLength(N, FCols * FRows);
  for y := 0 to FRows - 1 do
    for x := 0 to FCols - 1 do
      begin
        k := y * FCols + x;
        P[k] := LfsVec3(FX0 + x * FCell, FY0 + y * FCell, FHeights[k]);
        N[k] := LfsVecNormalize(LfsVec3((At(x - 1, y) - At(x + 1, y)) / (2 * FCell),
          (At(x, y - 1) - At(x, y + 1)) / (2 * FCell), 1));
      end;
  for y := 0 to FRows - 2 do
    for x := 0 to FCols - 2 do
      begin
        Mesh := FMeshes[y * Length(FMeshes) div (FRows - 1)];
        k := y * FCols + x;
        Mesh.AddSmoothTriangle(P[k], P[k + 1], P[k + FCols + 1], N[k], N[k + 1], N[k + FCols + 1], Color);
        Mesh.AddSmoothTriangle(P[k], P[k + FCols + 1], P[k + FCols], N[k], N[k + FCols + 1], N[k + FCols], Color);
      end;
end;

{ TLfsRace3DTerrainBuild }

constructor TLfsRace3DTerrainBuild.Create(const Samples: TLfsVector3Array; Count: Integer;
  Margin, Below, TexScale, Mottle: Single; Color: TLfsArgb);
begin
  FSamples := Copy(Samples, 0, Count);
  FMargin := Margin;
  FBelow := Below;
  FColor := Color;
  FTerrain := TLfsRace3DTerrain.Create(TexScale, Mottle);
  inherited Create(false);
end;

destructor TLfsRace3DTerrainBuild.Destroy;
begin
  inherited; // waits for its end
  FTerrain.Free;
end;

procedure TLfsRace3DTerrainBuild.Execute;
begin
  try
    FTerrain.Build(FSamples, Length(FSamples), FMargin, FBelow);
    FTerrain.BuildMeshes(FColor);
  finally
    FDone := true;
  end;
end;

function TLfsRace3DTerrainBuild.Take: TLfsRace3DTerrain;
begin
  WaitFor;
  Result := FTerrain;
  FTerrain := nil;
end;

{ Scenery }

procedure LfsBuildDummyCar(Ball, Line: TLfsRace3DMesh);
const
  LineRadius = 0.07; // metres
  TipRadius = 0.22;
  White = $FFFFFFFF;
var
  Tip: TLfsVector3;
begin
  Tip := LfsVec3(0, LfsHeadingTip * LfsDummyCarRadius, LfsDummyCarRadius);
  Ball.AddBall(LfsVec3(0, 0, LfsDummyCarRadius), LfsDummyCarRadius, White, 16);
  Line.AddCylinder(LfsVec3(0, LfsDummyCarRadius, LfsDummyCarRadius), Tip, LineRadius, LineRadius, LfsArgbOf(clBlack));
  Line.AddBall(Tip, TipRadius, White, 8);
end;

procedure LfsBuildTree(Mesh: TLfsRace3DMesh; const Base: TLfsVector3; Height: Single; Seed: Integer);
const
  Segments = 7;
var
  Leaves: TColor;
  i, Layer: Integer;
  R, Z0, Z1, A0, A1, Trunk: Single;
  Apex: TLfsVector3;
  Color: TLfsArgb;
begin
  Trunk := Height * 0.025;
  Mesh.AddCylinder(Base, LfsVec3(Base.X, Base.Y, Base.Z + Height * 0.35), Trunk, Trunk * 0.7, LfsArgbOf($00284A6A), 6, false);
  Leaves := LfsBlendColor($00306A2C, $00285A48, (Seed mod 7) / 6);
  Color := LfsArgbOf(Leaves, 0.85 + (Seed mod 5) * 0.06);
  for Layer := 0 to 1 do
    begin
      R := Height * (0.30 - Layer * 0.08);
      Z0 := Base.Z + Height * (0.22 + Layer * 0.30);
      Z1 := Base.Z + Height * (0.70 + Layer * 0.30);
      Apex := LfsVec3(Base.X, Base.Y, Z1);
      for i := 0 to Segments - 1 do
        begin
          A0 := 2 * Pi * (i + Seed * 0.37) / Segments;
          A1 := 2 * Pi * (i + 1 + Seed * 0.37) / Segments;
          Mesh.AddTriangle(LfsVec3(Base.X + R * Cos(A0), Base.Y + R * Sin(A0), Z0),
            LfsVec3(Base.X + R * Cos(A1), Base.Y + R * Sin(A1), Z0), Apex, Color,
            LfsVec3(Cos((A0 + A1) / 2), Sin((A0 + A1) / 2), 0.4));
          Mesh.AddTriangle(LfsVec3(Base.X + R * Cos(A0), Base.Y + R * Sin(A0), Z0),
            LfsVec3(Base.X + R * Cos(A1), Base.Y + R * Sin(A1), Z0), LfsVec3(Base.X, Base.Y, Z0), Color,
            LfsVec3(0, 0, -1));
        end;
    end;
end;

procedure LfsBuildSky(Mesh: TLfsRace3DMesh; Horizon, Zenith: TColor);
const
  Segments = 24;
  // Elevations (degrees) of the rings: below the horizon too, so that no gap shows
  Rings: array[0..6] of Single = (-30, 0, 8, 20, 40, 65, 90);
var
  i, k: Integer;
  E0, E1, A0, A1: Single;
  C0, C1: TLfsArgb;

  // Pale at the horizon, deepening overhead
  function Sky(Elevation: Single): TLfsArgb;
  begin
    Result := LfsArgbOf(LfsBlendColor(Horizon, Zenith, Sqrt(Max(0, Elevation) / 90)));
  end;

begin
  for k := 0 to High(Rings) - 1 do
    begin
      E0 := DegToRad(Rings[k]);
      E1 := DegToRad(Rings[k + 1]);
      for i := 0 to Segments - 1 do
        begin
          A0 := 2 * Pi * i / Segments;
          A1 := 2 * Pi * (i + 1) / Segments;
          C0 := Sky(Rings[k]);
          C1 := Sky(Rings[k + 1]);
          // Each ring in its colour, blended between: unlit, so the normal is any
          Mesh.AddShadedTriangle(DirectionAt(E0, A0), DirectionAt(E0, A1), DirectionAt(E1, A1), C0, C0, C1, LfsVec3(0, 0, -1));
          Mesh.AddShadedTriangle(DirectionAt(E0, A0), DirectionAt(E1, A1), DirectionAt(E1, A0), C0, C1, C1, LfsVec3(0, 0, -1));
        end;
    end;
end;

{ Textures }

function Grey(L: Single; Alpha: Cardinal = 255): Cardinal;
var
  G: Cardinal;
begin
  G := Round(EnsureRange(L, 0, 1) * 255);
  Result := (Alpha shl 24) or (G shl 16) or (G shl 8) or G;
end;

procedure MakePixels(Kind: TLfsRace3DTexture; Size: Integer; var Pixels: TLfsRace3DPixels);
var
  X, Y: Integer;
  U, V, L, D: Single;
begin
  SetLength(Pixels, Size * Size);
  for Y := 0 to Size - 1 do
    for X := 0 to Size - 1 do
      begin
        U := X / Size;
        V := Y / Size;
        case Kind of
          rtGrass:
            begin
              // Tufts and blades only: larger patches would repeat with the texture (the
              // meshes' Mottle gives them, without repeats)
              L := 0.3 * Noise(U, V, 16, 2) + 0.7 * Noise(U, V, 64, 3);
              Pixels[Y * Size + X] := Grey(0.78 + 0.26 * L);
            end;
          rtAsphalt:
            begin
              // Fine grain, a few darker and lighter stones, faint patches
              L := 0.6 * Lattice(X, Y, 7) + 0.25 * Noise(U, V, 32, 8) + 0.15 * Noise(U, V, 4, 9);
              if Lattice(X, Y, 10) > 0.985 then L := L * 0.55;
              if Lattice(X, Y, 11) > 0.99 then L := L + 0.35;
              Pixels[Y * Size + X] := Grey(0.78 + 0.26 * L);
            end;
        else
          begin
            // Shadow: dark in the middle, fading out towards the edges
            D := Sqr(2 * U - 1) + Sqr(2 * V - 1);
            L := EnsureRange(1 - D, 0, 1);
            Pixels[Y * Size + X] := Grey(0, Round(255 * L * L));
          end;
        end;
      end;
end;

// The next smaller mipmap level: each pixel the average of four
procedure HalvePixels(var Pixels: TLfsRace3DPixels; var Size: Integer);
var
  Half, X, Y, k, Shift: Integer;
  Sum: Cardinal;
  Next: TLfsRace3DPixels;
begin
  Half := Max(1, Size div 2);
  SetLength(Next, Half * Half);
  for Y := 0 to Half - 1 do
    for X := 0 to Half - 1 do
      begin
        Next[Y * Half + X] := 0;
        for k := 0 to 3 do
          begin
            Shift := k * 8;
            Sum := ((Pixels[(2 * Y) * Size + 2 * X] shr Shift) and $FF) +
              ((Pixels[(2 * Y) * Size + 2 * X + 1] shr Shift) and $FF) +
              ((Pixels[(2 * Y + 1) * Size + 2 * X] shr Shift) and $FF) +
              ((Pixels[(2 * Y + 1) * Size + 2 * X + 1] shr Shift) and $FF);
            Next[Y * Half + X] := Next[Y * Half + X] or ((Sum div 4) shl Shift);
          end;
      end;
  Pixels := Next;
  Size := Half;
end;

function LfsTextureLevels(Kind: TLfsRace3DTexture): TLfsRace3DLevels;
var
  Size, Level: Integer;
  Pixels: TLfsRace3DPixels;
begin
  if Kind = rtShadow then Size := 64 else Size := 256;
  MakePixels(Kind, Size, Pixels);
  Level := 0;
  repeat
    if Level > 0 then HalvePixels(Pixels, Size);
    SetLength(Result, Level + 1);
    Result[Level].Width := Size;
    Result[Level].Height := Size;
    Result[Level].Pixels := Pixels;
    Inc(Level);
  until Size = 1;
end;

end.
