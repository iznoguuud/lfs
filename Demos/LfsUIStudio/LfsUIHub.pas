{**********************************************************}
{                                                          }
{     LfsUI Studio                                         }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the GNU General Public License,       }
{     version 3 or later: see LICENSE.txt                  }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIHub;

// The LfsUI Hub: projects people share, in a repository on GitHub. Its list (ListAddress) is made there, from what each
// project says of itself; here it is read and compared with the projects in Folder, and the files of one are taken,
// checked and put there. No window: that is LfsUIStudio_frmHub; both runners tell of newer versions in their log.

interface

uses
  Windows, SysUtils, Classes, Contnrs, LfsTypes, LfsJs, LfsWeb, LfsUIProject, LfsUIRelease;

const
  LfsUIHubPage = 'https://github.com/iznoguuud/lfsui-hub';

type
  // Not in Folder; there in an older version; there; another one of its name is there, which stays
  TLfsUIHubState = (hsNew, hsOlder, hsThere, hsOther);

  TLfsUIHubProject = class
  private
    FFacts: TStringList;
    FFileName: string;
    FCompared: boolean; // FState and FHere are known
    FState: TLfsUIHubState;
    FHere: string;
    function GetFact(const Name: string): string;
    function GetState: TLfsUIHubState;
    function GetHere: string;
    // Whether Text, of the file Index, is a version the hub has or had: nobody else changed it
    function Known(Index: Integer; const Text: AnsiString): boolean;
    procedure Compare;
  public
    // Of the list's Lines, for the folder projects are put into
    constructor Create(const Lines, Folder: string);
    destructor Destroy; override;
    function FileCount: Integer;
    // Whether LfsUI is no older than the project needs
    function Suits: boolean;
    // name, description, group, author, version, licence, needs, host, commands, packets, page, created and updated (the
    // days the project came and that version went in: 2026-12-31), and web: the hosts it asks for; '' for one it does
    // not tell
    property Facts[const Name: string]: string read GetFact; default;
    // The project's file in Folder, there or not
    property FileName: string read FFileName;
    // Read from that file when it is asked for first
    property State: TLfsUIHubState read GetState;
    // The version that is there
    property Here: string read GetHere;
  end;

  TLfsUIHub = class
  private
    FWeb: TLfsWeb;
    FProjects: TObjectList;
    FFolder, FProblem: string;
    FTaken: TLfsUIHubProject; // whose files are asked for; nil: the list is
    FFiles: array of AnsiString;
    FLeft: Integer; // answers to come
    FOnAnswer: TNotifyEvent;
    procedure Ask(const Name, Url: string);
    procedure WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
    function GetProject(Index: Integer): TLfsUIHubProject;
  public
    // Folder: where projects are looked for and put, with its delimiter
    constructor Create(const Folder: string);
    destructor Destroy; override;
    // The list asked for, or the files of Project, which are put into Folder; Done is true some time later, on the main
    // thread, and Problem tells what went wrong, '' for nothing
    procedure Look;
    procedure Take(Project: TLfsUIHubProject);
    function Done: boolean;
    procedure Cancel;
    // The list read, as it came
    procedure ReadList(const Json: WideString);
    // The files of Project as they came, written when each is what the list says; an exception for any other. A project
    // that was changed here is kept as 'name (changed)'
    procedure Store(Project: TLfsUIHubProject; const Files: array of AnsiString);
    function Count: Integer;
    property Projects[Index: Integer]: TLfsUIHubProject read GetProject; default;
    property Problem: string read FProblem;
    // Done is true, after Look or Take
    property OnAnswer: TNotifyEvent read FOnAnswer write FOnAnswer;
  end;

implementation

