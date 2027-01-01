{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsOpenGL;

// OpenGL for the race map's OpenGL canvas and the 3D view's OpenGL renderer, for every Delphi
// version (Delphi 7 included): the OpenGL 1.1 functions, types and constants they use, and nothing else; the
// WGL_ARB_pixel_format / WGL_ARB_multisample extension; and the creation of a rendering
// context on a window's DC (LfsGLCreateContext, LfsGLMultisampleFormat).
//
// opengl32.dll ships with every Windows since 95: it is linked statically. The context
// functions wglCreateContext, wglMakeCurrent, wglDeleteContext and SwapBuffers come from
// the Windows unit.

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows;

type
  GLenum = Cardinal;
  GLbitfield = Cardinal;
  GLint = Integer;
  GLsizei = Integer;
  GLuint = Cardinal;
  PGLuint = ^GLuint;
  GLfloat = Single;
  PGLfloat = ^GLfloat;
  GLclampf = Single;
  GLdouble = Double;

const
  // Primitives
  GL_LINE_LOOP = $0002;
  GL_TRIANGLE_STRIP = $0005;
  GL_TRIANGLE_FAN = $0006;
  GL_QUADS = $0007;

  GL_COLOR_BUFFER_BIT = $00004000;

  // Blending
  GL_SRC_ALPHA = $0302;
  GL_ONE_MINUS_SRC_ALPHA = $0303;

  // Capabilities and hints
  GL_LINE_SMOOTH = $0B20;
  GL_BLEND = $0BE2;
  GL_LINE_SMOOTH_HINT = $0C52;
  GL_NICEST = $1102;
  GL_MULTISAMPLE_ARB = $809D;

  // Matrices
  GL_MODELVIEW = $1700;
  GL_PROJECTION = $1701;

  // Textures
  GL_UNPACK_ALIGNMENT = $0CF5;
  GL_TEXTURE_2D = $0DE1;
  GL_UNSIGNED_BYTE = $1401;
  GL_ALPHA = $1906;
  GL_MODULATE = $2100;
  GL_TEXTURE_ENV_MODE = $2200;
  GL_TEXTURE_ENV = $2300;
  GL_LINEAR = $2601;
  GL_TEXTURE_MAG_FILTER = $2800;
  GL_TEXTURE_MIN_FILTER = $2801;
  GL_TEXTURE_WRAP_S = $2802;
  GL_TEXTURE_WRAP_T = $2803;
  GL_CLAMP = $2900;

  // The 3D view (TLfsRace3D): depth, lighting, materials, fog, matrices, display lists
  GL_TRIANGLES = $0004;
  GL_DEPTH_BUFFER_BIT = $00000100;
  GL_LEQUAL = $0203;
  GL_DEPTH_TEST = $0B71;
  GL_LIGHTING = $0B50;
  GL_LIGHT0 = $4000;
  GL_AMBIENT = $1200;
  GL_DIFFUSE = $1201;
  GL_SPECULAR = $1202;
  GL_POSITION = $1203;
  GL_LIGHT_MODEL_AMBIENT = $0B53;
  GL_FRONT_AND_BACK = $0408;
  GL_SHININESS = $1601;
  GL_AMBIENT_AND_DIFFUSE = $1602;
  GL_COLOR_MATERIAL = $0B57;
  GL_NORMALIZE = $0BA1;
  GL_FOG = $0B60;
  GL_FOG_START = $0B63;
  GL_FOG_END = $0B64;
  GL_FOG_MODE = $0B65;
  GL_FOG_COLOR = $0B66;
  GL_COMPILE = $1300;
  GL_RGBA = $1908;
  GL_BGRA_EXT = $80E1;
  GL_NEAREST = $2600;
  GL_LINEAR_MIPMAP_LINEAR = $2703;
  GL_REPEAT = $2901;
  GL_LIGHT_MODEL_LOCAL_VIEWER = $0B51;
  // WGL_ARB_pixel_format / WGL_ARB_multisample
  WGL_DRAW_TO_WINDOW_ARB = $2001;
  WGL_SUPPORT_OPENGL_ARB = $2010;
  WGL_DOUBLE_BUFFER_ARB = $2011;
  WGL_PIXEL_TYPE_ARB = $2013;
  WGL_COLOR_BITS_ARB = $2014;
  WGL_DEPTH_BITS_ARB = $2022;
  WGL_TYPE_RGBA_ARB = $202B;
  WGL_SAMPLE_BUFFERS_ARB = $2041;
  WGL_SAMPLES_ARB = $2042;

procedure glBegin(mode: GLenum); stdcall;
procedure glEnd; stdcall;
procedure glVertex2f(x, y: GLfloat); stdcall;
procedure glColor4f(red, green, blue, alpha: GLfloat); stdcall;
procedure glColor4fv(v: PGLfloat); stdcall;
procedure glTexCoord2f(s, t: GLfloat); stdcall;
procedure glLineWidth(width: GLfloat); stdcall;

procedure glEnable(cap: GLenum); stdcall;
procedure glDisable(cap: GLenum); stdcall;
procedure glHint(target, mode: GLenum); stdcall;
procedure glBlendFunc(sfactor, dfactor: GLenum); stdcall;
procedure glClearColor(red, green, blue, alpha: GLclampf); stdcall;
procedure glClear(mask: GLbitfield); stdcall;

procedure glViewport(x, y: GLint; width, height: GLsizei); stdcall;
procedure glMatrixMode(mode: GLenum); stdcall;
procedure glLoadIdentity; stdcall;
procedure glOrtho(left, right, bottom, top, zNear, zFar: GLdouble); stdcall;

// Texture objects are OpenGL 1.1, missing from the Delphi 7 OpenGL unit
procedure glGenTextures(n: GLsizei; textures: PGLuint); stdcall;
procedure glBindTexture(target: GLenum; texture: GLuint); stdcall;
procedure glDeleteTextures(n: GLsizei; textures: PGLuint); stdcall;
procedure glTexParameteri(target, pname: GLenum; param: GLint); stdcall;
procedure glTexEnvi(target, pname: GLenum; param: GLint); stdcall;
procedure glPixelStorei(pname: GLenum; param: GLint); stdcall;
procedure glTexImage2D(target: GLenum; level, internalformat: GLint; width, height: GLsizei;
  border: GLint; format, _type: GLenum; pixels: Pointer); stdcall;

// The address of an extension function of the current context; nil where it has none
// The 3D view's
procedure glDepthMask(flag: ByteBool); stdcall;
procedure glDepthFunc(func: GLenum); stdcall;
procedure glLoadMatrixf(m: PGLfloat); stdcall;
procedure glMultMatrixf(m: PGLfloat); stdcall;
procedure glLightfv(light, pname: GLenum; params: PGLfloat); stdcall;
procedure glLightModelfv(pname: GLenum; params: PGLfloat); stdcall;
procedure glMaterialfv(face, pname: GLenum; params: PGLfloat); stdcall;
procedure glMaterialf(face, pname: GLenum; param: GLfloat); stdcall;
procedure glColorMaterial(face, mode: GLenum); stdcall;
procedure glFogi(pname: GLenum; param: GLint); stdcall;
procedure glFogf(pname: GLenum; param: GLfloat); stdcall;
procedure glFogfv(pname: GLenum; params: PGLfloat); stdcall;
function glGenLists(range: GLsizei): GLuint; stdcall;
procedure glDeleteLists(list: GLuint; range: GLsizei); stdcall;
procedure glNewList(list: GLuint; mode: GLenum); stdcall;
procedure glEndList; stdcall;
procedure glCallList(list: GLuint); stdcall;
procedure glVertex3f(x, y, z: GLfloat); stdcall;
procedure glNormal3f(nx, ny, nz: GLfloat); stdcall;
procedure glColor4ub(red, green, blue, alpha: Byte); stdcall;
function wglGetProcAddress(ProcName: PAnsiChar): Pointer; stdcall;

// Sets the pixel format of DC, Format or (0) the closest to RGBA, 24 bits, double buffered, with a
// depth buffer of DepthBits (0: none), and makes a new context of it current; 0 when none can be made
function LfsGLCreateContext(DC: HDC; Format: Integer; DepthBits: Byte = 0): HGLRC;
// A double-buffered 4x multisampled pixel format for windows, with a depth buffer of DepthBits (0:
// none); 0 where there is none
function LfsGLMultisampleFormat(DepthBits: Byte = 0): Integer;
// A new texture, bound, sampled with these filters and wrapped (GL_CLAMP, GL_REPEAT) both ways
function LfsGLNewTexture(MinFilter, MagFilter, Wrap: GLint): GLuint;
// Drawing in pixels of a Width x Height window, the origin at its top left
procedure LfsGLPixelView(Width, Height: Integer);

type
  // An OpenGL context of a window, on the window's DC (kept while the context lives): 4x
  // multisampled where the driver can, with a depth buffer of DepthBits (0: none). Made current
  // when created; Valid: it could be made.
  TLfsGLContext = class
  private
    FWindow: HWND;
    FDC: HDC;
    FRC: HGLRC;
    FMultisample: boolean;
  public
    constructor Create(Window: HWND; DepthBits: Byte = 0);
    destructor Destroy; override;
    function Valid: boolean;
    // Current on this thread; several contexts (several windows) take turns
    procedure MakeCurrent;
    procedure SwapBuffers;
    property DC: HDC read FDC;
    property Multisample: boolean read FMultisample;
  end;

implementation

uses
  Math;

const
  opengl32 = 'opengl32.dll';

  MultisampleAttribs: array[0..16] of Integer = (
    WGL_DRAW_TO_WINDOW_ARB, 1,
    WGL_SUPPORT_OPENGL_ARB, 1,
    WGL_DOUBLE_BUFFER_ARB, 1,
    WGL_PIXEL_TYPE_ARB, WGL_TYPE_RGBA_ARB,
    WGL_COLOR_BITS_ARB, 24,
    WGL_SAMPLE_BUFFERS_ARB, 1,
    WGL_SAMPLES_ARB, 4,
    WGL_DEPTH_BITS_ARB, 0, // set to the depth asked for
    0);

type
  TwglChoosePixelFormatARB = function(DC: HDC; piAttribIList: Pointer; pfAttribFList: Pointer;
    nMaxFormats: UINT; piFormats: PInteger; nNumFormats: PUINT): BOOL; stdcall;

var
  // By depth bits (none, 24): -1 = not looked up yet, 0 = not available
  MultisampleFormatIndex: array[boolean] of Integer = (-1, -1);

procedure glBegin; external opengl32;
procedure glEnd; external opengl32;
procedure glVertex2f; external opengl32;
procedure glColor4f; external opengl32;
procedure glColor4fv; external opengl32;
procedure glTexCoord2f; external opengl32;
procedure glLineWidth; external opengl32;
procedure glEnable; external opengl32;
procedure glDisable; external opengl32;
procedure glHint; external opengl32;
procedure glBlendFunc; external opengl32;
procedure glClearColor; external opengl32;
procedure glClear; external opengl32;
procedure glViewport; external opengl32;
procedure glMatrixMode; external opengl32;
procedure glLoadIdentity; external opengl32;
procedure glOrtho; external opengl32;
procedure glGenTextures; external opengl32;
procedure glBindTexture; external opengl32;
procedure glDeleteTextures; external opengl32;
procedure glTexParameteri; external opengl32;
procedure glTexEnvi; external opengl32;
procedure glPixelStorei; external opengl32;
procedure glTexImage2D; external opengl32;
procedure glDepthMask; external opengl32;
procedure glDepthFunc; external opengl32;
procedure glLoadMatrixf; external opengl32;
procedure glMultMatrixf; external opengl32;
procedure glLightfv; external opengl32;
procedure glLightModelfv; external opengl32;
procedure glMaterialfv; external opengl32;
procedure glMaterialf; external opengl32;
procedure glColorMaterial; external opengl32;
procedure glFogi; external opengl32;
procedure glFogf; external opengl32;
procedure glFogfv; external opengl32;
function glGenLists; external opengl32;
procedure glDeleteLists; external opengl32;
procedure glNewList; external opengl32;
procedure glEndList; external opengl32;
procedure glCallList; external opengl32;
procedure glVertex3f; external opengl32;
procedure glNormal3f; external opengl32;
procedure glColor4ub; external opengl32;
function wglGetProcAddress; external opengl32;

function LfsGLCreateContext(DC: HDC; Format: Integer; DepthBits: Byte): HGLRC;
var
  pfd: TPixelFormatDescriptor;
begin
  ZeroMemory(@pfd, SizeOf(pfd));
  pfd.nSize := SizeOf(TPixelFormatDescriptor);
  pfd.nVersion := 1;
  pfd.dwFlags := PFD_DRAW_TO_WINDOW or PFD_SUPPORT_OPENGL or PFD_DOUBLEBUFFER;
  pfd.iPixelType := PFD_TYPE_RGBA;
  pfd.cColorBits := 24;
  pfd.cDepthBits := DepthBits;
  pfd.iLayerType := PFD_MAIN_PLANE;
  if Format = 0 then
    Format := ChoosePixelFormat(DC, @pfd);
  DescribePixelFormat(DC, Format, SizeOf(pfd), pfd);
  SetPixelFormat(DC, Format, @pfd);
  Result := wglCreateContext(DC);
  if Result <> 0 then
    wglMakeCurrent(DC, Result);
end;

// wglChoosePixelFormatARB needs a current context, and a window's pixel format can be
// set only once: the format is looked up once, on a hidden window with a temporary context
function LfsGLMultisampleFormat(DepthBits: Byte): Integer;
var
  Wnd: HWND;
  DC: HDC;
  RC: HGLRC;
  ChoosePixelFormatARB: TwglChoosePixelFormatARB;
  Format: Integer;
  Count: UINT;
  Attribs: array[0..High(MultisampleAttribs)] of Integer;
  Depth: boolean;
begin
  Depth := DepthBits > 0;
  if MultisampleFormatIndex[Depth] < 0 then
    begin
      MultisampleFormatIndex[Depth] := 0;
      Move(MultisampleAttribs, Attribs, SizeOf(Attribs));
      Attribs[High(Attribs) - 1] := DepthBits;
      Wnd := CreateWindowEx(0, 'STATIC', '', WS_POPUP, 0, 0, 1, 1, 0, 0, HInstance, nil);
      if Wnd <> 0 then
        begin
          DC := GetDC(Wnd);
          RC := LfsGLCreateContext(DC, 0);
          if RC <> 0 then
            begin
              @ChoosePixelFormatARB := wglGetProcAddress('wglChoosePixelFormatARB');
              if Assigned(ChoosePixelFormatARB) and
                ChoosePixelFormatARB(DC, @Attribs, nil, 1, @Format, @Count) and (Count > 0) then
                MultisampleFormatIndex[Depth] := Format;
              wglMakeCurrent(0, 0);
              wglDeleteContext(RC);
            end;
          ReleaseDC(Wnd, DC);
          DestroyWindow(Wnd);
        end;
    end;
  Result := MultisampleFormatIndex[Depth];
end;

function LfsGLNewTexture(MinFilter, MagFilter, Wrap: GLint): GLuint;
begin
  glGenTextures(1, @Result);
  glBindTexture(GL_TEXTURE_2D, Result);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, MinFilter);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, MagFilter);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, Wrap);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, Wrap);
