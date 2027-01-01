{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIPlayers;

{$INCLUDE .\LfsDefines.inc}

// Who the players of a run are, the same for all its projects: the key a driver's results are kept under, and what they
// chose for themselves. Kept in players.ini, lines name=value in UTF-8:
//   user=MyUser      this computer's LFS user, as LFS told it last: in single player it tells none
//   units:bob=mph    a user whose speeds are in miles

interface

uses
  SysUtils, Classes, LfsTypes, LfsUISettings;

const
  LfsUIPlayersFile = 'players.ini';
  // The units of speeds, km/h first
  LfsUISpeedUnits: array[boolean] of string = ('km/h', 'mph');

type
  TLfsUIPlayers = class
  private
    FFileName: string;
    FLines: TStringList; // the file's
    FUnits: TStringList; // the players without a user name who want miles, until the program ends
    procedure SetFileName(const Value: string);
    procedure Write(const Name, Value: string);
    function GetMiles(const Key: string): boolean;
    procedure SetMiles(const Key: string; Value: boolean);
  public
    constructor Create;
    destructor Destroy; override;
    // Read as it is set; one that is not there is empty
    property FileName: string read FFileName write SetFileName;
    // This computer's user, '' before LFS told one
    function User: string;
    procedure Learn(const User: string);
    // Whether the player of a key has speeds in miles
    property Miles[const Key: string]: boolean read GetMiles write SetMiles;
    // units (what they are), units mph or units km/h, the words behind /i run: true for them, with the Answer
    function UnitsCommand(const Text, Key: string; out Answer: string): boolean;
  end;

// A driver's key: their LFS user name in small letters, else (User '') ? and the player name. No user name has a ?
function LfsUIPlayerKey(const User, Name: string): string;
// A speed as a player reads it
function LfsUISpeedIn(const Kmh: Double; Miles: boolean): Double;

implementation

const
  NoUser = '?';
  UserLine = 'user';
  UnitsLine = 'units:';
  UnitsWord = 'units';
  MilesInKm = 0.621371192;

function LfsUIPlayerKey(const User, Name: string): string;
begin
  if User <> '' then Result := LowerCase(User) else Result := NoUser + Name;
end;

function LfsUISpeedIn(const Kmh: Double; Miles: boolean): Double;
begin
  if Miles then Result := Kmh * MilesInKm else Result := Kmh;
end;

constructor TLfsUIPlayers.Create;
begin
  inherited;
  FLines := TStringList.Create;
  FUnits := TStringList.Create;
end;

destructor TLfsUIPlayers.Destroy;
begin
  FUnits.Free;
  FLines.Free;
  inherited;
end;

procedure TLfsUIPlayers.SetFileName(const Value: string);
begin
  if Value = FFileName then exit;
  FFileName := Value;
  FUnits.Clear;
  FLines.Text := LfsFromWide(LfsFileText(Value));
end;

// The file is read again first: another program beside this one may have changed it
procedure TLfsUIPlayers.Write(const Name, Value: string);
begin
  FLines.Text := LfsFromWide(LfsFileText(FFileName));
  FLines.Values[Name] := Value;
  try
    LfsUISaveChoices(FFileName, FLines.Text);
  except
    // a folder that cannot be written to: it holds for this run
  end;
end;

function TLfsUIPlayers.User: string;
begin
  Result := FLines.Values[UserLine];
end;

procedure TLfsUIPlayers.Learn(const User: string);
begin
  if (User <> '') and (User <> Self.User) then Write(UserLine, User);
end;

function TLfsUIPlayers.GetMiles(const Key: string): boolean;
begin
  if Copy(Key, 1, 1) = NoUser then
    Result := FUnits.IndexOf(Key) >= 0
  else
    Result := FLines.Values[UnitsLine + Key] = LfsUISpeedUnits[true];
end;

procedure TLfsUIPlayers.SetMiles(const Key: string; Value: boolean);
const
  Kept: array[boolean] of string = ('', 'mph');
var
  i: Integer;
begin
  if Value = Miles[Key] then exit;
  i := FUnits.IndexOf(Key);
  if Copy(Key, 1, 1) <> NoUser then Write(UnitsLine + Key, Kept[Value])
  else if Value then FUnits.Add(Key)
  else FUnits.Delete(i);
end;

function TLfsUIPlayers.UnitsCommand(const Text, Key: string; out Answer: string): boolean;
var
  Wanted: string;
begin
  Answer := '';
  Wanted := LowerCase(Trim(Text));
  Result := (Wanted = UnitsWord) or (Copy(Wanted, 1, Length(UnitsWord) + 1) = UnitsWord + ' ');
  if not Result then exit;
  Wanted := StringReplace(Trim(Copy(Wanted, Length(UnitsWord) + 1, MaxInt)), '/', '', [rfReplaceAll]);
  if Key = '' then
    Answer := 'LFS has not told your name yet, try again'
  else if (Wanted <> '') and (Wanted <> 'mph') and (Wanted <> 'kmh') then
    Answer := 'Speeds can be in km/h or mph'
  else
    begin
      if Wanted <> '' then Miles[Key] := Wanted = 'mph';
      Answer := Format('Your speeds are in %s', [LfsUISpeedUnits[Miles[Key]]]);
    end;
end;

end.