{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUILapper;

{$INCLUDE .\LfsDefines.inc}

// The servers of an LFSLapper, taken over for LfsUI Runner: what each has set in its .lpr as settings of the projects admin and
// laptimes, what does not come along and why, and its lap records. What stands for what is written in JavaScript,
// lapperServers in LfsUILapper.js, linked as the RCDATA of LfsUILapper.res (LfsUILapper.rc). LFSLapper's folder is only read.

interface

uses
  SysUtils, Classes, Contnrs, Variants, LfsTypes, LfsJs, LfsGame, LfsUISettings, LfsUIProjectRunner;

const
  // The projects that look after a server in the place of an LFSLapper
  LfsUILapsProject = 'laptimes';
  LfsUILapperProjects: array[0..1] of string = ('admin', LfsUILapsProject);

type
  // A rule of the server
  TLfsUILapperRule = class
    IsTaken: boolean; // else it does not come along: Note tells why
    What: string; // 'Idle drivers'
    Source: string; // '$OnIdleTimeout2 = 120'
    Becomes: string; // 'IDLE_TIME = 120'
    Note: string;
  end;

  TLfsUILapperServer = class
  private
    FRules: TObjectList;
    FSettings: TStringList;
    function GetRule(Index: Integer): TLfsUILapperRule;
  public
    ID, Address, Password: string;
    Port: Integer;
    Records: string; // the file of its laps, '' when it has none
    constructor Create;
    destructor Destroy; override;
    function RuleCount: Integer;
    property Rules[Index: Integer]: TLfsUILapperRule read GetRule;
    // What it has set, as settings of the projects: admin.IDLE_TIME=120. One with an object is the project's own again, as it
    // has none
    property Settings: TStringList read FSettings;
  end;

// The folder of an LFSLapper with a \ behind it: Folder, or the one it is in when only that has LFSServers.cfg
function LfsUILapperFolder(const Folder: string): string;
// The servers of LFSServers.cfg in it (TLfsUILapperServer) added to Servers; an exception when there is none
procedure LfsUIReadLapper(const Folder: string; Servers: TObjectList);
// The name Server gets in Game's ConfigFile; IsThere: it is one of it already, by its address and port
function LfsUILapperName(Server: TLfsUILapperServer; Game: TLfsGame; out IsThere: boolean): string;
// Server written into Game's ConfigFile, its settings and laps into the data folders of LfsUILapperProjects in ProjectsFolder:
// under its name, which it gives back. Game stays on the server it is on. In Problems what could not be
function LfsUIImportLapper(Server: TLfsUILapperServer; Game: TLfsGame; const ProjectsFolder: string; WatchOnly: boolean;
  Problems: TStrings): string;

implementation

{$R LfsUILapper.res}

const
  LapperResource = 'LFSUILAPPER';
  TimeLimit = 20000; // ms, for all servers together
  ServersFile = 'LFSServers.cfg';
  RecordsFile = 'GripPB.dbs'; // LfsUILapsProject takes the laps over from it in its data folder
  // What lapperServers gives, handed over by calls: each setting and rule is the last server's
  Glue =
    'function readLapper() {'#10 +
    '  for (const { id, address, port, password, records, settings, taken, open } of lapperServers(lapperFile)) {'#10 +
    '    lapperServer(id, address, port, password, records);'#10 +
    '    for (const project in settings)'#10 +
    '      for (const [name, value] of Object.entries(settings[project]))'#10 +
    '        lapperSetting(project + "." + name, value ?? "", value === null);'#10 +
    '    for (const { what, from, to, note } of taken) lapperRule(true, what, from, to, note);'#10 +
    '    for (const { what, why } of open) lapperRule(false, what, "", "", why);'#10 +
    '  }'#10 +
    '}'#10;

type
  TLapperCall = (lcFile, lcServer, lcSetting, lcRule);

  TReader = class
    Engine: TLfsJs;
    Folder: string;
    Servers: TObjectList;
    // A path as LFSLapper has it: from its folder on, or a whole one
    function FileOf(const Path: string): string;
    procedure Called(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
  end;

{ TLfsUILapperServer }

constructor TLfsUILapperServer.Create;
begin
  inherited;
  FRules := TObjectList.Create;
  FSettings := TStringList.Create;
end;

destructor TLfsUILapperServer.Destroy;
begin
  FSettings.Free;
  FRules.Free;
  inherited;
end;

function TLfsUILapperServer.RuleCount: Integer;
begin
  Result := FRules.Count;
end;

function TLfsUILapperServer.GetRule(Index: Integer): TLfsUILapperRule;
begin
  Result := TLfsUILapperRule(FRules[Index]);
end;

{ TReader }

function TReader.FileOf(const Path: string): string;
begin
  Result := LfsFileFrom(Folder, StringReplace(Path, '/', '\', [rfReplaceAll]));
end;

procedure TReader.Called(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
var
  Server: TLfsUILapperServer;
  Rule: TLfsUILapperRule;

  function Text(Arg: Integer): string;
  begin
    Result := LfsFromWide(Engine.HostText(Arg));
  end;

begin
  Server := nil;
  if Servers.Count > 0 then Server := TLfsUILapperServer(Servers.Last);
  case TLapperCall(Id) of
    lcFile: if FileExists(FileOf(Text(0))) then Value := LfsFileText(FileOf(Text(0)));
    lcServer:
      begin
        Server := TLfsUILapperServer.Create;
        Servers.Add(Server);
        Server.ID := Text(0);
        Server.Address := Text(1);
        Server.Port := Args[2];
        Server.Password := Text(3);
        if (Text(4) <> '') and FileExists(FileOf(Text(4))) then Server.Records := FileOf(Text(4));
      end;
    lcSetting:
      begin
        Server.Settings.Add(Text(0) + '=' + Text(1));
        if Args[2] then Server.Settings.Objects[Server.Settings.Count - 1] := Server;
      end;
    lcRule:
      begin
        Rule := TLfsUILapperRule.Create;
        Server.FRules.Add(Rule);
        Rule.IsTaken := Args[0];
        Rule.What := Text(1);
        Rule.Source := Text(2);
        Rule.Becomes := Text(3);
        Rule.Note := Text(4);
      end;
  end;
end;

function LfsUILapperFolder(const Folder: string): string;
var
  Above: string;
begin
  Above := ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
  Result := ExtractFilePath(LfsFileInEither(IncludeTrailingPathDelimiter(Folder), Above, ServersFile));
end;

procedure LfsUIReadLapper(const Folder: string; Servers: TObjectList);
const
  What = 'The reading of LFSLapper';
var
  Reader: TReader;
begin
  if not FileExists(Folder + ServersFile) then
    raise Exception.CreateFmt('There is no %s in this folder: choose the one LFSLapper.exe is in', [ServersFile]);
  Reader := TReader.Create;
  try
    Reader.Folder := Folder;
    Reader.Servers := Servers;
    Reader.Engine := TLfsJs.Create(64 shl 20, TimeLimit);
    Reader.Engine.OnHost := Reader.Called;
    Reader.Engine.AddFunction('lapperFile', Ord(lcFile), 1);
    Reader.Engine.AddFunction('lapperServer', Ord(lcServer), 5);
    Reader.Engine.AddFunction('lapperSetting', Ord(lcSetting), 3);
    Reader.Engine.AddFunction('lapperRule', Ord(lcRule), 5);
    Reader.Engine.Load(LfsResourceText(HInstance, LapperResource), What);
    Reader.Engine.Load(Glue, What);
    Reader.Engine.Invoke('readLapper', [], What);
    if Servers.Count = 0 then raise Exception.CreateFmt('%s names no server', [ServersFile]);
  finally
    Reader.Engine.Free;
    Reader.Free;
  end;
end;

function LfsUILapperName(Server: TLfsUILapperServer; Game: TLfsGame; out IsThere: boolean): string;
var
  Names, Keys: TStringList;
  Base: string;
  i: Integer;
begin
  Names := TStringList.Create;
  Keys := TStringList.Create;
  try
    Game.GetServers(Names);
    for i := 0 to Names.Count - 1 do
      begin
        Keys.Clear;
        Game.GetServerKeys(Names[i], Keys);
        IsThere := SameText(Keys.Values['Address'], Server.Address) and
          (StrToIntDef(Keys.Values['Port'], LFS_INSIM_PORT) = Server.Port);
        Result := Names[i];
        if IsThere then exit;
      end;
    IsThere := false;
    Base := Server.ID;
    // A letter that fits between two others
    for i := 1 to Length(Base) do
      if not LfsServerNameFits('a' + Base[i] + 'a') then Base[i] := '-';
    if not LfsServerNameFits(Base) then Base := 'LFSLapper';
    Result := LfsUniqueName(Base, Names, ' ');
  finally
    Keys.Free;
    Names.Free;
  end;
end;

// The settings that are Project's, over those chosen for the server Name before
procedure WriteSettings(Server: TLfsUILapperServer; const Project, FileName, Name: string; Problems: TStrings);
var
  Settings: TLfsUISettings;
  Setting: TLfsUISetting;
  Key: string;
  i: Integer;
begin
  Settings := LfsUIProjectSettings(FileName, Name);
  try
    for i := 0 to Server.Settings.Count - 1 do
      begin
        Key := Server.Settings.Names[i];
        if Pos(Project + '.', Key) <> 1 then continue;
        Delete(Key, 1, Length(Project) + 1);
        try
          Setting := Settings.Find(Key);
          if Setting = nil then raise Exception.CreateFmt('%s: %s has no such setting', [Key, Project]);
          Setting.Value := iif(Assigned(Server.Settings.Objects[i]), Setting.Own, Server.Settings.ValueFromIndex[i]);
        except
          on E: Exception do Problems.Add(E.Message);
        end;
      end;
    Settings.Save;
  finally
    Settings.Free;
  end;
end;

function LfsUIImportLapper(Server: TLfsUILapperServer; Game: TLfsGame; const ProjectsFolder: string; WatchOnly: boolean;
  Problems: TStrings): string;
var
  Before, After: TStringList;
  Writer: TLfsGame;
  Folder, Project: string;
  IsThere: boolean;
  i: Integer;
begin
  Result := LfsUILapperName(Server, Game, IsThere);
  Before := TStringList.Create;
  After := TStringList.Create;
  Writer := TLfsGame.Create(nil);
  try
    Writer.Assign(Game);
    if not IsThere then
      begin
        Writer.GetServers(Before);
        After.Assign(Before);
        Before.Add('');
        After.Add(Result);
        Writer.ChangeServers(Before, After);
      end;
    Writer.Server := Result;
    Writer.WriteConfigKey('Address', Server.Address);
    Writer.WriteConfigKey('Port', IntToStr(Server.Port));
    if Server.Password <> '' then Writer.WriteConfigKey('AdminPassword', Server.Password);
    Writer.WriteConfigKey('Host', BoolToStr(true, true));
    Writer.WriteConfigKey('WatchOnly', BoolToStr(WatchOnly, true));
  finally
    Writer.Free;
    After.Free;
    Before.Free;
  end;
  for i := 0 to High(LfsUILapperProjects) do
    begin
      Project := LfsUILapperProjects[i];
      try
        WriteSettings(Server, Project, ProjectsFolder + Project + LfsUIProjectExt, Result, Problems);
      except
        on E: Exception do Problems.Add(Format('%s: %s', [Project, E.Message]));
      end;
    end;
  if Server.Records = '' then exit;
  Folder := LfsUIDataFolder(ProjectsFolder + LfsUILapsProject + LfsUIProjectExt, Result);
  try
    ForceDirectories(Folder);
    LfsWriteFile(Folder + RecordsFile, LfsFileBytes(Server.Records, MaxInt, fmShareDenyNone));
  except
    on E: Exception do Problems.Add('The lap records: ' + E.Message);
  end;
end;

end.
