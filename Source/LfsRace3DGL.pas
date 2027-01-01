{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRace3DGL;

// The 3D race view's OpenGL engine (TLfsRace3D.Engine reOpenGL): OpenGL 1.1's fixed functions,
// lit and hazed as Direct3D's engine is

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Graphics, Math, LfsTypes, LfsOpenGL, LfsMath3D, LfsRace3DModels, LfsRace3DRender;

type
  // A context of the view's window with a 24 bit depth buffer, 4x multisampled where the driver
  // can. A large mesh is a display list. Several views take turns with their contexts: each
  // frame, and each image or list freed, makes its context current first.
  TLfsRace3DGLRenderer = class(TLfsRace3DRenderer)
  private
    FContext: TLfsGLContext;
    FView, FProj: TLfsMatrix;
    procedure Emit(Mesh: TLfsRace3DMesh);
    procedure LoadCamera;
  protected
    function NewBuffer(Mesh: TLfsRace3DMesh): TObject; override;
    procedure DrawTriangles(Mesh: TLfsRace3DMesh); override;
    procedure StartPixels(Width, Height: Integer); override;
    procedure EndPixels; override;
  public
    destructor Destroy; override;
    function Start: boolean; override;
    function BeginFrame(Width, Height: Integer; Background: TColor): boolean; override;
    procedure EndFrame; override;
    procedure SetCamera(const View: TLfsMatrix; Fov, Aspect, ZNear, ZFar: Single); override;
    procedure SetWorld(const World: TLfsMatrix); override;
    procedure SetFog(Color: TColor; Start, Stop: Single); override;
    procedure SetFogOn(On: boolean); override;
    procedure SetDepth(Test, Write: boolean); override;
    procedure SetBlend(On: boolean); override;
    procedure SetSurface(Surface: TLfsRace3DSurface); override;
    procedure SetPaint(Paint: TColor); override;
    procedure UseImage(Image: TLfsRace3DImage); override;
    function NewImage(const Levels: TLfsRace3DLevels; Repeating: boolean): TLfsRace3DImage; override;
    procedure DrawScreenQuad(X0, Y0, X1, Y1: Single; Color: TLfsArgb; U1, V1: Single); override;
  end;

implementation

const
  NoShine: TLfsColorF = (R: 0; G: 0; B: 0; A: 1);

type
  TGLImage = class(TLfsRace3DImage)
    Context: TLfsGLContext;
    Texture: GLuint;
    destructor Destroy; override;
  end;

  TGLList = class
    Context: TLfsGLContext;
    List: GLuint;
    destructor Destroy; override;
  end;

destructor TGLImage.Destroy;
begin
  Context.MakeCurrent;
  glDeleteTextures(1, @Texture);
  inherited;
end;

destructor TGLList.Destroy;
begin
  Context.MakeCurrent;
  glDeleteLists(List, 1);
  inherited;
end;

procedure Switch(Cap: GLenum; On: boolean);
begin
  if On then glEnable(Cap) else glDisable(Cap);
end;

// An ARGB colour as the current colour
procedure ColorARGB(Color: TLfsArgb);
begin
  glColor4ub(Byte(Color shr 16), Byte(Color shr 8), Byte(Color), Byte(Color shr 24));
end;

{ TLfsRace3DGLRenderer }

destructor TLfsRace3DGLRenderer.Destroy;
begin
  FContext.Free;
  inherited;
end;

// The states that stay: the light, normals normalized again (larger cars from above), the
// vertex colours as the world's material, linear haze, depth on, textures tinting the colours
function TLfsRace3DGLRenderer.Start: boolean;
var
  Sky: TLfsColorF;
  One: GLfloat;
begin
  FContext := TLfsGLContext.Create(FWindow, 24);
  Result := FContext.Valid;
  if not Result then exit;
  if FContext.Multisample then glEnable(GL_MULTISAMPLE_ARB);
  glDepthFunc(GL_LEQUAL);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glFogi(GL_FOG_MODE, GL_LINEAR);
  FrameStates;
  glEnable(GL_NORMALIZE);
  glEnable(GL_LIGHT0);
  glLightfv(GL_LIGHT0, GL_DIFFUSE, @LfsRace3DSunColor);
  glLightfv(GL_LIGHT0, GL_SPECULAR, @LfsRace3DSunShine);
  Sky := LfsColorF(LfsRace3DSkyLight);
  glLightModelfv(GL_LIGHT_MODEL_AMBIENT, @Sky);
  // Highlights as Direct3D's: towards the camera, not along its axis
  One := 1;
  glLightModelfv(GL_LIGHT_MODEL_LOCAL_VIEWER, @One);
  glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
  glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);
end;

function TLfsRace3DGLRenderer.BeginFrame(Width, Height: Integer; Background: TColor): boolean;
var
  C: TLfsColorF;
begin
  Result := inherited BeginFrame(Width, Height, Background);
  FContext.MakeCurrent;
  glViewport(0, 0, Width, Height);
  C := LfsColorF(Background);
  glClearColor(C.R, C.G, C.B, 1);
  glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);
end;

procedure TLfsRace3DGLRenderer.EndFrame;
begin
  FContext.SwapBuffers;
end;

// The projection, and the view with the sun in it (a light's position is in the coordinates of
// the matrix it is set with)
procedure TLfsRace3DGLRenderer.LoadCamera;
var
  Sun: TLfsVector3;
  Toward: array[0..3] of GLfloat;
begin
  glMatrixMode(GL_PROJECTION);
  glLoadMatrixf(@FProj);
  glMatrixMode(GL_MODELVIEW);
  glLoadMatrixf(@FView);
  Sun := LfsRace3DSun;
  Toward[0] := -Sun.X;
  Toward[1] := -Sun.Y;
  Toward[2] := -Sun.Z;
  Toward[3] := 0; // directional
  glLightfv(GL_LIGHT0, GL_POSITION, @Toward);
