{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit Steward_Model;

{$INCLUDE ..\..\Source\LfsDefines.inc}

// Race stewarding: every car contact (CON), hotlap violation (HLV: wall, off track, out of
// bounds, pit speeding) and object hit (OBH) is an incident with points for the drivers to
// blame; drivers get a licence from their points per distance driven, places where incidents
// pile up become hotspots that cars approaching them are warned about. With a database the
// drivers and the incidents are kept across runs: loaded at start, each incident written as it
// happens with its drivers' totals, the distances driven every SaveInterval and at the end.

interface

uses
  Windows, SysUtils, Classes, Contnrs, Math, Variants, InSim, LfsTypes, LfsRace, LfsSqlite;

type
  TIncidentKind = (ikContact, ikWall, ikOffTrack, ikOutOfBounds, ikPitSpeeding, ikObject);
  TLicence = (lcRookie, lcA, lcB, lcC, lcD);
  // What drivers are compared by (the columns of a driver list)
  TDriverColumn = (dcName, dcPLID, dcUName, dcUCID, dcLicence, dcKm, dcIncidents, dcPoints, dcRate);

  TStewardDriver = class
  public
    Key: string; // 'U:' + user name, or 'P:' + player name (AI, local player)
    Name: string; // player name without colour codes
    PName: string; // player name with colour codes, for in-game text
    UName: string; // LFS user name, '' for AI drivers
    IsAI: boolean;
    PLID: byte; // 0 while not on the track
    UCID: byte;
    Km: Single;
    Incidents: Integer; // incidents involved in
    Points: Single; // incident points to blame for
    Warned: Integer; // 0, 1 (WarnPoints reached), 2 (LimitPoints reached)
    LastPos: TLfsPoint;
    HasLastPos: boolean;
    InCaution: boolean; // approaching a hotspot (shown in-game)
    HudText: string; // in-game status last sent, '' = none since the car came on the track
    // Nothing shown in-game any more: status and caution are sent again when due
    procedure ResetHud;
    // Points per 10 km, 0 before RookieKm: over a shorter distance the rate means nothing
    function PointsPer10Km: Single;
    // PointsPer10Km as text, '' before RookieKm
    function FormatRate(const Fmt: string): string;
    function Licence: TLicence;
  end;

  TStewardIncident = class
  public
    Time: TDateTime;
    Track: string;
    Kind: TIncidentKind;
    Pos: TLfsPoint; // metres
    Z: Single; // metres: the height of car A then (its last position)
    Speed: Single; // m/s: closing speed of a contact or object hit, otherwise the car's speed
    Lap: Word;
    A: TStewardDriver;
    B: TStewardDriver; // the other car of a contact, nil otherwise
    PointsA, PointsB: Single;
    Verdict: string;
    function Points: Single;
    function Drivers: string;
    function PointsText: string;
    function Summary: string;
  end;

  THotspot = record
    Pos: TLfsPoint;
    Z: Single; // metres: the middle of its incidents' heights
    Count: Integer;
  end;
  THotspots = array of THotspot;

  TSteward = class
  private
    FRace: TLfsRace;
    FDrivers: TObjectList;
    FIncidents: TObjectList;
    FByPLID: array[1..255] of TStewardDriver;
    FIsAI: array[1..255] of boolean;
    FIsRemote: array[1..255] of boolean;
    FGuest: boolean;
    FHostName: string;
    FLastContact: array[byte, byte] of Cardinal; // GetTickCount of the last contact of two PLIDs
    FLastSolo: array[byte, TIncidentKind] of Cardinal;
    FHotspots: THotspots;
    FTrack: string;
    FDatabase: TLfsDatabase;
    FLastSave: Cardinal; // GetTickCount of the last save of the distances
    function GetDriver(Index: Integer): TStewardDriver;
    function GetDriverCount: Integer;
    function GetIncident(Index: Integer): TStewardIncident;
    function GetIncidentCount: Integer;
    function FindDriver(const Key: string): TStewardDriver;
    procedure Unlink(PLID: byte);
    procedure UnlinkAll;
    function Repeated(var Last: Cardinal): boolean;
    function NewIncident(Kind: TIncidentKind; A: TStewardDriver; X, Y, Speed: Single): TStewardIncident;
    procedure Commit(Incident: TStewardIncident);
    function Contact(const Con: IS_CON): TStewardIncident;
    function HotlapViolation(const Hlv: IS_HLV): TStewardIncident;
    function ObjectHit(const Obh: IS_OBH): TStewardIncident;
    procedure UpdateHotspots;
    procedure SaveDriver(Driver: TStewardDriver);
    procedure SaveIncident(Incident: TStewardIncident);
  public
    // Database: where the records are kept (nil: in memory only, for this run)
    constructor Create(Race: TLfsRace; Database: TLfsDatabase);
    destructor Destroy; override;
    // The drivers and incidents kept in Database, replacing those in memory (its tables made the
    // first time)
    procedure Load;
    // Every driver's totals into Database (the distances change on every update)
    procedure SaveDrivers;
    // Incident made by a packet (before the race has seen it), nil when there is none
    function ProcessPacket(const Packet): TStewardIncident;
    // After every race update: distance driven and the track's hotspots
    procedure Drive;
    // Forgets the drivers and the incidents, those kept in Database too
    procedure Clear;
    // The driver of a car on the track, created the first time; nil for no such car
    function DriverOf(PLID: byte): TStewardDriver;
    // The player of PLID joined as an AI driver
    function IsAI(PLID: byte): boolean;
    // The player of PLID is the human driver of this computer (not AI, not remote)
    function IsLocal(PLID: byte): boolean;
    // Warning level the driver has just reached (1 = WarnPoints, 2 = LimitPoints), 0 if none
    function NewWarning(Driver: TStewardDriver): Integer;
    // A car heading toward a hotspot of the current track, or in one
    function HotspotAhead(Player: PLfsDriver): boolean;
    // Drivers by points, most first
    procedure SortDrivers;
    function SaveReport(const FileName: string): boolean;
    property DriverCount: Integer read GetDriverCount;
    property Drivers[Index: Integer]: TStewardDriver read GetDriver;
    property IncidentCount: Integer read GetIncidentCount;
    property Incidents[Index: Integer]: TStewardIncident read GetIncident;
    property Hotspots: THotspots read FHotspots;
    property Track: string read FTrack;
    // nil: the records are not kept (a database that failed is set to nil)
    property Database: TLfsDatabase read FDatabase write FDatabase;
    // LFS has joined another host (IS_ISM): its game reaches only this computer's screen,
    // no other connections (IS_MTC is for hosts only, buttons go to UCID 0)
    property Guest: boolean read FGuest;
    property HostName: string read FHostName;
  end;

const
  // Contact points by closing speed (m/s): under TouchSpeed none (logged only)
  TouchSpeed = 2;
  LightSpeed = 5;
  HeavySpeed = 10;
  KindPoints: array[TIncidentKind] of Single = (0, 2, 1, 1, 1, 1);
  KindNames: array[TIncidentKind] of string = (
    'contact', 'wall', 'off track', 'out of bounds', 'pit speeding', 'object');
  // A car's share of the closing speed from which a contact is its fault alone
  FaultShare = 0.7;
  // Same incident again (contacts in a burst, a long excursion) within this time: not counted
  RepeatTime = 3000;
  WarnPoints = 8;
  LimitPoints = 15;
  RookieKm = 2;
  LicenceNames: array[TLicence] of string = ('Rookie', 'A', 'B', 'C', 'D');
  LicenceLfsColors: array[TLicence] of string = ('^7', '^2', '^6', '^3', '^1');
  HotspotRadius = 30; // metres: incidents this close together ...
  HotspotIncidents = 3; // ... and at least this many are a hotspot
  CautionReach = 150; // metres ahead a hotspot is warned about
  CautionAngle = 30; // degrees either side of the heading
  CautionSpeed = 3; // m/s: slower cars are not warned
  MaxStep = 100; // metres between two updates: farther is a reset or a jump to the pits
  SaveInterval = 10000; // ms between two saves of the distances driven

function FormatPoints(Points: Single): string;
// Order of A and B by Column, ascending or descending; equal ones by name, A to Z
function CompareDrivers(A, B: TStewardDriver; Column: TDriverColumn; Ascending: boolean): Integer;
// Time of day of an incident, hh:nn:ss
function FormatTime(Time: TDateTime): string;

implementation

// HLVC: hotlap violations
const
  HLVC_GROUND = 0;
  HLVC_WALL = 1;
  HLVC_SPEEDING = 4;
  HLVC_OUT_OF_BOUNDS = 5;

function FormatPoints(Points: Single): string;
begin
  Result := FormatFloat('0.#', Points);
end;

function FormatTime(Time: TDateTime): string;
begin
  Result := FormatDateTime('hh:nn:ss', Time);
end;

function ContactPoints(Speed: Single): Single;
begin
  if Speed < TouchSpeed then
    Result := 0
  else if Speed < LightSpeed then
    Result := 1
  else if Speed < HeavySpeed then
    Result := 2
  else
    Result := 4;
end;

const
  // The texts kept are LFS text (names with their code page switches and colours)
  DbText = [doLfsText];
  DbTables =
    'CREATE TABLE IF NOT EXISTS drivers (key TEXT PRIMARY KEY, name TEXT, pname TEXT, uname TEXT, ' +
    'ai INTEGER, km REAL, incidents INTEGER, points REAL, warned INTEGER);' +
    'CREATE TABLE IF NOT EXISTS incidents (id INTEGER PRIMARY KEY, time REAL, track TEXT, kind INTEGER, ' +
    'x REAL, y REAL, z REAL, speed REAL, lap INTEGER, a TEXT, b TEXT, points_a REAL, points_b REAL, verdict TEXT)';

// Every field quoted: names hold commas, numbers the decimal comma of some locales
function CsvLine(const Fields: array of string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Fields) do
    begin
      if i > 0 then Result := Result + ',';
      Result := Result + '"' + StringReplace(Fields[i], '"', '""', [rfReplaceAll]) + '"';
    end;
end;

{ TStewardDriver }

procedure TStewardDriver.ResetHud;
begin
  HudText := '';
  InCaution := false;
end;

function TStewardDriver.PointsPer10Km: Single;
begin
  if Km >= RookieKm then
    Result := Points * 10 / Km
  else
    Result := 0;
end;

function TStewardDriver.FormatRate(const Fmt: string): string;
begin
  if Km >= RookieKm then
    Result := Format(Fmt, [PointsPer10Km])
  else
    Result := '';
end;

function TStewardDriver.Licence: TLicence;
var
  Rate: Single;
begin
  if Km < RookieKm then
    begin
      Result := lcRookie;
      exit;
    end;
  Rate := PointsPer10Km;
  if Rate < 1 then
    Result := lcA
  else if Rate < 2.5 then
    Result := lcB
  else if Rate < 5 then
    Result := lcC
  else
    Result := lcD;
end;

{ TStewardIncident }

function TStewardIncident.Points: Single;
begin
  Result := PointsA + PointsB;
end;

function TStewardIncident.Drivers: string;
begin
  Result := A.Name;
  if Assigned(B) then
    Result := Result + ' / ' + B.Name;
end;

// The points of the drivers, in the order of Drivers
function TStewardIncident.PointsText: string;
begin
  Result := FormatPoints(PointsA);
  if Assigned(B) then
    Result := Result + ' / ' + FormatPoints(PointsB);
end;

// Kind, drivers and their points on one line
function TStewardIncident.Summary: string;
begin
  Result := Format('%s: %s (%s pts)', [KindNames[Kind], Drivers, PointsText]);
end;

{ TSteward }

constructor TSteward.Create(Race: TLfsRace; Database: TLfsDatabase);
begin
  inherited Create;
  FRace := Race;
  FDatabase := Database;
  FDrivers := TObjectList.Create;
  FIncidents := TObjectList.Create;
end;

destructor TSteward.Destroy;
begin
  SaveDrivers;
  FIncidents.Free;
  FDrivers.Free;
  inherited;
end;

function TSteward.GetDriver(Index: Integer): TStewardDriver;
begin
  Result := TStewardDriver(FDrivers[Index]);
end;

function TSteward.GetDriverCount: Integer;
begin
  Result := FDrivers.Count;
end;

function TSteward.GetIncident(Index: Integer): TStewardIncident;
begin
  Result := TStewardIncident(FIncidents[Index]);
end;

function TSteward.GetIncidentCount: Integer;
begin
  Result := FIncidents.Count;
end;

procedure TSteward.Clear;
begin
  if Assigned(FDatabase) then FDatabase.Exec('DELETE FROM incidents; DELETE FROM drivers', []);
  FIncidents.Clear;
  FDrivers.Clear;
  FillChar(FByPLID, SizeOf(FByPLID), 0);
  FillChar(FLastContact, SizeOf(FLastContact), 0);
  FillChar(FLastSolo, SizeOf(FLastSolo), 0);
  UpdateHotspots;
end;

procedure TSteward.Load;
var
  Rows: TLfsRows;
  Driver: TStewardDriver;
  Incident: TStewardIncident;
  i: Integer;
begin
  if FDatabase = nil then exit;
  FDatabase.Exec(DbTables, []);
  FIncidents.Clear;
  FDrivers.Clear;
  FillChar(FByPLID, SizeOf(FByPLID), 0);
  Rows := FDatabase.Query('SELECT * FROM drivers', [], DbText);
  try
    for i := 0 to Rows.Count - 1 do
      begin
        Driver := TStewardDriver.Create;
        Driver.Key := Rows[i, 'key'];
        Driver.Name := VarToStr(Rows[i, 'name']);
        Driver.PName := VarToStr(Rows[i, 'pname']);
        Driver.UName := VarToStr(Rows[i, 'uname']);
        Driver.IsAI := Rows[i, 'ai'] <> 0;
        Driver.Km := Rows[i, 'km'];
        Driver.Incidents := Rows[i, 'incidents'];
        Driver.Points := Rows[i, 'points'];
        Driver.Warned := Rows[i, 'warned'];
        FDrivers.Add(Driver);
      end;
  finally
    Rows.Free;
  end;
  Rows := FDatabase.Query('SELECT * FROM incidents ORDER BY id', [], DbText);
  try
    for i := 0 to Rows.Count - 1 do
      begin
        Driver := FindDriver(Rows[i, 'a']);
        if Driver = nil then continue;
        Incident := TStewardIncident.Create;
        Incident.A := Driver;
        if not VarIsNull(Rows[i, 'b']) then Incident.B := FindDriver(Rows[i, 'b']);
        Incident.Time := Rows[i, 'time'];
        Incident.Track := VarToStr(Rows[i, 'track']);
        Incident.Kind := TIncidentKind(Integer(Rows[i, 'kind']));
        Incident.Pos := LfsPoint(Rows[i, 'x'], Rows[i, 'y']);
        Incident.Z := Rows[i, 'z'];
        Incident.Speed := Rows[i, 'speed'];
        Incident.Lap := Rows[i, 'lap'];
        Incident.PointsA := Rows[i, 'points_a'];
        Incident.PointsB := Rows[i, 'points_b'];
        Incident.Verdict := VarToStr(Rows[i, 'verdict']);
        FIncidents.Add(Incident);
      end;
  finally
    Rows.Free;
  end;
  UpdateHotspots;
end;

// A driver's names and totals into the database, a new one added
procedure TSteward.SaveDriver(Driver: TStewardDriver);
begin
  if FDatabase = nil then exit;
  FDatabase.Exec('INSERT INTO drivers (key, name, pname, uname, ai, km, incidents, points, warned) ' +
    'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (key) DO UPDATE SET name = excluded.name, ' +
    'pname = excluded.pname, uname = excluded.uname, ai = excluded.ai, km = excluded.km, ' +
    'incidents = excluded.incidents, points = excluded.points, warned = excluded.warned',
    [Driver.Key, Driver.Name, Driver.PName, Driver.UName, Driver.IsAI, Driver.Km, Driver.Incidents,
    Driver.Points, Driver.Warned], DbText);
end;

procedure TSteward.SaveDrivers;
var
  i: Integer;
begin
  FLastSave := GetTickCount;
  if (FDatabase = nil) or (FDrivers.Count = 0) then exit;
  FDatabase.BeginTransaction;
  try
    for i := 0 to FDrivers.Count - 1 do
      SaveDriver(Drivers[i]);
    FDatabase.Commit;
  except
    FDatabase.Rollback;
    raise;
  end;
end;

// An incident and its drivers' new totals into the database, all or nothing
procedure TSteward.SaveIncident(Incident: TStewardIncident);
var
  B: Variant;
begin
  if FDatabase = nil then exit;
  B := Null;
  if Assigned(Incident.B) then B := Incident.B.Key;
  FDatabase.BeginTransaction;
  try
    FDatabase.Exec('INSERT INTO incidents (time, track, kind, x, y, z, speed, lap, a, b, points_a, points_b, ' +
      'verdict) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', [Double(Incident.Time), Incident.Track,
      Ord(Incident.Kind), Incident.Pos.X, Incident.Pos.Y, Incident.Z, Incident.Speed, Incident.Lap,
      Incident.A.Key, B, Incident.PointsA, Incident.PointsB, Incident.Verdict], DbText);
    SaveDriver(Incident.A);
    if Assigned(Incident.B) then SaveDriver(Incident.B);
    FDatabase.Commit;
  except
    FDatabase.Rollback;
    raise;
  end;
end;

function TSteward.FindDriver(const Key: string): TStewardDriver;
var
  i: Integer;
begin
  for i := 0 to FDrivers.Count - 1 do
    begin
      Result := Drivers[i];
      if Result.Key = Key then exit;
    end;
  Result := nil;
end;

function TSteward.DriverOf(PLID: byte): TStewardDriver;
var
  Player: PLfsDriver;
  Name, UName, Key: string;
begin
  Result := nil;
  if PLID = 0 then exit;
  Result := FByPLID[PLID];
  if Assigned(Result) then exit;
  Player := FRace.Player(PLID);
  if not (psfjoined in Player.State) then exit;
  Name := LfsColorless(LfsStr(Player.PName));
  UName := '';
  if not FIsAI[PLID] and Assigned(Player.Connection) then
    UName := LfsStr(Player.Connection.UName);
  if UName <> '' then
    Key := 'U:' + UName
  else
    Key := 'P:' + Name;
  Result := FindDriver(Key);
  if Result = nil then
    begin
      Result := TStewardDriver.Create;
      Result.Key := Key;
      FDrivers.Add(Result);
    end;
  Result.Name := Name;
  Result.PName := LfsStr(Player.PName);
  Result.UName := UName;
  Result.IsAI := FIsAI[PLID];
  Result.PLID := PLID;
  Result.UCID := Player.UCID;
  Result.HasLastPos := false;
  Result.ResetHud;
  FByPLID[PLID] := Result;
  SaveDriver(Result);
end;

function TSteward.IsAI(PLID: byte): boolean;
begin
  Result := (PLID > 0) and FIsAI[PLID];
end;

function TSteward.IsLocal(PLID: byte): boolean;
begin
  Result := (PLID > 0) and not FIsAI[PLID] and not FIsRemote[PLID];
end;

procedure TSteward.Unlink(PLID: byte);
begin
  if (PLID = 0) or (FByPLID[PLID] = nil) then exit;
  FByPLID[PLID].PLID := 0;
  FByPLID[PLID].ResetHud;
  FByPLID[PLID] := nil;
end;

procedure TSteward.UnlinkAll;
var
  i: Integer;
begin
  for i := Low(FByPLID) to High(FByPLID) do
    Unlink(i);
end;

function TSteward.ProcessPacket(const Packet): TStewardIncident;
begin
  Result := nil;
  case TLfsBuffer(Packet)[1] of
    ISP_NPL:
      begin
        // A new player on this PLID: linked again on its next use
        FIsAI[IS_NPL(Packet).PLID] := IS_NPL(Packet).PType and PTYPE_AI <> 0;
        FIsRemote[IS_NPL(Packet).PLID] := IS_NPL(Packet).PType and PTYPE_REMOTE <> 0;
        Unlink(IS_NPL(Packet).PLID);
      end;
    ISP_PLL:
      Unlink(IS_PLL(Packet).PLID);
    ISP_ISM:
      begin
        FHostName := LfsStr(IS_ISM(Packet).HName);
        FGuest := (IS_ISM(Packet).Host = 0) and (FHostName <> '');
      end;
    ISP_NONE:
      begin
        FGuest := false;
        FHostName := '';
        UnlinkAll;
      end;
    ISP_TINY:
      case IS_TINY(Packet).SubT of
        TINY_REN: UnlinkAll;
        TINY_MPE: // left or ended the host
          begin
            FGuest := false;
            FHostName := '';
          end;
      end;
    ISP_CON:
      Result := Contact(IS_CON(Packet));
    ISP_HLV:
      Result := HotlapViolation(IS_HLV(Packet));
    ISP_OBH:
      Result := ObjectHit(IS_OBH(Packet));
  end;
end;

function TSteward.Repeated(var Last: Cardinal): boolean;
var
  Tick: Cardinal;
begin
  Tick := GetTickCount;
  Result := (Last <> 0) and (Tick - Last < RepeatTime);
  Last := Tick;
end;

function TSteward.NewIncident(Kind: TIncidentKind; A: TStewardDriver; X, Y, Speed: Single): TStewardIncident;
begin
  Result := TStewardIncident.Create;
  Result.Time := Now;
  Result.Track := FRace.Track;
  Result.Kind := Kind;
  Result.A := A;
  Result.Pos := LfsPoint(X, Y);
  Result.Z := LfsUnit(FRace.Player(A.PLID).Info.Z);
  Result.Speed := Speed;
  Result.Lap := FRace.Player(A.PLID).Info.Lap;
end;

procedure TSteward.Commit(Incident: TStewardIncident);
begin
  FIncidents.Add(Incident);
  Inc(Incident.A.Incidents);
  Incident.A.Points := Incident.A.Points + Incident.PointsA;
  if Assigned(Incident.B) then
    begin
      Inc(Incident.B.Incidents);
      Incident.B.Points := Incident.B.Points + Incident.PointsB;
    end;
  if Incident.Points > 0 then
    UpdateHotspots;
  SaveIncident(Incident);
end;

// The car that closed the gap is to blame; when both did, a racing incident shared by both
function TSteward.Contact(const Con: IS_CON): TStewardIncident;
var
  A, B: TStewardDriver;
  Speed, Points, ApproachA, ApproachB, Total: Single;
begin
  Result := nil;
  A := DriverOf(Con.A.PLID);
  B := DriverOf(Con.B.PLID);
  if (A = nil) or (B = nil) then exit;
  if Repeated(FLastContact[Min(A.PLID, B.PLID), Max(A.PLID, B.PLID)]) then exit;
  Speed := LfsClosingSpeed(Con.SpClose);
  // Midway between the cars
  Result := NewIncident(ikContact, A, LfsContactUnit(Con.A.X + Con.B.X) / 2, LfsContactUnit(Con.A.Y + Con.B.Y) / 2, Speed);
  Result.B := B;
  Points := ContactPoints(Speed);
  ApproachA := Max(0, LfsContactApproach(Con.A, Con.B));
  ApproachB := Max(0, LfsContactApproach(Con.B, Con.A));
  Total := ApproachA + ApproachB;
  if Points = 0 then
    Result.Verdict := 'touch'
  else if (Total > 0.5) and (ApproachA >= FaultShare * Total) then
    begin
      Result.PointsA := Points;
      Result.Verdict := A.Name + ' at fault';
    end
  else if (Total > 0.5) and (ApproachB >= FaultShare * Total) then
    begin
      Result.PointsB := Points;
      Result.Verdict := B.Name + ' at fault';
    end
  else
    begin
      Result.PointsA := Points / 2;
      Result.PointsB := Points / 2;
      Result.Verdict := 'racing incident';
    end;
  Commit(Result);
end;

function TSteward.HotlapViolation(const Hlv: IS_HLV): TStewardIncident;
var
  A: TStewardDriver;
  Kind: TIncidentKind;
begin
  Result := nil;
  A := DriverOf(Hlv.PLID);
  if A = nil then exit;
  case Hlv.HLVC of
    HLVC_GROUND: Kind := ikOffTrack;
    HLVC_WALL: Kind := ikWall;
    HLVC_SPEEDING: Kind := ikPitSpeeding;
    HLVC_OUT_OF_BOUNDS: Kind := ikOutOfBounds;
  else
    exit;
  end;
  if Repeated(FLastSolo[A.PLID, Kind]) then exit;
  Result := NewIncident(Kind, A, LfsContactUnit(Hlv.C.X), LfsContactUnit(Hlv.C.Y), Hlv.C.Speed);
  Result.PointsA := KindPoints[Kind];
  Commit(Result);
end;

function TSteward.ObjectHit(const Obh: IS_OBH): TStewardIncident;
var
  A: TStewardDriver;
  Speed: Single;
begin
  Result := nil;
  A := DriverOf(Obh.PLID);
  if A = nil then exit;
  if Repeated(FLastSolo[A.PLID, ikObject]) then exit;
  Speed := LfsClosingSpeed(Obh.SpClose);
  Result := NewIncident(ikObject, A, LfsContactUnit(Obh.X), LfsContactUnit(Obh.Y), Speed);
  if Speed >= TouchSpeed then
    Result.PointsA := KindPoints[ikObject]
  else
    Result.Verdict := 'touch';
  Commit(Result);
end;

function TSteward.NewWarning(Driver: TStewardDriver): Integer;
begin
  Result := 0;
  if (Driver.Points >= LimitPoints) and (Driver.Warned < 2) then
    Result := 2
  else if (Driver.Points >= WarnPoints) and (Driver.Warned < 1) then
    Result := 1;
  if Result > 0 then
    Driver.Warned := Result;
end;

procedure TSteward.Drive;
var
  i: Integer;
  Player: PLfsDriver;
  Driver: TStewardDriver;
  P: TLfsPoint;
  Step: Single;
begin
  if FRace.Track <> FTrack then
    begin
      FTrack := FRace.Track;
      UpdateHotspots;
    end;
  for i := 1 to FRace.PlayerSlots do
    begin
      Player := FRace.Player(i);
      if not TLfsRace.Ready(Player) then
        begin
          if Assigned(FByPLID[i]) then
            FByPLID[i].HasLastPos := false;
          continue;
        end;
      Driver := DriverOf(i);
      if Driver = nil then continue;
      P := LfsCarPoint(Player.Info);
      if Driver.HasLastPos then
        begin
          Step := LfsDistance(P, Driver.LastPos);
          if Step < MaxStep then
            Driver.Km := Driver.Km + Step / 1000;
        end;
      Driver.LastPos := P;
      Driver.HasLastPos := true;
    end;
  if GetTickCount - FLastSave >= SaveInterval then SaveDrivers;
end;

// Greedy clusters of the scored incidents of the current track: the incident with the most
// others within HotspotRadius makes a hotspot at their middle, until no incident has enough
procedure TSteward.UpdateHotspots;
var
  Pos: array of TLfsPoint;
  Z: array of Single;
  Used: array of boolean;
  i, j, n, Best, BestCount, Count: Integer;
  Sum: TLfsPoint;
  SumZ: Single;

  function Near(i, j: Integer): boolean;
  begin
    Result := LfsDistance(Pos[i], Pos[j]) <= HotspotRadius;
  end;

begin
  SetLength(FHotspots, 0);
  SetLength(Pos, FIncidents.Count);
  SetLength(Z, FIncidents.Count);
  n := 0;
  for i := 0 to FIncidents.Count - 1 do
    if (Incidents[i].Points > 0) and (Incidents[i].Track = FTrack) then
      begin
        Pos[n] := Incidents[i].Pos;
        Z[n] := Incidents[i].Z;
        Inc(n);
      end;
  SetLength(Used, n);
  for i := 0 to n - 1 do
    Used[i] := false;
  repeat
    Best := -1;
    BestCount := 0;
    for i := 0 to n - 1 do
      if not Used[i] then
        begin
          Count := 0;
          for j := 0 to n - 1 do
            if not Used[j] and Near(i, j) then Inc(Count);
          if Count > BestCount then
            begin
              Best := i;
              BestCount := Count;
            end;
        end;
    if BestCount < HotspotIncidents then break;
    Sum := LfsPoint(0, 0);
    SumZ := 0;
    for j := 0 to n - 1 do
      if not Used[j] and Near(Best, j) and (j <> Best) then
        begin
          Sum.X := Sum.X + Pos[j].X;
          Sum.Y := Sum.Y + Pos[j].Y;
          SumZ := SumZ + Z[j];
          Used[j] := true;
        end;
    Used[Best] := true;
    SetLength(FHotspots, Length(FHotspots) + 1);
    FHotspots[High(FHotspots)].Pos := LfsPoint((Sum.X + Pos[Best].X) / BestCount, (Sum.Y + Pos[Best].Y) / BestCount);
    FHotspots[High(FHotspots)].Z := (SumZ + Z[Best]) / BestCount;
    FHotspots[High(FHotspots)].Count := BestCount;
  until false;
end;

function TSteward.HotspotAhead(Player: PLfsDriver): boolean;
var
  i: Integer;
  Heading, dx, dy, d, Side, Ahead: Extended;
  Car: TLfsPoint;
begin
  Result := false;
  if not TLfsRace.Ready(Player) or (LfsSpeedMS(Player.Info.Speed) < CautionSpeed) then exit;
  Heading := LfsHeadingRad(Player.Info.Heading);
  Car := LfsCarPoint(Player.Info);
  for i := 0 to High(FHotspots) do
    begin
      dx := FHotspots[i].Pos.X - Car.X;
      dy := FHotspots[i].Pos.Y - Car.Y;
      d := Hypot(dx, dy);
      LfsToLocal(Heading, dx, dy, Side, Ahead);
      Result := (d <= HotspotRadius) or ((d <= CautionReach) and (Ahead >= d * Cos(DegToRad(CautionAngle))));
      if Result then exit;
    end;
end;

function CompareDrivers(A, B: TStewardDriver; Column: TDriverColumn; Ascending: boolean): Integer;
begin
  case Column of
    dcPLID: Result := A.PLID - B.PLID;
    dcUName: Result := AnsiCompareText(A.UName, B.UName);
    dcUCID: Result := A.UCID - B.UCID;
    dcLicence: Result := Ord(A.Licence) - Ord(B.Licence);
    dcKm: Result := CompareValue(A.Km, B.Km);
    dcIncidents: Result := A.Incidents - B.Incidents;
    dcPoints: Result := CompareValue(A.Points, B.Points);
    dcRate: Result := CompareValue(A.PointsPer10Km, B.PointsPer10Km);
  else
    Result := AnsiCompareText(A.Name, B.Name);
  end;
  if not Ascending then
    Result := -Result;
  if Result = 0 then
    Result := AnsiCompareText(A.Name, B.Name);
end;

// Most points first
function CompareByPoints(Item1, Item2: Pointer): Integer;
begin
  Result := CompareDrivers(TStewardDriver(Item1), TStewardDriver(Item2), dcPoints, false);
end;

procedure TSteward.SortDrivers;
begin
  FDrivers.Sort(CompareByPoints);
end;

function TSteward.SaveReport(const FileName: string): boolean;
var
  Lines: TStringList;
  i: Integer;
  Driver: TStewardDriver;
  Incident: TStewardIncident;
  Other, OtherPoints: string;
begin
  SortDrivers;
  Lines := TStringList.Create;
  try
    Lines.Add(CsvLine(['Driver', 'Licence', 'Km', 'Incidents', 'Points', 'Points per 10 km']));
    for i := 0 to DriverCount - 1 do
      begin
        Driver := Drivers[i];
        Lines.Add(CsvLine([Driver.Name, LicenceNames[Driver.Licence], Format('%.2f', [Driver.Km]),
          IntToStr(Driver.Incidents), FormatPoints(Driver.Points), Driver.FormatRate('%.2f')]));
      end;
    Lines.Add('');
    Lines.Add(CsvLine(['Time', 'Track', 'Lap', 'Incident', 'Driver', 'Points', 'Other driver', 'Other points', 'Speed m/s', 'Verdict']));
    for i := 0 to IncidentCount - 1 do
      begin
        Incident := Incidents[i];
        Other := '';
        OtherPoints := '';
        if Assigned(Incident.B) then
          begin
            Other := Incident.B.Name;
            OtherPoints := FormatPoints(Incident.PointsB);
          end;
        Lines.Add(CsvLine([FormatTime(Incident.Time), Incident.Track, IntToStr(Incident.Lap),
          KindNames[Incident.Kind], Incident.A.Name, FormatPoints(Incident.PointsA), Other, OtherPoints,
          Format('%.1f', [Incident.Speed]), Incident.Verdict]));
      end;
    try
      Lines.SaveToFile(FileName);
      Result := true;
    except
      Result := false;
    end;
  finally
    Lines.Free;
  end;
end;

end.