end;

procedure LfsGLPixelView(Width, Height: Integer);
begin
  glViewport(0, 0, Width, Height);
  glMatrixMode(GL_PROJECTION);
  glLoadIdentity;
  glOrtho(0, Width, Height, 0, -1, 1);
  glMatrixMode(GL_MODELVIEW);
  glLoadIdentity;
end;

{ TLfsGLContext }

constructor TLfsGLContext.Create(Window: HWND; DepthBits: Byte);
var
  Format: Integer;
begin
  inherited Create;
  FWindow := Window;
  Format := LfsGLMultisampleFormat(DepthBits);
  FMultisample := Format <> 0;
  FDC := GetDC(Window);
  FRC := LfsGLCreateContext(FDC, Format, DepthBits);
end;

destructor TLfsGLContext.Destroy;
begin
  if wglGetCurrentContext = FRC then wglMakeCurrent(0, 0);
  if FRC <> 0 then wglDeleteContext(FRC);
  if (FDC <> 0) and IsWindow(FWindow) then ReleaseDC(FWindow, FDC);
  inherited;
end;

function TLfsGLContext.Valid: boolean;
begin
  Result := FRC <> 0;
end;

procedure TLfsGLContext.MakeCurrent;
begin
  if (FRC <> 0) and (wglGetCurrentContext <> FRC) then
    wglMakeCurrent(FDC, FRC);
end;

procedure TLfsGLContext.SwapBuffers;
begin
  Windows.SwapBuffers(FDC);
end;

initialization
  // OpenGL drivers can raise floating point exceptions in their own code: all of them are
  // masked (x87 and, on Win64, SSE), as the Delphi 7 OpenGL unit did
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);
end.
