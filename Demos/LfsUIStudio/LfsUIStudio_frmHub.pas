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

unit LfsUIStudio_frmHub;

// The window of the LfsUI Hub, of LfsUI Studio and of LfsUI Runner's window: the projects of its list, those that are
// here and those with a newer version told apart, searched and installed; and a project of the user's handed in.

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, StdCtrls, ComCtrls, Dialogs, LfsTypes, LfsUIProject, LfsDialogs,
  LfsUIRelease, LfsUIHub, LfsUI_Common;

type
  TfrmHub = class(TForm)
    edSearch: TEdit;
    cbGroups: TComboBox;
    lvProjects: TListView;
    memAbout: TMemo;
    btnReadme: TButton;
    btnTake: TButton;
    btnClose: TButton;
    procedure FormShow(Sender: TObject);
    procedure ShowList(Sender: TObject);
    procedure lvProjectsColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvProjectsCompare(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
    procedure ShowSelected(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure btnTakeClick(Sender: TObject);
    procedure btnReadmeClick(Sender: TObject);
  private
    FHub: TLfsUIHub;
    FUseText, FChosen: string;
    FSortColumn: Integer;
    FAscending: boolean;
    function Selected: TLfsUIHubProject;
  end;

// The hub, FileName a project of it that is here when the user chose UseText for it (Open); false when they did not
function ShowHub(const UseText: string; out FileName: string): boolean;

// The project handed in to the hub: GitHub's page for it opened, and its folder. What it still needs for that is told
procedure HandInProject(Project: TLfsUIProject);

implementation

{$R *.dfm}

const
  ReadmeExt = '.md';
  // Of the list's columns, those that are no texts
  VersionColumns = [3, 4];
  States: array[TLfsUIHubState] of string = ('', 'Update from %s', 'Installed', 'Another one of this name');

// What the project may do beyond its own screens, a line for each; '' for nothing
function RightsText(Project: TLfsUIHubProject): string;
begin
  Result := '';
  if Project['commands'] = 'true' then
    Result := Result + 'It gives LFS commands: on a server it can kick, ban and change the race.'#13#10;
  if Project['packets'] = 'true' then
    Result := Result + 'It sends LFS packets of its own, which can do the same.'#13#10;
  if Project['web'] <> '' then
    Result := Result + Format('It can reach %s on the web, once you allow it in its settings.'#13#10, [Project['web']]);
end;

function ShowHub(const UseText: string; out FileName: string): boolean;
var
  Form: TfrmHub;
begin
  Form := TfrmHub.Create(Application);
  try
    Form.FHub := TLfsUIHub.Create(NewProjectFolder);
    try
      Form.FHub.Look;
      Result := WaitUntil('The projects of the hub are being looked up...', Form.FHub.Done);
      if Result and (Form.FHub.Problem <> '') then
        begin
          Ask(Format('The hub could not be read: %s.', [Form.FHub.Problem]), mtWarning, [mbOK]);
          Result := false;
        end;
      if not Result then exit;
      Form.FUseText := UseText;
      Result := Form.ShowModal = mrOk;
      FileName := Form.FChosen;
    finally
      Form.FHub.Free;
    end;
  finally
    Form.Free;
  end;
end;

{ TfrmHub }

// The groups there are in the hub, behind All groups; the list sorted by its first column, the names
procedure TfrmHub.FormShow(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to FHub.Count - 1 do
    if cbGroups.Items.IndexOf(FHub[i]['group']) < 0 then cbGroups.Items.Add(FHub[i]['group']);
  FAscending := true;
  ShowSortArrow(lvProjects, FSortColumn, FAscending);
  ShowList(nil);
end;

function TfrmHub.Selected: TLfsUIHubProject;
begin
  if lvProjects.Selected = nil then Result := nil else Result := TLfsUIHubProject(lvProjects.Selected.Data);
end;

// The projects of the group chosen that have what is searched for in their name, description or author
procedure TfrmHub.ShowList(Sender: TObject);
var
  Project, Was: TLfsUIHubProject;
  Wanted: string;
  i, Row: Integer;
begin
  Was := Selected;
  Wanted := AnsiLowerCase(Trim(edSearch.Text));
  Row := 0;
  lvProjects.Items.BeginUpdate;
  try
    for i := 0 to FHub.Count - 1 do
      begin
        Project := FHub[i];
        if (cbGroups.ItemIndex > 0) and (cbGroups.Text <> Project['group']) then continue;
        if (Wanted <> '') and (Pos(Wanted, AnsiLowerCase(Project['name'] + ' ' + Project['description'] + ' ' +
          Project['author'])) = 0) then continue;
        SetRow(lvProjects, Row, [Project['name'], Project['description'], Project['author'], Project['version'],
          Project['needs'], Project['created'], Project['updated'], Format(States[Project.State], [Project.Here])]).Data := Project;
        if Project = Was then lvProjects.Selected := lvProjects.Items[Row];
        Inc(Row);
      end;
    CutRows(lvProjects, Row);
    lvProjects.AlphaSort;
    if (Row > 0) and ((Selected = nil) or (Selected <> Was)) then lvProjects.Selected := lvProjects.Items[0];
  finally
    lvProjects.Items.EndUpdate;
  end;
  ShowSelected(nil, nil, ctState);
end;

procedure TfrmHub.lvProjectsColumnClick(Sender: TObject; Column: TListColumn);
begin
  SortByColumn(lvProjects, Column.Index, FSortColumn, FAscending);
end;

// By the texts of the column, the versions by their numbers; those that are the same by the project's name
procedure TfrmHub.lvProjectsCompare(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);

  function Cell(Item: TListItem): string;
  begin
    if FSortColumn = 0 then Result := Item.Caption else Result := Item.SubItems[FSortColumn - 1];
  end;

begin
  if FSortColumn in VersionColumns then
    Compare := Ord(NewerVersion(Cell(Item1), Cell(Item2))) - Ord(NewerVersion(Cell(Item2), Cell(Item1)))
  else
    Compare := AnsiCompareText(Cell(Item1), Cell(Item2));
  if not FAscending then Compare := -Compare;
  if Compare = 0 then Compare := AnsiCompareText(Item1.Caption, Item2.Caption);
end;

procedure TfrmHub.ShowSelected(Sender: TObject; Item: TListItem; Change: TItemChange);
var
  Project: TLfsUIHubProject;
  Text: string;
begin
  Project := Selected;
  btnReadme.Enabled := Project <> nil;
  btnTake.Enabled := (Project <> nil) and (Project.State <> hsOther) and (Project.Suits or (Project.State = hsThere));
  if Project = nil then
    begin
      memAbout.Clear;
      exit;
    end;
  case Project.State of
    hsOlder: btnTake.Caption := 'Update';
    hsThere: btnTake.Caption := FUseText;
  else
    btnTake.Caption := 'Install';
  end;
  Text := Format('%s'#13#10'%s %s by %s, %s'#13#10, [Project['description'], Project['name'], Project['version'],
    Project['author'], Project['licence']]);
  if Project['host'] = 'true' then Text := Text + 'For every player of a server too (host mode).'#13#10;
  if not Project.Suits then
    Text := Text + Format('It needs LfsUI %s, you have %s: update LfsUI first.'#13#10, [Project['needs'], OwnVersion])
  else if Project['needs'] <> '' then
    Text := Text + Format('It needs LfsUI %s or later.'#13#10, [Project['needs']]);
  Text := Text + RightsText(Project);
  if memAbout.Text <> Text then memAbout.Text := Text;
end;

procedure TfrmHub.btnTakeClick(Sender: TObject);
var
  Project: TLfsUIHubProject;
begin
  Project := Selected;
  if (Project = nil) or not btnTake.Enabled then exit;
  if Project.State = hsThere then
    begin
      FChosen := Project.FileName;
      ModalResult := mrOk;
      exit;
    end;
  if (RightsText(Project) <> '') and (Ask(Format('Install %s by %s?'#13#10#13#10'%s',
    [Project['name'], Project['author'], RightsText(Project)]), mtConfirmation, [mbYes, mbCancel],
    [btnTake.Caption, 'Cancel']) <> mrYes) then exit;
  FHub.Take(Project);
  if not WaitUntil(Format('%s is being downloaded...', [Project['name']]), FHub.Done) then
    FHub.Cancel
  else if FHub.Problem <> '' then
    Ask(Format('%s could not be installed: %s.', [Project['name'], FHub.Problem]), mtWarning, [mbOK]);
  ShowList(nil);
end;

procedure TfrmHub.btnReadmeClick(Sender: TObject);
begin
  if Selected <> nil then OpenLink(Selected['page']);
end;

procedure HandInProject(Project: TLfsUIProject);
var
  Name, Missing: string;
  i: Integer;
begin
  Name := LfsFileTitle(Project.FileName);
  Missing := '';
  for i := 1 to Length(Name) do
    if not LfsCharIn(Name[i], ['a'..'z', '0'..'9', '-']) then
      Missing := 'a file name of small letters, digits and - alone';
  if (Missing = '') and not FileExists(ChangeFileExt(Project.FileName, ReadmeExt)) then
    Missing := Format('a readme beside it, %s, that tells how to use it', [Name + ReadmeExt]);
  if Missing <> '' then
    begin
      Ask(Format('For the hub the project needs %s.', [Missing]), mtInformation, [mbOK]);
      exit;
    end;
  if Ask(Format('Hand %s in to the LfsUI Hub?'#13#10#13#10'Its folder and a page of GitHub open: drag %0:s.lfsproj and ' +
    '%0:s.md onto the page and propose the change. You need an account there, and your name of it is seen. The project ' +
    'is checked and tested there, and a new one is looked at before others get it.', [Name]), mtConfirmation,
    [mbYes, mbCancel], ['&Go on', 'Cancel']) <> mrYes then exit;
  OpenLink('explorer.exe', Format('/select,"%s"', [Project.FileName]));
  OpenLink(Format('%s/upload/main/projects/%s', [LfsUIHubPage, Name]));
end;

end.
