{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUILetters;

{$INCLUDE .\LfsDefines.inc}

// LFS's text metrics, and LFS's own letters (LfsLetters), which the design surface draws the text
// with.
//
// The letters are captured from the LFS running on this computer; the LFS developers allow
// captured letters to be shipped with a program. This unit links them in: the RCDATA resource
// LFSLETTERS of LfsLetters.res, which LfsLetters.rc builds from LfsLetters.dat (a letters file),
// all three beside this unit. LfsLetters loads them from it the first time they are wanted.
// Capture shows every character in a sheet of buttons through InSim (a TLfsUI), copies the LFS
// window twice, with the text and with the same buttons blank, and takes each letter's coverage
// from the difference, free of the scene behind the buttons; SaveToFile and SaveToResFile then
// write LfsLetters.dat and LfsLetters.res again, and the programs built afterwards have them. The
// controls drawn with the letters (AddView) are redrawn when they change.

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Math, InSim, LfsTypes, LfsClock, LfsConfig, LfsUI;

const
  // The characters LFS's letters are known of
  LfsFirstChar = 32;
  LfsLastChar = 126;
  // How far LFS moves on after each character of codes 32 to 126, in thousandths of the capital
  // height; measured on its screen through InSim (a run of 20 of each less a run of 10)
  LfsTextAdvances: array[LfsFirstChar..LfsLastChar] of Word = (
    404, 459, 545, 842, 842, 699, 842, 249, 555, 565, 823, 689,
    325, 699, 344, 699, 689, 699, 699, 689, 689, 689, 689, 699,
    689, 689, 344, 344, 689, 689, 699, 689, 1110, 699, 689, 689,
    689, 689, 699, 689, 699, 316, 517, 699, 555, 986, 775, 689,
    699, 689, 699, 689, 689, 708, 699, 1014, 689, 689, 708, 459,
    699, 459, 545, 708, 459, 699, 689, 699, 708, 689, 545, 689,
    689, 325, 364, 689, 335, 986, 699, 689, 699, 689, 488, 699,
    555, 699, 660, 986, 670, 660, 699, 584, 278, 574, 842);
  // Other characters: the width of most of LFS's letters and digits
  LfsDefaultAdvance = 699;

type
  TLfsUILetter = record
    X: Integer; // first column in the strip
    Width: Integer; // columns, 0 for a character without ink
    Origin: Integer; // columns from the pen to the first column (negative: before the pen)
  end;

  // A letter resampled to a size: its coverage (0 - 255), W x H by rows
  TLfsUILetterMask = record
    Made: boolean;
    W, H: Integer;
    Coverage: array of Byte;
  end;

  // The letters resampled to one size: capitals CapHeight pixels high, narrowed by Squeeze
  TLfsUILetterSize = class
    CapHeight: Integer;
    Squeeze: Double;
    Masks: array[LfsFirstChar..LfsLastChar] of TLfsUILetterMask;
  end;

  // Error: '' when the capture worked. The new letters are in place; Accept set to false throws
  // them away and brings back those there were (always so after an error)
  TLfsUICaptureEvent = procedure(Sender: TObject; const Error: string; var Accept: boolean) of object;


  // A component for the free notifications of the TLfsUI capturing and of the views, not placed
  // on forms: the program's letters are LfsLetters
  TLfsUILetters = class(TComponent)
  private
    FCap: Integer; // capital height in the strip, pixels
    FAscent: Integer; // rows of the strip above the baseline
    FDescent: Integer; // and below
    FLetters: array[LfsFirstChar..LfsLastChar] of TLfsUILetter;
    FStrip: array of Byte; // coverage 0 - 255, FStripWidth x (FAscent + FDescent), by rows
    FStripWidth: Integer;
    FUI: TLfsUI; // showing the sheet while capturing
    FResourceTried: boolean; // looked for the resource since nothing was loaded
    FViews: TList; // the controls drawn with the letters
    FTimer: TLfsTimer;
    FStage: Integer;
    FWithText: TBitmap;
    FPrevious: TMemoryStream; // the letters before the capture, empty for none
    FSizes: TList; // TLfsUILetterSize, the one drawn last first
    FScratch: TBitmap; // a letter in its colour, premultiplied, for AlphaBlend
    FOnCaptured: TLfsUICaptureEvent;
    procedure ClearSizes;
    function SizeFor(CapHeight: Integer; Squeeze: Double): TLfsUILetterSize;
    procedure MakeMask(var Mask: TLfsUILetterMask; const Letter: TLfsUILetter; Scale, ScaleX: Double);
    procedure ClearData;
    procedure Clear;
    // From an RCDATA resource of a module holding a letters file; false when it has none
    function LoadFromResourceName(Instance: THandle; const ResName: string): boolean;
    procedure Changed;
    procedure SendSheet(Blank: boolean);
    procedure EndSheet;
    procedure CaptureStep(Sender: TObject);
    procedure Analyse(WithText, Blank: TBitmap);
    procedure Finish(const Error: string);
    function Coverage(const Letter: TLfsUILetter; Col, Row: Integer): Integer;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    // Letters are loaded (from the resource, the first time they are wanted) or captured
    function Ready: boolean;
    procedure LoadFromStream(Stream: TStream);
    procedure SaveToStream(Stream: TStream);
    procedure SaveToFile(const FileName: string);
    // A resource file (.res) holding the letters file as the RCDATA resource LFSLETTERS, as
    // LfsLetters.rc builds LfsLetters.res
    procedure SaveToResFile(const FileName: string);
    // Captures the letters from the LFS of this computer through UI (connected to it): its
    // buttons go off this computer's screen, a sheet of characters is shown for a second, and the
    // buttons are asked back as after SHIFT+B (TLfsUI.RequestButtons). OnCaptured tells how it
    // went.
    procedure Capture(UI: TLfsUI);
    function Capturing: boolean;
    // A control drawn with the letters: invalidated when they change (until it is freed)
    procedure AddView(View: TControl);
    // There is a letter for the character: they are known of codes 32 to 126
    function HasLetter(C: WideChar): boolean;
    // A character, its pen at PenX on the baseline, capitals CapHeight pixels high, narrowed by
    // Squeeze; nothing for one without a letter
    procedure DrawLetter(DC: HDC; C: WideChar; PenX: Double; Baseline, CapHeight: Integer;
      Squeeze: Double; Color: TColor);
    property OnCaptured: TLfsUICaptureEvent read FOnCaptured write FOnCaptured;
  end;

// How far LFS moves on after a character, in capitals
function LfsAdvance(C: WideChar): Double;
// The LFS window of this computer as it is now, without its frame: an exception when there is none, or it is minimized
function LfsCopyWindow: TBitmap;
// The program's letters: those of the resource linked in with this unit, or captured
function LfsLetters: TLfsUILetters;

implementation

{$R LfsLetters.res}

const
  Signature: array[0..3] of AnsiChar = 'LFSL';
  LettersResourceName = 'LFSLETTERS';
  Version = 1;
  // The sheet: 8 x 12 cells of 25 x 16 units, one centred character in each, white on dark
  // buttons from this ClickID; wide enough for the widest character (@, 1.11 capitals) inside
  // LFS's insets (0.3 of the height on each side), so that none is narrowed
  SheetColumns = 8;
  SheetLeft = 0;
  SheetTop = 4;
  CellWidth = 25;
  CellHeight = 16;
  SheetStyle = ISB_DARK or 3; // centred, colour 3 (white)
  FirstID = 0;
  StepMs = 700; // time LFS takes to show a change, with room
  LocalUCID = 0; // the screen of the LFS on this computer, whose window is copied
  PW_CLIENTONLY = 1;
  PW_RENDERFULLCONTENT = 2;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

function LfsAdvance(C: WideChar): Double;
begin
  if (Ord(C) >= Low(LfsTextAdvances)) and (Ord(C) <= High(LfsTextAdvances)) then
    Result := LfsTextAdvances[Ord(C)] / 1000
  else
    Result := LfsDefaultAdvance / 1000;
end;

{ TLfsUILetters }

constructor TLfsUILetters.Create(AOwner: TComponent);
begin
  inherited;
  FTimer := LfsNewTimer(Self, CaptureStep, StepMs);
  FViews := TList.Create;
  FSizes := TList.Create;
end;

destructor TLfsUILetters.Destroy;
begin
  ClearSizes;
  FSizes.Free;
  FScratch.Free;
  FWithText.Free;
  FPrevious.Free;
  FreeAndNil(FViews);
  inherited;
end;

var
  GLetters: TLfsUILetters;

function LfsLetters: TLfsUILetters;
begin
  if GLetters = nil then GLetters := TLfsUILetters.Create(nil);
  Result := GLetters;
end;

procedure TLfsUILetters.AddView(View: TControl);
begin
  if FViews.IndexOf(View) >= 0 then exit;
  FViews.Add(View);
  View.FreeNotification(Self);
end;

procedure TLfsUILetters.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FUI then FUI := nil;
  if Assigned(FViews) then FViews.Remove(AComponent);
end;

// The views draw them again
procedure TLfsUILetters.Changed;
var
  i: Integer;
begin
  for i := 0 to FViews.Count - 1 do
    TControl(FViews[i]).Invalidate;
end;

// Nothing loaded: the resource linked in with this unit (in the module of this code: the program,
// or the package), looked for once
function TLfsUILetters.Ready: boolean;
begin
  if (FCap = 0) and not FResourceTried then
    begin
      FResourceTried := true;
      try
        LoadFromResourceName(HInstance, LettersResourceName);
      except
        on EStreamError do ;
      end;
    end;
  Result := FCap > 0;
end;

procedure TLfsUILetters.Clear;
begin
  ClearData;
  Changed;
end;

procedure TLfsUILetters.ClearData;
begin
  ClearSizes;
  FCap := 0;
  FAscent := 0;
  FDescent := 0;
  FStripWidth := 0;
  FStrip := nil;
  FillChar(FLetters, SizeOf(FLetters), 0);
end;

procedure TLfsUILetters.LoadFromStream(Stream: TStream);
var
  Sign: array[0..3] of AnsiChar;
  V, Size, C: Integer;
  Damaged: boolean;
begin
  ClearData;
  try
    Stream.ReadBuffer(Sign, SizeOf(Sign));
    Stream.ReadBuffer(V, SizeOf(V));
    if (Sign <> Signature) or (V <> Version) then raise EReadError.Create('Not a letters file');
    Stream.ReadBuffer(FCap, SizeOf(FCap));
    Stream.ReadBuffer(FAscent, SizeOf(FAscent));
    Stream.ReadBuffer(FDescent, SizeOf(FDescent));
    Stream.ReadBuffer(FStripWidth, SizeOf(FStripWidth));
    Stream.ReadBuffer(FLetters, SizeOf(FLetters));
    Size := FStripWidth * (FAscent + FDescent);
    // A damaged file: sizes that do not fit what is left of it
    Damaged := (FCap <= 0) or (FStripWidth < 0) or (FAscent < 0) or (FDescent < 0) or
      (Size < 0) or (Size > Stream.Size - Stream.Position);
    for C := Low(FLetters) to High(FLetters) do
      with FLetters[C] do
        if (X < 0) or (Width < 0) or (X + Width > FStripWidth) then Damaged := true;
    if Damaged then raise EReadError.Create('Damaged letters file');
    SetLength(FStrip, Size);
    if Size > 0 then Stream.ReadBuffer(FStrip[0], Size);
  except
    // Nothing of a file that failed
    ClearData;
    Changed;
    raise;
  end;
  Changed;
end;

procedure TLfsUILetters.SaveToStream(Stream: TStream);
var
  V: Integer;
begin
  V := Version;
  Stream.WriteBuffer(Signature, SizeOf(Signature));
  Stream.WriteBuffer(V, SizeOf(V));
  Stream.WriteBuffer(FCap, SizeOf(FCap));
  Stream.WriteBuffer(FAscent, SizeOf(FAscent));
  Stream.WriteBuffer(FDescent, SizeOf(FDescent));
  Stream.WriteBuffer(FStripWidth, SizeOf(FStripWidth));
  Stream.WriteBuffer(FLetters, SizeOf(FLetters));
  if Length(FStrip) > 0 then Stream.WriteBuffer(FStrip[0], Length(FStrip));
end;


function TLfsUILetters.LoadFromResourceName(Instance: THandle; const ResName: string): boolean;
var
  Stream: TResourceStream;
begin
  Result := FindResource(Instance, PChar(ResName), RT_RCDATA) <> 0;
  if not Result then exit;
  Stream := TResourceStream.Create(Instance, ResName, RT_RCDATA);
  try
    LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;

procedure TLfsUILetters.SaveToFile(const FileName: string);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    SaveToStream(Stream);
  finally
    Stream.Free;
  end;
end;

// A 32-bit resource file: an empty entry, then the RCDATA entry, its header (type and name as
// numbers or zero-ended UTF-16 names, each part on a DWORD boundary) then the data, padded
procedure TLfsUILetters.SaveToResFile(const FileName: string);
const
  EmptyEntry: array[0..7] of DWORD = (0, 32, $0000FFFF, $0000FFFF, 0, 0, 0, 0);
  // Data version; flags (moveable, pure) and language (neutral); version; characteristics
  Trailer: array[0..3] of DWORD = (0, $0030, 0, 0);
var
  Data: TMemoryStream;
  Stream: TFileStream;
  Name: WideString;
  NameSize: Integer;
  Head: array[0..2] of DWORD;

  // Zeros up to the next DWORD boundary after Size bytes
  procedure Pad(Size: Integer);
  const
    Zero: DWORD = 0;
  begin
    Stream.WriteBuffer(Zero, (4 - Size mod 4) mod 4);
  end;

begin
  Data := TMemoryStream.Create;
  try
    SaveToStream(Data);
    Name := LettersResourceName;
    NameSize := (Length(Name) + 1) * SizeOf(WideChar);
    // Data size, header size, type (a number: RT_RCDATA); the name, padded, then the trailer
    Head[0] := Data.Size;
    Head[1] := SizeOf(Head) + NameSize + (4 - NameSize mod 4) mod 4 + SizeOf(Trailer);
    Head[2] := $FFFF or (DWORD(Windows.RT_RCDATA) shl 16);
    Stream := TFileStream.Create(FileName, fmCreate);
    try
      Stream.WriteBuffer(EmptyEntry, SizeOf(EmptyEntry));
      Stream.WriteBuffer(Head, SizeOf(Head));
      Stream.WriteBuffer(PWideChar(Name)^, NameSize);
      Pad(NameSize);
      Stream.WriteBuffer(Trailer, SizeOf(Trailer));
      Stream.WriteBuffer(Data.Memory^, Data.Size);
      Pad(Data.Size);
    finally
      Stream.Free;
    end;
  finally
    Data.Free;
  end;
end;
{ Capture }

function TLfsUILetters.Capturing: boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TLfsUILetters.Capture(UI: TLfsUI);
begin
  if Capturing then exit;
  // Held, with a free notification, until the capture ends
  LfsRelink(Self, TComponent(FUI), UI);
  // What Finish brings back when the new letters are not accepted
  FreeAndNil(FPrevious);
  FPrevious := TMemoryStream.Create;
  if Ready then SaveToStream(FPrevious);
  if FUI = nil then
    Finish('No TLfsUI to show the characters with')
  else if not FUI.Connected then
    Finish('Connect to LFS first')
  else if LfsWindow = 0 then
    Finish('LFS is not running on this computer')
  else
    begin
      FUI.HideButtons(LocalUCID);
      SendSheet(false);
      FStage := 1;
      FTimer.Enabled := true;
    end;
end;

// The cell of a character on the sheet, in units
function CellUnits(C: Integer): TRect;
var
  Index: Integer;
begin
  Index := C - LfsFirstChar;
  Result.Left := SheetLeft + (Index mod SheetColumns) * CellWidth;
  Result.Top := SheetTop + (Index div SheetColumns) * CellHeight;
  Result.Right := Result.Left + CellWidth;
  Result.Bottom := Result.Top + CellHeight;
end;

// Every character 32 - 126 in its own centred button; Blank: the same buttons with a space
procedure TLfsUILetters.SendSheet(Blank: boolean);
var
  C: Integer;
  Text: string;
  Cell: TRect;
begin
  for C := Low(FLetters) to High(FLetters) do
    begin
      if Blank then Text := ' ' else Text := LfsEscaped(Chr(C));
      Cell := CellUnits(C);
      FUI.SendBTN(FUI.CreateButton(true, FirstID + C - Low(FLetters), Cell.Left, Cell.Top,
        CellWidth, CellHeight, SheetStyle, Text), LocalUCID);
    end;
end;

// The sheet off the screen, and the buttons it covered asked back
procedure TLfsUILetters.EndSheet;
begin
  if (FUI = nil) or not FUI.Connected then exit;
  FUI.HideButtons(LocalUCID);
  FUI.RequestButtons(LocalUCID);
end;

function LfsCopyWindow: TBitmap;
var
  Wnd: HWND;
  R: TRect;
begin
  Wnd := LfsWindow;
  if Wnd = 0 then raise Exception.Create('LFS does not run on this computer');
  if IsIconic(Wnd) then raise Exception.Create('LFS is minimized');
  Result := TBitmap.Create;
  try
    GetClientRect(Wnd, R);
    Result.PixelFormat := pf32bit;
    Result.Width := R.Right;
    Result.Height := R.Bottom;
    if not PrintWindow(Wnd, Result.Canvas.Handle, PW_CLIENTONLY or PW_RENDERFULLCONTENT) then
      raise Exception.Create('The LFS window could not be copied');
  except
    Result.Free;
    raise;
  end;
end;

procedure TLfsUILetters.CaptureStep(Sender: TObject);
var
  Blank: TBitmap;
begin
  try
    if FUI = nil then raise Exception.Create('The TLfsUI went away');
    case FStage of
      1:
        begin
          FWithText := LfsCopyWindow;
          SendSheet(true);
          FStage := 2;
        end;
      2:
        begin
          FTimer.Enabled := false;
          Blank := LfsCopyWindow;
          try
            EndSheet;
            Analyse(FWithText, Blank);
          finally
            Blank.Free;
            FreeAndNil(FWithText);
          end;
          Finish('');
        end;
    end;
  except
    on E: Exception do
      begin
        FTimer.Enabled := false;
        FreeAndNil(FWithText);
        EndSheet;
        Finish(E.Message);
      end;
  end;
end;

procedure TLfsUILetters.Finish(const Error: string);
var
  Accept: boolean;
begin
  Accept := Error = '';
  try
    if Assigned(FOnCaptured) then FOnCaptured(Self, Error, Accept);
  finally
    if Accept and (Error = '') then
      Changed
    else if FPrevious.Size > 0 then
      begin
        FPrevious.Position := 0;
        LoadFromStream(FPrevious);
      end
    else
      Clear;
    FreeAndNil(FPrevious);
    LfsRelink(Self, TComponent(FUI), nil);
  end;
end;

// The letters from the two copies: coverage = how far a pixel went from the blank button's
// colour towards white
procedure TLfsUILetters.Analyse(WithText, Blank: TBitmap);
var
  Cov: array of Byte;
  W, H, X, Y, C, Col, Row: Integer;
  ScaleX, ScaleY, OffsetX: Double;
  Cells: array[LfsFirstChar..LfsLastChar] of TRect;
  Inks: array[LfsFirstChar..LfsLastChar] of TRect;
  Baseline: array[LfsFirstChar..LfsLastChar] of Integer;
  Lit, Dark, V: Integer;
  P, Q: PLfsBGRAs;
  Ink, Cell: TRect;
  HasInk: boolean;
  Pen: Double;

  function CovAt(X, Y: Integer): Integer;
  begin
    Result := Cov[Y * W + X];
  end;

begin
  if (WithText.Width <> Blank.Width) or (WithText.Height <> Blank.Height) then
    raise Exception.Create('The LFS window changed size during the capture');
  // The letters resampled from the old strip go
  ClearSizes;
  W := WithText.Width;
  H := WithText.Height;
  SetLength(Cov, W * H);
  for Y := 0 to H - 1 do
    begin
      P := WithText.ScanLine[Y];
      Q := Blank.ScanLine[Y];
      for X := 0 to W - 1 do
        begin
          Lit := Max(P[X].R, Max(P[X].G, P[X].B));
          Dark := Max(Q[X].R, Max(Q[X].G, Q[X].B));
          V := 0;
          if Lit > Dark then V := Min(255, (Lit - Dark) * 255 div Max(1, 255 - Dark));
          Cov[Y * W + X] := V;
        end;
    end;
  LfsUIScreenScale(W, H, ScaleX, ScaleY, OffsetX);
  for C := Low(Cells) to High(Cells) do
    begin
      // In pixels, a pixel in from the button's edges
      Cell := CellUnits(C);
      Cells[C] := Rect(Round(OffsetX + Cell.Left * ScaleX) + 1, Round(Cell.Top * ScaleY) + 1,
        Round(OffsetX + Cell.Right * ScaleX) - 1, Round(Cell.Bottom * ScaleY) - 1);
      // The ink of the character
      Ink := Rect(MaxInt, MaxInt, -1, -1);
      for Y := Max(0, Cells[C].Top) to Min(H, Cells[C].Bottom) - 1 do
        for X := Max(0, Cells[C].Left) to Min(W, Cells[C].Right) - 1 do
          if CovAt(X, Y) > 10 then
            begin
              Ink.Left := Min(Ink.Left, X);
              Ink.Top := Min(Ink.Top, Y);
              Ink.Right := Max(Ink.Right, X + 1);
              Ink.Bottom := Max(Ink.Bottom, Y + 1);
            end;
      Inks[C] := Ink;
    end;
  // The H gives the capitals and the baseline, the same place in every cell
  Ink := Inks[Ord('H')];
  if Ink.Right < 0 then raise Exception.Create('No letters were found on the LFS screen');
  FCap := Ink.Bottom - Ink.Top;
  for C := Low(Cells) to High(Cells) do
    Baseline[C] := Cells[C].Top + (Ink.Bottom - Cells[Ord('H')].Top);
  FAscent := 0;
  FDescent := 0;
  for C := Low(Cells) to High(Cells) do
    if Inks[C].Right >= 0 then
      begin
        FAscent := Max(FAscent, Baseline[C] - Inks[C].Top);
        FDescent := Max(FDescent, Inks[C].Bottom - Baseline[C]);
      end;
  // The strip: the letters side by side, a column apart, rows from the ascent to the descent
  FStripWidth := 0;
  for C := Low(Cells) to High(Cells) do
    if Inks[C].Right >= 0 then Inc(FStripWidth, Inks[C].Right - Inks[C].Left + 1);
  SetLength(FStrip, FStripWidth * (FAscent + FDescent));
  FillChar(FStrip[0], Length(FStrip), 0);
  X := 0;
  for C := Low(Cells) to High(Cells) do
    begin
      HasInk := Inks[C].Right >= 0;
      FLetters[C].X := X;
      if not HasInk then
        begin
          FLetters[C].Width := 0;
          FLetters[C].Origin := 0;
          continue;
        end;
      FLetters[C].Width := Inks[C].Right - Inks[C].Left;
      // LFS centres the advance in the button: the pen is half an advance left of the centre
      Pen := (Cells[C].Left + Cells[C].Right) / 2 - LfsAdvance(WideChar(C)) * FCap / 2;
      FLetters[C].Origin := Round(Inks[C].Left - Pen);
      for Row := 0 to FAscent + FDescent - 1 do
        begin
          Y := Baseline[C] - FAscent + Row;
          if (Y < 0) or (Y >= H) then continue;
          for Col := 0 to FLetters[C].Width - 1 do
            FStrip[Row * FStripWidth + X + Col] := CovAt(Inks[C].Left + Col, Y);
        end;
      Inc(X, FLetters[C].Width + 1);
    end;
end;

{ Drawing }

function TLfsUILetters.Coverage(const Letter: TLfsUILetter; Col, Row: Integer): Integer;
begin
  if (Col < 0) or (Col >= Letter.Width) or (Row < 0) or (Row >= FAscent + FDescent) then
    Result := 0
  else
    Result := FStrip[Row * FStripWidth + Letter.X + Col];
end;

const
  // Sizes of letters kept resampled; the oldest drawn goes past it (a resize narrowing text
  // makes a new size at every step)
  MaxSizes = 64;

procedure TLfsUILetters.ClearSizes;
var
  i: Integer;
begin
  for i := 0 to FSizes.Count - 1 do
    TLfsUILetterSize(FSizes[i]).Free;
  FSizes.Clear;
end;

// The letters of a size, made the first of the list
function TLfsUILetters.SizeFor(CapHeight: Integer; Squeeze: Double): TLfsUILetterSize;
var
  i: Integer;
begin
  for i := 0 to FSizes.Count - 1 do
    begin
      Result := FSizes[i];
      if (Result.CapHeight = CapHeight) and (Result.Squeeze = Squeeze) then
        begin
          if i > 0 then FSizes.Move(i, 0);
          exit;
        end;
    end;
  if FSizes.Count >= MaxSizes then
    begin
      TLfsUILetterSize(FSizes.Last).Free;
      FSizes.Delete(FSizes.Count - 1);
    end;
  Result := TLfsUILetterSize.Create;
  Result.CapHeight := CapHeight;
  Result.Squeeze := Squeeze;
  FSizes.Insert(0, Result);
end;

// A letter resampled from the strip: Scale down, ScaleX across
procedure TLfsUILetters.MakeMask(var Mask: TLfsUILetterMask; const Letter: TLfsUILetter;
  Scale, ScaleX: Double);
var
  X0, X1, Y0, Y1, Sum, Weight, OverlapX, OverlapY, FX, FY: Double;
  X, Y, SX, SY, A: Integer;
begin
  Mask.W := Max(1, Round(Letter.Width * ScaleX));
  Mask.H := Max(1, Round((FAscent + FDescent) * Scale));
  SetLength(Mask.Coverage, Mask.W * Mask.H);
  for Y := 0 to Mask.H - 1 do
    for X := 0 to Mask.W - 1 do
      begin
        if (ScaleX >= 1) and (Scale >= 1) then
          begin
            // Enlarged: between the four nearest
            FX := (X + 0.5) / ScaleX - 0.5;
            FY := (Y + 0.5) / Scale - 0.5;
            SX := Floor(FX);
            SY := Floor(FY);
            FX := FX - SX;
            FY := FY - SY;
            Sum := Coverage(Letter, SX, SY) * (1 - FX) * (1 - FY) +
              Coverage(Letter, SX + 1, SY) * FX * (1 - FY) +
              Coverage(Letter, SX, SY + 1) * (1 - FX) * FY +
              Coverage(Letter, SX + 1, SY + 1) * FX * FY;
            A := Round(Sum);
          end
        else
          begin
            // Made smaller: the average of the area the pixel covers
            X0 := X / ScaleX;
            X1 := (X + 1) / ScaleX;
            Y0 := Y / Scale;
            Y1 := (Y + 1) / Scale;
            Sum := 0;
            Weight := 0;
            for SY := Floor(Y0) to Ceil(Y1) - 1 do
              for SX := Floor(X0) to Ceil(X1) - 1 do
                begin
                  OverlapX := Min(X1, SX + 1) - Max(X0, SX);
                  OverlapY := Min(Y1, SY + 1) - Max(Y0, SY);
                  Sum := Sum + Coverage(Letter, SX, SY) * OverlapX * OverlapY;
                  Weight := Weight + OverlapX * OverlapY;
                end;
            if Weight > 0 then A := Round(Sum / Weight) else A := 0;
          end;
        Mask.Coverage[Y * Mask.W + X] := EnsureRange(A, 0, 255);
      end;
  Mask.Made := true;
end;

function TLfsUILetters.HasLetter(C: WideChar): boolean;
begin
  Result := Ready and (Ord(C) >= Low(FLetters)) and (Ord(C) <= High(FLetters));
end;

// The letter is resampled once for each size (SizeFor) and kept; each draw only colours it
procedure TLfsUILetters.DrawLetter(DC: HDC; C: WideChar; PenX: Double; Baseline,
  CapHeight: Integer; Squeeze: Double; Color: TColor);
var
  Letter: TLfsUILetter;
  Scale, ScaleX: Double;
  Size: TLfsUILetterSize;
  Left, Top, X, Y, A, Stride: Integer;
  R, G, B: Cardinal;
  First: PAnsiChar;
  Row: PLfsBGRAs;
  Source: PByte;
  Ink: Cardinal;
begin
  if not HasLetter(C) then exit;
  Letter := FLetters[Ord(C)];
  if Letter.Width = 0 then exit;
  Scale := CapHeight / FCap;
  ScaleX := Scale * Squeeze;
  Size := SizeFor(CapHeight, Squeeze);
  if not Size.Masks[Ord(C)].Made then MakeMask(Size.Masks[Ord(C)], Letter, Scale, ScaleX);
  Left := Round(PenX + Letter.Origin * ScaleX);
  Top := Baseline - Round(FAscent * Scale);
  with Size.Masks[Ord(C)] do
    begin
      if FScratch = nil then
        begin
          FScratch := TBitmap.Create;
          FScratch.PixelFormat := pf32bit;
        end;
      if FScratch.Width < W then FScratch.Width := W;
      if FScratch.Height < Max(H, 2) then FScratch.Height := Max(H, 2);
      Ink := ColorToRGB(Color);
      R := GetRValue(Ink);
      G := GetGValue(Ink);
      B := GetBValue(Ink);
      Source := @Coverage[0];
      // Each ScanLine waits for GDI: two for a letter, not one for each of its rows
      First := FScratch.ScanLine[0];
      Stride := PAnsiChar(FScratch.ScanLine[1]) - First;
      // Premultiplied alpha
      for Y := 0 to H - 1 do
        begin
          Row := PLfsBGRAs(First + Y * Stride);
          for X := 0 to W - 1 do
            begin
              A := Source^;
              Row[X].R := R * Cardinal(A) div 255;
              Row[X].G := G * Cardinal(A) div 255;
              Row[X].B := B * Cardinal(A) div 255;
              Row[X].A := A;
              Inc(Source);
            end;
        end;
      LfsAlphaBlend(DC, Bounds(Left, Top, W, H), FScratch.Canvas.Handle, W, H, 255, true);
    end;
end;
initialization

finalization
  FreeAndNil(GLetters);

end.
