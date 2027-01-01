{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsOutSim;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  InSim, LfsTypes;

type
  // One OutSim update, from either packet format. Opts holds the OSO_ bits of the
  // blocks that were in the packet; the other fields are zero.
  TLfsOutSimData = record
    Opts: Word;
    ID: Integer;
    Time: Cardinal;
    Main: OutSimMain;
    Inputs: OutSimInputs;
    Drive: OutSimDrive;
    Distance: OutSimDistance;
    Wheels: array[0..3] of OutSimWheel;
    Extra1: OutSimExtra1;
  end;

// Data of a packet of Size bytes. Opts must equal "OutSim Opts" in LFS's cfg.txt (hexadecimal there): 0 for the OutSimPack
// packet, else the OSO_ blocks of docs\OutSimPack.txt. The size a packet with these Opts has, -1 for another packet;
// blocks beyond Size are left zero
function LfsReadOutSim(const Packet; Size: Integer; Opts: Word; out Data: TLfsOutSimData): Integer;
// The packet LFS sends for Data with OutSim Opts OSO_ALL
function LfsOutSimPacket(const Data: TLfsOutSimData): AnsiString;

const
  OSO_ALL = $1FF; // every block

implementation

const
  Header2: array[0..3] of AnsiChar = 'LFST';

function LfsOutSimPacket(const Data: TLfsOutSimData): AnsiString;

  procedure Add(const Field; Size: Integer);
  var
    Bytes: AnsiString;
  begin
    SetString(Bytes, PAnsiChar(@Field), Size);
    Result := Result + Bytes;
  end;

begin
  Result := '';
  Add(Header2, SizeOf(Header2));
  Add(Data.ID, SizeOf(Data.ID));
  Add(Data.Time, SizeOf(Data.Time));
  Add(Data.Main, SizeOf(Data.Main));
  Add(Data.Inputs, SizeOf(Data.Inputs));
  Add(Data.Drive, SizeOf(Data.Drive));
  Add(Data.Distance, SizeOf(Data.Distance));
  Add(Data.Wheels, SizeOf(Data.Wheels));
  Add(Data.Extra1, SizeOf(Data.Extra1));
end;

function LfsReadOutSim(const Packet; Size: Integer; Opts: Word; out Data: TLfsOutSimData): Integer;
var
  Offset: Integer;
  Header: packed array[0..3] of AnsiChar;

  function Has(Bit: Word): boolean;
  begin
    Result := (Data.Opts and Bit) <> 0;
  end;

  // Next block of the packet, when present
  procedure Take(Bit: Word; var Field; FieldSize: Integer);
  begin
    if not Has(Bit) then exit;
    if Offset + FieldSize <= Size then
      Move(TLfsBuffer(Packet)[Offset], Field, FieldSize);
    Inc(Offset, FieldSize);
  end;

begin
  FillChar(Data, SizeOf(Data), 0);
  Header := #0#0#0#0;
  Offset := 0;
  if Opts = 0 then
    begin
      // OutSimPack: Time, main block, then ID only when "OutSim ID" is not zero
      Data.Opts := OSO_TIME or OSO_MAIN;
      if Size >= SizeOf(OutSimPack) then
        Data.Opts := Data.Opts or OSO_ID;
      Take(OSO_TIME, Data.Time, SizeOf(Data.Time));
      Take(OSO_MAIN, Data.Main, SizeOf(Data.Main));
      Take(OSO_ID, Data.ID, SizeOf(Data.ID));
    end
  else
    begin
      Data.Opts := Opts;
      Take(OSO_HEADER, Header, SizeOf(Header));
      Take(OSO_ID, Data.ID, SizeOf(Data.ID));
      Take(OSO_TIME, Data.Time, SizeOf(Data.Time));
      Take(OSO_MAIN, Data.Main, SizeOf(Data.Main));
      Take(OSO_INPUTS, Data.Inputs, SizeOf(Data.Inputs));
      Take(OSO_DRIVE, Data.Drive, SizeOf(Data.Drive));
      Take(OSO_DISTANCE, Data.Distance, SizeOf(Data.Distance));
      Take(OSO_WHEELS, Data.Wheels, SizeOf(Data.Wheels));
      Take(OSO_EXTRA_1, Data.Extra1, SizeOf(Data.Extra1));
    end;
  Result := Offset;
  if Has(OSO_HEADER) and (Header <> Header2) then
    Result := -1; // not an OutSim2 packet
end;

end.
