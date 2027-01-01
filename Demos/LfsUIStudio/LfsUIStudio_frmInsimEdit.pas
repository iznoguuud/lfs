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

unit LfsUIStudio_frmInsimEdit;

// The servers of server.ini in LfsUI Studio's window and LfsUI Runner's: the button of the tool bar that chooses one
// (TServerMenu), and the window opened from its menu that adds, renames, moves and takes out servers and changes their
// settings. A setting is written only when it was changed: comments, other keys and values that do not fit stay as they
// are in the file. Notepad is for those the window does not have (Flags, Version).

interface

uses
  Windows, Messages, SysUtils, Classes, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF} Dialogs, StdCtrls,
  ComCtrls, Menus, ActnList, Contnrs, Math, LfsTypes, LfsGame, LfsDialogs, LfsUIAlert, LfsUI_Common;

type
  // An edit of a key of LfsServerKeys has its name behind edt (edtPort)
  TfrmInsimEdit = class(TForm)
    gbServers: TGroupBox;
    lvServers: TListView;
    btnAdd: TButton;
    btnRemove: TButton;
    gbServer: TGroupBox;
    lblName: TLabel;
    edtName: TEdit;
    lblNameNote: TLabel;
    gbConnection: TGroupBox;
    rbLocal: TRadioButton;
    rbRemote: TRadioButton;
    edtAddress: TEdit;
    lblPort: TLabel;
    edtPort: TEdit;
    lblAdminPassword: TLabel;
    edtAdminPassword: TEdit;
    chkShowPassword: TCheckBox;
    gbInLfs: TGroupBox;
    chkHost: TCheckBox;
    chkWatchOnly: TCheckBox;
    lblUpdateRate: TLabel;
    cbUpdateRate: TComboBox;
    lblIName: TLabel;
    edtIName: TEdit;
    lblPrefix: TLabel;
    edtPrefix: TEdit;
    gbThisComputer: TGroupBox;
    lblLfsFolder: TLabel;
    edtLfsFolder: TEdit;
    btnLfsFolder: TButton;
    lblLfsFolderNote: TLabel;
    gbAlert: TGroupBox;
    lblAlertAddress: TLabel;
    edtAlertAddress: TEdit;
    btnTryAlert: TButton;
    lblAlertNote: TLabel;
    lblProblem: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    btnNotepad: TButton;
    OpenDialog1: TOpenDialog;
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure lvServersChange(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure lvServersClick(Sender: TObject);
    procedure btnAddClick(Sender: TObject);
    procedure btnRemoveClick(Sender: TObject);
    procedure edtNameChange(Sender: TObject);
    procedure PlaceClick(Sender: TObject);
    procedure EditChange(Sender: TObject);
    procedure chkShowPasswordClick(Sender: TObject);
    procedure chkKeyClick(Sender: TObject);
    procedure cbUpdateRateChange(Sender: TObject);
    procedure btnLfsFolderClick(Sender: TObject);
    procedure btnTryAlertClick(Sender: TObject);
  private
    FGame: TLfsGame; // reads and writes the file: the program's own goes on meanwhile
    FServers: TObjectList; // of TServer, in the order of lvServers
    FRemoved: TStringList; // the names in the file of those taken out
    FShown: Integer; // the server whose settings are shown
    FInUse: TObject; // the TServer the program uses, nil once it is taken out
    FAlerts: TLfsUIAlerts; // tries an address; nil before the first time
    FFilling: boolean; // they are being put into the fields: no change of the user's
    function KeyEdit(const Key: string): TEdit;
    procedure LoadServers(const InUse: string);
    procedure ShowRow(Index: Integer);
    procedure ShowServer(Index: Integer);
    procedure MoveServer(From, Place: Integer);
    procedure SetKey(const Key, Value: string);
    procedure ShowState;
    function ProblemOf(Index: Integer; out Field: TWinControl): string;
    procedure WriteServers;
    procedure AlertAnswered(Sender: TObject);
  end;

  TChooseServer = procedure(const Name: string) of object;

  // The button of a tool bar that chooses the server Game connects to, owned by the button: its action opens its
  // DropdownMenu, which begins with a separator. Above that come the servers as Game's file has them at that moment,
  // the one in use marked, one chosen given to OnChoose, whose exception is told. EditAction opens the window of the
  // servers. The button's caption is the server's name, its hint tells it too
  TServerMenu = class(TComponent)
  private
    FButton: TToolButton;
    FGame: TLfsGame;
    FOnChoose: TChooseServer;
    FLine: TMenuItem;
    FHint: string; // the action's own
    procedure Open(Sender: TObject);
    procedure Popup(Sender: TObject);
    procedure ItemClick(Sender: TObject);
    procedure Edit(Sender: TObject);
    procedure Choose(const Name: string);
  public
    constructor Create(Button: TToolButton; EditAction: TAction; Game: TLfsGame; OnChoose: TChooseServer); reintroduce;
    procedure ShowServer;
  end;

// The servers of Game's file edited: true when it was written. InUse: the name Game's Server has now, '' when it was
// taken out
function EditServers(Game: TLfsGame; out InUse: string): boolean;

implementation

uses
  TypInfo;

{$R *.dfm}

type
  // A server: its name now and in the file ('' there for a new one), its keys now and in the file, KEY=value each, none
  // for one that is left out. Local: on this computer, whatever address was typed before
  TServer = class
    Name, NameInFile: string;
    Local: boolean;
    Keys, InFile: TStringList;
    constructor Create(const AName, ANameInFile: string);
    destructor Destroy; override;
    function Place: string;
  end;

constructor TServer.Create(const AName, ANameInFile: string);
begin
  inherited Create;
  Name := AName;
  NameInFile := ANameInFile;
  Keys := TStringList.Create;
  InFile := TStringList.Create;
end;

destructor TServer.Destroy;
begin
  InFile.Free;
  Keys.Free;
  inherited;
end;

// 'This computer', '192.168.1.20:29999'
function TServer.Place: string;
begin
  Result := 'This computer';
  if Local then exit;
  Result := Keys.Values['Address'];
  if Keys.Values['Port'] <> '' then Result := Result + ':' + Keys.Values['Port'];
end;

function EditServers(Game: TLfsGame; out InUse: string): boolean;
var
  Form: TfrmInsimEdit;
  FileName: string;
  Answer: Integer;
begin
  Form := TfrmInsimEdit.Create(Application);
  try
    Form.FGame := TLfsGame.Create(Form);
    Form.FGame.Assign(Game);
    FileName := Form.FGame.ConfigFileName;
    Form.Caption := Form.Caption + ' - ' + FileName;
    Form.LoadServers(Game.Server);
    Answer := Form.ShowModal;
    Result := Answer <> mrCancel;
    InUse := '';
    if Assigned(Form.FInUse) then InUse := TServer(Form.FInUse).Name;
  finally
    Form.Free;
  end;
  if Answer = mrYes then OpenLink('notepad.exe', '"' + FileName + '"');
end;

{ TfrmInsimEdit }

procedure TfrmInsimEdit.LoadServers(const InUse: string);
var
  Names: TStringList;
  Server: TServer;
  Rate: TLfsInSimUpdateRate;
  i: Integer;
begin
  FServers := TObjectList.Create;
  FRemoved := TStringList.Create;
  // What the program itself takes: shown where the file has nothing
  FGame.UseOwnSettings;
  cbUpdateRate.Items.Add(Format('As the program has it (every %d ms)', [LfsInSimUpdateRateMs[FGame.UpdateRate]]));
  for Rate := Low(Rate) to High(Rate) do
    cbUpdateRate.Items.Add(Format('Every %d ms', [LfsInSimUpdateRateMs[Rate]]));
  Names := TStringList.Create;
  try
    FGame.GetServers(Names);
    for i := 0 to Names.Count - 1 do
      begin
        Server := TServer.Create(Names[i], Names[i]);
        FServers.Add(Server);
        FGame.GetServerKeys(Names[i], Server.InFile);
        Server.Keys.Assign(Server.InFile);
        Server.Local := Server.Keys.Values['Address'] = '';
        ShowRow(i);
      end;
    i := Names.IndexOf(InUse);
    if i >= 0 then FInUse := FServers[i];
    ShowServer(Max(0, i));
  finally
    Names.Free;
  end;
end;

procedure TfrmInsimEdit.FormDestroy(Sender: TObject);
begin
  FAlerts.Free;
  FRemoved.Free;
  FServers.Free;
end;

// The cues are grey, in a field that is empty: what the program takes then
procedure TfrmInsimEdit.FormShow(Sender: TObject);

  procedure SetCue(Edit: TEdit; const Text: WideString);
  const
    EM_SETCUEBANNER = $1501;
  begin
    SendMessage(Edit.Handle, EM_SETCUEBANNER, 0, LPARAM(PWideChar(Text)));
  end;

begin
  MakeRowsMovable(lvServers, MoveServer);
  SetCue(edtAddress, 'Name or IP address');
  SetCue(edtPort, LfsToWide(IntToStr(FGame.InSimPort)));
  SetCue(edtAdminPassword, 'None');
  SetCue(edtIName, LfsToWide(FGame.IName));
  SetCue(edtPrefix, LfsToWide(string(FGame.Prefix)));
  SetCue(edtLfsFolder, 'Found by itself');
end;

// nil for a key without one
function TfrmInsimEdit.KeyEdit(const Key: string): TEdit;
begin
  Result := FindComponent('edt' + Key) as TEdit;
end;

procedure TfrmInsimEdit.ShowRow(Index: Integer);
begin
  with TServer(FServers[Index]) do SetRow(lvServers, Index, [Name, Place]);
end;

procedure TfrmInsimEdit.ShowServer(Index: Integer);
var
  Server: TServer;
  i: Integer;
begin
  FShown := Index;
  Server := TServer(FServers[Index]);
  FFilling := true;
  try
    ShowRow(Index);
    lvServers.Items[Index].Selected := true;
    lvServers.Items[Index].Focused := true;
    lvServers.Items[Index].MakeVisible(false);
    edtName.Text := Server.Name;
    for i := 0 to High(LfsServerKeys) do
      if Assigned(KeyEdit(LfsServerKeys[i])) then KeyEdit(LfsServerKeys[i]).Text := Server.Keys.Values[LfsServerKeys[i]];
    rbLocal.Checked := Server.Local;
    rbRemote.Checked := not Server.Local;
    chkHost.Checked := StrToBoolDef(Server.Keys.Values['Host'], false);
    chkWatchOnly.Checked := StrToBoolDef(Server.Keys.Values['WatchOnly'], false);
    // -1 for none, or for one there is not
    cbUpdateRate.ItemIndex := GetEnumValue(TypeInfo(TLfsInSimUpdateRate), Server.Keys.Values['UpdateRate']) + 1;
  finally
    FFilling := false;
  end;
  ShowState;
end;

// What follows from the settings shown: its row, the fields that are on, what is wrong
procedure TfrmInsimEdit.ShowState;
const
  AlertNote = 'A Discord webhook, or https://ntfy.sh/<name>';
  NameNotes: array[boolean] of string = ('Each server has its own projects and data.',
    'A new name: no projects yet, and new data.');
var
  Server: TServer;
  Field: TWinControl;
begin
  Server := TServer(FServers[FShown]);
  ShowRow(FShown);
  btnRemove.Enabled := FServers.Count > 1;
  lblNameNote.Caption := NameNotes[(Server.NameInFile <> '') and (Server.Name <> Server.NameInFile)];
  edtAddress.Enabled := not Server.Local;
  edtPort.Enabled := not Server.Local;
  lblPort.Enabled := not Server.Local;
  btnTryAlert.Enabled := (Server.Keys.Values['AlertAddress'] <> '') and
    (LfsUIAlertProblem(Server.Keys.Values['AlertAddress']) = '');
  lblAlertNote.Caption := AlertNote;
  lblProblem.Caption := ProblemOf(FShown, Field);
end;

// Why the server cannot be written so, and the field to change; '' when it can
function TfrmInsimEdit.ProblemOf(Index: Integer; out Field: TWinControl): string;
var
  Server: TServer;
  Port: string;
  i: Integer;
begin
  Result := '';
  Server := TServer(FServers[Index]);
  Field := edtName;
  if Server.Name = '' then
    Result := 'The server needs a name.'
  else if not LfsServerNameFits(Server.Name) then
    Result := 'A name has none of \ / : * ? " < > | ] in it, and no dot at its end.';
  for i := 0 to FServers.Count - 1 do
    if (i <> Index) and SameText(TServer(FServers[i]).Name, Server.Name) then
      Result := 'Another server has this name.';
  if Result <> '' then exit;
  Field := edtAlertAddress;
  Result := LfsUIAlertProblem(Server.Keys.Values['AlertAddress']);
  if (Result <> '') or Server.Local then exit;
  Field := edtAddress;
  if Server.Keys.Values['Address'] = '' then Result := 'Type the address of the computer LFS runs on.';
  if Result <> '' then exit;
  Field := edtPort;
  Port := Server.Keys.Values['Port'];
  if (Port <> '') and ((StrToIntDef(Port, 0) < 1) or (StrToIntDef(Port, 0) > 65535)) then
    Result := 'The port is a number from 1 to 65535.';
end;

procedure TfrmInsimEdit.lvServersChange(Sender: TObject; Item: TListItem; Change: TItemChange);
begin
  if not FFilling and (Change = ctState) and Item.Selected and (Item.Index <> FShown) then ShowServer(Item.Index);
end;

// The first one is the one without a choice
procedure TfrmInsimEdit.MoveServer(From, Place: Integer);
var
  i: Integer;
begin
  FServers.Move(From, Place);
  FShown := Place;
  for i := Min(From, Place) to Max(From, Place) do ShowRow(i);
end;

// Below the rows: the server shown stays the one selected
procedure TfrmInsimEdit.lvServersClick(Sender: TObject);
begin
  if lvServers.Selected = nil then lvServers.Items[FShown].Selected := true;
end;

// On this computer at first, its name to be typed
procedure TfrmInsimEdit.btnAddClick(Sender: TObject);
var
  Names: TStringList;
  Server: TServer;
  i: Integer;
begin
  Names := TStringList.Create;
  try
    for i := 0 to FServers.Count - 1 do Names.Add(TServer(FServers[i]).Name);
    Server := TServer.Create(LfsUniqueName('New server', Names, ' '), '');
  finally
    Names.Free;
  end;
  Server.Local := true;
  ShowServer(FServers.Add(Server));
  edtName.SetFocus;
  edtName.SelectAll;
end;

// Gone from the file at OK
procedure TfrmInsimEdit.btnRemoveClick(Sender: TObject);
var
  Server: TServer;
begin
  Server := TServer(FServers[FShown]);
  if Server.NameInFile <> '' then FRemoved.Add(Server.NameInFile);
  if Server = FInUse then FInUse := nil;
  FServers.Delete(FShown);
  FFilling := true;
  try
    lvServers.Items.Delete(FShown);
  finally
    FFilling := false;
  end;
  ShowServer(Min(FShown, FServers.Count - 1));
  lvServers.SetFocus;
end;

procedure TfrmInsimEdit.edtNameChange(Sender: TObject);
begin
  if FFilling then exit;
  TServer(FServers[FShown]).Name := Trim(edtName.Text);
  ShowState;
end;

// The two places LFS can be at
procedure TfrmInsimEdit.PlaceClick(Sender: TObject);
begin
  if FFilling then exit;
  TServer(FServers[FShown]).Local := rbLocal.Checked;
  ShowState;
  if rbRemote.Checked and (edtAddress.Text = '') then edtAddress.SetFocus;
end;

// '' leaves the key out
procedure TfrmInsimEdit.SetKey(const Key, Value: string);
begin
  if FFilling then exit;
  TServer(FServers[FShown]).Keys.Values[Key] := Value;
  ShowState;
end;

procedure TfrmInsimEdit.EditChange(Sender: TObject);
begin
  SetKey(Copy((Sender as TEdit).Name, 4, MaxInt), Trim(TEdit(Sender).Text));
end;

// A box has the name of its key behind chk
procedure TfrmInsimEdit.chkKeyClick(Sender: TObject);
begin
  SetKey(Copy((Sender as TCheckBox).Name, 4, MaxInt), BoolToStr(TCheckBox(Sender).Checked, true));
end;

procedure TfrmInsimEdit.cbUpdateRateChange(Sender: TObject);
begin
  if cbUpdateRate.ItemIndex <= 0 then
    SetKey('UpdateRate', '')
  else
    SetKey('UpdateRate', GetEnumName(TypeInfo(TLfsInSimUpdateRate), cbUpdateRate.ItemIndex - 1));
end;

procedure TfrmInsimEdit.chkShowPasswordClick(Sender: TObject);
const
  Chars: array[boolean] of Char = ('*', #0);
begin
  edtAdminPassword.PasswordChar := Chars[chkShowPassword.Checked];
end;

// LFS.exe chosen, so that it is LFS's folder
procedure TfrmInsimEdit.btnLfsFolderClick(Sender: TObject);
begin
  LfsDialogFolder(OpenDialog1, edtLfsFolder.Text);
  if LfsExecute(OpenDialog1) then edtLfsFolder.Text := ExtractFileDir(OpenDialog1.FileName);
end;

// One that is typed and not saved yet too
procedure TfrmInsimEdit.btnTryAlertClick(Sender: TObject);
begin
  if FAlerts = nil then
    begin
      FAlerts := TLfsUIAlerts.Create;
      FAlerts.OnAnswer := AlertAnswered;
    end;
  FAlerts.Address := Trim(edtAlertAddress.Text);
  FAlerts.From := Format('LfsUI Runner, %s:', [edtName.Text]);
  FAlerts.Forget;
  FAlerts.Tell('A try: errors of this server come here');
  btnTryAlert.Enabled := false;
  lblAlertNote.Caption := 'Sending ...';
  FAlerts.Flush;
end;

procedure TfrmInsimEdit.AlertAnswered(Sender: TObject);
begin
  btnTryAlert.Enabled := true;
  lblAlertNote.Caption := iif(FAlerts.Problem = '', 'Sent: look whether it has arrived', 'Not sent: ' + FAlerts.Problem);
  // Not tried again by itself
  FAlerts.Address := '';
end;

// A server with something wrong is shown, first of all the one that is: of two with one name it is the one just named.
// The window stays when the file cannot be written
procedure TfrmInsimEdit.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  Field: TWinControl;
  First, n, i: Integer;
begin
  if ModalResult = mrCancel then exit;
  First := FShown;
  for n := 0 to FServers.Count - 1 do
    begin
      i := (First + n) mod FServers.Count;
      if ProblemOf(i, Field) = '' then continue;
      CanClose := false;
      ShowServer(i);
      Field.SetFocus;
      MessageBeep(MB_ICONWARNING);
      exit;
    end;
  try
    WriteServers;
  except
    on E: Exception do
      begin
        CanClose := false;
        Ask(Format('%s cannot be written: %s', [FGame.ConfigFileName, E.Message]), mtError, [mbOK]);
      end;
  end;
end;

// The servers first, then the keys that changed; what is written is no change any more, should the rest fail and be tried
// again. Notepad needs a file, without one a server is written
procedure TfrmInsimEdit.WriteServers;
var
  Old, New: TStringList;
  Server: TServer;
  i, k: Integer;
begin
  Old := TStringList.Create;
  New := TStringList.Create;
  try
    for i := 0 to FServers.Count - 1 do
      begin
        Old.Add(TServer(FServers[i]).NameInFile);
        New.Add(TServer(FServers[i]).Name);
      end;
    for i := 0 to FRemoved.Count - 1 do
      begin
        Old.Add(FRemoved[i]);
        New.Add('');
      end;
    FGame.ChangeServers(Old, New);
    FRemoved.Clear;
    for i := 0 to FServers.Count - 1 do
      TServer(FServers[i]).NameInFile := TServer(FServers[i]).Name;
  finally
    New.Free;
    Old.Free;
  end;
  for i := 0 to FServers.Count - 1 do
    begin
      Server := TServer(FServers[i]);
      if Server.Local and (Server.InFile.Values['Address'] + Server.Keys.Values['Address'] <> '') then
        begin
          Server.Keys.Values['Address'] := '';
          Server.Keys.Values['Port'] := '';
        end;
      FGame.Server := Server.Name;
      for k := 0 to High(LfsServerKeys) do
        if Server.Keys.Values[LfsServerKeys[k]] <> Server.InFile.Values[LfsServerKeys[k]] then
          begin
            FGame.WriteConfigKey(LfsServerKeys[k], Server.Keys.Values[LfsServerKeys[k]]);
            Server.InFile.Values[LfsServerKeys[k]] := Server.Keys.Values[LfsServerKeys[k]];
          end;
    end;
  if not FileExists(FGame.ConfigFileName) then FGame.WriteConfigKey('Host', BoolToStr(FGame.Host, true));
end;


{ TServerMenu }

constructor TServerMenu.Create(Button: TToolButton; EditAction: TAction; Game: TLfsGame; OnChoose: TChooseServer);
begin
  inherited Create(Button);
  FButton := Button;
  FGame := Game;
  FOnChoose := OnChoose;
  FLine := Button.DropdownMenu.Items[0];
  FHint := (Button.Action as TAction).Hint;
  Button.Action.OnExecute := Open;
  Button.DropdownMenu.OnPopup := Popup;
  EditAction.OnExecute := Edit;
  ShowServer;
end;

procedure TServerMenu.ShowServer;
begin
  with FButton.Action as TAction do
    begin
      Caption := MenuText(FGame.Server);
      Hint := Format('%s (now %s)', [FHint, FGame.Server]);
    end;
end;

procedure TServerMenu.Open(Sender: TObject);
begin
  FButton.CheckMenuDropdown;
end;

// Each item's name its Hint: the file may be another one by the time it is clicked
procedure TServerMenu.Popup(Sender: TObject);
var
  Names: TStringList;
  i: Integer;
begin
  Names := TStringList.Create;
  try
    FGame.GetServers(Names);
    FillMenu(FButton.DropdownMenu.Items, FLine, Names, ItemClick, false);
    for i := 0 to Names.Count - 1 do
      with FButton.DropdownMenu.Items[i] do
        begin
          Hint := Names[i];
          RadioItem := true;
          Checked := SameText(Names[i], FGame.Server);
        end;
  finally
    Names.Free;
  end;
end;

procedure TServerMenu.ItemClick(Sender: TObject);
begin
  if not (Sender as TMenuItem).Checked then Choose(TMenuItem(Sender).Hint);
end;

procedure TServerMenu.Choose(const Name: string);
begin
  try
    FOnChoose(Name);
  except
    on E: Exception do Ask(E.Message, mtError, [mbOK]);
  end;
  ShowServer;
end;

// The server in use keeps being it under a new name; the first one follows when it was taken out. What was changed for it
// holds at once
procedure TServerMenu.Edit(Sender: TObject);
var
  InUse: string;
begin
  if not EditServers(FGame, InUse) then exit;
  if InUse = FGame.Server then FGame.ReadConfigFile else Choose(InUse);
end;

end.
