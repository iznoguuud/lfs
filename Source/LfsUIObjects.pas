{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIObjects;

{$INCLUDE .\LfsDefines.inc}

// The objects of a layout that a script places (placeObject) or reads from a file of LFS's (loadLayout), by names
// instead of LFS's numbers: what a kind and its colour are in an ObjectInfo, and back. The numbers are those of LFS 0.8's
// layout files (lfs.net/programmer/lyt): Index the kind, in Flags the colour (bits 0-2) and the one of several pictures
// (bits 3-6).

interface

uses
  SysUtils, Classes, Math, InSim, LfsTypes, LfsCommands, LfsJs, LfsUI;

type
  TLfsUILayoutObjects = array of ObjectInfo;

  TLfsUIObjectColors = (ocNone, ocCone, ocTyre, ocChalk, ocPaint, ocPost);

const
  // In the order of LFS's numbers
  LfsUIObjectColors: array[TLfsUIObjectColors] of string = ('', 'red,blue,lightBlue,green,orange,white,yellow',
    'black,white,red,blue,green,yellow', 'white,red,blue,yellow', 'white,yellow', 'green,orange,red,white');

  LfsUIObjectKinds: array[0..86] of record
    Name: string;
    Index, Picture: Byte;
    Colors: TLfsUIObjectColors;
  end = (
    (Name: 'cone'; Index: 20; Picture: 0; Colors: ocCone), (Name: 'cone2'; Index: 21; Picture: 0; Colors: ocCone),
    (Name: 'tallCone'; Index: 32; Picture: 0; Colors: ocCone),
    (Name: 'tallCone2'; Index: 33; Picture: 0; Colors: ocCone),
    (Name: 'pointerCone'; Index: 40; Picture: 0; Colors: ocCone),
    (Name: 'tyre'; Index: 48; Picture: 0; Colors: ocTyre), (Name: 'tyres2'; Index: 49; Picture: 0; Colors: ocTyre),
    (Name: 'tyres3'; Index: 50; Picture: 0; Colors: ocTyre), (Name: 'tyres4'; Index: 51; Picture: 0; Colors: ocTyre),
    (Name: 'bigTyre'; Index: 52; Picture: 0; Colors: ocTyre),
    (Name: 'bigTyres2'; Index: 53; Picture: 0; Colors: ocTyre),
    (Name: 'bigTyres3'; Index: 54; Picture: 0; Colors: ocTyre),
    (Name: 'bigTyres4'; Index: 55; Picture: 0; Colors: ocTyre),
    (Name: 'armco'; Index: 96; Picture: 0; Colors: ocNone), (Name: 'armco3'; Index: 97; Picture: 0; Colors: ocNone),
    (Name: 'armco5'; Index: 98; Picture: 0; Colors: ocNone),
    (Name: 'longBarrier'; Index: 104; Picture: 0; Colors: ocNone),
    (Name: 'redBarrier'; Index: 105; Picture: 0; Colors: ocNone),
    (Name: 'whiteBarrier'; Index: 106; Picture: 0; Colors: ocNone),
    (Name: 'railing'; Index: 147; Picture: 0; Colors: ocNone),
    (Name: 'railing2'; Index: 148; Picture: 0; Colors: ocNone),
    (Name: 'post'; Index: 136; Picture: 0; Colors: ocPost), (Name: 'bale'; Index: 144; Picture: 0; Colors: ocNone),
    (Name: 'bin'; Index: 145; Picture: 0; Colors: ocNone), (Name: 'bin2'; Index: 146; Picture: 0; Colors: ocNone),
    (Name: 'banner'; Index: 112; Picture: 0; Colors: ocNone),
    (Name: 'banner2'; Index: 112; Picture: 1; Colors: ocNone),
    (Name: 'marquee'; Index: 140; Picture: 0; Colors: ocNone),
    (Name: 'ramp'; Index: 120; Picture: 0; Colors: ocNone), (Name: 'ramp2'; Index: 121; Picture: 0; Colors: ocNone),
    (Name: 'kerb'; Index: 132; Picture: 0; Colors: ocNone),
    (Name: 'speedHump10'; Index: 128; Picture: 0; Colors: ocNone),
    (Name: 'speedHump6'; Index: 129; Picture: 0; Colors: ocNone),
    (Name: 'speedHump2'; Index: 130; Picture: 0; Colors: ocNone),
    (Name: 'speedHump1'; Index: 131; Picture: 0; Colors: ocNone),
    (Name: 'suv'; Index: 124; Picture: 0; Colors: ocNone), (Name: 'van'; Index: 125; Picture: 0; Colors: ocNone),
    (Name: 'truck'; Index: 126; Picture: 0; Colors: ocNone),
    (Name: 'ambulance'; Index: 127; Picture: 0; Colors: ocNone),
    (Name: 'chalkLine'; Index: 4; Picture: 0; Colors: ocChalk),
    (Name: 'chalkAhead'; Index: 6; Picture: 0; Colors: ocChalk),
    (Name: 'chalkLeft'; Index: 8; Picture: 0; Colors: ocChalk),
    (Name: 'chalkRight'; Index: 11; Picture: 0; Colors: ocChalk),
    (Name: 'arrowLeft'; Index: 17; Picture: 0; Colors: ocPaint),
    (Name: 'arrowRight'; Index: 17; Picture: 1; Colors: ocPaint),
    (Name: 'arrowCurveLeft'; Index: 17; Picture: 4; Colors: ocPaint),
    (Name: 'arrowCurveRight'; Index: 17; Picture: 5; Colors: ocPaint),
    (Name: 'arrowAhead'; Index: 17; Picture: 6; Colors: ocPaint),
    (Name: 'markerCurveLeft'; Index: 64; Picture: 0; Colors: ocNone),
    (Name: 'markerCurveRight'; Index: 64; Picture: 1; Colors: ocNone),
    (Name: 'markerLeft'; Index: 64; Picture: 2; Colors: ocNone),
    (Name: 'markerRight'; Index: 64; Picture: 3; Colors: ocNone),
    (Name: 'markerHardLeft'; Index: 64; Picture: 4; Colors: ocNone),
    (Name: 'markerHardRight'; Index: 64; Picture: 5; Colors: ocNone),
    (Name: 'markerLeftRight'; Index: 64; Picture: 6; Colors: ocNone),
    (Name: 'markerRightLeft'; Index: 64; Picture: 7; Colors: ocNone),
    (Name: 'markerSLeft'; Index: 64; Picture: 8; Colors: ocNone),
    (Name: 'markerSRight'; Index: 64; Picture: 9; Colors: ocNone),
    (Name: 'markerS2Left'; Index: 64; Picture: 10; Colors: ocNone),
    (Name: 'markerS2Right'; Index: 64; Picture: 11; Colors: ocNone),
    (Name: 'markerULeft'; Index: 64; Picture: 12; Colors: ocNone),
    (Name: 'markerURight'; Index: 64; Picture: 13; Colors: ocNone),
    (Name: 'markerKinkLeft'; Index: 64; Picture: 14; Colors: ocNone),
    (Name: 'markerKinkRight'; Index: 64; Picture: 15; Colors: ocNone),
    (Name: 'distance25'; Index: 84; Picture: 0; Colors: ocNone),
    (Name: 'distance50'; Index: 84; Picture: 1; Colors: ocNone),
    (Name: 'distance75'; Index: 84; Picture: 2; Colors: ocNone),
    (Name: 'distance100'; Index: 84; Picture: 3; Colors: ocNone),
    (Name: 'distance125'; Index: 84; Picture: 4; Colors: ocNone),
    (Name: 'distance150'; Index: 84; Picture: 5; Colors: ocNone),
    (Name: 'distance200'; Index: 84; Picture: 6; Colors: ocNone),
    (Name: 'distance250'; Index: 84; Picture: 7; Colors: ocNone),
    (Name: 'keepLeft'; Index: 160; Picture: 0; Colors: ocNone),
    (Name: 'keepRight'; Index: 160; Picture: 1; Colors: ocNone),
    (Name: 'signLeft'; Index: 160; Picture: 2; Colors: ocNone),
    (Name: 'signRight'; Index: 160; Picture: 3; Colors: ocNone),
    (Name: 'signAhead'; Index: 160; Picture: 6; Colors: ocNone),
    (Name: 'noEntry'; Index: 160; Picture: 7; Colors: ocNone),
    (Name: 'chevronLeft'; Index: 164; Picture: 0; Colors: ocNone),
    (Name: 'chevronRight'; Index: 165; Picture: 0; Colors: ocNone),
    (Name: 'speed80'; Index: 168; Picture: 0; Colors: ocNone),
    (Name: 'speed50'; Index: 168; Picture: 1; Colors: ocNone),
    (Name: 'speed50mph'; Index: 168; Picture: 2; Colors: ocNone),
    (Name: 'speed40mph'; Index: 168; Picture: 3; Colors: ocNone),
    (Name: 'startLights'; Index: AXO_START_LIGHTS1; Picture: 0; Colors: ocNone),
    (Name: 'startLights2'; Index: AXO_START_LIGHTS2; Picture: 0; Colors: ocNone),
    (Name: 'startLights3'; Index: AXO_START_LIGHTS3; Picture: 0; Colors: ocNone));

// Index and Flags of Info for a kind and one of its colours ('': the first); an exception of Caller's for one there is
// not
procedure LfsUIObjectSet(var Info: ObjectInfo; const Kind, Color, Caller: string);
// The kind of an object and its colour ('' for one without); '' for one that is none of LfsUIObjectKinds
function LfsUIObjectName(const Info: ObjectInfo; out Color: string): string;
// An object as a script has it, with the names of placeObject: { kind, color, x, y, heading, z }, LFS's number and
// flags for one without a name, the flags of one that floats too
function LfsUIObjectJson(const Info: ObjectInfo): TLfsUtf8;
// The objects of a layout file (.lyt), those of an LFS before 0.8 as 0.8 has them; an exception for another file, or
// one older than the files of 0.7
function LfsUILayoutRead(const Bytes: AnsiString): TLfsUILayoutObjects;
function LfsUILayoutWrite(const Objects: TLfsUILayoutObjects): AnsiString;

implementation

const
  PictureShift = 3;
  PaintShift = 1; // of what is painted on the road, which has one bit for its colour
  Floating = $80; // the bit of the flags for one that is not put on the ground

  // A layout file: its first bytes, the revision this knows, and of its small revisions the oldest one and the first
  // one that has 0.8's kinds
  LayoutMark = 'LFSLYT';
  LayoutRevision = 252;
  LayoutOldest = 8;
  LayoutKinds = 9;

  // Kinds before 0.8 that are a colour or a picture of another one since: Index and Flags of First, Step more flags for
  // each number after it
  OldKinds: array[0..17] of record
    First, Last, Index, Flags, Step: Byte;
  end = (
    (First: 22; Last: 22; Index: 20; Flags: 0; Step: 0), (First: 23; Last: 23; Index: 20; Flags: 1; Step: 0),
    (First: 24; Last: 24; Index: 21; Flags: 2; Step: 0), (First: 25; Last: 25; Index: 20; Flags: 3; Step: 0),
    (First: 26; Last: 26; Index: 21; Flags: 3; Step: 0), (First: 27; Last: 27; Index: 21; Flags: 4; Step: 0),
    (First: 28; Last: 28; Index: 20; Flags: 5; Step: 0), (First: 29; Last: 29; Index: 20; Flags: 6; Step: 0),
    (First: 30; Last: 30; Index: 21; Flags: 6; Step: 0), (First: 41; Last: 41; Index: 40; Flags: 2; Step: 0),
    (First: 42; Last: 42; Index: 40; Flags: 3; Step: 0), (First: 43; Last: 43; Index: 40; Flags: 6; Step: 0),
    (First: 65; Last: 77; Index: 64; Flags: 8; Step: 8), (First: 85; Last: 91; Index: 84; Flags: 8; Step: 8),
    (First: 113; Last: 113; Index: 112; Flags: 8; Step: 0), (First: 137; Last: 139; Index: 136; Flags: 1; Step: 1),
    (First: 161; Last: 161; Index: 160; Flags: 8; Step: 0), (First: 169; Last: 169; Index: 168; Flags: 8; Step: 0));

type
  TLayoutHead = packed record
    Mark: array[0..5] of AnsiChar;
    Version, Revision: Byte;
    Count: Word;
    Laps, Small: Byte;
  end;

function FlagsOf(Kind, Color: Integer): Byte;
begin
  with LfsUIObjectKinds[Kind] do
    if Colors = ocPaint then Result := Picture shl PaintShift + Color else Result := Picture shl PictureShift + Color;
end;

function ColorsOf(Kind: Integer): TStringList;
begin
  Result := TStringList.Create;
  Result.CommaText := LfsUIObjectColors[LfsUIObjectKinds[Kind].Colors];
end;

procedure LfsUIObjectSet(var Info: ObjectInfo; const Kind, Color, Caller: string);
var
  Colors: TStringList;
  i, n: Integer;
begin
  i := 0;
  while (i <= High(LfsUIObjectKinds)) and not SameText(LfsUIObjectKinds[i].Name, Kind) do
    Inc(i);
  if i > High(LfsUIObjectKinds) then raise ELfsUI.CreateFmt('%s: there is no kind "%s"', [Caller, Kind]);
  Colors := ColorsOf(i);
  try
    n := Colors.IndexOf(Color);
    if (Color <> '') and (Colors.Count = 0) then raise ELfsUI.CreateFmt('%s: a %s has no colours', [Caller, Kind]);
    if (Color <> '') and (n < 0) then
      raise ELfsUI.CreateFmt('%s: a %s is %s, not "%s"', [Caller, Kind,
        StringReplace(Colors.CommaText, ',', ', ', [rfReplaceAll]), Color]);
  finally
    Colors.Free;
  end;
  if n < 0 then n := 0;
  Info.Index := LfsUIObjectKinds[i].Index;
  Info.Flags := FlagsOf(i, n);
end;

function LfsUIObjectName(const Info: ObjectInfo; out Color: string): string;
var
  Colors: TStringList;
  i, n: Integer;
begin
  Result := '';
  Color := '';
  for i := 0 to High(LfsUIObjectKinds) do
    if LfsUIObjectKinds[i].Index = Info.Index then
      begin
        Colors := ColorsOf(i);
        try
          for n := 0 to Max(Colors.Count - 1, 0) do
            if FlagsOf(i, n) = Info.Flags and not Floating then
              begin
                Result := LfsUIObjectKinds[i].Name;
                if n < Colors.Count then Color := Colors[n];
              end;
        finally
          Colors.Free;
        end;
      end;
end;

function LfsUIObjectJson(const Info: ObjectInfo): TLfsUtf8;
var
  Kind, Color, Flags: string;
  X, Y, Heading: Double;
begin
  LfsObjectPlace(Info, X, Y, Heading);
  Kind := LfsUIObjectName(Info, Color);
  Flags := '';
  if (Kind = '') or (Info.Flags and Floating <> 0) then Flags := Format(',"flags":%d', [Info.Flags]);
  if Kind = '' then Kind := IntToStr(Info.Index) else Kind := '"' + Kind + '"';
  Result := TLfsUtf8(Format('{"kind":%s,"color":"%s","x":%s,"y":%s,"heading":%s,"z":%s%s}', [Kind, Color,
    LfsJsNumber(X), LfsJsNumber(Y), LfsJsNumber(Heading), LfsJsNumber(Info.Zbyte / 4), Flags]));
end;

function LfsUILayoutRead(const Bytes: AnsiString): TLfsUILayoutObjects;
var
  Head: TLayoutHead;
  i, j: Integer;
begin
  FillChar(Head, SizeOf(Head), 0);
  if Length(Bytes) >= SizeOf(Head) then Move(Bytes[1], Head, SizeOf(Head));
  if Head.Mark <> LayoutMark then raise ELfsUI.Create('it is no layout of LFS');
  if (Head.Version > 0) or (Head.Revision > LayoutRevision) then raise ELfsUI.Create('it is of a newer LFS');
  if (Head.Revision < LayoutRevision) or (Head.Small < LayoutOldest) then
    raise ELfsUI.Create('it is of an old LFS: load it in LFS and save it again');
  if Length(Bytes) < SizeOf(Head) + Head.Count * SizeOf(ObjectInfo) then raise ELfsUI.Create('its end is missing');
  SetLength(Result, Head.Count);
  if Head.Count > 0 then Move(Bytes[SizeOf(Head) + 1], Result[0], Head.Count * SizeOf(ObjectInfo));
  if Head.Small >= LayoutKinds then exit;
  for i := 0 to High(Result) do
    if Result[i].Flags = 0 then
      for j := 0 to High(OldKinds) do
        with OldKinds[j] do
          if Result[i].Index in [First..Last] then
            begin
              Result[i].Flags := Flags + (Result[i].Index - First) * Step;
              Result[i].Index := Index;
              break;
            end;
end;

function LfsUILayoutWrite(const Objects: TLfsUILayoutObjects): AnsiString;
var
  Head: TLayoutHead;
begin
  FillChar(Head, SizeOf(Head), 0);
  Head.Mark := LayoutMark;
  Head.Revision := LayoutRevision;
  Head.Count := Length(Objects);
  Head.Laps := 1;
  Head.Small := LayoutKinds;
  SetLength(Result, SizeOf(Head) + Length(Objects) * SizeOf(ObjectInfo));
  Move(Head, Result[1], SizeOf(Head));
  if Length(Objects) > 0 then Move(Objects[0], Result[SizeOf(Head) + 1], Length(Objects) * SizeOf(ObjectInfo));
end;

end.
