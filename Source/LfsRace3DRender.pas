{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRace3DRender;

// The engines of the 3D race view (TLfsRace3D): what the view asks of an engine, whichever draws
// it (Direct3D 9: LfsRace3DD3D, OpenGL: LfsRace3DGL), and the light they share. The view decides
// what is drawn and in which states; an engine only carries the states and draws.

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Graphics, LfsTypes, LfsMath3D, LfsRace3DModels;

type
  TLfsRace3DEngine = (reDirect3D, reOpenGL);

  // How a surface is lit: the track and scenery by the sun, the vertex colours their material;
  // unlit (sky, shadows, marker, overlay); a car's paint (SetPaint's colour, shiny)
  TLfsRace3DSurface = (sfWorld, sfUnlit, sfPaint);

  // A texture of an engine, made by NewImage; freed before its engine
  TLfsRace3DImage = class
  end;

  // Draws the frames of a view on its window. A state stays as it was set; a frame starts with
  // depth tested and written, haze on and no blending, and what changes them for a part of the
  // frame sets them back. Images and mesh buffers are freed before the engine.
  TLfsRace3DRenderer = class
  private
    FWidth, FHeight: Integer;
  protected
    FWindow: HWND;
    // A buffer of a large mesh's vertices, kept by the engine; nil where none can be made
    function NewBuffer(Mesh: TLfsRace3DMesh): TObject; virtual; abstract;
    // The mesh's triangles, from its Buffer where it has one
    procedure DrawTriangles(Mesh: TLfsRace3DMesh); virtual; abstract;
    // Drawing in pixels of the frame, and back to the camera (BeginOverlay, EndOverlay)
    procedure StartPixels(Width, Height: Integer); virtual; abstract;
    procedure EndPixels; virtual; abstract;
    // A frame's states: depth tested and written, no blending, haze on
    procedure FrameStates;
  public
    constructor Create(Window: HWND); virtual;
    // Ready to draw on the window; false: the engine is not available here
    function Start: boolean; virtual; abstract;
    // A frame of Width x Height pixels, cleared to Background; false: none now (a lost device)
    function BeginFrame(Width, Height: Integer; Background: TColor): boolean; virtual;
    // Shows the frame
    procedure EndFrame; virtual; abstract;
    // The camera: View from the world to the camera, a right-handed perspective of a vertical
    // field of view Fov (radians), between ZNear and ZFar metres
    procedure SetCamera(const View: TLfsMatrix; Fov, Aspect, ZNear, ZFar: Single); virtual; abstract;
    // From the coordinates of what is drawn next to the world
    procedure SetWorld(const World: TLfsMatrix); virtual; abstract;
    // Haze from Start metres on, Color at Stop metres
    procedure SetFog(Color: TColor; Start, Stop: Single); virtual; abstract;
    procedure SetFogOn(On: boolean); virtual; abstract;
    procedure SetDepth(Test, Write: boolean); virtual; abstract;
    // Blending by the alpha of what is drawn
    procedure SetBlend(On: boolean); virtual; abstract;
    procedure SetSurface(Surface: TLfsRace3DSurface); virtual; abstract;
    // The colour of sfPaint
    procedure SetPaint(Paint: TColor); virtual; abstract;
    // The texture that tints the vertex colours; nil: the colours as they are
    procedure UseImage(Image: TLfsRace3DImage); virtual; abstract;
    // A texture of Levels (an image and its mipmaps); Repeating: tiled and mipmapped (the
    // world's), else clamped and sampled texel for pixel (the overlay's); nil if it cannot be made
    function NewImage(const Levels: TLfsRace3DLevels; Repeating: boolean): TLfsRace3DImage; virtual; abstract;
    // The buffer of a large mesh that has none yet, made on its first draw otherwise; false: nothing to make
    function Prepare(Mesh: TLfsRace3DMesh): boolean;
    procedure DrawMesh(Mesh: TLfsRace3DMesh);
    // Over the frame in its pixels: no depth, no haze, blended, unlit; the textures sampled texel
    // for pixel. EndOverlay sets the frame's states back.
    procedure BeginOverlay;
    // A rectangle of pixels X0, Y0 to X1, Y1 (whole pixels: the image's texels on the pixels), the
    // image's U, V from 0, 0 to U1, V1 over it
    procedure DrawScreenQuad(X0, Y0, X1, Y1: Single; Color: TLfsArgb; U1, V1: Single); virtual; abstract;
    procedure EndOverlay;
  end;
  TLfsRace3DRendererClass = class of TLfsRace3DRenderer;

const
  LfsRace3DEngineNames: array[TLfsRace3DEngine] of string = ('Direct3D 9', 'OpenGL');
  // The light: the sun high in the south west, a little warm, and a bluish light of the sky in
  // the shade; the paint's highlights
  LfsRace3DSunColor: TLfsColorF = (R: 0.80; G: 0.78; B: 0.72; A: 1);
  LfsRace3DSunShine: TLfsColorF = (R: 0.7; G: 0.7; B: 0.7; A: 1);
  LfsRace3DSkyLight: TColor = $00786C64;
  LfsRace3DPaintShine: TLfsColorF = (R: 0.65; G: 0.65; B: 0.65; A: 1);
  LfsRace3DPaintPower = 36;

// The way the sunlight goes, a unit vector
function LfsRace3DSun: TLfsVector3;

implementation

function LfsRace3DSun: TLfsVector3;
begin
  Result := LfsVecNormalize(LfsVec3(0.45, 0.55, -0.70));
end;

{ TLfsRace3DRenderer }

constructor TLfsRace3DRenderer.Create(Window: HWND);
begin
  inherited Create;
  FWindow := Window;
end;

function TLfsRace3DRenderer.BeginFrame(Width, Height: Integer; Background: TColor): boolean;
begin
  FWidth := Width;
  FHeight := Height;
  Result := true;
end;

function TLfsRace3DRenderer.Prepare(Mesh: TLfsRace3DMesh): boolean;
begin
  Result := (Mesh.Buffer = nil) and (Mesh.Count >= LfsRace3DBufferedVertices);
  if not Result then exit;
  Mesh.Buffer := NewBuffer(Mesh);
  Result := Mesh.Buffer <> nil;
end;

procedure TLfsRace3DRenderer.DrawMesh(Mesh: TLfsRace3DMesh);
begin
  if Mesh.Count < 3 then exit;
  Prepare(Mesh);
  DrawTriangles(Mesh);
end;

procedure TLfsRace3DRenderer.BeginOverlay;
begin
  SetDepth(false, false);
  SetFogOn(false);
  SetBlend(true);
  SetSurface(sfUnlit);
  StartPixels(FWidth, FHeight);
end;

procedure TLfsRace3DRenderer.EndOverlay;
begin
  EndPixels;
  FrameStates;
end;

procedure TLfsRace3DRenderer.FrameStates;
begin
  SetDepth(true, true);
  SetBlend(false);
  SetFogOn(true);
end;

end.