const
  ListAddress = 'https://raw.githubusercontent.com/iznoguuud/lfsui-hub/main/list.json';
  // The files a project has at most, by their place in the list
  FileExts: array[0..1] of string = ('.lfsproj', '.md');
  ShortHash = 16; // digits, of a version there was
  // projects(text): of the list each project's facts, a line name=value for each, an empty line between two. What would
  // take a file from elsewhere, or to elsewhere, is refused
  ListScript =
    'function projects(text) {'#10 +
    '  const list = JSON.parse(text);'#10 +
    '  if (list.format !== 1) throw new Error("the list of the hub is for a newer LfsUI");'#10 +
    '  const line = ([name, value]) => `${name}=${String(value).replace(/\s+/g, " ")}`;'#10 +
    '  return list.projects.map(({ files, web, ...facts }) => {'#10 +
    '    if (!/^[a-z0-9][a-z0-9-]{0,39}$/.test(facts.name)) throw new Error("a project of the list has no right name");'#10 +
    '    if (!files.every((file) => file.url.startsWith("https://raw.githubusercontent.com/iznoguuud/")))'#10 +
    '      throw new Error(`${facts.name} is not in the hub`);'#10 +
    '    const parts = files.flatMap((file, i) => Object.entries(file).map(([name, value]) => [name + i, value]));'#10 +
    '    return [...Object.entries(facts), ["web", (web ?? []).join(", ")], ["files", files.length], ...parts]'#10 +
    '      .map(line).join("\n");'#10 +
    '  }).join("\n\n");'#10 +
    '}';

// Text with LineEnd at the end of each line, whichever it had
function WithLineEnds(const Text, LineEnd: AnsiString): AnsiString;
var
  i, j, Size: Integer;
begin
  Size := 0;
  for i := 1 to Length(Text) do
    if Text[i] = #10 then Inc(Size, Length(LineEnd))
    else if Text[i] <> #13 then Inc(Size);
  SetLength(Result, Size);
  Size := 0;
  for i := 1 to Length(Text) do
    if Text[i] = #10 then
      for j := 1 to Length(LineEnd) do
        begin
          Inc(Size);
          Result[Size] := LineEnd[j];
        end
    else if Text[i] <> #13 then
      begin
        Inc(Size);
        Result[Size] := Text[i];
      end;
end;

