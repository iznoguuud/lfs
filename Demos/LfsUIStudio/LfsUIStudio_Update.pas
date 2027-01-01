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

unit LfsUIStudio_Update;

// Updates of LfsUI Studio and LfsUI Runner, which one setup installs: a newer release (LfsUIRelease) is offered, its setup
// downloaded, and started as the program closes, since it replaces its files

interface

uses
  Windows, SysUtils, Classes, LfsUIRelease;

type
  // Owned by the main window
  TUpdater = class(TComponent)
  private
    FRelease: TLfsUIRelease;
    FManual: boolean;
    FDownload: TThread; // one that was cancelled goes on, and is taken up by the next update
    FSetup: string; // started as this is freed
    function GetDaily: boolean;
    procedure SetDaily(Value: boolean);
    procedure Answered(Sender: TObject);
    procedure Offer;
    procedure Download;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Looks for a newer release, which is offered. Manual: what else comes of it is told too
    procedure Check(Manual: boolean);
    // At the program's start: with Daily, once a day
    procedure CheckDaily;
    // Kept as it is set
    property Daily: boolean read GetDaily write SetDaily;
  end;

implementation

uses
  Forms, Controls, Dialogs, UrlMon, LfsTypes, LfsUI_Common;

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

{ TUpdater }

constructor TUpdater.Create(AOwner: TComponent);
begin
  inherited;
  FRelease := TLfsUIRelease.Create;
  FRelease.OnAnswer := Answered;
end;

destructor TUpdater.Destroy;
begin
  FRelease.Free;
  if FSetup <> '' then OpenLink(FSetup);
  inherited;
end;

function TUpdater.GetDaily: boolean;
begin
  Result := LooksForReleases;
end;

procedure TUpdater.SetDaily(Value: boolean);
begin
  SetLooksForReleases(Value);
end;

procedure TUpdater.CheckDaily;
begin
  if Daily and (ReleaseDay <> Trunc(Date)) then Check(false);
end;

procedure TUpdater.Check(Manual: boolean);
begin
  FManual := Manual;
  FRelease.Look;
end;

procedure TUpdater.Answered(Sender: TObject);
begin
  // Not over another question: the next start looks again
  if not FManual and not IsWindowEnabled(Application.MainForm.Handle) then exit;
  if FRelease.Problem <> '' then
    begin
      if FManual then Ask(Format('Updates could not be looked for: %s.', [FRelease.Problem]), mtWarning, [mbOK]);
      exit;
    end;
  SetReleaseDay(Trunc(Date));
  if FRelease.Version <> '' then
    Offer
  else if FManual then
    Ask(Format('LfsUI Studio %s is the latest version.', [OwnVersion]), mtInformation, [mbOK]);
end;

procedure TUpdater.Offer;
begin
  if Ask(Format('LfsUI Studio %s is available, you have %s.'#13#10'To update, its setup is downloaded, then ' +
    '%s closes and the setup starts.', [FRelease.Version, OwnVersion, ProgramName]), mtConfirmation,
    [mbYes, mbCancel, mbHelp], ['&Update', '&Later', '&What''s new'], 0, LfsUIReleasePage) = mrYes then
    Download;
end;

procedure TUpdater.Download;
var
  Loading: TDownload;
  Bytes: AnsiString;
  Ok: boolean;
begin
  if FDownload = nil then
    FDownload := TDownload.Create(FRelease.SetupUrl, LfsTempFolder + 'LfsUIStudio-setup.exe');
  Loading := TDownload(FDownload);
  if not WaitUntil(Format('LfsUI Studio %s is being downloaded...', [FRelease.Version]), Loading.Done) then exit;
  Bytes := '';
  if Loading.FOk then Bytes := LfsFileBytes(Loading.FFileName);
  Ok := (Length(Bytes) = FRelease.SetupSize) and ((FRelease.SetupHash = '') or (Sha256(Bytes) = FRelease.SetupHash));
  if Ok then FSetup := Loading.FFileName;
  FreeAndNil(FDownload);
  if Ok then Application.MainForm.Close
  else Ask('The setup could not be downloaded. Try again later.', mtWarning, [mbOK]);
end;

end.
