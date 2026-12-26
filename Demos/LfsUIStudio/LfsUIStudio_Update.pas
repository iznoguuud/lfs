unit LfsUIStudio_Update;

// LfsUI Studio's updates: the latest release on GitHub compared with this program, its setup downloaded, and started as
// the studio closes, since it replaces the studio's files

interface

uses
  Windows, SysUtils, Classes, LfsWeb;

type
  // Owned by the main window
  TUpdater = class(TComponent)
  private
    FWeb: TLfsWeb;
    FManual: boolean;
    FDaily: boolean;
    FDay: Integer;
    FDownload: TThread; // one that was cancelled goes on, and is taken up by the next update
    FSetup: string; // started as this is freed
    procedure WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
    procedure Offer(const Release: string);
    procedure Download(const Version, Url: string; Size: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Looks for a newer release, which is offered. Manual: what else comes of it is told too
    procedure Check(Manual: boolean);
    // At the studio's start: with Daily, once a day
    procedure CheckDaily;
    property Daily: boolean read FDaily write FDaily;
    // The day GitHub answered last (a TDateTime's)
    property Day: Integer read FDay write FDay;
  end;

implementation

uses
  Forms, Controls, Dialogs, Variants, UrlMon, LfsTypes, LfsJs, LfsUIStudio_Common;

const
  LatestRelease = 'iznoguuud/lfs/releases/latest';
  // release(text, own): of GitHub's answer the version, the address of the setup and its size, a line each; '' when the
  // program's own version is no older
  ReleaseScript =
    'function release(text, own) {'#10 +
    '  const found = JSON.parse(text), version = found.tag_name.slice(1), parts = version.split(".").map(Number);'#10 +
    '  const owns = own.split(".").map(Number), i = parts.findIndex((part, i) => part !== owns[i]);'#10 +
    '  if (i < 0 || parts[i] < owns[i]) return "";'#10 +
    '  const setup = found.assets.find((asset) => asset.name.endsWith("-setup.exe"));'#10 +
    '  return [version, setup.browser_download_url, setup.size].join("\n");'#10 +
    '}';

type
  TDownload = class(TThread)
  private
    FUrl, FFileName: string;
    FOk, FDone: boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const Url, FileName: string);
    function Done: boolean;
  end;

// The fields first: Delphi 7's thread starts inside the inherited constructor
constructor TDownload.Create(const Url, FileName: string);
begin
  FUrl := Url;
  FFileName := FileName;
  inherited Create(false);
end;

procedure TDownload.Execute;
begin
  FOk := URLDownloadToFile(nil, PChar(FUrl), PChar(FFileName), 0, nil) = S_OK;
  FDone := true;
end;

function TDownload.Done: boolean;
begin
  Result := FDone;
end;

function OwnVersion: string;
begin
  Result := VersionValue('FileVersion');
end;

{ TUpdater }

constructor TUpdater.Create(AOwner: TComponent);
begin
  inherited;
  FWeb := TLfsWeb.Create;
  FWeb.OnAnswer := WebAnswer;
end;

destructor TUpdater.Destroy;
begin
  FWeb.Free;
  if FSetup <> '' then OpenLink(FSetup);
  inherited;
end;

procedure TUpdater.CheckDaily;
begin
  if FDaily and (FDay <> Trunc(Date)) then Check(false);
end;

procedure TUpdater.Check(Manual: boolean);
begin
  FWeb.Forget;
  FManual := Manual;
  FWeb.Send('', 'https://api.github.com/repos/' + LatestRelease, 'GET', '', '');
end;

procedure TUpdater.WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
var
  Engine: TLfsJs;
  Release: Variant;
  Problem: string;
begin
  // Not over another question: the next start looks again
  if not FManual and not IsWindowEnabled(Application.MainForm.Handle) then exit;
  Problem := '';
  Release := '';
  if Status = 0 then
    Problem := LfsFromWide(Text)
  else if Status <> 200 then
    Problem := Format('GitHub answered with status %d', [Status])
  else
    begin
      Engine := TLfsJs.Create;
      try
        if not Engine.Run(ReleaseScript) or not Engine.Call('release', [Text, LfsToWide(OwnVersion)], Release) then
          Problem := Engine.Error;
      finally
        Engine.Free;
      end;
    end;
  if Problem <> '' then
    begin
      if FManual then Ask(Format('Updates could not be looked for: %s.', [Problem]), mtWarning, [mbOK]);
      exit;
    end;
  FDay := Trunc(Date);
  if Release <> '' then
    Offer(Release)
  else if FManual then
    Ask(Format('LfsUI Studio %s is the latest version.', [OwnVersion]), mtInformation, [mbOK]);
end;

procedure TUpdater.Offer(const Release: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := Release;
    if Ask(Format('LfsUI Studio %s is available, you have %s.'#13#10'To update, its setup is downloaded, then ' +
      'the studio closes and the setup starts.', [Lines[0], OwnVersion]), mtConfirmation, [mbYes, mbCancel, mbHelp],
      ['&Update', '&Later', '&What''s new'], 0, 'https://github.com/' + LatestRelease) = mrYes then
      Download(Lines[0], Lines[1], StrToInt(Lines[2]));
  finally
    Lines.Free;
  end;
end;

procedure TUpdater.Download(const Version, Url: string; Size: Integer);
var
  Loading: TDownload;
  Ok: boolean;
begin
  if FDownload = nil then
    FDownload := TDownload.Create(Url, LfsTempFolder + 'LfsUIStudio-setup.exe');
  Loading := TDownload(FDownload);
  if not WaitUntil(Format('LfsUI Studio %s is being downloaded...', [Version]), Loading.Done) then exit;
  Ok := Loading.FOk and (Length(LfsFileBytes(Loading.FFileName)) = Size);
  if Ok then FSetup := Loading.FFileName;
  FreeAndNil(FDownload);
  if Ok then Application.MainForm.Close
  else Ask('The setup could not be downloaded. Try again later.', mtWarning, [mbOK]);
end;

end.