end;

procedure TLfsRace3DGLRenderer.SetCamera(const View: TLfsMatrix; Fov, Aspect, ZNear, ZFar: Single);
begin
  FView := View;
  FProj := LfsMatPerspective(Fov, Aspect, ZNear, ZFar, cdMinusOneToOne);
  LoadCamera;
end;

procedure TLfsRace3DGLRenderer.SetWorld(const World: TLfsMatrix);
begin
  glLoadMatrixf(@FView);
  glMultMatrixf(@World);
end;

procedure TLfsRace3DGLRenderer.SetFog(Color: TColor; Start, Stop: Single);
var
  C: TLfsColorF;
begin
  C := LfsColorF(Color);
  glFogfv(GL_FOG_COLOR, @C);
  glFogf(GL_FOG_START, Start);
  glFogf(GL_FOG_END, Stop);
end;

procedure TLfsRace3DGLRenderer.SetFogOn(On: boolean);
begin
  Switch(GL_FOG, On);
end;

procedure TLfsRace3DGLRenderer.SetDepth(Test, Write: boolean);
begin
  Switch(GL_DEPTH_TEST, Test);
  glDepthMask(Write);
end;

procedure TLfsRace3DGLRenderer.SetBlend(On: boolean);
begin
  Switch(GL_BLEND, On);
end;

procedure TLfsRace3DGLRenderer.SetSurface(Surface: TLfsRace3DSurface);
begin
  Switch(GL_LIGHTING, Surface <> sfUnlit);
  Switch(GL_COLOR_MATERIAL, Surface <> sfPaint);
  if Surface <> sfPaint then
    glMaterialfv(GL_FRONT_AND_BACK, GL_SPECULAR, @NoShine);
end;

procedure TLfsRace3DGLRenderer.SetPaint(Paint: TColor);
var
  C: TLfsColorF;
begin
  C := LfsColorF(Paint);
  glMaterialfv(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE, @C);
  glMaterialfv(GL_FRONT_AND_BACK, GL_SPECULAR, @LfsRace3DPaintShine);
  glMaterialf(GL_FRONT_AND_BACK, GL_SHININESS, LfsRace3DPaintPower);
end;

procedure TLfsRace3DGLRenderer.UseImage(Image: TLfsRace3DImage);
begin
  Switch(GL_TEXTURE_2D, Image <> nil);
  if Image <> nil then
    glBindTexture(GL_TEXTURE_2D, TGLImage(Image).Texture);
end;

// The pixels' ARGB in memory is OpenGL's BGRA
function TLfsRace3DGLRenderer.NewImage(const Levels: TLfsRace3DLevels; Repeating: boolean): TLfsRace3DImage;
var
  Level: Integer;
begin
  FContext.MakeCurrent;
  Result := TGLImage.Create;
  TGLImage(Result).Context := FContext;
  if Repeating then
    TGLImage(Result).Texture := LfsGLNewTexture(GL_LINEAR_MIPMAP_LINEAR, GL_LINEAR, GL_REPEAT)
  else
    TGLImage(Result).Texture := LfsGLNewTexture(GL_NEAREST, GL_NEAREST, GL_CLAMP);
  for Level := 0 to High(Levels) do
    with Levels[Level] do
      glTexImage2D(GL_TEXTURE_2D, Level, GL_RGBA, Width, Height, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, @Pixels[0]);
end;

procedure TLfsRace3DGLRenderer.Emit(Mesh: TLfsRace3DMesh);
var
  i: Integer;
begin
  glBegin(GL_TRIANGLES);
  for i := 0 to Mesh.Count div 3 * 3 - 1 do
    with Mesh.Vertices[i] do
      begin
        ColorARGB(Color);
        glNormal3f(NX, NY, NZ);
        glTexCoord2f(U, V);
        glVertex3f(X, Y, Z);
      end;
  glEnd;
end;

function TLfsRace3DGLRenderer.NewBuffer(Mesh: TLfsRace3DMesh): TObject;
var
  List: GLuint;
begin
  Result := nil;
  FContext.MakeCurrent; // Prepare comes before the frame
  List := glGenLists(1);
  if List = 0 then exit;
  glNewList(List, GL_COMPILE);
  Emit(Mesh);
  glEndList;
  Result := TGLList.Create;
  TGLList(Result).Context := FContext;
  TGLList(Result).List := List;
end;

procedure TLfsRace3DGLRenderer.DrawTriangles(Mesh: TLfsRace3DMesh);
begin
  if Mesh.Buffer <> nil then
    glCallList(TGLList(Mesh.Buffer).List)
  else
    Emit(Mesh);
end;

procedure TLfsRace3DGLRenderer.StartPixels(Width, Height: Integer);
begin
  LfsGLPixelView(Width, Height);
end;

procedure TLfsRace3DGLRenderer.EndPixels;
begin
  LoadCamera;
end;

// Pixel edges at whole coordinates: a texel on each pixel as it is
procedure TLfsRace3DGLRenderer.DrawScreenQuad(X0, Y0, X1, Y1: Single; Color: TLfsArgb; U1, V1: Single);
begin
  ColorARGB(Color);
  glBegin(GL_QUADS);
  glTexCoord2f(0, 0);
  glVertex2f(X0, Y0);
  glTexCoord2f(U1, 0);
  glVertex2f(X1, Y0);
  glTexCoord2f(U1, V1);
  glVertex2f(X1, Y1);
  glTexCoord2f(0, V1);
  glVertex2f(X0, Y1);
  glEnd;
end;

end.
