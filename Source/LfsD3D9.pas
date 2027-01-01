{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsD3D9;

// Direct3D 9 for the 3D race view's Direct3D engine (LfsRace3DD3D), for every Delphi version
// (Delphi 7 included): the interfaces, records and constants the engine uses. Its vectors,
// matrices and colours are the engine-neutral ones of LfsMath3D and LfsTypes (the same memory as
// D3DVECTOR, D3DMATRIX and D3DCOLORVALUE); D3DX is not used (a separate, versioned DLL).
//
// A COM call goes through the method's slot in the interface, so every method up to the last
// one used is declared, in the order of the SDK header (d3d9.h). Methods the view does not call
// are placeholders: a leading underscore and no parameters; they keep the slots in place and are
// never called. Records are passed by pointer, as in the header.
//
// d3d9.dll is loaded on first use, not when the program starts: a program still starts where
// Direct3D 9 is missing, and LfsD3D9Available tells.

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Math, LfsTypes, LfsMath3D;

const
  D3D_SDK_VERSION = 32;
  D3DADAPTER_DEFAULT = 0;
  D3DDEVTYPE_HAL = 1;

  D3DCREATE_FPU_PRESERVE = $00000002; // the FPU keeps Delphi's double / extended precision
  D3DCREATE_SOFTWARE_VERTEXPROCESSING = $00000020;
  D3DCREATE_HARDWARE_VERTEXPROCESSING = $00000040;

  D3DFMT_A8R8G8B8 = 21;
  D3DFMT_X8R8G8B8 = 22;
  D3DFMT_D24X8 = 77;
  D3DFMT_D16 = 80;
  // Compressed textures (DDS files): 'DXT1', 'DXT3', 'DXT5' as four characters

  D3DSWAPEFFECT_DISCARD = 1;
  D3DPRESENT_INTERVAL_IMMEDIATE = $80000000; // no wait for the display's refresh
  D3DMULTISAMPLE_NONE = 0;
  D3DMULTISAMPLE_4_SAMPLES = 4;
  D3DPOOL_MANAGED = 1; // kept by Direct3D: survives a device reset
  D3DUSAGE_WRITEONLY = $00000008;

  D3DCLEAR_TARGET = $00000001;
  D3DCLEAR_ZBUFFER = $00000002;

  D3DTS_VIEW = 2;
  D3DTS_PROJECTION = 3;
  D3DTS_WORLD = 256;

  D3DRS_ZENABLE = 7;
  D3DRS_ZWRITEENABLE = 14;
  D3DRS_SRCBLEND = 19;
  D3DRS_DESTBLEND = 20;
  D3DRS_CULLMODE = 22;
  D3DRS_ALPHABLENDENABLE = 27;
  D3DRS_FOGENABLE = 28;
  D3DRS_FOGCOLOR = 34;
  D3DRS_FOGTABLEMODE = 35;
  D3DRS_FOGSTART = 36;
  D3DRS_FOGEND = 37;
  D3DRS_SPECULARENABLE = 29;
  D3DRS_LIGHTING = 137;
  D3DRS_AMBIENT = 139;
  D3DRS_NORMALIZENORMALS = 143;
  D3DRS_DIFFUSEMATERIALSOURCE = 145;
  D3DRS_SPECULARMATERIALSOURCE = 146;
  D3DRS_AMBIENTMATERIALSOURCE = 147;
  D3DRS_MULTISAMPLEANTIALIAS = 161;
  D3DMCS_MATERIAL = 0;
  D3DMCS_COLOR1 = 1; // the vertex's diffuse colour
  D3DLIGHT_DIRECTIONAL = 3;

  D3DCULL_NONE = 1;
  D3DBLEND_SRCALPHA = 5;
  D3DBLEND_INVSRCALPHA = 6;
  D3DFOG_LINEAR = 3;

  D3DTSS_COLOROP = 1;
  D3DTSS_COLORARG1 = 2;
  D3DTSS_COLORARG2 = 3;
  D3DTSS_ALPHAOP = 4;
  D3DTSS_ALPHAARG1 = 5;
  D3DTSS_ALPHAARG2 = 6;
  D3DTOP_DISABLE = 1;
  D3DTOP_SELECTARG1 = 2;
  D3DTOP_SELECTARG2 = 3;
  D3DTOP_MODULATE = 4;
  D3DTA_DIFFUSE = 0;
  D3DTA_TEXTURE = 2;

  D3DSAMP_ADDRESSU = 1;
  D3DSAMP_ADDRESSV = 2;
  D3DSAMP_MAGFILTER = 5;
  D3DSAMP_MINFILTER = 6;
  D3DSAMP_MIPFILTER = 7;
  D3DSAMP_MAXANISOTROPY = 10;
  D3DTEXF_NONE = 0;
  D3DTEXF_POINT = 1;
  D3DTEXF_LINEAR = 2;
  D3DTEXF_ANISOTROPIC = 3;
  D3DTADDRESS_WRAP = 1;
  D3DTADDRESS_CLAMP = 3;
  D3DPT_LINELIST = 2;
  D3DPT_TRIANGLELIST = 4;
  D3DPT_TRIANGLESTRIP = 5;

  D3DFVF_XYZ = $002;
  D3DFVF_XYZRHW = $004;
  D3DFVF_NORMAL = $010;
  D3DFVF_DIFFUSE = $040;
  D3DFVF_TEX1 = $100;

  // MAKE_D3DHRESULT(2152), (2153)
  D3DERR_DEVICELOST = HResult($88760868);
  D3DERR_DEVICENOTRESET = HResult($88760869);

type
  // C enumerations are 32 bits
  D3D_ENUM = Cardinal;
  TD3DColor = Cardinal; // ARGB

  TD3DPresentParameters = record
    BackBufferWidth: UINT;
    BackBufferHeight: UINT;
    BackBufferFormat: D3D_ENUM;
    BackBufferCount: UINT;
    MultiSampleType: D3D_ENUM;
    MultiSampleQuality: DWORD;
    SwapEffect: D3D_ENUM;
    hDeviceWindow: HWND;
    Windowed: BOOL;
    EnableAutoDepthStencil: BOOL;
    AutoDepthStencilFormat: D3D_ENUM;
    Flags: DWORD;
    FullScreen_RefreshRateInHz: UINT;
    PresentationInterval: UINT;
  end;
  PD3DPresentParameters = ^TD3DPresentParameters;

  TD3DLockedRect = record
    Pitch: Integer;
    pBits: Pointer;
  end;

  TD3DMaterial9 = record
    Diffuse, Ambient, Specular, Emissive: TLfsColorF;
    Power: Single;
  end;
  PD3DMaterial9 = ^TD3DMaterial9;

  TD3DLight9 = record
    Type_: D3D_ENUM;
    Diffuse, Specular, Ambient: TLfsColorF;
    Position, Direction: TLfsVector3;
    Range, Falloff, Attenuation0, Attenuation1, Attenuation2, Theta, Phi: Single;
  end;
  PD3DLight9 = ^TD3DLight9;
  IDirect3DDevice9 = interface;

  IDirect3D9 = interface(IUnknown)
    ['{81bdcbca-64d4-426d-ae8d-ad0147f4275c}']
    procedure _RegisterSoftwareDevice; stdcall;
    procedure _GetAdapterCount; stdcall;
    procedure _GetAdapterIdentifier; stdcall;
    procedure _GetAdapterModeCount; stdcall;
    procedure _EnumAdapterModes; stdcall;
    procedure _GetAdapterDisplayMode; stdcall;
    procedure _CheckDeviceType; stdcall;
    procedure _CheckDeviceFormat; stdcall;
    function CheckDeviceMultiSampleType(Adapter: UINT; DeviceType: D3D_ENUM; SurfaceFormat: D3D_ENUM;
      Windowed: BOOL; MultiSampleType: D3D_ENUM; pQualityLevels: PDWORD): HResult; stdcall;
    procedure _CheckDepthStencilMatch; stdcall;
    procedure _CheckDeviceFormatConversion; stdcall;
    procedure _GetDeviceCaps; stdcall;
    procedure _GetAdapterMonitor; stdcall;
    function CreateDevice(Adapter: UINT; DeviceType: D3D_ENUM; hFocusWindow: HWND; BehaviorFlags: DWORD;
      pPresentationParameters: PD3DPresentParameters; out ppReturnedDeviceInterface: IDirect3DDevice9): HResult; stdcall;
  end;

  IDirect3DResource9 = interface(IUnknown)
    ['{05eec05d-8f7d-4362-b999-d1baf357c704}']
    procedure _GetDevice; stdcall;
    procedure _SetPrivateData; stdcall;
    procedure _GetPrivateData; stdcall;
    procedure _FreePrivateData; stdcall;
    procedure _SetPriority; stdcall;
    procedure _GetPriority; stdcall;
    procedure _PreLoad; stdcall;
    procedure _GetType; stdcall;
  end;

  IDirect3DBaseTexture9 = interface(IDirect3DResource9)
    ['{580ca87e-1d3c-4d54-991d-b7d3e3c298ce}']
    procedure _SetLOD; stdcall;
    procedure _GetLOD; stdcall;
    procedure _GetLevelCount; stdcall;
    procedure _SetAutoGenFilterType; stdcall;
    procedure _GetAutoGenFilterType; stdcall;
    procedure _GenerateMipSubLevels; stdcall;
  end;

  IDirect3DTexture9 = interface(IDirect3DBaseTexture9)
    ['{85c31227-3de5-4f00-9b3a-f11ac38c18b5}']
    procedure _GetLevelDesc; stdcall;
    procedure _GetSurfaceLevel; stdcall;
    function LockRect(Level: UINT; out pLockedRect: TD3DLockedRect; pRect: PRect; Flags: DWORD): HResult; stdcall;
    function UnlockRect(Level: UINT): HResult; stdcall;
  end;

  IDirect3DVertexBuffer9 = interface(IDirect3DResource9)
    ['{b64bb1b5-fd70-4df6-bf91-19d0a12455e3}']
    function Lock(OffsetToLock, SizeToLock: UINT; out ppbData: Pointer; Flags: DWORD): HResult; stdcall;
    function Unlock: HResult; stdcall;
  end;

  IDirect3DDevice9 = interface(IUnknown)
    ['{d0223b96-bf7a-43fd-92bd-a43b0d82b9eb}']
    function TestCooperativeLevel: HResult; stdcall;
    procedure _GetAvailableTextureMem; stdcall;
    procedure _EvictManagedResources; stdcall;
    procedure _GetDirect3D; stdcall;
    procedure _GetDeviceCaps; stdcall;
    procedure _GetDisplayMode; stdcall;
    procedure _GetCreationParameters; stdcall;
    procedure _SetCursorProperties; stdcall;
    procedure _SetCursorPosition; stdcall;
    procedure _ShowCursor; stdcall;
    procedure _CreateAdditionalSwapChain; stdcall;
    procedure _GetSwapChain; stdcall;
    procedure _GetNumberOfSwapChains; stdcall;
    function Reset(pPresentationParameters: PD3DPresentParameters): HResult; stdcall;
    function Present(pSourceRect, pDestRect: PRect; hDestWindowOverride: HWND; pDirtyRegion: Pointer): HResult; stdcall;
    procedure _GetBackBuffer; stdcall;
    procedure _GetRasterStatus; stdcall;
    procedure _SetDialogBoxMode; stdcall;
    procedure _SetGammaRamp; stdcall;
    procedure _GetGammaRamp; stdcall;
    function CreateTexture(Width, Height, Levels: UINT; Usage: DWORD; Format: D3D_ENUM; Pool: D3D_ENUM;
      out ppTexture: IDirect3DTexture9; pSharedHandle: Pointer): HResult; stdcall;
    procedure _CreateVolumeTexture; stdcall;
    procedure _CreateCubeTexture; stdcall;
    function CreateVertexBuffer(Length: UINT; Usage, FVF: DWORD; Pool: D3D_ENUM;
      out ppVertexBuffer: IDirect3DVertexBuffer9; pSharedHandle: Pointer): HResult; stdcall;
    procedure _CreateIndexBuffer; stdcall;
    procedure _CreateRenderTarget; stdcall;
    procedure _CreateDepthStencilSurface; stdcall;
    procedure _UpdateSurface; stdcall;
    procedure _UpdateTexture; stdcall;
    procedure _GetRenderTargetData; stdcall;
    procedure _GetFrontBufferData; stdcall;
    procedure _StretchRect; stdcall;
    procedure _ColorFill; stdcall;
    procedure _CreateOffscreenPlainSurface; stdcall;
    procedure _SetRenderTarget; stdcall;
    procedure _GetRenderTarget; stdcall;
    procedure _SetDepthStencilSurface; stdcall;
    procedure _GetDepthStencilSurface; stdcall;
    function BeginScene: HResult; stdcall;
    function EndScene: HResult; stdcall;
    function Clear(Count: DWORD; pRects: Pointer; Flags: DWORD; Color: TD3DColor; Z: Single; Stencil: DWORD): HResult; stdcall;
    function SetTransform(State: D3D_ENUM; pMatrix: PLfsMatrix): HResult; stdcall;
    procedure _GetTransform; stdcall;
    procedure _MultiplyTransform; stdcall;
    procedure _SetViewport; stdcall;
    procedure _GetViewport; stdcall;
    function SetMaterial(pMaterial: PD3DMaterial9): HResult; stdcall;
    procedure _GetMaterial; stdcall;
    function SetLight(Index: DWORD; pLight: PD3DLight9): HResult; stdcall;
    procedure _GetLight; stdcall;
    function LightEnable(Index: DWORD; Enable: BOOL): HResult; stdcall;    procedure _GetLightEnable; stdcall;
    procedure _SetClipPlane; stdcall;
    procedure _GetClipPlane; stdcall;
    function SetRenderState(State: D3D_ENUM; Value: DWORD): HResult; stdcall;
    procedure _GetRenderState; stdcall;
    procedure _CreateStateBlock; stdcall;
    procedure _BeginStateBlock; stdcall;
    procedure _EndStateBlock; stdcall;
    procedure _SetClipStatus; stdcall;
    procedure _GetClipStatus; stdcall;
    procedure _GetTexture; stdcall;
    function SetTexture(Stage: DWORD; const pTexture: IDirect3DBaseTexture9): HResult; stdcall;
    procedure _GetTextureStageState; stdcall;
    function SetTextureStageState(Stage: DWORD; Type_: D3D_ENUM; Value: DWORD): HResult; stdcall;
    procedure _GetSamplerState; stdcall;
    function SetSamplerState(Sampler: DWORD; Type_: D3D_ENUM; Value: DWORD): HResult; stdcall;
    procedure _ValidateDevice; stdcall;
    procedure _SetPaletteEntries; stdcall;
    procedure _GetPaletteEntries; stdcall;
    procedure _SetCurrentTexturePalette; stdcall;
    procedure _GetCurrentTexturePalette; stdcall;
    procedure _SetScissorRect; stdcall;
    procedure _GetScissorRect; stdcall;
    procedure _SetSoftwareVertexProcessing; stdcall;
    procedure _GetSoftwareVertexProcessing; stdcall;
    procedure _SetNPatchMode; stdcall;
    procedure _GetNPatchMode; stdcall;
    function DrawPrimitive(PrimitiveType: D3D_ENUM; StartVertex, PrimitiveCount: UINT): HResult; stdcall;
    procedure _DrawIndexedPrimitive; stdcall;
    function DrawPrimitiveUP(PrimitiveType: D3D_ENUM; PrimitiveCount: UINT; pVertexStreamZeroData: Pointer;
      VertexStreamZeroStride: UINT): HResult; stdcall;
    procedure _DrawIndexedPrimitiveUP; stdcall;
    procedure _ProcessVertices; stdcall;
    procedure _CreateVertexDeclaration; stdcall;
    procedure _SetVertexDeclaration; stdcall;
    procedure _GetVertexDeclaration; stdcall;
    function SetFVF(FVF: DWORD): HResult; stdcall;
    procedure _GetFVF; stdcall;
    procedure _CreateVertexShader; stdcall;
    procedure _SetVertexShader; stdcall;
    procedure _GetVertexShader; stdcall;
    procedure _SetVertexShaderConstantF; stdcall;
    procedure _GetVertexShaderConstantF; stdcall;
    procedure _SetVertexShaderConstantI; stdcall;
    procedure _GetVertexShaderConstantI; stdcall;
    procedure _SetVertexShaderConstantB; stdcall;
    procedure _GetVertexShaderConstantB; stdcall;
    function SetStreamSource(StreamNumber: UINT; const pStreamData: IDirect3DVertexBuffer9;
      OffsetInBytes, Stride: UINT): HResult; stdcall;
  end;

// The Direct3D 9 object, made once (loads d3d9.dll); nil where Direct3D 9 is missing
function LfsDirect3D9: IDirect3D9;
// Whether Direct3D 9 can be used
function LfsD3D9Available: boolean;

// A float render state value (fog start and end) as the DWORD SetRenderState takes
function D3DFloatState(Value: Single): DWORD;

implementation

type
  TDirect3DCreate9 = function(SDKVersion: UINT): Pointer; stdcall;

var
  Bound: boolean;
  D3D9Library: HMODULE;
  D3D9Object: IDirect3D9;

// Direct3DCreate9 returns a COM pointer in EAX: a Delphi function returning an interface
// expects it through a hidden parameter, so it is declared returning a Pointer and owned here
// as it comes (its reference count is already 1)
procedure Bind;
var
  Create: TDirect3DCreate9;
  Obj: Pointer;
begin
  if Bound then exit;
  Bound := true;
  D3D9Library := LoadLibrary('d3d9.dll');
  if D3D9Library = 0 then exit;
  @Create := GetProcAddress(D3D9Library, 'Direct3DCreate9');
  if not Assigned(Create) then exit;
  Obj := Create(D3D_SDK_VERSION);
  if Obj <> nil then
    Pointer(D3D9Object) := Obj;
end;

function LfsDirect3D9: IDirect3D9;
begin
  Bind;
  Result := D3D9Object;
end;

function LfsD3D9Available: boolean;
begin
  Result := LfsDirect3D9 <> nil;
end;

function D3DFloatState(Value: Single): DWORD;
begin
  Result := PDWORD(@Value)^;
end;

initialization
  // Direct3D drivers can raise floating point exceptions in their own code: all of them are
  // masked (x87 and, on Win64, SSE), as LfsOpenGL does for OpenGL drivers
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);

finalization
  D3D9Object := nil;
end.
