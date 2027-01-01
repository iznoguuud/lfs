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

unit LfsUIRunner_frmLapper;

// File > Import from LFSLapper of LfsUI Runner: the servers of an LFSLapper, what each has set there and what becomes of it
// (LfsUILapper), looked at first and then taken over: into the server list, the settings of admin and laptimes, and a group.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ComCtrls, Contnrs, LfsUILapper;

type
  TfrmLapper = class(TForm)
    gbLapper: TGroupBox;
    lblFolder: TLabel;
    edtFolder: TEdit;
    btnFolder: TButton;
    lblFolderNote: TLabel;
    gbServers: TGroupBox;
    lvServers: TListView;
    gbTaken: TGroupBox;
    lvTaken: TListView;
    gbLeft: TGroupBox;
    lvLeft: TListView;
    chkWatchOnly: TCheckBox;
    lblProblem: TLabel;
    btnImport: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnFolderClick(Sender: TObject);
    procedure edtFolderChange(Sender: TObject);
    procedure lvServersChange(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure RuleTip(Sender: TObject; Item: TListItem; var InfoTip: string);
  private
    FFolder: string; // read, with a \ behind it
    FServers: TObjectList; // of TLfsUILapperServer, a row of lvServers each
    procedure ShowServer;
    procedure ShowState;
    procedure Take;
  end;

// The servers the user chooses, taken over; the first of them is the runner's then. False: none was
function ImportLapper: boolean;

implementation

uses
  LfsTypes, LfsUI_Common, LfsUIRunner_dmMain;

{$R *.dfm}

function ImportLapper: boolean;
begin
  with TfrmLapper.Create(Application) do
    try
      Result := ShowModal = mrOk;
      if Result then Take;
    finally
      Free;
    end;
end;

procedure TfrmLapper.FormCreate(Sender: TObject);
begin
  FServers := TObjectList.Create;
  ShowState;
end;

procedure TfrmLapper.FormDestroy(Sender: TObject);
begin
  FServers.Free;
end;

procedure TfrmLapper.btnFolderClick(Sender: TObject);
var
  Folder: string;
begin
  Folder := Trim(edtFolder.Text);
  if ChooseFolder('The folder LFSLapper.exe is in', Folder) then edtFolder.Text := Folder;
end;

procedure TfrmLapper.edtFolderChange(Sender: TObject);
const
  Here: array[boolean] of string = ('new', 'in the list already: its settings change');
  Laps: array[boolean] of string = ('none', 'taken over');
var
  Server: TLfsUILapperServer;
  Name: string;
  Folder: string;
  IsThere: boolean;
  i: Integer;
begin
  Folder := Trim(edtFolder.Text);
  if Folder <> '' then Folder := LfsUILapperFolder(Folder);
  if Folder = FFolder then exit;
  FFolder := Folder;
  lblProblem.Caption := '';
  lvServers.Items.Clear;
  FServers.Clear;
  if FFolder <> '' then
    try
      LfsUIReadLapper(FFolder, FServers);
    except
      on E: Exception do lblProblem.Caption := E.Message;
    end;
  for i := 0 to FServers.Count - 1 do
    begin
      Server := TLfsUILapperServer(FServers[i]);
      Name := LfsUILapperName(Server, dmMain.LfsGame1, IsThere);
      SetRow(lvServers, i, [Name, Format('%s:%d', [Server.Address, Server.Port]), Here[IsThere],
        Laps[Server.Records <> '']]).Checked := true;
    end;
  if FServers.Count > 0 then lvServers.Items[0].Selected := true;
  ShowServer;
  ShowState;
end;

// A box, or another row
procedure TfrmLapper.lvServersChange(Sender: TObject; Item: TListItem; Change: TItemChange);
begin
  if (Change <> ctState) or (FServers.Count <> lvServers.Items.Count) then exit;
  ShowServer;
  ShowState;
end;

// The rules of the server selected
procedure TfrmLapper.ShowServer;
var
  Server: TLfsUILapperServer;
  Taken, Left, i: Integer;
begin
  Taken := 0;
  Left := 0;
  if Assigned(lvServers.Selected) then
    begin
      Server := TLfsUILapperServer(FServers[lvServers.Selected.Index]);
      for i := 0 to Server.RuleCount - 1 do
        with Server.Rules[i] do
          if IsTaken then
            begin
              SetRow(lvTaken, Taken, [What, Source, Becomes, Note]);
              Inc(Taken);
            end
          else
            begin
              SetRow(lvLeft, Left, [What, Note]);
              Inc(Left);
            end;
    end;
  CutRows(lvTaken, Taken);
  CutRows(lvLeft, Left);
end;

procedure TfrmLapper.ShowState;
var
  i: Integer;
begin
  btnImport.Enabled := false;
  for i := 0 to lvServers.Items.Count - 1 do
    if lvServers.Items[i].Checked then btnImport.Enabled := true;
end;

// The whole row, as its columns can be too narrow for it
procedure TfrmLapper.RuleTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  InfoTip := Trim(Item.Caption + #13#10 + Item.SubItems.Text);
end;

procedure TfrmLapper.Take;
const
  Watched = 'LFSLapper can go on as ever: with Watch only nothing LfsUI does reaches LFS. Press Run in LFS, and the log tells ' +
    'what it would do.';
  ForReal = 'End LFSLapper before you press Run in LFS, or both look after the server.';
var
  Problems: TStringList;
  Name: string;
  i: Integer;
begin
  Problems := TStringList.Create;
  try
    try
      // The first one is the runner's in the end
      for i := FServers.Count - 1 downto 0 do
        if lvServers.Items[i].Checked then
          begin
            Name := LfsUIImportLapper(TLfsUILapperServer(FServers[i]), dmMain.LfsGame1, LfsProgramFile(LfsProjectsFolder),
              chkWatchOnly.Checked, Problems);
            dmMain.ChooseServer(Name);
            // Drift points are LFSLapper's too, but not of every server
            dmMain.AddExamples(LfsUILapperProjects, ['drift']);
            dmMain.AddLog(Name + ': taken over from LFSLapper');
          end;
    except
      on E: Exception do Problems.Add(E.Message);
    end;
    if Problems.Count = 0 then
      Ask(iif(chkWatchOnly.Checked, Watched, ForReal), mtInformation, [mbOK])
    else
      Ask('Not all could be taken over.'#13#10#13#10 + Trim(Problems.Text), mtWarning, [mbOK]);
  finally
    Problems.Free;
  end;
end;

end.
