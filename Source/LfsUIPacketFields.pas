{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIPacketFields;

{$INCLUDE .\LfsDefines.inc}

// The packets of LFS's InSim for a script: as bytes, or as an object of their fields with LFS's own names (InSim.txt),
// both ways; and the values of a setup (IS_SET).
// A packet's fields are told by a text, from its fourth byte on (Size, Type and ReqI are the same in all):
//   'UCID:b Action:b -2'   a name and what it is, -2: two bytes that say nothing
//   b, c a byte without and with a sign, w, s the same of two bytes, d, i of four, f a single, t24 a text in 24
//   bytes, n the code of a car or a mod in four; (...) fields in it
//   *4 four of them, an array; *#48 as many as the packet's fourth byte says, *~20 as many as there are, at most these

interface

uses
  SysUtils, Classes, Variants, Math, InSim, LfsTypes, LfsJs, LfsRace;

const
  LfsUIPacketMax = 255 * 4; // bytes, by a packet's first one
  // The tyre compounds (TYRE_x)
  LfsUITyreNames: array[0..TYRE_NUM - 1] of string = ('R1', 'R2', 'R3', 'R4', 'road super', 'road normal', 'hybrid',
    'knobbly');
  LfsUITyreMakers: array[0..6] of string = ('Cromo Plain', 'Cromo', 'Torro', 'Michelin', 'Evostar', 'Bridgestone',
    'Avon');
  LfsUIDiffNames: array[0..3] of string = ('open', 'locked', 'viscous', 'clutchPack');

// The bytes of a packet, as a JSON array
function LfsUIPacketJson(const Packet; Count: Integer): TLfsUtf8;
// A packet of the script's: Json is an array of its bytes, or an object with some of the fields of a Kind, the others
// 0; the number of its bytes, its type not filled in. An exception of Caller's for what fits into none
function LfsUIPacketBytes(const Kind, Json, Caller: string; out Packet: TLfsBuffer): Integer;
// The fields of a packet, as a JSON object; those behind Count, its bytes, are left out
function LfsUIPacketFieldsJson(const Kind, Caller: string; const Packet: TLfsBuffer; Count: Integer): TLfsUtf8;
// The bytes the fields of a packet take with all their items, 0 for a Kind that is not known
function LfsUIPacketFieldsSize(Kind: Byte): Integer;
// '' for a tyre not changed (IS_PIT)
function LfsUITyreName(Tyre: Byte): string;
// A setup as onSetup has it (240 hexadecimal digits), its values as a JSON object
function LfsUISetupJson(const Setup, Caller: string): TLfsUtf8;
// The packet of sendPacket(Kind, Data) and its size in bytes; an exception for one LFS does not take
function LfsUIPacketToSend(const Kind, Data: string; out Packet: TLfsBuffer): Integer;
// The fields of the bytes Data, a JSON array, of the packet Kind: an object. Caller is named in what is wrong
function LfsUIPacketAsFields(const Kind, Data, Caller: string): TLfsUtf8;

implementation

const
  HeaderSize = 3; // Size, Type, ReqI
  CountAt = 3; // the byte that has the number of items

  ObjectFields = '(X:s Y:s Zbyte:b Flags:b Index:b Heading:b)';
  PlaceFields = '(Direction:b Heading:b Speed:b Zbyte:b X:s Y:s)';
  VectorFields = '(X:f Y:f Z:f)';
  CarFields = '(PLID:b Info:b -1 Steer:c ThrBrk:b CluHan:b GearSp:b Speed:b Direction:b Heading:b AccelF:c AccelR:c ' +
    'X:s Y:s)';

  // All that a script is told of or can send: not IS_ISI, IS_NLP, IS_MCI
  PacketFields: array[0..66] of record
    Kind: Byte;
    Fields: string;
  end = (
    (Kind: ISP_VER; Fields: '-1 Version:t8 Product:t6 InSimVer:b -1'),
    (Kind: ISP_TINY; Fields: 'SubT:b'),
    (Kind: ISP_SMALL; Fields: 'SubT:b UVal:d'),
    (Kind: ISP_STA; Fields: '-1 ReplaySpeed:f Flags:w InGameCam:b ViewPLID:b NumP:b NumConns:b NumFinished:b ' +
      'RaceInProg:b QualMins:b RaceLaps:b -1 ServerStatus:b Track:t6 Weather:b Wind:b'),
    (Kind: ISP_SCH; Fields: '-1 CharB:b Flags:b -2'),
    (Kind: ISP_SFP; Fields: '-1 Flag:w OffOn:b -1'),
    (Kind: ISP_SCC; Fields: '-1 ViewPLID:b InGameCam:b -2'),
    (Kind: ISP_CPP; Fields: '-1 Pos:(X:i Y:i Z:i) H:w P:w R:w ViewPLID:b InGameCam:b FOV:f Time:w Flags:w'),
    (Kind: ISP_ISM; Fields: '-1 Host:b -3 HName:t32'),
    (Kind: ISP_MSO; Fields: 'MSOData:b UCID:b PLID:b UserType:b TextStart:b Msg:t128'),
    (Kind: ISP_III; Fields: '-1 UCID:b PLID:b -2 Msg:t64'),
    (Kind: ISP_MST; Fields: '-1 Msg:t64'),
    (Kind: ISP_MTC; Fields: 'Sound:b UCID:b PLID:b -2 Msg:t128'),
    (Kind: ISP_MOD; Fields: '-1 Bits16:i RR:i Width:i Height:i'),
    (Kind: ISP_VTN; Fields: '-1 UCID:b Action:b -2'),
    (Kind: ISP_RST; Fields: '-1 RaceLaps:b QualMins:b NumP:b Timing:b Track:t6 Weather:b Wind:b Flags:w ' +
      'NumNodes:w Finish:w Split1:w Split2:w Split3:w'),
    (Kind: ISP_NCN; Fields: 'UCID:b UName:t24 PName:t24 Admin:b Total:b Flags:b -1'),
    (Kind: ISP_CNL; Fields: 'UCID:b Reason:b Total:b -2'),
    (Kind: ISP_CPR; Fields: 'UCID:b PName:t24 Plate:t8'),
    (Kind: ISP_NPL; Fields: 'PLID:b UCID:b PType:b Flags:w PName:t24 Plate:t8 CName:n SName:t16 Tyres:b*4 ' +
      'H_Mass:b H_TRes:b Model:b Pass:b RWAdj:b FWAdj:b RIFlags:b -1 SetF:b NumP:b Config:b Fuel:b'),
    (Kind: ISP_PLP; Fields: 'PLID:b'),
    (Kind: ISP_PLL; Fields: 'PLID:b'),
    (Kind: ISP_LAP; Fields: 'PLID:b LTime:d ETime:d LapsDone:w Flags:w -1 Penalty:b NumStops:b Fuel200:b'),
    (Kind: ISP_SPX; Fields: 'PLID:b STime:d ETime:d Split:b Penalty:b NumStops:b Fuel200:b'),
    (Kind: ISP_PIT; Fields: 'PLID:b LapsDone:w Flags:w FuelAdd:b Penalty:b NumStops:b -1 Tyres:b*4 Work:d -4'),
    (Kind: ISP_PSF; Fields: 'PLID:b STime:d -4'),
    (Kind: ISP_PLA; Fields: 'PLID:b Fact:b -3'),
    (Kind: ISP_CCH; Fields: 'PLID:b Camera:b -3'),
    (Kind: ISP_PEN; Fields: 'PLID:b OldPen:b NewPen:b Reason:b -1'),
    (Kind: ISP_TOC; Fields: 'PLID:b OldUCID:b NewUCID:b -2'),
    (Kind: ISP_FLG; Fields: 'PLID:b OffOn:b Flag:b CarBehind:b -1'),
    (Kind: ISP_PFL; Fields: 'PLID:b Flags:w -2'),
    (Kind: ISP_FIN; Fields: 'PLID:b TTime:d BTime:d -1 NumStops:b Confirm:b -1 LapsDone:w Flags:w'),
    (Kind: ISP_RES; Fields: 
      'PLID:b UName:t24 PName:t24 Plate:t8 CName:n TTime:d BTime:d -1 NumStops:b Confirm:b ' +
      '-1 LapsDone:w Flags:w ResultNum:b NumRes:b PSeconds:w'),
    (Kind: ISP_REO; Fields: 'NumP:b PLID:b*#48'),
    (Kind: ISP_MSX; Fields: '-1 Msg:t96'),
    (Kind: ISP_MSL; Fields: 'Sound:b Msg:t128'),
    (Kind: ISP_CRS; Fields: 'PLID:b'),
    (Kind: ISP_BFN; Fields: 'SubT:b UCID:b ClickID:b ClickMax:b Inst:b'),
    (Kind: ISP_AXI; Fields: '-1 AXStart:b NumCP:b NumO:w LName:t32'),
    (Kind: ISP_AXO; Fields: 'PLID:b'),
    (Kind: ISP_BTN; Fields: 'UCID:b ClickID:b Inst:b BStyle:b TypeIn:b L:b T:b W:b H:b Text:t240'),
    (Kind: ISP_BTC; Fields: 'UCID:b ClickID:b Inst:b CFlags:b -1'),
    (Kind: ISP_BTT; Fields: 'UCID:b ClickID:b Inst:b TypeIn:b -1 Text:t96'),
    (Kind: ISP_RIP; Fields: 'Error:b MPR:b Paused:b Options:b -1 CTime:d TTime:d RName:t64'),
    (Kind: ISP_SSH; Fields: 'Error:b -4 Name:t32'),
    (Kind: ISP_CON; Fields: '-1 SpClose:w -2 Time:d A:' + CarFields + ' B:' + CarFields),
    (Kind: ISP_OBH; Fields: 'PLID:b SpClose:w -2 Time:d C:' + PlaceFields +
      ' X:s Y:s Zbyte:b -1 Index:b OBHFlags:b'),
    (Kind: ISP_HLV; Fields: 'PLID:b HLVC:b -3 Time:d C:' + PlaceFields),
    (Kind: ISP_PLC; Fields: '-1 UCID:b -3 Cars:d'),
    (Kind: ISP_AXM; Fields: 'NumO:b UCID:b PMOAction:b PMOFlags:b -1 Info:' + ObjectFields + '*#60'),
    (Kind: ISP_ACR; Fields: '-1 UCID:b Admin:b Result:b -1 Text:t64'),
    (Kind: ISP_HCP; Fields: '-1 Info:(H_Mass:b H_TRes:b)*32'),
    (Kind: ISP_NCI; Fields: 'UCID:b Language:b License:b -2 UserID:d IPAddress:d'),
    (Kind: ISP_JRR; Fields: 'PLID:b UCID:b JRRAction:b -2 StartPos:' + ObjectFields),
    (Kind: ISP_UCO; Fields: 'PLID:b -1 UCOAction:b -2 Time:d C:' + PlaceFields + ' Info:' + ObjectFields),
    (Kind: ISP_OCO; Fields: '-1 OCOAction:b Index:b Identifier:b Data:b'),
    (Kind: ISP_TTC; Fields: 'SubT:b UCID:b B1:b B2:b B3:b'),
    (Kind: ISP_SLC; Fields: 'UCID:b CName:n'),
    (Kind: ISP_CSC; Fields: 'PLID:b -1 CSCAction:b -2 Time:d C:' + PlaceFields),
    (Kind: ISP_CIM; Fields: 'UCID:b Mode:b SubMode:b SelType:b -1'),
    (Kind: ISP_MAL; Fields: 'NumM:b UCID:b Flags:b -2 SkinID:n*#120'),
    (Kind: ISP_PLH; Fields: 'NumP:b HCaps:(PLID:b Flags:b H_Mass:b H_TRes:b)*#48'),
    (Kind: ISP_IPB; Fields: 'NumB:b -4 BanIPs:d*#120'),
    (Kind: ISP_AIC; Fields: 'PLID:b Inputs:(Input:b Time:b Value:w)*~20'),
    (Kind: ISP_AII; Fields: 'PLID:b OSData:(AngVel:' + VectorFields + ' Heading:f Pitch:f Roll:f Accel:' +
      VectorFields + ' Vel:' + VectorFields + ' Pos:(X:i Y:i Z:i)) Flags:b Gear:b -2 RPM:f -8 ShowLights:d -12'),
    (Kind: ISP_SET; Fields: 'PLID:b CName:n -4 FuelLoad:b -3 Setup:b*120'));

type
  TFieldCount = (fcOne, fcMany, fcCounted, fcAll); // no array, *4, *#, *~

  TField = record
    Name: string; // '' for bytes that say nothing
    Kind: Char; // as above, '(' for fields in it
    Fields: string; // those in it
    Size: Integer; // of one, in bytes
    Count: TFieldCount;
    Items: Integer;
  end;

function FieldsOf(Kind: Byte): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(PacketFields) do
    if PacketFields[i].Kind = Kind then Result := PacketFields[i].Fields;
end;

function SizeOfFields(Fields: string): Integer; forward;

// The first field of Fields, taken off them; false when there is none
function TakeField(var Fields: string; out Field: TField): boolean;
var
  Stop, Depth, i: Integer;
  Text, Many: string;
begin
  Result := Fields <> '';
  if not Result then exit;
  Depth := 0;
  Stop := 1;
  while (Stop <= Length(Fields)) and ((Fields[Stop] <> ' ') or (Depth > 0)) do
    begin
      if Fields[Stop] = '(' then Inc(Depth);
      if Fields[Stop] = ')' then Dec(Depth);
      Inc(Stop);
    end;
  Text := Copy(Fields, 1, Stop - 1);
  Delete(Fields, 1, Stop);
  Field.Name := '';
  Field.Kind := '-';
  Field.Fields := '';
  Field.Count := fcOne;
  Field.Items := 1;
  if Text[1] = '-' then
    begin
      Field.Size := StrToInt(Copy(Text, 2, MaxInt));
      exit;
    end;
  i := Pos(':', Text);
  Field.Name := Copy(Text, 1, i - 1);
  Delete(Text, 1, i);
  // Behind the fields in it
  i := LastDelimiter(')*', Text);
  if (i > 0) and (Text[i] = '*') then
    begin
      Many := Copy(Text, i + 1, MaxInt);
      Delete(Text, i, MaxInt);
      case Many[1] of
        '#': Field.Count := fcCounted;
        '~': Field.Count := fcAll;
      else
        Field.Count := fcMany;
      end;
      if Field.Count <> fcMany then Delete(Many, 1, 1);
      Field.Items := StrToInt(Many);
    end;
  Field.Kind := Text[1];
  case Field.Kind of
    'b', 'c': Field.Size := 1;
    'w', 's': Field.Size := 2;
    't': Field.Size := StrToInt(Copy(Text, 2, MaxInt));
    '(':
      begin
        Field.Fields := Copy(Text, 2, Length(Text) - 2);
        Field.Size := SizeOfFields(Field.Fields);
      end;
  else
    Field.Size := 4;
  end;
end;

function SizeOfFields(Fields: string): Integer;
var
  Field: TField;
begin
  Result := 0;
  while TakeField(Fields, Field) do
    Inc(Result, Field.Size * Field.Items);
end;

function LfsUIPacketFieldsSize(Kind: Byte): Integer;
begin
  Result := SizeOfFields(FieldsOf(Kind));
  if Result > 0 then Inc(Result, HeaderSize);
end;

{ From a packet }

function LfsUIPacketJson(const Packet; Count: Integer): TLfsUtf8;
var
  i: Integer;
begin
  Result := '[';
  for i := 0 to Count - 1 do
    begin
      if i > 0 then Result := Result + ',';
      Result := Result + TLfsUtf8(IntToStr(TByteArray(Packet)[i]));
    end;
  Result := Result + ']';
end;

// A text or a car's code in Size bytes
function TextIn(const Bytes: TLfsBuffer; At, Size: Integer; IsCar: boolean): string;
var
  Text: array[0..LfsUIPacketMax] of AnsiChar;
begin
  FillChar(Text, SizeOf(Text), 0);
  Move(Bytes[At], Text, Size);
  if not IsCar then Result := LfsStr(Text)
  else if (Bytes[At] or Bytes[At + 1] or Bytes[At + 2]) = 0 then Result := ''
  else Result := LfsCarName(Text);
end;

function FieldsJson(Fields: string; const Bytes: TLfsBuffer; At, Count: Integer): TLfsUtf8;
var
  Field: TField;
  i, Items: Integer;
  Value: TLfsUtf8;

  function OneAt(At: Integer): TLfsUtf8;
  var
    Single4: Single;
    Number: Int64;
  begin
    case Field.Kind of
      'b': Number := Bytes[At];
      'c': Number := ShortInt(Bytes[At]);
      'w': Number := Word(Bytes[At] or Bytes[At + 1] shl 8);
      's': Number := SmallInt(Bytes[At] or Bytes[At + 1] shl 8);
      'd', 'i':
        begin
          Number := Integer(Bytes[At] or Bytes[At + 1] shl 8 or Bytes[At + 2] shl 16 or Bytes[At + 3] shl 24);
          if Field.Kind = 'd' then Number := Number and $FFFFFFFF;
        end;
      'f':
        begin
          Move(Bytes[At], Single4, SizeOf(Single4));
          Result := TLfsUtf8(LfsJsNumber(Single4));
          exit;
        end;
      '(':
        begin
          Result := FieldsJson(Field.Fields, Bytes, At, Count);
          exit;
        end;
    else
      Result := LfsJsQuoted(TextIn(Bytes, At, Min(Field.Size, Count - At), Field.Kind = 'n'));
      exit;
    end;
    Result := TLfsUtf8(IntToStr(Number));
  end;

  // Whether one of it is there; a text at the end can be shorter
  function IsAt(At: Integer): boolean;
  begin
    if Field.Kind = 't' then Result := At < Count else Result := At + Field.Size <= Count;
  end;

begin
  Result := '';
  while TakeField(Fields, Field) do
    begin
      Items := Field.Items;
      if Field.Count = fcCounted then Items := Min(Items, Bytes[CountAt]);
      if (Field.Name <> '') and ((Field.Count <> fcOne) or IsAt(At)) then
        begin
          if Field.Count = fcOne then Value := OneAt(At)
          else
            begin
              Value := '';
              for i := 0 to Items - 1 do
                if IsAt(At + i * Field.Size) then Value := Value + ',' + OneAt(At + i * Field.Size);
              Value := '[' + Copy(Value, 2, MaxInt) + ']';
            end;
          Result := Result + ',"' + TLfsUtf8(Field.Name) + '":' + Value;
        end;
      Inc(At, Field.Size * Items);
    end;
  Result := '{' + Copy(Result, 2, MaxInt) + '}';
end;

function LfsUIPacketFieldsJson(const Kind, Caller: string; const Packet: TLfsBuffer; Count: Integer): TLfsUtf8;
var
  Fields: string;
begin
  Fields := FieldsOf(Max(LfsNameIndex(Kind, ISP_NAMES), 0));
  if Fields = '' then
    raise ELfsJs.CreateFmt('%s: there is no packet "%s", or a script is not told of it', [Caller, Kind]);
  Result := '{"ReqI":' + TLfsUtf8(IntToStr(Packet[HeaderSize - 1])) + ',' +
    Copy(FieldsJson(Fields, Packet, HeaderSize, Count), 2, MaxInt);
end;

{ To a packet }

// Behind the last byte that AllFields need, with what Json, an object with some of them, has of lists and texts
function PutFields(const AllFields, Json, Caller: string; var Bytes: TLfsBuffer; Start: Integer;
  IsPacket: boolean): Integer;
var
  Names, Items: TStringList;
  Values: TLfsJsValues;
  Fields, Known: string;
  Field: TField;
  At, Index, i, Used: Integer;

  procedure Fail(const Why: string);
  begin
    raise ELfsJs.CreateFmt('%s: %s %s', [Caller, Field.Name, Why]);
  end;

  // Value of a field at At
  procedure Put(const Value: Variant; At: Integer);
  const
    Least: array[0..5] of Double = (0, -128, 0, -32768, 0, -2147483648.0);
    Most: array[0..5] of Double = (255, 127, 65535, 32767, 4294967295.0, 2147483647);
  var
    Number: Double;
    Single4: Single;
    Whole: Int64;
    Text: array[0..LfsUIPacketMax] of AnsiChar;
    Kind, Written: Integer;
  begin
    Written := Field.Size;
    if VarIsNull(Value) then
    else if Field.Kind = '(' then
      begin
        if Copy(VarToStr(Value), 1, 1) <> '{' then Fail('takes an object');
        PutFields(Field.Fields, VarToStr(Value), Caller, Bytes, At, false);
      end
    else if (Field.Kind = 't') or (Field.Kind = 'n') then
      begin
        FillChar(Text, SizeOf(Text), 0);
        if Field.Kind = 'n' then LfsSetCarName(Text, VarToStr(Value))
        else Written := LfsSetStr(Text, VarToStr(Value)) + 1;
        if Written > Field.Size then Fail(Format('has %d bytes at most, not %d', [Field.Size - 1, Written - 1]));
        Move(Text, Bytes[At], Written);
      end
    else
      begin
        if VarIsStr(Value) then Fail(Format('is "%s", no number', [VarToStr(Value)]));
        if VarType(Value) = varBoolean then Number := Ord(Boolean(Value)) else Number := Value;
        if Field.Kind = 'f' then
          begin
            Single4 := Number;
            Move(Single4, Bytes[At], SizeOf(Single4));
          end
        else
          begin
            Kind := Pos(Field.Kind, 'bcwsdi') - 1;
            if (Number < Least[Kind]) or (Number > Most[Kind]) or (Frac(Number) <> 0) then
              Fail(Format('is %s, not a whole number from %.0f to %.0f', [VarToStr(Value), Least[Kind], Most[Kind]]));
            Whole := Round(Number);
            Move(Whole, Bytes[At], Field.Size);
          end;
      end;
    Used := Max(Used, At + Written);
  end;

begin
  Result := Start;
  Names := TStringList.Create;
  Items := TStringList.Create;
  try
    Values := LfsJsFields(Json, Names);
    Fields := AllFields;
    At := Start;
    Used := Start;
    Known := '';
    while TakeField(Fields, Field) do
      begin
        if Field.Name <> '' then Known := Known + ', ' + Field.Name;
        Index := -1;
        for i := 0 to Names.Count - 1 do
          if (Field.Name <> '') and SameText(Names[i], Field.Name) then Index := i;
        if Index >= 0 then
          begin
            Names[Index] := '';
            if Field.Count = fcOne then Put(Values[Index], At)
            else
              begin
                Items.Clear;
                if not LfsJsItems(VarToStr(Values[Index]), Items) then Fail('takes an array');
                if Items.Count > Field.Items then
                  Fail(Format('has %d items, more than there is room for', [Items.Count]));
                for i := 0 to Items.Count - 1 do
                  Put(LfsJsValue(Items[i]), At + i * Field.Size);
                if Field.Count = fcCounted then Bytes[CountAt] := Items.Count;
              end;
          end;
        // Nothing comes behind those whose number is not fixed, nor behind a text that is only as long as it has to be
        Inc(At, Field.Size * Field.Items);
        if (Field.Kind <> 't') and (Field.Count in [fcOne, fcMany]) then Used := Max(Used, At);
      end;
    if IsPacket then Known := Known + ', ReqI';
    for i := 0 to Names.Count - 1 do
      if SameText(Names[i], 'ReqI') and IsPacket then
        begin
          Field.Name := Names[i];
          Field.Kind := 'b';
          Field.Size := 1;
          Put(Values[i], HeaderSize - 1);
        end
      else if Names[i] <> '' then
        raise ELfsJs.CreateFmt('%s: "%s" is none of %s', [Caller, Names[i], Copy(Known, 3, MaxInt)]);
    Result := Used;
  finally
    Names.Free;
    Items.Free;
  end;
end;

function LfsUIPacketBytes(const Kind, Json, Caller: string; out Packet: TLfsBuffer): Integer;
var
  Bytes: AnsiString;
  Fields: string;
begin
  FillChar(Packet, SizeOf(Packet), 0);
  Result := 0;
  if Copy(Json, 1, 1) = '{' then
    begin
      // One without fields is no packet of a script's: its caller tells what it is
      Fields := FieldsOf(Max(LfsNameIndex(Kind, ISP_NAMES), 0));
      if Fields <> '' then Result := PutFields(Fields, Json, Caller + ' "' + Kind + '"', Packet, HeaderSize, true);
      exit;
    end;
  if not LfsJsBytes(Json, Caller, Bytes) then
    raise ELfsJs.CreateFmt('%s: a packet is an object of its fields or an array of its bytes', [Caller]);
  Result := Length(Bytes);
  if Result > LfsUIPacketMax then raise ELfsJs.CreateFmt('%s: more than %d bytes', [Caller, LfsUIPacketMax]);
  if Result > 0 then Move(Bytes[1], Packet, Result);
end;

{ A setup }

function LfsUITyreName(Tyre: Byte): string;
begin
  if Tyre <= High(LfsUITyreNames) then Result := LfsUITyreNames[Tyre] else Result := '';
end;

function LfsUISetupJson(const Setup, Caller: string): TLfsUtf8;
const
  SetupSize = 120;
  // From the start of an axle's values
  Rear = 40;
  Front = 80;
  Seats: array[0..3] of string = ('front', 'rearLeft', 'rearMiddle', 'rearRight');
  Passengers: array[0..3] of string = ('', 'male', 'female', '');
var
  Bytes: array[0..SetupSize - 1] of Byte;
  i, Value: Integer;

  function Number(const Name: string; const Value: Double): string;
  begin
    Result := ',"' + Name + '":' + LfsJsNumber(Value);
  end;

  function WordAt(At: Integer): Integer;
  begin
    Result := Bytes[At] or Bytes[At + 1] shl 8;
  end;

  function SingleAt(At: Integer): Double;
  var
    Value: Single;
  begin
    Move(Bytes[At], Value, SizeOf(Value));
    Result := Value;
  end;

  function Named(const Name: string; Value: Byte; const Names: array of string): string;
  begin
    if Value <= High(Names) then Result := Names[Value] else Result := '';
    Result := ',"' + Name + '":"' + Result + '"';
  end;

  function Flag(const Name: string; Bit: Byte): string;
  begin
    Result := ',"' + Name + '":' + LfsJsBools[Bytes[0] and Bit <> 0];
  end;

  // Three decimals, as LFS shows it
  function Gear(Index: Integer): string;
  begin
    Result := LfsJsNumber(Round((WordAt(20 + 2 * Index) * 7 / 65534 + 0.5) * 1000) / 1000);
  end;

  function Pair(const Name, Left, Right: string): string;
  begin
    Result := ',"' + Name + '":[' + Left + ',' + Right + ']';
  end;

  function Camber(At: Integer): string;
  begin
    Result := LfsJsNumber((Bytes[At] - 45) / 10);
  end;

  function Axle(const Name: string; At: Integer): string;
  begin
    Result := Number('rideHeight', SingleAt(At)) + Number('stiffness', SingleAt(At + 4) / 1000) +
      Number('bumpDamping', SingleAt(At + 8) / 1000) + Number('reboundDamping', SingleAt(At + 12) / 1000) +
      Number('antiRoll', SingleAt(At + 16) / 1000) + Number('toe', (Bytes[At + 24] - 9) / 10) +
      Number('caster', Bytes[At + 25] / 10) + Named('tyre', Bytes[At + 26], LfsUITyreNames) +
      Number('tyreWarmer', Bytes[At + 27]) + Pair('camber', Camber(At + 28), Camber(At + 29)) +
      Number('tyreSize', Bytes[At + 30]) + Number('diffPreload', Bytes[At + 31] * 10) +
      Named('diff', Bytes[At + 32], LfsUIDiffNames) + Number('diffViscous', Bytes[At + 33]) +
      Number('diffPower', Bytes[At + 34]) + Number('diffCoast', Bytes[At + 35]) +
      Pair('pressure', IntToStr(WordAt(At + 36)), IntToStr(WordAt(At + 38)));
    Result := ',"' + Name + '":{' + Copy(Result, 2, MaxInt) + '}';
  end;

var
  Text: string;
begin
  if Length(Setup) <> 2 * SetupSize then
    raise ELfsJs.CreateFmt('%s: a setup has %d digits, as onSetup gives it', [Caller, 2 * SetupSize]);
  for i := 0 to SetupSize - 1 do
    begin
      Value := StrToIntDef('$' + Copy(Setup, 2 * i + 1, 2), -1);
      if Value < 0 then raise ELfsJs.CreateFmt('%s: a setup has hexadecimal digits only', [Caller]);
      Bytes[i] := Value;
    end;
  Text := Flag('symmetricWheels', SETF_SYMM_WHEELS) + Flag('tractionControl', SETF_TC_ENABLE) +
    Flag('abs', SETF_ABS_ENABLE) + Number('addedMass', Bytes[10]) + Number('massPosition', Bytes[2]) +
    Number('restriction', Bytes[11]) + Named('tyreMaker', Bytes[3], LfsUITyreMakers) +
    Number('brakeStrength', SingleAt(4)) + Number('brakeBalance', Bytes[14]) +
    Number('handbrakeStrength', SingleAt(60)) + Number('engineBrakeReduction', Bytes[15]) +
    Number('steeringLock', Bytes[12]) + Number('parallelSteering', Bytes[13]) + Number('frontWing', Bytes[9]) +
    Number('rearWing', Bytes[8]) + Number('tractionSlip', Bytes[38] / 10) + Number('tractionSpeed', Bytes[39]) +
    Named('centreDiff', Bytes[16], LfsUIDiffNames) + Number('centreDiffViscous', Bytes[17]) +
    Number('torqueSplit', Bytes[19]) + Number('configuration', Bytes[37]) + ',"gears":[';
  for i := 0 to 6 do
    begin
      if i > 0 then Text := Text + ',';
      Text := Text + Gear(i);
    end;
  Text := Text + '],"finalDrive":' + Gear(7) + ',"passengers":{';
  for i := 0 to High(Seats) do
    begin
      if i > 0 then Text := Text + ',';
      Text := Text + '"' + Seats[i] + '":"' + Passengers[(Bytes[36] shr (2 * i)) and 3] + '"';
    end;
  Text := Text + '}' + Axle('front', Front) + Axle('rear', Rear);
  Result := TLfsUtf8('{' + Copy(Text, 2, MaxInt) + '}');
end;

const
  // The packets LFS takes (sendPacket) and their sizes in bytes. Each: those of an item, with their number in byte 3.
  // Without it one between Least and Most ends with a text or inputs, a multiple of 4. IS_ISI is the program's
  TakenPackets: array[0..25] of record
    Kind: Byte;
    Least, Most, Each: Integer;
  end = (
    (Kind: ISP_TINY; Least: SizeOf(IS_TINY); Most: SizeOf(IS_TINY); Each: 0),
    (Kind: ISP_SMALL; Least: SizeOf(IS_SMALL); Most: SizeOf(IS_SMALL); Each: 0),
    (Kind: ISP_SCH; Least: SizeOf(IS_SCH); Most: SizeOf(IS_SCH); Each: 0),
    (Kind: ISP_SFP; Least: SizeOf(IS_SFP); Most: SizeOf(IS_SFP); Each: 0),
    (Kind: ISP_SCC; Least: SizeOf(IS_SCC); Most: SizeOf(IS_SCC); Each: 0),
    (Kind: ISP_CPP; Least: SizeOf(IS_CPP); Most: SizeOf(IS_CPP); Each: 0),
    (Kind: ISP_MST; Least: SizeOf(IS_MST); Most: SizeOf(IS_MST); Each: 0),
    (Kind: ISP_MTC; Least: 12; Most: SizeOf(IS_MTC); Each: 0),
    (Kind: ISP_MOD; Least: SizeOf(IS_MOD); Most: SizeOf(IS_MOD); Each: 0),
    (Kind: ISP_REO; Least: SizeOf(IS_REO); Most: SizeOf(IS_REO); Each: 0),
    (Kind: ISP_MSX; Least: SizeOf(IS_MSX); Most: SizeOf(IS_MSX); Each: 0),
    (Kind: ISP_MSL; Least: SizeOf(IS_MSL); Most: SizeOf(IS_MSL); Each: 0),
    (Kind: ISP_BFN; Least: SizeOf(IS_BFN); Most: SizeOf(IS_BFN); Each: 0),
    (Kind: ISP_BTN; Least: SizeOf(IS_BTN); Most: SizeOf(IS_BTN) + 240; Each: 0),
    (Kind: ISP_RIP; Least: SizeOf(IS_RIP); Most: SizeOf(IS_RIP); Each: 0),
    (Kind: ISP_SSH; Least: SizeOf(IS_SSH); Most: SizeOf(IS_SSH); Each: 0),
    (Kind: ISP_PLC; Least: SizeOf(IS_PLC); Most: SizeOf(IS_PLC); Each: 0),
    (Kind: ISP_AXM; Least: 8; Most: SizeOf(IS_AXM); Each: SizeOf(ObjectInfo)),
    (Kind: ISP_HCP; Least: SizeOf(IS_HCP); Most: SizeOf(IS_HCP); Each: 0),
    (Kind: ISP_JRR; Least: SizeOf(IS_JRR); Most: SizeOf(IS_JRR); Each: 0),
    (Kind: ISP_OCO; Least: SizeOf(IS_OCO); Most: SizeOf(IS_OCO); Each: 0),
    (Kind: ISP_TTC; Least: SizeOf(IS_TTC); Most: SizeOf(IS_TTC); Each: 0),
    (Kind: ISP_MAL; Least: 8; Most: SizeOf(IS_MAL); Each: 4),
    (Kind: ISP_PLH; Least: 4; Most: SizeOf(IS_PLH); Each: SizeOf(PlayerHCap)),
    (Kind: ISP_IPB; Least: 8; Most: SizeOf(IS_IPB); Each: 4),
    (Kind: ISP_AIC; Least: 8; Most: SizeOf(IS_AIC); Each: 0));

// Data: its bytes, a JSON array. One LFS does not take, or takes in another size, is an exception and not sent, and so
// is what would end the connection, which the program and other projects use. Bytes left out at the end are 0
function LfsUIPacketToSend(const Kind, Data: string; out Packet: TLfsBuffer): Integer;
var
  i, Count, Size: Integer;
begin
  Count := LfsUIPacketBytes(Kind, Data, 'sendPacket', Packet);
  Packet[1] := Max(LfsNameIndex(Kind, ISP_NAMES), 0);
  if (Packet[1] = ISP_ISI) or (Packet[1] = ISP_TINY) and (Packet[3] = TINY_CLOSE) then
    raise ELfsJs.Create('sendPacket: this would end the connection, which is the program''s');
  i := 0;
  while (i <= High(TakenPackets)) and (TakenPackets[i].Kind <> Packet[1]) do
    Inc(i);
  if i > High(TakenPackets) then raise ELfsJs.CreateFmt('sendPacket: LFS takes no packet "%s"', [Kind]);
  with TakenPackets[i] do
    if Each > 0 then Size := Least + Packet[3] * Each else Size := Max((Count + 3) and not 3, Least);
  if (Count > Size) or (Size > TakenPackets[i].Most) then
    begin
      if Size > TakenPackets[i].Most then Size := TakenPackets[i].Most;
      raise ELfsJs.CreateFmt('sendPacket: this %s has %d bytes at most, not %d', [Kind, Size, Count]);
    end;
  Result := Size;
end;

function LfsUIPacketAsFields(const Kind, Data, Caller: string): TLfsUtf8;
var
  Packet: TLfsBuffer;
  Count: Integer;
begin
  Count := LfsUIPacketBytes(Kind, Data, Caller, Packet);
  Result := LfsUIPacketFieldsJson(Kind, Caller, Packet, Count);
end;

end.