// Git gives a text with LF, the studio writes CRLF: the same text has one hash
function TextHash(const Text: AnsiString): string;
begin
  Result := Sha256(WithLineEnds(Text, #10));
end;

{ TLfsUIHubProject }

constructor TLfsUIHubProject.Create(const Lines, Folder: string);
begin
  inherited Create;
  FFacts := TStringList.Create;
  FFacts.Text := Lines;
  FFileName := Folder + Facts['name'] + FileExts[0];
end;

destructor TLfsUIHubProject.Destroy;
begin
  FFacts.Free;
  inherited;
end;

function TLfsUIHubProject.GetFact(const Name: string): string;
begin
  Result := FFacts.Values[Name];
end;

function TLfsUIHubProject.GetState: TLfsUIHubState;
begin
  Compare;
  Result := FState;
end;

function TLfsUIHubProject.GetHere: string;
begin
  Compare;
  Result := FHere;
end;

function TLfsUIHubProject.FileCount: Integer;
begin
  Result := StrToIntDef(Facts['files'], 0);
  if Result > Length(FileExts) then Result := Length(FileExts);
end;

function TLfsUIHubProject.Suits: boolean;
begin
  Result := not NewerVersion(Facts['needs'], OwnVersion);
end;

function TLfsUIHubProject.Known(Index: Integer; const Text: AnsiString): boolean;
var
  Hash: string;
begin
  Hash := TextHash(Text);
  Result := (Hash = Facts['sha256' + IntToStr(Index)]) or
    (Pos(Copy(Hash, 1, ShortHash), Facts['was' + IntToStr(Index)]) > 0);
end;

// What is in the folder by its name. One of the same author is the hub's, changed or not; one that says nothing of itself
// only when the hub had it so
procedure TLfsUIHubProject.Compare;
var
  About: TStringList;
begin
  if FCompared then exit;
  FCompared := true;
  FHere := '';
  FState := hsNew;
  if not FileExists(FFileName) then exit;
  FState := hsOther;
  About := TStringList.Create;
  try
    try
      TLfsUIProject.ReadAbout(FFileName, About);
    except
      exit; // not to be read: nothing of the hub's
    end;
    FHere := About.Values['version'];
    if (About.Values['author'] <> Facts['author']) and
      ((About.Count > 0) or not Known(0, LfsFileBytes(FFileName))) then exit;
    if NewerVersion(Facts['version'], FHere) then FState := hsOlder else FState := hsThere;
  finally
    About.Free;
  end;
end;

{ TLfsUIHub }

constructor TLfsUIHub.Create(const Folder: string);
begin
  inherited Create;
  FFolder := Folder;
  FProjects := TObjectList.Create;
  FWeb := TLfsWeb.Create;
  FWeb.OnAnswer := WebAnswer;
end;

destructor TLfsUIHub.Destroy;
begin
  FWeb.Free;
  FProjects.Free;
  inherited;
end;

function TLfsUIHub.Count: Integer;
begin
  Result := FProjects.Count;
end;

function TLfsUIHub.GetProject(Index: Integer): TLfsUIHubProject;
begin
  Result := TLfsUIHubProject(FProjects[Index]);
end;

procedure TLfsUIHub.Ask(const Name, Url: string);
begin
  Inc(FLeft);
  FWeb.Send(Name, LfsToWide(Url), 'GET', '', '');
end;

procedure TLfsUIHub.Look;
begin
  Cancel;
  FTaken := nil;
  Ask('', ListAddress);
end;

procedure TLfsUIHub.Take(Project: TLfsUIHubProject);
var
  i: Integer;
begin
  Cancel;
  FTaken := Project;
  SetLength(FFiles, Project.FileCount);
  for i := 0 to High(FFiles) do
    Ask(IntToStr(i), Project['url' + IntToStr(i)]);
end;

function TLfsUIHub.Done: boolean;
begin
  Result := FLeft = 0;
end;

procedure TLfsUIHub.Cancel;
begin
  FWeb.Forget;
  FLeft := 0;
  FProblem := '';
end;

procedure TLfsUIHub.WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
var
  Wrong: string;
begin
  Dec(FLeft);
  Wrong := GitHubProblem(Status, Text);
  if Wrong = '' then
    try
      if FTaken = nil then
        ReadList(Text)
      else
        begin
          FFiles[StrToInt(Name)] := FWeb.AnswerBytes;
          if FLeft = 0 then Store(FTaken, FFiles);
        end;
    except
      on E: Exception do Wrong := E.Message;
    end;
  if Wrong <> '' then
    begin
      Cancel; // the other file is of no use
      FProblem := Wrong;
    end;
  if Done and Assigned(FOnAnswer) then FOnAnswer(Self);
end;

procedure TLfsUIHub.ReadList(const Json: WideString);
const
  What = 'The list of the projects';
var
  Engine: TLfsJs;
  Lines: TStringList;
  Facts: string;
  i: Integer;
begin
  Engine := TLfsJs.Create;
  Lines := TStringList.Create;
  try
    Engine.Load(ListScript, What);
    Engine.Invoke('projects', [Json], What);
    Lines.Text := LfsFromWide(Engine.CallText);
    Lines.Add('');
    FProjects.Clear;
    Facts := '';
    for i := 0 to Lines.Count - 1 do
      if Lines[i] <> '' then
        Facts := Facts + Lines[i] + #13#10
      else if Facts <> '' then
        begin
          FProjects.Add(TLfsUIHubProject.Create(Facts, FFolder));
          Facts := '';
        end;
  finally
    Lines.Free;
    Engine.Free;
  end;
end;

procedure TLfsUIHub.Store(Project: TLfsUIHubProject; const Files: array of AnsiString);
var
  FileName, Kept: string;
  Ends: AnsiString;
  i, Number: Integer;
begin
  if Project.State = hsOther then
    raise Exception.CreateFmt('Another project named %s is there: rename it first', [Project['name']]);
  for i := 0 to High(Files) do
    if TextHash(Files[i]) <> Project['sha256' + IntToStr(i)] then
      raise Exception.CreateFmt('%s%s did not arrive as the hub has it', [Project['name'], FileExts[i]]);
  for i := 0 to High(Files) do
    begin
      FileName := ChangeFileExt(Project.FileName, FileExts[i]);
      if FileExists(FileName) and not Project.Known(i, LfsFileBytes(FileName)) then
        begin
          Kept := ChangeFileExt(FileName, ' (changed)' + FileExts[i]);
          Number := 1;
          while FileExists(Kept) do
            begin
              Inc(Number);
              Kept := ChangeFileExt(FileName, Format(' (changed %d)%s', [Number, FileExts[i]]));
            end;
          if not RenameFile(FileName, Kept) then RaiseLastOSError;
        end;
      if i = 0 then Ends := #13#10 else Ends := #10;
      LfsWriteFile(FileName, WithLineEnds(Files[i], Ends));
      // The setup takes a project written after it for one the user changed: this one has the program's own date
      FileSetDate(FileName, DateTimeToFileDate(LfsFileTime(ParamStr(0))));
    end;
  Project.FCompared := false;
end;

end.
