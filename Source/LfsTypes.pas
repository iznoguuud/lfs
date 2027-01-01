{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsTypes;

interface

uses
  Windows, Classes, Sysutils, Types, Graphics;

const
  // To a control, once its window is on a monitor with another DPI; Delphi 7's Messages has it not
  WM_DPICHANGED_AFTERPARENT = $02E3;

  LFS_BUFFER_SIZE = 16 * 1024;
  // The colours of the text colour codes ^0 .. ^7
  LfsTextColors: array[0..7] of TColor = ($00000000, $000000FF, $0000FF00, $0000FFFF,
    $00FF0000, $00FF00FF, $00FFFF00, $00FFFFFF);
  // Beside the LfsUI programs (LfsProgramFile): the example projects, what tests share, where a new one is saved
  LfsProjectsFolder = '.projects\';

type
  // UTF-8 text for a C library (LfsToUtf8, LfsFromUtf8)
  {$IFDEF UNICODE}
  TLfsUtf8 = UTF8String;
  TLfsBytes = RawByteString; // any of them, as it is: an AnsiString would have UTF-8 turned into the process code page
  {$ELSE}
  TLfsUtf8 = AnsiString;
  TLfsBytes = AnsiString;
  {$ENDIF}
  TLfsRects = array of TRect;
  TLfsBuffer = array[0..LFS_BUFFER_SIZE - 1] of byte;
  TLfsPoint = packed record
    X: single;
    Y: single;
  end;

  TLfsRect = packed record
    case Integer of
      0: (Left, Top, Right, Bottom: single);
      1: (TopLeft, BottomRight: TLfsPoint);
  end;

  TLfsSize = packed record
    Width: single;
    Height: single;
  end;

  TLfsPointArray = array of TLfsPoint;
  TLfsSingleArray = array of Single;
  TLfsDoubleArray = array of Double;
  TLfsByteArray = array of Byte;
  TLfsBooleanArray = array of boolean;
  TLfsIntPointArray = array of TPoint;

  // A colour as floating point channels, 0..1 each
  TLfsColorF = packed record
    R, G, B, A: Single;
  end;

  // A part of LFS text in one colour: Color 0..7 (^0 black .. ^7 white), -1 the default (no
  // colour code, ^8 or ^9)
  TLfsTextRun = record
    Text: WideString;
    Color: Integer;
  end;
  TLfsTextRuns = array of TLfsTextRun;

  TLfsEvent = procedure(Sender: TObject) of object;
  // A line of a log: it tells of an error, that a test passed, or neither; or it is what LFS writes on its screen, its
  // colour codes (^1) and escapes (^v) still in it (LfsLogRuns, LfsLogText)
  TLfsLogKind = (lkPlain, lkError, lkPassed, lkMessage);
  TLfsLogEvent = procedure(Sender: TObject; const Text: string; Kind: TLfsLogKind) of object;
  TLfsSinCos = record
    sin, cos: Extended;
  end;

  TLfsSinCosLookup = array[-360..360] of TLfsSinCos;

  // A pixel of a 32-bit bitmap, and its rows
  TLfsBGRA = packed record
    B, G, R, A: Byte;
  end;
  TLfsBGRAs = array[0..MaxInt div SizeOf(TLfsBGRA) - 1] of TLfsBGRA;
  PLfsBGRAs = ^TLfsBGRAs;

  // The list of client components of a server component (LfsRelink)
  TLfsClientList = function(Server: TComponent): TList;

function LfsSize(Width, Height: single): TLfsSize;
function LfsPointToPoint(Point: TLfsPoint): TPoint;
function LfsPoint(Point: TPoint): TLfsPoint; overload;
function LfsPoint(X, Y: single): TLfsPoint; overload;
function LfsRect(Left, Top, Right, Bottom: single): TLfsRect; overload;
function LfsRectToRect(Rect: TLfsRect): TRect; overload;
function LfsRect(Rect: TRect): TLfsRect; overload;
// Grows a world rectangle (Top the largest Y) to hold X, Y, with Padding beyond the point on
// the sides that grow; Empty: it becomes the point with Padding around it. True when a
// rectangle that was not Empty grew.
function LfsExtendRect(var Rect: TLfsRect; X, Y: single; var Empty: boolean; Padding: single = 0): boolean;
// The rectangle grown about its centre: its left and right sides Share of its width further
// out, its top and bottom Share of its height (in world or screen coordinates)
function LfsGrowRect(const Rect: TLfsRect; Share: single): TLfsRect;
// The colour T (0..1) of the way from A to B
function LfsBlendColor(A, B: TColor; T: single): TColor;
// How bright a colour is to the eye, 0 to 255; LfsIsDark: a ground for light text
function LfsBrightness(Color: TColor): Integer;
function LfsIsDark(Ground: TColor): boolean;
// The height of a line of text in it, pixels: without a canvas, as for a list's rows before it has a window
function LfsFontHeight(Font: TFont): Integer;
// A text of a row a control draws itself: on one line in the middle of R, ending in ... where it is too long
procedure LfsDrawRowText(Canvas: TCanvas; const Text: string; R: TRect);
// Index of a name in a list of names, in any case; -1 when it is not there
function LfsNameIndex(const Value: string; const Names: array of string): Integer;
// The names with ', ' between them
function LfsNameList(const Names: array of string): string;
// Color as floating point channels, Opacity (0..1) its alpha
function LfsColorF(Color: TColor; Opacity: Single = 1): TLfsColorF;
function LfsAngle(Value: Longint): Word;
// Degrees of an LFS heading or direction (65536 a full turn), with their fraction; LfsAngle whole ones
function LfsHeadingDegrees(Value: Longint): Double;
// Degrees as an LFS heading or direction, FullTurn a full turn (65536, or 256 for CarContact's)
function LfsDegreesHeading(Degrees: Double; FullTurn: Integer = 65536): Integer;
// Radians of an LFS heading or direction: 65536 (Word) or 256 (Byte, CarContact) a full turn
function LfsHeadingRad(Value: Longint): Extended;
function LfsByteHeadingRad(Value: Byte): Extended;
// The offset dx, dy (world axes) in the frame of a car heading Heading (radians): LFS headings
// run anticlockwise from world Y, so the car's right is (cos, sin) and its front (-sin, cos).
// The SinCos form takes the sine and cosine of the heading ready made (lookup tables).
procedure LfsToLocal(Heading: Extended; dx, dy: Extended; out Right, Ahead: Extended); overload;
procedure LfsToLocal(const SinCos: TLfsSinCos; dx, dy: Extended; out Right, Ahead: Extended); overload;
function LfsUnit(Value: Longint): single;
function LfsUnitL(Value: Longint): Longint;
// A - B in metres; Double arithmetic, the Longint difference can overflow
function LfsUnitDelta(A, B: Longint): Double;
// Car speed (CompCar.Speed, 32768 = 100 m/s) in m/s, in km/h rounded, and in km/h
function LfsSpeedMS(Value: Longint): Single;
function LfsSpeed(Value: Longint): Word;
function LfsSpeedKmh(Value: Longint): Double;
// The length of a race as LFS packs it (RaceLaps of IS_STA and IS_RST): its laps, or its minutes when it goes by
// hours; both 0 for practice, qualifying and no lap timing (255)
procedure LfsRaceLength(RaceLaps: Byte; out Laps, Minutes: Integer);
// ... and packed: Laps, or whole hours when Minutes is not 0; 0 for neither
function LfsRaceLaps(Laps, Minutes: Integer): Byte;
const
  LfsCarGround = 0.4; // metres from a car's position (its centre, CompCar's Z) down to the road

// Positions of CarContact, CarContOBJ and object packets (16 = 1 metre) in metres
function LfsContactUnit(Value: Integer): Single;
// Closing speed of a contact or object hit (SpClose, low 12 bits: 10 = 1 m/s) in m/s
function LfsClosingSpeed(SpClose: Word): Single;
// A time of LFS's (ms) as m:ss.mmm, from an hour on h:mm:ss.mmm
function LfsTimeText(Ms: Cardinal): string;
// Point geometry: distance; the point T (0..1) of the way from A to B; where P projects onto
// the segment A-B (T 0 at A, 1 at B), false (T 0.5) for a segment of no length
function LfsDistance(const A, B: TLfsPoint): Extended;
function LfsLerp(const A, B: TLfsPoint; T: Single): TLfsPoint;
function LfsProject(const P, A, B: TLfsPoint; out T: Single): boolean;
const
  LfsDropSteps = 12; // arc points of a drop's side
  LfsTearDropTip = 1.7; // a teardrop's point from its centre, in radii
  LfsHeadingTip = 2; // the end of a car's heading line from the middle of its circle or ball, in radii

type
  // A side of a drop (LfsDropOutline), from its point round to its back
  TLfsDropSide = array[0..LfsDropSteps + 1] of TLfsPoint;

// A drop about (0, 0) in a car's coordinates (X ahead, Y to the left): a circle of Radius with
// a point TipRatio radii ahead, its sides touching the circle (a TipRatio of 1: the circle
// itself, its front the point). Left and Right run from the point round to the back.
procedure LfsDropOutline(Radius, TipRatio: Single; var Left, Right: TLfsDropSide);
// LFS text in UTF-16 runs of one colour each: code pages decoded, special characters restored
function LfsTextRuns(const Text: string): TLfsTextRuns;
// LFS text without its colour codes, as LFS itself takes them out: the letters and the other escapes stay as they are
function LfsDropColors(const Text: string): string;
// LFS text in UTF-16: code pages decoded, special characters restored, colours dropped
function LfsColorlessWide(const Text: string): WideString;
// A log's line in runs of one colour each: one alone, but for LFS's own (lkMessage). LfsLogText: all of them, as it is read
function LfsLogRuns(const Line: WideString; Kind: TLfsLogKind): TLfsTextRuns;
function LfsLogText(const Line: WideString; Kind: TLfsLogKind): WideString;
// Text with LFS's special characters (| * : \ / ? " < > # ^) written as their escapes (^v ...)
function LfsEscaped(const Text: string): string;
// C is one of the digits 0..9
function LfsIsDigit(C: Char): boolean;
// LfsColorlessWide in the process code page
function LfsColorless(Text: string): string;
// A string of the process code page (CP_ACP, as the window controls read it; UTF-8 under an
// activeCodePage manifest) to UTF-16 and back. Delphi 7's own string <-> WideString conversion
// uses the code page of the user's locale (CP_THREAD_ACP), which can be another one.
function LfsToWide(const Text: string): WideString;
function LfsFromWide(const Text: WideString): string;
// The first Max characters of a longer text, then '...': whole ones, a letter can have several bytes
function LfsShortened(const Text: string; Max: Integer): string;
// The first word of Text; Rest is what stands behind it, without the spaces around it
function LfsFirstWord(const Text: string; out Rest: string): string;
// Text in lines of Max characters at most, broken at its spaces; a word that is longer is cut
procedure LfsWrap(const Text: string; Max: Integer; Lines: TStrings);
// LFS text (packet text fields) in a string: Delphi 7's strings are bytes; a Unicode Delphi's hold
// one character per byte (U+0000..U+00FF), whatever the process code page (UTF-8 would lose the
// code page bytes that are no UTF-8). LfsBytes gives the bytes back; there a character above U+00FF
// (text typed in a Unicode program) goes in an LFS code page, the one in use switched back after it.
function LfsStr(const Buf: array of AnsiChar): string;
function LfsBytes(const Text: string): AnsiString;
function LfsFromBytes(const Bytes: AnsiString): string;
// The texts of a button (IS_BTN), the bytes behind the packet's fields: the title of its type-in dialog may come first
// (a zero, the title, a zero)
procedure LfsButtonText(const Bytes: AnsiString; out Caption, Text: string);
// C is one of Chars: Delphi 7's "C in Chars", CharInSet in Unicode Delphi (a WideChar in a set
// warns there)
function LfsCharIn(C: Char; const Chars: TSysCharSet): boolean;
// How many line ends (#10) Text has
function LfsLineBreaks(const Text: string): Integer;
// Text as UTF-8 (to a C library: the JavaScript engine, Scintilla) and back; Delphi 7's strings are
// in the process code page (LfsToWide, LfsFromWide)
function LfsToUtf8(const S: string): TLfsUtf8;
function LfsFromUtf8(Text: PAnsiChar; Len: Integer): string;
// Bytes as base64, on one line
function LfsBase64(const Bytes: AnsiString): AnsiString;
// UTF-16 as UTF-8 and back
function LfsWideToUtf8(const Text: WideString): TLfsUtf8;
function LfsUtf8ToWide(Text: PAnsiChar; Len: Integer): WideString;
// LFS text (bytes in the code pages its ^x switches choose, as LfsStr gives it) in UTF-16: the
// code page switches decoded, the colours (^1) and the other escapes (^v ...) kept as they are
function LfsTextToWide(const Text: string): WideString;
// UTF-16 to LFS text: each letter in an LFS code page that has it, a ^x switch where the code page
// changes ('?' for a letter none has), as LFS writes typed text; escapes and colours as they are
function LfsWideToText(const Text: WideString): string;
// A string of the program (the process code page) as LFS text and back
function LfsToText(const Text: string): string;
function LfsFromText(const Text: string): string;
// The same for a text that is to be seen as it is, its ^1 too: LFS has a ^ twice then, as it gives one a player typed in a
// dialog or behind /i. Everything else they type comes as it is
function LfsToLiteral(const Text: string): string;
function LfsFromLiteral(const Text: string): string;
// LFS text as UTF-8 (to the JavaScript engine: LfsTextToWide) and back (LfsWideToText)
function LfsTextToUtf8(const Text: string): TLfsUtf8;
function LfsTextFromUtf8(Text: PAnsiChar; Len: Integer): string;
function LfsSetStr(var Buf: array of AnsiChar; const Text: string): Integer;
// Copies a packet text field into another (bytes as they are, no code page conversion),
// truncated to leave room for the terminating zero, the rest zero filled
procedure LfsCopyStr(var Dest: array of AnsiChar; const Source: array of AnsiChar);
procedure LfsLink(Server: TComponent; List: TList; Client: TComponent; Linked: boolean);
// Points the field Server of Client at Value: unlinked from the old server's client list,
// linked into the new one's (ListOf gives the list of a server; nil for a server without one,
// only the free notifications then)
procedure LfsRelink(Client: TComponent; var Server: TComponent; Value: TComponent; ListOf: TLfsClientList = nil);
// Blends the source rectangle 0, 0, SourceWidth x SourceHeight of Source over R of DC: with
// Alpha, or (PerPixel) by the source's own premultiplied alpha
procedure LfsAlphaBlend(DC: HDC; const R: TRect; Source: HDC; SourceWidth, SourceHeight: Integer;
  Alpha: Byte; PerPixel: boolean);
function LfsGrowCapacity(Capacity, Needed, Minimum: Integer): Integer;

type
  TLfsNumberBytes = array[0..9] of Byte;

// A number from 0 on in as few bytes as it needs, 7 bits in each, the low ones first; gives how many
function LfsNumberBytes(Value: Int64; out Bytes: TLfsNumberBytes): Integer;
// A number above or below 0 as one from 0 on, the small ones small: 0, -1, 1, -2, 2 ...
function LfsFolded(Value: Integer): Cardinal;
// A function of a DLL that stays loaded; nil where Windows has not got it
function LfsDllFunction(const Dll, Name: string): Pointer;
// The DPI Windows lays out the window Wnd for, whatever the VCL makes of it: Delphi 7's own follows no monitor
function LfsWindowDpi(Wnd: HWND): Integer;
// The vertical scroll bar of Wnd as Windows has it there, false without one that is seen: GetScrollBarInfo tells its
// width and its buttons for the system's DPI (the thumb is left so)
function LfsVerticalBar(Wnd: HWND; out Place: TRect; out Button: Integer): boolean;
// The smallest power of two of N or more (texture sizes of OpenGL 1.1 and older adapters)
function LfsPowerOfTwo(N: Integer): Integer;
// A file or folder of the program: FileName itself when it has a drive or starts at the root, else
// from the program's folder
function LfsProgramFile(const FileName: string): string;
// The same from another folder, given with its backslash
function LfsFileFrom(const Folder, FileName: string): string;
// The file Name in Folder, or in Other when it is there alone ('': no other folder), both with their backslash
function LfsFileInEither(const Folder, Other, Name: string): string;
// Windows' folder for temporary files, with its backslash
function LfsTempFolder: string;
// A new folder in Name there, with its backslash: LfsDeleteFolder takes it away again
function LfsNewTempFolder(const Name: string): string;
// Folder, with a backslash at its end, deleted with all that is in it
procedure LfsDeleteFolder(const Folder: string);
// The name of a file without its folder and extension
function LfsFileTitle(const FileName: string): string;
// Whether Name is a file's or a name alone, without a folder or what no file's name has
function LfsPlainName(const Name: string): boolean;

type
  TLfsZoomCommand = (zcNone, zcIn, zcOut, zcFit);
const
  LfsZoomStep = 1.25; // a wheel notch or a key
  LfsWheelNotch = 120; // of WheelDelta
// What Ctrl+Plus, Ctrl+Minus and Ctrl+0 mean to a control that zooms
function LfsZoomKey(Key: Word; Shift: TShiftState): TLfsZoomCommand;
// Base, or with a number behind it (2 and up, after Space) when Names has it
function LfsUniqueName(const Base: string; Names: TStrings; const Space: string = ''): string;
// A parameter of the command line is Name=value
function LfsIsParam(const Param, Name: string): boolean;
// The value of the parameter Name=value on the command line, '' without it
function LfsParamValue(const Name: string): string;
// When a file was written last, in this computer's time; 0 when there is none
function LfsFileTime(const FileName: string): TDateTime;
// The same as ms since 1970 in UTC, and the file's bytes; false when there is none
function LfsFileInfo(const FileName: string; out Time, Size: Int64): boolean;
// The bytes of a file, the first Most of a longer one; '' when there is none. Share: fmShareDenyNone for one that
// another program may be writing
function LfsFileBytes(const FileName: string; Most: Integer = MaxInt; Share: Word = fmShareDenyWrite): AnsiString;
// Bytes made the file FileName at once: written to a file beside it, which then takes its place, so the file is
// whole whenever the program ends. The one there was is kept as Backup ('': not kept)
procedure LfsWriteFile(const FileName: string; const Bytes: TLfsBytes; const Backup: string = '');
// The files of a mask ('C:\work\*.lfsproj'), each with the mask's folder, added to Files
procedure LfsFindFiles(const Mask: string; Files: TStrings);
// The text of an RCDATA resource of Instance, plain ASCII
function LfsResourceText(Instance: THandle; const Name: string): string;
// A file's text: UTF-8, or LFS text when its bytes are no UTF-8 (what saveData wrote before it wrote UTF-8)
function LfsFileText(const FileName: string): WideString;
// A window for messages only, those sent or posted to it: Method gets them. Not one of the screen, as that of
// AllocateHWnd is: Wine without a display makes none of those. Classes.DeallocateHWnd ends it
function LfsNewWindow(Method: TWndMethod): HWND;
// Dispatches the messages waiting for this thread: a program without the VCL's message loop gets its components'
// packets and timers with it
procedure LfsDispatchMessages;
// What is to be painted in this thread's windows painted now, before something that keeps the thread from it
procedure LfsPaintWindows;
// Room for at least Needed items in a reused array (its length is its capacity), grown with
// LfsGrowCapacity; the items it holds stay
procedure LfsReserve(var A: TLfsPointArray; Needed: Integer; Minimum: Integer = 256); overload;
procedure LfsReserve(var A: TLfsSingleArray; Needed: Integer; Minimum: Integer = 256); overload;
procedure LfsReserve(var A: TLfsByteArray; Needed: Integer; Minimum: Integer = 256); overload;
procedure LfsReserve(var A: TLfsIntPointArray; Needed: Integer; Minimum: Integer = 256); overload;
procedure LfsReserve(var A: TLfsBooleanArray; Needed: Integer; Minimum: Integer = 256); overload;
function LfsChange(var Field: TColor; const Value: TColor): boolean; overload;
function LfsChange(var Field: Integer; const Value: Integer): boolean; overload;
function LfsChange(var Field: Word; const Value: Word): boolean; overload;
function LfsChange(var Field: Byte; const Value: Byte): boolean; overload;
function LfsChange(var Field: Boolean; const Value: Boolean): boolean; overload;
function LfsChange(var Field: Single; const Value: Single): boolean; overload;
function LfsChange(var Field: string; const Value: string): boolean; overload;
function iif(AValue: boolean; const ATrue: Double; const AFalse: Double): Double; overload;
function iif(AValue: boolean; const ATrue: string; const AFalse: string): string; overload;
function iif(AValue: boolean; const ATrue: boolean; const AFalse: boolean): boolean; overload;
function iif(AValue: boolean; const ATrue: Integer; const AFalse: Integer): Integer; overload;

var
  LfsSinCosLookup: TLfsSinCosLookup;

const
  // The kind of a line that gives a total: whether all went well
  LfsLogTotals: array[boolean] of TLfsLogKind = (lkError, lkPassed);

implementation

uses
  Math;

function LfsSize(Width, Height: single): TLfsSize;
begin
  Result.Width := Width;
  Result.Height := Height;
end;

function LfsPoint(X, Y: single): TLfsPoint;
begin
  Result.X := X;
  Result.Y := Y;
end;

function LfsPoint(Point: TPoint): TLfsPoint;
begin
  Result := LfsPoint(Point.X, Point.Y);
end;

function LfsPointToPoint(Point: TLfsPoint): TPoint;
begin
  Result := Types.Point(Round(Point.X), Round(Point.Y));
end;

function LfsRect(Left, Top, Right, Bottom: single): TLfsRect;
begin
  Result.Left := Left;
  Result.Top := Top;
  Result.Bottom := Bottom;
  Result.Right := Right;
end;

function LfsExtendRect(var Rect: TLfsRect; X, Y: single; var Empty: boolean; Padding: single = 0): boolean;
begin
  Result := false;
  if Empty then
    begin
      Rect := LfsRect(X - Padding, Y + Padding, X + Padding, Y - Padding);
      Empty := false;
      exit;
    end;
  if X < Rect.Left then
    begin
      Rect.Left := X - Padding;
      Result := true;
    end;
  if X > Rect.Right then
    begin
      Rect.Right := X + Padding;
      Result := true;
    end;
  if Y > Rect.Top then
    begin
      Rect.Top := Y + Padding;
      Result := true;
    end;
  if Y < Rect.Bottom then
    begin
      Rect.Bottom := Y - Padding;
      Result := true;
    end;
end;

function LfsGrowRect(const Rect: TLfsRect; Share: single): TLfsRect;
var
  dX, dY: single;
begin
  dX := (Rect.Right - Rect.Left) * Share;
  dY := (Rect.Top - Rect.Bottom) * Share;
  Result := LfsRect(Rect.Left - dX, Rect.Top + dY, Rect.Right + dX, Rect.Bottom - dY);
end;

function LfsRect(Rect: TRect): TLfsRect;
begin
  Result := LfsRect(Rect.Left, Rect.Top, Rect.Right, Rect.Bottom);
end;

function LfsRectToRect(Rect: TLfsRect): TRect;
begin
  Result := Types.Rect(Round(Rect.Left), Round(Rect.Top), Round(Rect.Right), Round(Rect.Bottom));
end;

function LfsHeadingDegrees(Value: Longint): Double;
begin
  Result := Value * (360 / 65536);
end;

function LfsDegreesHeading(Degrees: Double; FullTurn: Integer): Integer;
begin
  Result := Round(Degrees * FullTurn / 360) mod FullTurn;
  if Result < 0 then Inc(Result, FullTurn);
end;

function LfsAngle(Value: Longint): Word;
begin
  Result := Round(LfsHeadingDegrees(Value));
end;

function LfsHeadingRad(Value: Longint): Extended;
begin
  Result := Value * (2 * Pi / 65536);
end;

function LfsByteHeadingRad(Value: Byte): Extended;
begin
  Result := Value * (2 * Pi / 256);
end;

procedure LfsToLocal(Heading: Extended; dx, dy: Extended; out Right, Ahead: Extended);
var
  SC: TLfsSinCos;
begin
  SinCos(Heading, SC.sin, SC.cos);
  LfsToLocal(SC, dx, dy, Right, Ahead);
end;

procedure LfsToLocal(const SinCos: TLfsSinCos; dx, dy: Extended; out Right, Ahead: Extended);
begin
  Right := dx * SinCos.cos + dy * SinCos.sin;
  Ahead := -dx * SinCos.sin + dy * SinCos.cos;
end;

// LFS world units: 65536 = 1 metre
function LfsUnit(Value: Longint): single;
begin
  result := Value / 65536;
end;

function LfsUnitL(Value: Longint): Longint;
begin
  result := Value div 65536;
end;

function LfsUnitDelta(A, B: Longint): Double;
begin
  Result := (1.0 * A - B) / 65536;
end;

function LfsSpeedMS(Value: Longint): Single;
begin
  Result := Value * 100 / 32768;
end;

// m/s / 100 is exactly Value / 32768 again; the products in this order keep the rounding of
// the speeds exactly half way between two km/h (e.g. 6144 = 67.5 km/h: 67)
function LfsSpeed(Value: Longint): Word;
begin
  Result := Round(LfsSpeedMS(Value) / 100 * 3.6 * 100);
end;

procedure LfsRaceLength(RaceLaps: Byte; out Laps, Minutes: Integer);
begin
  Laps := 0;
  Minutes := 0;
  case RaceLaps of
    1..99: Laps := RaceLaps;
    100..190: Laps := (RaceLaps - 100) * 10 + 100;
    191..238: Minutes := (RaceLaps - 190) * 60;
  end;
end;

function LfsRaceLaps(Laps, Minutes: Integer): Byte;
begin
  if Minutes > 0 then Result := 190 + Minutes div 60
  else if Laps < 100 then Result := Laps
  else Result := 100 + (Laps - 100) div 10;
end;

function LfsSpeedKmh(Value: Longint): Double;
begin
  Result := Value * 360 / 32768;
end;

function LfsContactUnit(Value: Integer): Single;
begin
  Result := Value / 16;
end;

function LfsClosingSpeed(SpClose: Word): Single;
begin
  Result := (SpClose and $0FFF) / 10;
end;

function LfsTimeText(Ms: Cardinal): string;
begin
  if Ms < 3600000 then Result := Format('%d', [Ms div 60000])
  else Result := Format('%d:%.2d', [Ms div 3600000, Ms div 60000 mod 60]);
  Result := Result + Format(':%.2d.%.3d', [Ms div 1000 mod 60, Ms mod 1000]);
end;

function LfsDistance(const A, B: TLfsPoint): Extended;
begin
  Result := Hypot(A.X - B.X, A.Y - B.Y);
end;

function LfsLerp(const A, B: TLfsPoint; T: Single): TLfsPoint;
begin
  Result.X := A.X + (B.X - A.X) * T;
  Result.Y := A.Y + (B.Y - A.Y) * T;
end;

function LfsProject(const P, A, B: TLfsPoint; out T: Single): boolean;
var
  Len2: Single;
begin
  Len2 := Sqr(B.X - A.X) + Sqr(B.Y - A.Y);
  Result := Len2 <> 0;
  if Result then
    T := ((P.X - A.X) * (B.X - A.X) + (P.Y - A.Y) * (B.Y - A.Y)) / Len2
  else
    T := 0.5;
end;

function LfsBlendColor(A, B: TColor; T: single): TColor;
begin
  A := ColorToRGB(A);
  B := ColorToRGB(B);
  if T < 0 then T := 0 else if T > 1 then T := 1;
  Result := RGB(
    Round(GetRValue(A) + (GetRValue(B) - GetRValue(A)) * T),
    Round(GetGValue(A) + (GetGValue(B) - GetGValue(A)) * T),
    Round(GetBValue(A) + (GetBValue(B) - GetBValue(A)) * T));
end;

function LfsBrightness(Color: TColor): Integer;
begin
  Color := ColorToRGB(Color);
  Result := (3 * GetRValue(Color) + 6 * GetGValue(Color) + GetBValue(Color)) div 10;
end;

function LfsIsDark(Ground: TColor): boolean;
begin
  Result := LfsBrightness(Ground) < 128;
end;

function LfsFontHeight(Font: TFont): Integer;
var
  DC: HDC;
  Old: HGDIOBJ;
  Metrics: TTextMetric;
begin
  DC := GetDC(0);
  Old := SelectObject(DC, Font.Handle);
  GetTextMetrics(DC, Metrics);
  SelectObject(DC, Old);
  ReleaseDC(0, DC);
  Result := Metrics.tmHeight;
end;

procedure LfsDrawRowText(Canvas: TCanvas; const Text: string; R: TRect);
begin
  SetBkMode(Canvas.Handle, TRANSPARENT);
  DrawText(Canvas.Handle, PChar(Text), Length(Text), R, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

function LfsNameList(const Names: array of string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Names) do
    if i = 0 then Result := Names[0] else Result := Result + ', ' + Names[i];
end;

function LfsNameIndex(const Value: string; const Names: array of string): Integer;
begin
  for Result := 0 to High(Names) do
    if SameText(Value, Names[Result]) then exit;
  Result := -1;
end;

function LfsColorF(Color: TColor; Opacity: Single = 1): TLfsColorF;
begin
  Color := ColorToRGB(Color);
  Result.R := GetRValue(Color) / 255;
  Result.G := GetGValue(Color) / 255;
  Result.B := GetBValue(Color) / 255;
  Result.A := Opacity;
end;

// A Unicode Delphi's string is UTF-16 already: both are plain copies there
function LfsToWide(const Text: string): WideString;
{$IFDEF UNICODE}
begin
  Result := Text;
end;
{$ELSE}
var
  Len: Integer;
begin
  Result := '';
  if Text = '' then exit;
  Len := MultiByteToWideChar(CP_ACP, 0, PAnsiChar(Text), Length(Text), nil, 0);
  SetLength(Result, Len);
  if Len > 0 then
    MultiByteToWideChar(CP_ACP, 0, PAnsiChar(Text), Length(Text), PWideChar(Result), Len);
end;
{$ENDIF}

function LfsFromWide(const Text: WideString): string;
{$IFDEF UNICODE}
begin
  Result := Text;
end;
{$ELSE}
var
  Len: Integer;
begin
  Result := '';
  if Text = '' then exit;
  Len := WideCharToMultiByte(CP_ACP, 0, PWideChar(Text), Length(Text), nil, 0, nil, nil);
  SetLength(Result, Len);
  if Len > 0 then
    WideCharToMultiByte(CP_ACP, 0, PWideChar(Text), Length(Text), PAnsiChar(Result), Len, nil, nil);
end;
{$ENDIF}

function LfsShortened(const Text: string; Max: Integer): string;
var
  Wide: WideString;
begin
  Result := Text;
  if Length(Text) <= Max then exit; // a text has at least as many bytes as characters
  Wide := LfsToWide(Text);
  if Length(Wide) <= Max then exit;
  // Not between the two halves of a character
  if (Max > 0) and (Ord(Wide[Max]) and $FC00 = $D800) then Dec(Max);
  Result := LfsFromWide(Copy(Wide, 1, Max)) + '...';
end;

function LfsFirstWord(const Text: string; out Rest: string): string;
var
  At: Integer;
begin
  At := Pos(' ', Text + ' ');
  Result := Copy(Text, 1, At - 1);
  Rest := Trim(Copy(Text, At + 1, MaxInt));
end;

procedure LfsWrap(const Text: string; Max: Integer; Lines: TStrings);
var
  Rest: WideString;
  At: Integer;
begin
  Lines.Clear;
  Rest := Trim(LfsToWide(Text));
  while Length(Rest) > Max do
    begin
      At := Max + 1;
      while (At > 1) and (Rest[At] <> ' ') do
        Dec(At);
      if At = 1 then At := Max + 1;
      Lines.Add(LfsFromWide(TrimRight(Copy(Rest, 1, At - 1))));
      Rest := TrimLeft(Copy(Rest, At, MaxInt));
    end;
  if Rest <> '' then Lines.Add(LfsFromWide(Rest));
end;

type
  // An LFS code page: the letter of its ^x switch
  TLfsCodePage = record
    Letter: AnsiChar;
    CodePage: UINT;
  end;

const
  // LFS's special characters: each escape letter followed by the character it stands for
  LfsSpecials: string = 'v|a*c:d\s/q?t"l<r>h#^^';
  // LFS's code pages, Latin-1 (^L, the default) first: the order the encoder tries them in
  LfsCodePages: array[0..9] of TLfsCodePage = ((Letter: 'L'; CodePage: 1252), (Letter: 'E'; CodePage: 1250),
    (Letter: 'T'; CodePage: 1254), (Letter: 'B'; CodePage: 1257), (Letter: 'G'; CodePage: 1253),
    (Letter: 'C'; CodePage: 1251), (Letter: 'J'; CodePage: 932), (Letter: 'S'; CodePage: 936),
    (Letter: 'K'; CodePage: 949), (Letter: 'H'; CodePage: 950));
  LfsDefaultCodePage = 1252;
  NoBestFit = $400; // WC_NO_BEST_FIT_CHARS (not in Delphi 7's Windows unit)

// The code page of a ^x switch; 0 when x is none (^9: the default colour and code page)
function SwitchCodePage(C: Char): UINT;
var
  k: Integer;
begin
  Result := 0;
  if C = '9' then Result := LfsDefaultCodePage;
  for k := Low(LfsCodePages) to High(LfsCodePages) do
    if Char(LfsCodePages[k].Letter) = C then Result := LfsCodePages[k].CodePage;
end;

// The letter of an LFS code page's ^x switch
function CodePageLetter(CodePage: UINT): AnsiChar;
var
  k: Integer;
begin
  Result := 'L';
  for k := Low(LfsCodePages) to High(LfsCodePages) do
    if LfsCodePages[k].CodePage = CodePage then Result := LfsCodePages[k].Letter;
end;

// LFS text to UTF-16. LFS text is bytes in the code page the last ^x switch chose (^L Latin-1
// from the start; ^9 too): each run of bytes goes to Unicode in its own code page. In a
// double-byte code page (^J ^S ^K ^H) a lead byte and the byte after it are one character: that
// byte may be '^'. KeepEscapes false: the special characters (^v |, ^a *, ...) become themselves,
// a colour (^0..^9) starts a new run, unknown escapes are dropped; true: one run, the escapes
// other than code page switches kept as they are.
function DecodeLfsText(const Text: string; KeepEscapes: boolean): TLfsTextRuns;
var
  Wide: WideString;
  Bytes, Run: AnsiString;
  Escape: Char;
  CodePage: UINT;
  Color, i, k: Integer;

  // The bytes of the current code page so far, to Unicode
  procedure FlushRun;
  var
    Len: Integer;
    Buf: WideString;
  begin
    if Run = '' then exit;
    Len := MultiByteToWideChar(CodePage, 0, PAnsiChar(Run), Length(Run), nil, 0);
    SetLength(Buf, Len);
    if Len > 0 then
      MultiByteToWideChar(CodePage, 0, PAnsiChar(Run), Length(Run), PWideChar(Buf), Len);
    Wide := Wide + Buf;
    Run := '';
  end;

  // The text so far, in the current colour
  procedure AddRun;
  begin
    FlushRun;
    if Wide = '' then exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Text := Wide;
    Result[High(Result)].Color := Color;
    Wide := '';
  end;

begin
  Result := nil;
  Wide := '';
  Run := '';
  CodePage := LfsDefaultCodePage;
  Color := -1;
  // The bytes LFS sent: a Unicode Delphi's string has them decoded in the process code page
  // (LfsStr), which gives them back
  Bytes := LfsBytes(Text);
  i := 1;
  while i <= Length(Bytes) do
    if IsDBCSLeadByteEx(CodePage, Byte(Bytes[i])) and (i < Length(Bytes)) then
      begin
        Run := Run + Bytes[i] + Bytes[i + 1];
        Inc(i, 2);
      end
    else if (Bytes[i] = '^') and (i < Length(Bytes)) then
      begin
        Escape := Char(Bytes[i + 1]);
        k := Pos(Escape, LfsSpecials);
        // Kept: every escape but a code page switch (^9, a colour too, kept and switching)
        if KeepEscapes and ((SwitchCodePage(Escape) = 0) or (Escape = '9')) then
          Run := Run + '^' + AnsiChar(Escape);
        if KeepEscapes then
          begin
            if SwitchCodePage(Escape) <> 0 then
              begin
                FlushRun;
                CodePage := SwitchCodePage(Escape);
              end;
          end
        else if Odd(k) then
          Run := Run + AnsiChar(LfsSpecials[k + 1]) // ASCII: the same in every code page
        else
          begin
            if LfsIsDigit(Escape) then
              begin
                AddRun;
                // ^8 and ^9: the default colour
                Color := Ord(Escape) - Ord('0');
                if Color > 7 then Color := -1;
              end;
            if SwitchCodePage(Escape) <> 0 then
              begin
                FlushRun;
                CodePage := SwitchCodePage(Escape);
              end;
          end;
        Inc(i, 2);
      end
    else
      begin
        Run := Run + Bytes[i];
        Inc(i);
      end;
  AddRun;
end;

function LfsTextRuns(const Text: string): TLfsTextRuns;
begin
  Result := DecodeLfsText(Text, false);
end;

procedure LfsDropOutline(Radius, TipRatio: Single; var Left, Right: TLfsDropSide);
var
  i: Integer;
  Start, A: Single;
begin
  Left[0] := LfsPoint(Radius * TipRatio, 0);
  Right[0] := Left[0];
  Start := ArcCos(1 / TipRatio);
  for i := 0 to LfsDropSteps do
    begin
      A := Start + (Pi - Start) * i / LfsDropSteps;
      Left[i + 1] := LfsPoint(Cos(A) * Radius, Sin(A) * Radius);
      Right[i + 1] := LfsPoint(Cos(A) * Radius, -Sin(A) * Radius);
    end;
end;

function LfsTextToWide(const Text: string): WideString;
var
  Runs: TLfsTextRuns;
begin
  Runs := DecodeLfsText(Text, true);
  if Runs = nil then Result := '' else Result := Runs[0].Text;
end;

// Text in LFS's code pages, starting in CodePage, which it leaves at the code page in use at the end
function EncodeLfs(const Text: WideString; var CodePage: UINT): AnsiString;
var
  Bytes, Letter: AnsiString;
  Escape, Found: boolean;
  i, k: Integer;

  // C in code page CP (no best fit: a letter it lacks is none)
  function Encode(CP: UINT; C: WideChar; out Encoded: AnsiString): boolean;
  var
    Buf: array[0..7] of AnsiChar;
    Len: Integer;
    UsedDefault: BOOL;
  begin
    UsedDefault := false;
    Len := WideCharToMultiByte(CP, NoBestFit, @C, 1, Buf, SizeOf(Buf), nil, @UsedDefault);
    Result := (Len > 0) and not UsedDefault;
    if Result then SetString(Encoded, Buf, Len);
  end;

begin
  Bytes := '';
  Escape := false;
  for i := 1 to Length(Text) do
    if Ord(Text[i]) < 128 then
      begin
        Bytes := Bytes + AnsiChar(Text[i]);
        // ^9 brings the default code page back; ^^ is a caret
        if Escape and (Text[i] = '9') then CodePage := LfsDefaultCodePage;
        Escape := not Escape and (Text[i] = '^');
      end
    else
      begin
        Escape := false;
        if Encode(CodePage, Text[i], Letter) then
          Bytes := Bytes + Letter
        else
          begin
            Found := false;
            for k := Low(LfsCodePages) to High(LfsCodePages) do
              if not Found and Encode(LfsCodePages[k].CodePage, Text[i], Letter) then
                begin
                  Bytes := Bytes + '^' + LfsCodePages[k].Letter + Letter;
                  CodePage := LfsCodePages[k].CodePage;
                  Found := true;
                end;
            if not Found then Bytes := Bytes + '?';
          end;
      end;
  Result := Bytes;
end;

function LfsWideToText(const Text: WideString): string;
var
  CodePage: UINT;
begin
  CodePage := LfsDefaultCodePage;
  Result := LfsFromBytes(EncodeLfs(Text, CodePage));
end;

function LfsEscaped(const Text: string): string;
var
  i, k: Integer;
  Escape: Char;
begin
  Result := '';
  for i := 1 to Length(Text) do
    begin
      Escape := #0;
      for k := 1 to Length(LfsSpecials) div 2 do
        if Text[i] = LfsSpecials[2 * k] then Escape := LfsSpecials[2 * k - 1];
      if Escape <> #0 then
        Result := Result + '^' + Escape
      else
        Result := Result + Text[i];
    end;
end;

function LfsIsDigit(C: Char): boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function LfsColorlessWide(const Text: string): WideString;
var
  Runs: TLfsTextRuns;
  i: Integer;
begin
  Runs := LfsTextRuns(Text);
  Result := '';
  for i := 0 to High(Runs) do
    Result := Result + Runs[i].Text;
  Result := Trim(Result);
end;

// By UTF-16, which keeps the code page ^9 switches back
function LfsDropColors(const Text: string): string;
var
  Wide: WideString;
  i: Integer;
begin
  Result := Text;
  if Pos('^', Text) = 0 then exit;
  Wide := LfsTextToWide(Text);
  i := 1;
  while i < Length(Wide) do
    if Wide[i] <> '^' then
      Inc(i)
    else if (Wide[i + 1] >= '0') and (Wide[i + 1] <= '9') then
      Delete(Wide, i, 2)
    else
      Inc(i, 2);
  Result := LfsWideToText(Wide);
end;

function LfsLogRuns(const Line: WideString; Kind: TLfsLogKind): TLfsTextRuns;
begin
  Result := nil;
  if Kind = lkMessage then
    Result := LfsTextRuns(LfsWideToText(Line))
  else if Line <> '' then
    begin
      SetLength(Result, 1);
      Result[0].Text := Line;
      Result[0].Color := -1;
    end;
end;

function LfsLogText(const Line: WideString; Kind: TLfsLogKind): WideString;
begin
  if Kind = lkMessage then Result := LfsColorlessWide(LfsWideToText(Line)) else Result := Line;
end;

// LfsColorlessWide to the code page of the process, where a letter it lacks becomes its closest
// one or '?'
function LfsColorless(Text: string): string;
begin
  Result := LfsFromWide(LfsColorlessWide(Text));
end;

// Length of the text of a fixed-size packet text field, which is not always zero terminated
function StrLength(const Buf: array of AnsiChar): Integer;
begin
  Result := 0;
  while (Result < Length(Buf)) and (Buf[Result] <> #0) do
    Inc(Result);
end;

// Len characters of Text into a fixed-size packet text field, truncated to leave room for
// the terminating zero, the rest zero filled; the number of characters written
function StoreStr(var Buf: array of AnsiChar; Text: PAnsiChar; Len: Integer): Integer;
begin
  FillChar(Buf[0], Length(Buf), 0);
  Result := Len;
  if Result > High(Buf) then Result := High(Buf);
  if Result > 0 then Move(Text^, Buf[0], Result);
end;

function LfsStr(const Buf: array of AnsiChar): string;
var
  Text: AnsiString;
begin
  SetString(Text, PAnsiChar(@Buf[0]), StrLength(Buf));
  Result := LfsFromBytes(Text);
end;

procedure LfsButtonText(const Bytes: AnsiString; out Caption, Text: string);
var
  Start: Integer;
begin
  Start := 1;
  Caption := '';
  if (Bytes <> '') and (Bytes[1] = #0) then
    begin
      Caption := LfsFromBytes(AnsiString(PAnsiChar(@Bytes[2])));
      Start := 2 + Length(AnsiString(PAnsiChar(@Bytes[2]))) + 1;
    end;
  if Start <= Length(Bytes) then Text := LfsFromBytes(AnsiString(PAnsiChar(@Bytes[Start]))) else Text := '';
end;

function LfsFromBytes(const Bytes: AnsiString): string;
{$IFDEF UNICODE}
var
  i: Integer;
begin
  SetLength(Result, Length(Bytes));
  for i := 1 to Length(Bytes) do
    Result[i] := Char(Byte(Bytes[i]));
end;
{$ELSE}
begin
  Result := Bytes;
end;
{$ENDIF}

function LfsBytes(const Text: string): AnsiString;
{$IFDEF UNICODE}
var
  CodePage, Before: UINT;
  Escape: boolean;
  i, j: Integer;
begin
  Result := '';
  CodePage := LfsDefaultCodePage;
  Escape := false;
  i := 1;
  while i <= Length(Text) do
    if Ord(Text[i]) <= 255 then
      begin
        Result := Result + AnsiChar(Ord(Text[i]));
        // The code page the bytes are in, as their ^x switches set it
        if Escape and (SwitchCodePage(Text[i]) <> 0) then CodePage := SwitchCodePage(Text[i]);
        Escape := not Escape and (Text[i] = '^');
        Inc(i);
      end
    else
      begin
        // A run of letters above U+00FF in LFS's code pages, then the bytes' code page again
        j := i;
        while (j <= Length(Text)) and (Ord(Text[j]) > 255) do Inc(j);
        Before := CodePage;
        Result := Result + EncodeLfs(Copy(Text, i, j - i), CodePage);
        if CodePage <> Before then Result := Result + '^' + CodePageLetter(Before);
        CodePage := Before;
        Escape := false;
        i := j;
      end;
end;
{$ELSE}
begin
  Result := Text;
end;
{$ENDIF}

// Writes a fixed-size packet text field; returns the number of characters written
function LfsSetStr(var Buf: array of AnsiChar; const Text: string): Integer;
var
  Bytes: AnsiString;
begin
  Bytes := LfsBytes(Text);
  Result := StoreStr(Buf, PAnsiChar(Bytes), Length(Bytes));
end;

procedure LfsCopyStr(var Dest: array of AnsiChar; const Source: array of AnsiChar);
begin
  StoreStr(Dest, @Source[0], StrLength(Source));
end;

// Adds Client to (or removes it from) the client list of Server, with free notifications
// both ways so that neither keeps a dangling reference when the other is destroyed
procedure LfsLink(Server: TComponent; List: TList; Client: TComponent; Linked: boolean);
begin
  if Server = nil then exit;
  if Linked then
    begin
      if Assigned(List) and (List.IndexOf(Client) < 0) then List.Add(Client);
      Server.FreeNotification(Client);
    end
  else
    begin
      if Assigned(List) then List.Remove(Client);
      Server.RemoveFreeNotification(Client);
    end;
end;

procedure LfsRelink(Client: TComponent; var Server: TComponent; Value: TComponent; ListOf: TLfsClientList = nil);

  function ClientsOf(Server: TComponent): TList;
  begin
    if Assigned(ListOf) then Result := ListOf(Server) else Result := nil;
  end;

begin
  if Server = Value then exit;
  if Assigned(Server) then
    LfsLink(Server, ClientsOf(Server), Client, false);
  Server := Value;
  if Assigned(Server) then
    LfsLink(Server, ClientsOf(Server), Client, true);
end;

procedure LfsAlphaBlend(DC: HDC; const R: TRect; Source: HDC; SourceWidth, SourceHeight: Integer;
  Alpha: Byte; PerPixel: boolean);
var
  Blend: TBlendFunction;
begin
  Blend.BlendOp := AC_SRC_OVER;
  Blend.BlendFlags := 0;
  Blend.SourceConstantAlpha := Alpha;
  if PerPixel then Blend.AlphaFormat := AC_SRC_ALPHA else Blend.AlphaFormat := 0;
  Windows.AlphaBlend(DC, R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top, Source, 0, 0,
    SourceWidth, SourceHeight, Blend);
end;

function LfsPlainName(const Name: string): boolean;
begin
  Result := (Trim(Name) <> '') and (LastDelimiter('\/:*?"<>|', Name) = 0);
end;

function LfsZoomKey(Key: Word; Shift: TShiftState): TLfsZoomCommand;
const
  VK_OEM_PLUS = $BB;
  VK_OEM_MINUS = $BD;
begin
  Result := zcNone;
  if not (ssCtrl in Shift) then exit;
  case Key of
    VK_ADD, VK_OEM_PLUS: Result := zcIn;
    VK_SUBTRACT, VK_OEM_MINUS: Result := zcOut;
    Ord('0'), VK_NUMPAD0: Result := zcFit;
  end;
end;

function LfsNumberBytes(Value: Int64; out Bytes: TLfsNumberBytes): Integer;
begin
  Result := 0;
  repeat
    Bytes[Result] := Value and $7F;
    Value := Value shr 7;
    if Value <> 0 then Bytes[Result] := Bytes[Result] or $80;
    Inc(Result);
  until Value = 0;
end;

function LfsFolded(Value: Integer): Cardinal;
begin
  Result := Cardinal(Value) shl 1;
  if Value < 0 then Result := not Result;
end;

function CryptBinaryToString(Data: Pointer; Size, Flags: DWORD; Text: PAnsiChar; var Length: DWORD): BOOL; stdcall;
  external 'crypt32.dll' name 'CryptBinaryToStringA';

function LfsBase64(const Bytes: AnsiString): AnsiString;
const
  Base64 = $40000001; // CRYPT_STRING_BASE64 or CRYPT_STRING_NOCRLF
var
  Size: DWORD;
begin
  Result := '';
  if Bytes = '' then exit;
  // The size with the #0 after the text, then without it
  if not CryptBinaryToString(PAnsiChar(Bytes), Length(Bytes), Base64, nil, Size) then RaiseLastOSError;
  SetLength(Result, Size);
  if not CryptBinaryToString(PAnsiChar(Bytes), Length(Bytes), Base64, PAnsiChar(Result), Size) then RaiseLastOSError;
  SetLength(Result, Size);
end;

function LfsUniqueName(const Base: string; Names: TStrings; const Space: string): string;
var
  n: Integer;
begin
  Result := Base;
  n := 1;
  while Names.IndexOf(Result) >= 0 do
    begin
      Inc(n);
      Result := Base + Space + IntToStr(n);
    end;
end;

function FileData(const FileName: string; out Data: TWin32FileAttributeData): boolean;
begin
  Result := GetFileAttributesEx(PChar(FileName), GetFileExInfoStandard, @Data);
end;

function LfsFileInfo(const FileName: string; out Time, Size: Int64): boolean;
const
  Units = 10000; // of a FILETIME in a ms
  UnixStart = 11644473600000; // ms from its first day, in 1601, to 1970
var
  Data: TWin32FileAttributeData;
begin
  Result := FileData(FileName, Data);
  if not Result then exit;
  Time := (Int64(Data.ftLastWriteTime.dwHighDateTime) shl 32 or Data.ftLastWriteTime.dwLowDateTime) div Units - UnixStart;
  Size := Int64(Data.nFileSizeHigh) shl 32 or Data.nFileSizeLow;
end;

function LfsFileTime(const FileName: string): TDateTime;
var
  Data: TWin32FileAttributeData;
  Local: TFileTime;
  Time: TSystemTime;
begin
  if FileData(FileName, Data) and
    FileTimeToLocalFileTime(Data.ftLastWriteTime, Local) and FileTimeToSystemTime(Local, Time) then
    Result := SystemTimeToDateTime(Time)
  else
    Result := 0;
end;

function LfsIsParam(const Param, Name: string): boolean;
begin
  Result := SameText(Copy(Param, 1, Length(Name) + 1), Name + '=');
end;

function LfsParamValue(const Name: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to ParamCount do
    if LfsIsParam(ParamStr(i), Name) then
      Result := Copy(ParamStr(i), Length(Name) + 2, MaxInt);
end;

// The bytes as UTF-8, '' when they are none
function ValidUtf8(const Bytes: AnsiString): WideString;
const
  ErrInvalidChars = 8; // MB_ERR_INVALID_CHARS
begin
  SetLength(Result, MultiByteToWideChar(CP_UTF8, ErrInvalidChars, PAnsiChar(Bytes), Length(Bytes), nil, 0));
  if Result <> '' then
    MultiByteToWideChar(CP_UTF8, ErrInvalidChars, PAnsiChar(Bytes), Length(Bytes), PWideChar(Result), Length(Result));
end;

function LfsFileText(const FileName: string): WideString;
var
  Bytes: AnsiString;
begin
  Bytes := LfsFileBytes(FileName);
  Result := ValidUtf8(Bytes);
  if (Result = '') and (Bytes <> '') then Result := LfsTextToWide(LfsFromBytes(Bytes));
end;

procedure LfsFindFiles(const Mask: string; Files: TStrings);
var
  Search: TSearchRec;
begin
  if FindFirst(Mask, faAnyFile and not faDirectory, Search) <> 0 then exit;
  try
    repeat
      Files.Add(ExtractFilePath(Mask) + Search.Name);
    until FindNext(Search) <> 0;
  finally
    SysUtils.FindClose(Search);
  end;
end;

function LfsResourceText(Instance: THandle; const Name: string): string;
var
  Stream: TResourceStream;
  Bytes: AnsiString;
begin
  Stream := TResourceStream.Create(Instance, Name, RT_RCDATA);
  try
    SetLength(Bytes, Stream.Size);
    if Stream.Size > 0 then Stream.ReadBuffer(Bytes[1], Stream.Size);
  finally
    Stream.Free;
  end;
  Result := string(Bytes);
end;

function LfsFileBytes(const FileName: string; Most: Integer; Share: Word): AnsiString;
var
  Stream: TFileStream;
begin
  Result := '';
  if not FileExists(FileName) then exit;
  Stream := TFileStream.Create(FileName, fmOpenRead or Share);
  try
    if Stream.Size < Most then Most := Stream.Size;
    SetLength(Result, Most);
    if Result <> '' then Stream.ReadBuffer(Result[1], Length(Result));
  finally
    Stream.Free;
  end;
end;

// Windows' ReplaceFile, which Delphi 7 does not declare
function SwapFile(Replaced, Replacement, Backup: PChar; Flags: DWORD; Exclude, Reserved: Pointer): BOOL; stdcall;
  external kernel32 name {$IFDEF UNICODE}'ReplaceFileW'{$ELSE}'ReplaceFileA'{$ENDIF};

// SwapFile keeps the file's rights and takes both steps in one; where it does not work (a file system without it) the
// backup is a copy, and the new file is moved over the old one
procedure LfsWriteFile(const FileName: string; const Bytes: TLfsBytes; const Backup: string);
const
  TempExt = '.tmp';
var
  Temp: string;
  Stream: TFileStream;
  Old: PChar;
begin
  Temp := FileName + TempExt;
  try
    Stream := TFileStream.Create(Temp, fmCreate);
    try
      if Bytes <> '' then Stream.WriteBuffer(Bytes[1], Length(Bytes));
      FlushFileBuffers(Stream.Handle);
    finally
      Stream.Free;
    end;
    if Backup = '' then Old := nil else Old := PChar(Backup);
    if FileExists(FileName) and SwapFile(PChar(FileName), PChar(Temp), Old, 0, nil, nil) then exit;
    if Assigned(Old) and FileExists(FileName) then CopyFile(PChar(FileName), Old, false);
    if not MoveFileEx(PChar(Temp), PChar(FileName), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  except
    DeleteFile(Temp);
    raise;
  end;
end;

function LfsNewWindow(Method: TWndMethod): HWND;
const
  HWND_MESSAGE = HWND(-3); // not in Delphi 7's Windows unit
  WindowClass: TWndClass = (lpfnWndProc: @DefWindowProc; lpszClassName: 'TLfsWindow');
var
  NewClass, Known: TWndClass;
begin
  NewClass := WindowClass;
  NewClass.hInstance := HInstance;
  // An unloaded package leaves its class behind, with the address DefWindowProc had in that build
  if not GetClassInfo(HInstance, NewClass.lpszClassName, Known) or (Known.lpfnWndProc <> NewClass.lpfnWndProc) then
    begin
      Windows.UnregisterClass(NewClass.lpszClassName, HInstance);
      Windows.RegisterClass(NewClass);
    end;
  Result := CreateWindow(NewClass.lpszClassName, '', 0, 0, 0, 0, 0, HWND_MESSAGE, 0, HInstance, nil);
  if Result = 0 then RaiseLastOSError;
  {$IFDEF CPUX64}SetWindowLongPtr{$ELSE}SetWindowLong{$ENDIF}(Result, GWL_WNDPROC, LPARAM(MakeObjectInstance(Method)));
end;

procedure LfsDispatchMessages;
var
  Msg: TMsg;
begin
  while PeekMessage(Msg, 0, 0, 0, PM_REMOVE) do
    begin
      TranslateMessage(Msg);
      DispatchMessage(Msg);
    end;
end;

function PaintWindow(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  RedrawWindow(Wnd, nil, 0, RDW_UPDATENOW or RDW_ALLCHILDREN);
  Result := true;
end;

procedure LfsPaintWindows;
begin
  EnumThreadWindows(GetCurrentThreadId, @PaintWindow, 0);
end;

function LfsFileFrom(const Folder, FileName: string): string;
begin
  Result := FileName;
  if (ExtractFileDrive(Result) = '') and (Copy(Result, 1, 1) <> '\') then Result := Folder + Result;
end;

function LfsFileInEither(const Folder, Other, Name: string): string;
begin
  Result := Folder + Name;
  if (Other <> '') and not FileExists(Result) and FileExists(Other + Name) then Result := Other + Name;
end;

function LfsTempFolder: string;
var
  Folder: array[0..MAX_PATH] of Char;
begin
  GetTempPath(Length(Folder), Folder);
  Result := Folder;
end;

function LfsNewTempFolder(const Name: string): string;
begin
  Result := Format('%s%s\%d-%d\', [LfsTempFolder, Name, GetCurrentProcessId, GetTickCount]);
  ForceDirectories(Result);
end;

procedure LfsDeleteFolder(const Folder: string);
var
  Search: TSearchRec;
begin
  if FindFirst(Folder + '*', faAnyFile, Search) = 0 then
    try
      repeat
        if Search.Attr and faDirectory = 0 then
          DeleteFile(Folder + Search.Name)
        else if (Search.Name <> '.') and (Search.Name <> '..') then
          LfsDeleteFolder(Folder + Search.Name + PathDelim);
      until FindNext(Search) <> 0;
    finally
      SysUtils.FindClose(Search);
    end;
  RemoveDir(Folder);
end;

function LfsFileTitle(const FileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(FileName), '');
end;

function LfsProgramFile(const FileName: string): string;
begin
  Result := LfsFileFrom(ExtractFilePath(ParamStr(0)), FileName);
end;

// Capacity of a growing array for at least Needed items: doubles from Capacity (at least
// Minimum), so it stays a power of two when Minimum is one
function LfsGrowCapacity(Capacity, Needed, Minimum: Integer): Integer;
begin
  Result := Capacity;
  if Result < Minimum then Result := Minimum;
  while Result < Needed do
    Result := Result * 2;
end;

function LfsDllFunction(const Dll, Name: string): Pointer;
var
  Module: HMODULE;
begin
  Module := GetModuleHandle(PChar(Dll));
  if Module = 0 then Module := LoadLibrary(PChar(Dll));
  if Module <> 0 then Result := GetProcAddress(Module, PChar(Name)) else Result := nil;
end;

function LfsWindowDpi(Wnd: HWND): Integer;
var
  WindowDpi: function(Wnd: HWND): UINT; stdcall;
  DC: HDC;
begin
  @WindowDpi := LfsDllFunction(user32, 'GetDpiForWindow');
  if Assigned(WindowDpi) then Result := WindowDpi(Wnd) else Result := 0;
  if Result > 0 then exit;
  DC := GetDC(0);
  Result := GetDeviceCaps(DC, LOGPIXELSY);
  ReleaseDC(0, DC);
end;

function LfsVerticalBar(Wnd: HWND; out Place: TRect; out Button: Integer): boolean;
var
  Bar: TScrollBarInfo;
  MetricsForDpi: function(Index: Integer; Dpi: UINT): Integer; stdcall;
begin
  FillChar(Bar, SizeOf(Bar), 0);
  Bar.cbSize := SizeOf(Bar);
  Result := GetScrollBarInfo(Wnd, Longint(OBJID_VSCROLL), Bar) and (Bar.rgstate[0] and STATE_SYSTEM_INVISIBLE = 0);
  Place := Bar.rcScrollBar;
  Button := Bar.dxyLineButton;
  @MetricsForDpi := LfsDllFunction(user32, 'GetSystemMetricsForDpi');
  if not Result or not Assigned(MetricsForDpi) then exit;
  // Its side at the client area is where it is
  Place.Right := Place.Left + MetricsForDpi(SM_CXVSCROLL, LfsWindowDpi(Wnd));
  Button := Min(MetricsForDpi(SM_CYVSCROLL, LfsWindowDpi(Wnd)), (Place.Bottom - Place.Top) div 2);
end;

function LfsPowerOfTwo(N: Integer): Integer;
begin
  Result := LfsGrowCapacity(1, N, 1);
end;

// One body per array type (no generics in Delphi 7)
procedure LfsReserve(var A: TLfsPointArray; Needed: Integer; Minimum: Integer = 256);
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

procedure LfsReserve(var A: TLfsSingleArray; Needed: Integer; Minimum: Integer = 256);
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

procedure LfsReserve(var A: TLfsByteArray; Needed: Integer; Minimum: Integer = 256);
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

procedure LfsReserve(var A: TLfsIntPointArray; Needed: Integer; Minimum: Integer = 256);
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

procedure LfsReserve(var A: TLfsBooleanArray; Needed: Integer; Minimum: Integer = 256);
begin
  if Length(A) < Needed then SetLength(A, LfsGrowCapacity(Length(A), Needed, Minimum));
end;

function LfsCharIn(C: Char; const Chars: TSysCharSet): boolean;
begin
  {$IFDEF UNICODE}
  Result := CharInSet(C, Chars);
  {$ELSE}
  Result := C in Chars;
  {$ENDIF}
end;

function LfsLineBreaks(const Text: string): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 1 to Length(Text) do
    if Text[i] = #10 then Inc(Result);
end;

function LfsWideToUtf8(const Text: WideString): TLfsUtf8;
begin
  Result := UTF8Encode(Text);
end;

function LfsUtf8ToWide(Text: PAnsiChar; Len: Integer): WideString;
var
  U: TLfsUtf8;
begin
  SetString(U, Text, Len);
  {$IFDEF UNICODE}
  Result := UTF8ToString(U);
  {$ELSE}
  Result := UTF8Decode(U);
  {$ENDIF}
end;

function LfsToUtf8(const S: string): TLfsUtf8;
begin
  Result := LfsWideToUtf8(LfsToWide(S));
end;

function LfsFromUtf8(Text: PAnsiChar; Len: Integer): string;
begin
  Result := LfsFromWide(LfsUtf8ToWide(Text, Len));
end;

function LfsToText(const Text: string): string;
begin
  Result := LfsWideToText(LfsToWide(Text));
end;

function LfsFromText(const Text: string): string;
begin
  Result := LfsFromWide(LfsTextToWide(Text));
end;

function LfsToLiteral(const Text: string): string;
begin
  Result := LfsToText(StringReplace(Text, '^', '^^', [rfReplaceAll]));
end;

function LfsFromLiteral(const Text: string): string;
begin
  Result := StringReplace(LfsFromText(Text), '^^', '^', [rfReplaceAll]);
end;

function LfsTextToUtf8(const Text: string): TLfsUtf8;
begin
  Result := LfsWideToUtf8(LfsTextToWide(Text));
end;

function LfsTextFromUtf8(Text: PAnsiChar; Len: Integer): string;
begin
  Result := LfsWideToText(LfsUtf8ToWide(Text, Len));
end;

// Property setters: assigns Value and returns whether the field changed (e.g. to repaint)
function LfsChange(var Field: TColor; const Value: TColor): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function LfsChange(var Field: Integer; const Value: Integer): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function LfsChange(var Field: Word; const Value: Word): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function LfsChange(var Field: Byte; const Value: Byte): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function LfsChange(var Field: Boolean; const Value: Boolean): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function LfsChange(var Field: Single; const Value: Single): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function LfsChange(var Field: string; const Value: string): boolean;
begin
  Result := Field <> Value;
  Field := Value;
end;

function iif(AValue: boolean; const ATrue: Double; const AFalse: Double): Double;
begin
  if AValue then
    Result := ATrue
  else
    Result := AFalse;
end;

function iif(AValue: boolean; const ATrue: string; const AFalse: string): string;
begin
  if AValue then
    Result := ATrue
  else
    Result := AFalse;
end;

function iif(AValue: boolean; const ATrue: Integer; const AFalse: Integer): Integer;
begin
  if AValue then
    Result := ATrue
  else
    Result := AFalse;
end;

function iif(AValue: boolean; const ATrue: boolean; const AFalse: boolean): boolean;
begin
  if AValue then
    Result := ATrue
  else
    Result := AFalse;
end;

var
  i: integer;
  rad: Extended;
initialization
  for i := Low(LfsSinCosLookup) to High(LfsSinCosLookup) do
    begin
      rad := i * PI / 180;
      LfsSinCosLookup[i].cos := cos(rad);
      LfsSinCosLookup[i].sin := sin(rad);
    end;
end.

