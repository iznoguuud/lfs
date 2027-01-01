{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRace3DD3D;

// The 3D race view's Direct3D 9 engine (TLfsRace3D.Engine reDirect3D)

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Graphics, Math, LfsTypes, LfsMath3D, LfsD3D9, LfsRace3DModels, LfsRace3DRender;

type
  // A windowed device on the view's window: a 24 bit depth buffer where the adapter can (16 bits
  // cannot keep a car apart from what lies just behind it when it is far away), 4x multisampled
  // where it can, hardware vertex processing where it can; the FPU keeps Delphi's precision.
  // Frames are presented at once: waiting for the display's refresh would hold the UI thread at
  // every frame of every view. A lost device (another program in full screen, a locked session)
  // is reset once it can be, and after a resize.
  TLfsRace3DD3DRenderer = class(TLfsRace3DRenderer)
  private
    FDevice: IDirect3DDevice9;
    FParams: TD3DPresentParameters;
    FLost: boolean;
    FStatesSet: boolean; // the device's lasting states are set (lost with every reset)
    function DeviceReady(Width, Height: Integer): boolean;
    procedure SetStates;
    procedure SetSampling(Filter, Mip, Address: Cardinal);
  protected
    function NewBuffer(Mesh: TLfsRace3DMesh): TObject; override;
    procedure DrawTriangles(Mesh: TLfsRace3DMesh); override;
    procedure StartPixels(Width, Height: Integer); override;
    procedure EndPixels; override;
  public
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
  // The meshes' vertices (TLfsRace3DVertex): position, normal, colour, texture coordinates
  MeshFVF = D3DFVF_XYZ or D3DFVF_NORMAL or D3DFVF_DIFFUSE or D3DFVF_TEX1;
  // The overlay's: pixels of the window, colour, texture coordinates
  ScreenFVF = D3DFVF_XYZRHW or D3DFVF_DIFFUSE or D3DFVF_TEX1;

type
  TScreenVertex = packed record
    X, Y, Z, RHW: Single;
    Color: TLfsArgb;
    U, V: Single;
  end;

  TD3DImage = class(TLfsRace3DImage)
    Texture: IDirect3DTexture9;
  end;

  TD3DBuffer = class
    Buffer: IDirect3DVertexBuffer9;
  end;

function TLfsRace3DD3DRenderer.Start: boolean;
const
  DepthFormats: array[0..1] of D3D_ENUM = (D3DFMT_D24X8, D3DFMT_D16);
var
  D3D: IDirect3D9;
  Depth: Integer;
  R: TRect;

  function TryCreate: boolean;
  begin
    Result := Succeeded(D3D.CreateDevice(D3DADAPTER_DEFAULT, D3DDEVTYPE_HAL, FWindow,
        D3DCREATE_HARDWARE_VERTEXPROCESSING or D3DCREATE_FPU_PRESERVE, @FParams, FDevice))
      or Succeeded(D3D.CreateDevice(D3DADAPTER_DEFAULT, D3DDEVTYPE_HAL, FWindow,
        D3DCREATE_SOFTWARE_VERTEXPROCESSING or D3DCREATE_FPU_PRESERVE, @FParams, FDevice));
  end;

begin
  Result := false;
  D3D := LfsDirect3D9;
  if D3D = nil then exit;
  GetClientRect(FWindow, R);
  FillChar(FParams, SizeOf(FParams), 0);
  FParams.BackBufferWidth := Max(1, R.Right);
  FParams.BackBufferHeight := Max(1, R.Bottom);
  FParams.BackBufferFormat := D3DFMT_X8R8G8B8;
  FParams.BackBufferCount := 1;
  FParams.SwapEffect := D3DSWAPEFFECT_DISCARD;
  FParams.hDeviceWindow := FWindow;
  FParams.Windowed := true;
  FParams.EnableAutoDepthStencil := true;
  FParams.PresentationInterval := D3DPRESENT_INTERVAL_IMMEDIATE;
  for Depth := 0 to High(DepthFormats) do
    begin
      FParams.AutoDepthStencilFormat := DepthFormats[Depth];
      FParams.MultiSampleType := D3DMULTISAMPLE_NONE;
      if Succeeded(D3D.CheckDeviceMultiSampleType(D3DADAPTER_DEFAULT, D3DDEVTYPE_HAL, D3DFMT_X8R8G8B8, true, D3DMULTISAMPLE_4_SAMPLES, nil))
        and Succeeded(D3D.CheckDeviceMultiSampleType(D3DADAPTER_DEFAULT, D3DDEVTYPE_HAL, DepthFormats[Depth], true, D3DMULTISAMPLE_4_SAMPLES, nil)) then
        FParams.MultiSampleType := D3DMULTISAMPLE_4_SAMPLES;
      Result := TryCreate;
      if not Result and (FParams.MultiSampleType <> D3DMULTISAMPLE_NONE) then
        begin
          FParams.MultiSampleType := D3DMULTISAMPLE_NONE;
          Result := TryCreate;
        end;
      if Result then break;
    end;
  // The first frame after the device was made can be lost: one more follows
  if Result then InvalidateRect(FWindow, nil, false);
end;

// Reset after a resize or once a lost device can be; false: lost now
function TLfsRace3DD3DRenderer.DeviceReady(Width, Height: Integer): boolean;
begin
  Result := false;
  if FLost or (Integer(FParams.BackBufferWidth) <> Width) or (Integer(FParams.BackBufferHeight) <> Height) then
    begin
      if FDevice.TestCooperativeLevel = D3DERR_DEVICELOST then
        begin
          FLost := true;
          exit;
        end;
      FParams.BackBufferWidth := Width;
      FParams.BackBufferHeight := Height;
      FLost := Failed(FDevice.Reset(@FParams));
      if FLost then exit;
      FStatesSet := false;
    end;
  Result := true;
end;

function TLfsRace3DD3DRenderer.BeginFrame(Width, Height: Integer; Background: TColor): boolean;
begin
  Result := inherited BeginFrame(Width, Height, Background) and DeviceReady(Width, Height);
  if not Result then exit;
  FDevice.Clear(0, nil, D3DCLEAR_TARGET or D3DCLEAR_ZBUFFER, LfsArgbOf(Background), 1, 0);
  Result := Succeeded(FDevice.BeginScene);
  if not Result then exit;
  if not FStatesSet then SetStates;
  FDevice.SetFVF(MeshFVF);
end;

procedure TLfsRace3DD3DRenderer.EndFrame;
begin
  FDevice.EndScene;
  if FDevice.Present(nil, nil, 0, nil) = D3DERR_DEVICELOST then
    FLost := true;
end;

// The states that stay until the device is reset: the light, normals normalized again (larger
// cars from above), linear haze, depth on, no blending, the world's sampling
procedure TLfsRace3DD3DRenderer.SetStates;
var
  Light: TD3DLight9;
begin
  FDevice.SetRenderState(D3DRS_CULLMODE, D3DCULL_NONE);
  FDevice.SetRenderState(D3DRS_MULTISAMPLEANTIALIAS, 1);
  FDevice.SetRenderState(D3DRS_SRCBLEND, D3DBLEND_SRCALPHA);
  FDevice.SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
  FDevice.SetRenderState(D3DRS_FOGTABLEMODE, D3DFOG_LINEAR);
  FrameStates;
  FillChar(Light, SizeOf(Light), 0);
  Light.Type_ := D3DLIGHT_DIRECTIONAL;
  Light.Diffuse := LfsRace3DSunColor;
  Light.Specular := LfsRace3DSunShine;
  Light.Direction := LfsRace3DSun;
  FDevice.SetLight(0, @Light);
  FDevice.LightEnable(0, true);
  FDevice.SetRenderState(D3DRS_AMBIENT, LfsArgbOf(LfsRace3DSkyLight));
  FDevice.SetRenderState(D3DRS_SPECULARMATERIALSOURCE, D3DMCS_MATERIAL);
  FDevice.SetRenderState(D3DRS_NORMALIZENORMALS, 1);
  FDevice.SetTextureStageState(0, D3DTSS_COLORARG1, D3DTA_DIFFUSE);
  FDevice.SetTextureStageState(0, D3DTSS_COLORARG2, D3DTA_TEXTURE);
  FDevice.SetTextureStageState(0, D3DTSS_ALPHAARG1, D3DTA_DIFFUSE);
  FDevice.SetTextureStageState(0, D3DTSS_ALPHAARG2, D3DTA_TEXTURE);
  SetSampling(D3DTEXF_LINEAR, D3DTEXF_LINEAR, D3DTADDRESS_WRAP);
  FStatesSet := true;
end;

procedure TLfsRace3DD3DRenderer.SetSampling(Filter, Mip, Address: Cardinal);
begin
  FDevice.SetSamplerState(0, D3DSAMP_MINFILTER, Filter);
  FDevice.SetSamplerState(0, D3DSAMP_MAGFILTER, Filter);
  FDevice.SetSamplerState(0, D3DSAMP_MIPFILTER, Mip);
  FDevice.SetSamplerState(0, D3DSAMP_ADDRESSU, Address);
  FDevice.SetSamplerState(0, D3DSAMP_ADDRESSV, Address);
end;

procedure TLfsRace3DD3DRenderer.SetCamera(const View: TLfsMatrix; Fov, Aspect, ZNear, ZFar: Single);
var
  Proj: TLfsMatrix;
begin
  Proj := LfsMatPerspective(Fov, Aspect, ZNear, ZFar);
  FDevice.SetTransform(D3DTS_VIEW, @View);
  FDevice.SetTransform(D3DTS_PROJECTION, @Proj);
end;

procedure TLfsRace3DD3DRenderer.SetWorld(const World: TLfsMatrix);
begin
  FDevice.SetTransform(D3DTS_WORLD, @World);
end;

procedure TLfsRace3DD3DRenderer.SetFog(Color: TColor; Start, Stop: Single);
begin
  FDevice.SetRenderState(D3DRS_FOGCOLOR, LfsArgbOf(Color));
  FDevice.SetRenderState(D3DRS_FOGSTART, D3DFloatState(Start));
  FDevice.SetRenderState(D3DRS_FOGEND, D3DFloatState(Stop));
end;

procedure TLfsRace3DD3DRenderer.SetFogOn(On: boolean);
begin
  FDevice.SetRenderState(D3DRS_FOGENABLE, Ord(On));
end;

procedure TLfsRace3DD3DRenderer.SetDepth(Test, Write: boolean);
begin
  FDevice.SetRenderState(D3DRS_ZENABLE, Ord(Test));
  FDevice.SetRenderState(D3DRS_ZWRITEENABLE, Ord(Write));
end;

procedure TLfsRace3DD3DRenderer.SetBlend(On: boolean);
begin
  FDevice.SetRenderState(D3DRS_ALPHABLENDENABLE, Ord(On));
end;

procedure TLfsRace3DD3DRenderer.SetSurface(Surface: TLfsRace3DSurface);
var
  Material: TD3DMaterial9;
  Source: DWORD;
begin
  FDevice.SetRenderState(D3DRS_LIGHTING, Ord(Surface <> sfUnlit));
  FDevice.SetRenderState(D3DRS_SPECULARENABLE, Ord(Surface = sfPaint));
  if Surface = sfPaint then Source := D3DMCS_MATERIAL else Source := D3DMCS_COLOR1;
  FDevice.SetRenderState(D3DRS_DIFFUSEMATERIALSOURCE, Source);
  FDevice.SetRenderState(D3DRS_AMBIENTMATERIALSOURCE, Source);
  if Surface = sfPaint then exit;
  FillChar(Material, SizeOf(Material), 0);
  FDevice.SetMaterial(@Material);
end;

procedure TLfsRace3DD3DRenderer.SetPaint(Paint: TColor);
var
  Material: TD3DMaterial9;
begin
  FillChar(Material, SizeOf(Material), 0);
  Material.Diffuse := LfsColorF(Paint);
  Material.Ambient := Material.Diffuse;
  Material.Specular := LfsRace3DPaintShine;
  Material.Power := LfsRace3DPaintPower;
  FDevice.SetMaterial(@Material);
end;

procedure TLfsRace3DD3DRenderer.UseImage(Image: TLfsRace3DImage);
const
  Ops: array[boolean] of Cardinal = (D3DTOP_SELECTARG1, D3DTOP_MODULATE);
begin
  if Image <> nil then
    FDevice.SetTexture(0, TD3DImage(Image).Texture)
  else
    FDevice.SetTexture(0, nil);
  FDevice.SetTextureStageState(0, D3DTSS_COLOROP, Ops[Image <> nil]);
  FDevice.SetTextureStageState(0, D3DTSS_ALPHAOP, Ops[Image <> nil]);
end;

// The sampling is the device's, not the texture's: the world's, or the overlay's (StartPixels)
function TLfsRace3DD3DRenderer.NewImage(const Levels: TLfsRace3DLevels; Repeating: boolean): TLfsRace3DImage;
var
  Texture: IDirect3DTexture9;
  Locked: TD3DLockedRect;
  Level, Row: Integer;
begin
  Result := nil;
  if Failed(FDevice.CreateTexture(Levels[0].Width, Levels[0].Height, Length(Levels), 0, D3DFMT_A8R8G8B8,
    D3DPOOL_MANAGED, Texture, nil)) then exit;
  for Level := 0 to High(Levels) do
    with Levels[Level] do
      begin
        if Failed(Texture.LockRect(Level, Locked, nil, 0)) then exit;
        for Row := 0 to Height - 1 do
          Move(Pixels[Row * Width], (PAnsiChar(Locked.pBits) + Row * Locked.Pitch)^, Width * 4);
        Texture.UnlockRect(Level);
      end;
  Result := TD3DImage.Create;
  TD3DImage(Result).Texture := Texture;
end;

function TLfsRace3DD3DRenderer.NewBuffer(Mesh: TLfsRace3DMesh): TObject;
var
  Buffer: IDirect3DVertexBuffer9;
  Data: Pointer;
  Size: Integer;
begin
  Result := nil;
  Size := Mesh.Count * SizeOf(TLfsRace3DVertex);
  if Failed(FDevice.CreateVertexBuffer(Size, D3DUSAGE_WRITEONLY, MeshFVF, D3DPOOL_MANAGED, Buffer, nil))
    or Failed(Buffer.Lock(0, 0, Data, 0)) then exit;
  Move(Mesh.Vertices[0], Data^, Size);
  Buffer.Unlock;
  Result := TD3DBuffer.Create;
  TD3DBuffer(Result).Buffer := Buffer;
end;

// In pieces of at most 20000 triangles: every device draws that many in one call
procedure TLfsRace3DD3DRenderer.DrawTriangles(Mesh: TLfsRace3DMesh);
const
  MaxTriangles = 20000;
var
  First, Triangles: Integer;
  Buffered: boolean;
begin
  Buffered := Mesh.Buffer <> nil;
  if Buffered then
    FDevice.SetStreamSource(0, TD3DBuffer(Mesh.Buffer).Buffer, 0, SizeOf(TLfsRace3DVertex));
  First := 0;
  repeat
    Triangles := Min(MaxTriangles, (Mesh.Count - First) div 3);
    if Triangles = 0 then break;
    if Buffered then
      FDevice.DrawPrimitive(D3DPT_TRIANGLELIST, First, Triangles)
    else
      FDevice.DrawPrimitiveUP(D3DPT_TRIANGLELIST, Triangles, @Mesh.Vertices[First], SizeOf(TLfsRace3DVertex));
    Inc(First, Triangles * 3);
  until false;
end;

procedure TLfsRace3DD3DRenderer.StartPixels(Width, Height: Integer);
begin
  SetSampling(D3DTEXF_POINT, D3DTEXF_NONE, D3DTADDRESS_CLAMP);
  FDevice.SetFVF(ScreenFVF);
end;

procedure TLfsRace3DD3DRenderer.EndPixels;
begin
  SetSampling(D3DTEXF_LINEAR, D3DTEXF_LINEAR, D3DTADDRESS_WRAP);
  FDevice.SetFVF(MeshFVF);
end;

procedure TLfsRace3DD3DRenderer.DrawScreenQuad(X0, Y0, X1, Y1: Single; Color: TLfsArgb; U1, V1: Single);
var
  V: array[0..3] of TScreenVertex;

  procedure Corner(i: Integer; X, Y, U, TV: Single);
  begin
    // Pixel centres are at whole coordinates: half a pixel back puts texels on pixels
    V[i].X := X - 0.5;
    V[i].Y := Y - 0.5;
    V[i].Z := 0;
    V[i].RHW := 1;
    V[i].Color := Color;
    V[i].U := U;
    V[i].V := TV;
  end;

begin
  Corner(0, X0, Y0, 0, 0);
  Corner(1, X1, Y0, U1, 0);
  Corner(2, X0, Y1, 0, V1);
  Corner(3, X1, Y1, U1, V1);
  FDevice.DrawPrimitiveUP(D3DPT_TRIANGLESTRIP, 2, @V[0], SizeOf(TScreenVertex));
end;

end.
