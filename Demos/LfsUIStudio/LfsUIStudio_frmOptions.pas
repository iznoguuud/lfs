unit LfsUIStudio_frmOptions;

// Tools > Options: the server to connect to and the settings of each, which the InSim's ConfigFile (insim.ini, read by
// LfsUI Runner too) keeps, with servers added, renamed and taken out, the script editor's font, when its completion
// list opens and its right margin (Format's width), Format's options (Prettier's: the indent, also the editor's, quotes,
// semicolons, commas, braces, arrows, keys), whether the project is checked while it is edited, the script debugger
// (whether an error pauses the script), the AI assistant (one of those installed or a command line), and the start (the
// last project opened, how many recent projects are kept, the start page's look). OK applies them: the servers and the
// keys that changed are written to that file then.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF} Dialogs,
  StdCtrls, ComCtrls, Contnrs, LfsInSim, LfsJsFormat, ExtCtrls;

type
  TfrmOptions = class(TForm)
    pgcOptions: TPageControl;
    tsConnection: TTabSheet;
    lblServer: TLabel;
    lblAddress: TLabel;
    lblNoAddress: TLabel;
    lblAdminPassword: TLabel;
    lblIName: TLabel;
    lblUpdateRate: TLabel;
    lblConfigFile: TLabel;
    cbServer: TComboBox;
    btnAddServer: TButton;
    btnRemoveServer: TButton;
    chkHost: TCheckBox;
    edtAddress: TEdit;
    edtPort: TEdit;
    edtAdminPassword: TEdit;
    edtIName: TEdit;
    cbUpdateRate: TComboBox;
    tsEditor: TTabSheet;
    lblFontCaption: TLabel;
    lblFont: TLabel;
    lblCompletion: TLabel;
    lblCompletionUnit: TLabel;
    btnFont: TButton;
    edtCompletion: TEdit;
    udCompletion: TUpDown;
    lblRightMargin: TLabel;
    lblRightMarginUnit: TLabel;
    edtRightMargin: TEdit;
    udRightMargin: TUpDown;
    chkAutoCheck: TCheckBox;
    chkNavigatorByName: TCheckBox;
    tsFormatter: TTabSheet;
    lblTabWidth: TLabel;
    lblTabWidthUnit: TLabel;
    edtTabWidth: TEdit;
    udTabWidth: TUpDown;
    chkUseTabs: TCheckBox;
    lblQuotes: TLabel;
    cbQuotes: TComboBox;
    chkSemi: TCheckBox;
    lblTrailingComma: TLabel;
    cbTrailingComma: TComboBox;
    chkBracketSpacing: TCheckBox;
    lblArrowParens: TLabel;
    cbArrowParens: TComboBox;
    lblQuoteProps: TLabel;
    cbQuoteProps: TComboBox;
    btnFormatDefaults: TButton;
    tsDebugger: TTabSheet;
    chkPauseOnErrors: TCheckBox;
    tsAssistant: TTabSheet;
    lblAssistant: TLabel;
    lblAssistantCommand: TLabel;
    lblAssistantHelp: TLabel;
    cbAssistant: TComboBox;
    mmAssistantCommand: TMemo;
    tsGeneral: TTabSheet;
    lblRecent: TLabel;
    chkOpenLast: TCheckBox;
    edtRecent: TEdit;
    udRecent: TUpDown;
    lblStartPage: TLabel;
    cbStartPage: TComboBox;
    chkUpdates: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    FontDialog1: TFontDialog;
    Bevel1: TBevel;
    procedure btnFontClick(Sender: TObject);
    procedure btnFormatDefaultsClick(Sender: TObject);
    procedure btnAddServerClick(Sender: TObject);
    procedure btnRemoveServerClick(Sender: TObject);
    procedure cbAssistantClick(Sender: TObject);
    procedure cbServerChange(Sender: TObject);
    procedure cbServerClick(Sender: TObject);
    procedure cbServerDropDown(Sender: TObject);
    procedure edtAddressChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  private
    FInSim: TLfsInSim; // reads and writes the file: the studio's own goes on meanwhile
    FServers: TObjectList; // of TServerKeys, in the order of cbServer (its list: the names as of ShowServer)
    FRemoved: TStringList; // the names in the file of those taken out
    FShown: Integer; // the one on the page, -1 for none
    FOwnCommand: string; // the command line of OwnAssistant, while another one's is shown
    function OwnAssistantShown: boolean;
    procedure KeepOwnCommand;
    procedure ShowFont;
    procedure ShowFormat(const Options: TLfsJsFormatOptions);
    function GetFormat: TLfsJsFormatOptions;
    procedure AddServer(const Name, NameInFile: string);
    procedure LoadConnection;
    procedure KeepServer;
    procedure ShowServer(Index: Integer);
    procedure ListTypedName(Index: Integer);
    procedure ApplyConnection;
    procedure Load;
    procedure Apply;
  public
    destructor Destroy; override;
  end;

// The options edited: true after OK, the options applied
function EditOptions: boolean;

implementation

uses
  StrUtils, Math, TypInfo, LfsTypes, LfsUIStudio_Common, LfsUIStudio_Assistant,
  LfsUIStudio_StartPage, LfsUIStudio_frmMain;

{$R *.dfm}

type
  // A server: its name now and in the file, '' there for a new one, and its LfsServerKeys that are on the page, a line
  // KEY=value each, none for one that is not given
  TServerKeys = class
    Name, NameInFile: string;
    InFile, OnPage: TStringList;
    constructor Create;
    destructor Destroy; override;
  end;

constructor TServerKeys.Create;
begin
  inherited;
  InFile := TStringList.Create;
  OnPage := TStringList.Create;
end;

destructor TServerKeys.Destroy;
begin
  OnPage.Free;
  InFile.Free;
  inherited;
end;

function EditOptions: boolean;
var
  Form: TfrmOptions;
begin
  Form := TfrmOptions.Create(Application);
  try
    Form.Load;
    Result := Form.ShowModal = mrOk;
    if Result then Form.Apply;
  finally
    Form.Free;
  end;
end;

destructor TfrmOptions.Destroy;
begin
  FRemoved.Free;
  FServers.Free;
  inherited;
end;

// 'Courier New, 12 pt'
procedure TfrmOptions.ShowFont;
begin
  lblFont.Caption := Format('%s, %d pt', [FontDialog1.Font.Name, FontDialog1.Font.Size]);
end;

procedure TfrmOptions.btnFontClick(Sender: TObject);
begin
  if FontDialog1.Execute then ShowFont;
end;

// Format's options on their page; a value the combo boxes do not have (the settings file edited) shows the first
procedure TfrmOptions.ShowFormat(const Options: TLfsJsFormatOptions);
begin
  udTabWidth.Position := Options.TabWidth;
  chkUseTabs.Checked := Options.UseTabs;
  cbQuotes.ItemIndex := Ord(Options.SingleQuote);
  chkSemi.Checked := Options.Semi;
  cbTrailingComma.ItemIndex := Max(0, AnsiIndexStr(Options.TrailingComma, LfsJsTrailingCommas));
  chkBracketSpacing.Checked := Options.BracketSpacing;
  cbArrowParens.ItemIndex := Max(0, AnsiIndexStr(Options.ArrowParens, LfsJsArrowParens));
  cbQuoteProps.ItemIndex := Max(0, AnsiIndexStr(Options.QuoteProps, LfsJsQuoteProps));
end;

// Format's options as the page shows them (PrintWidth as it was: the right margin is the width)
function TfrmOptions.GetFormat: TLfsJsFormatOptions;
begin
  Result := frmMain.FormatOptions;
  Result.TabWidth := udTabWidth.Position;
  Result.UseTabs := chkUseTabs.Checked;
  Result.SingleQuote := cbQuotes.ItemIndex = 1;
  Result.Semi := chkSemi.Checked;
  Result.TrailingComma := LfsJsTrailingCommas[cbTrailingComma.ItemIndex];
  Result.BracketSpacing := chkBracketSpacing.Checked;
  Result.ArrowParens := LfsJsArrowParens[cbArrowParens.ItemIndex];
  Result.QuoteProps := LfsJsQuoteProps[cbQuoteProps.ItemIndex];
end;

procedure TfrmOptions.btnFormatDefaultsClick(Sender: TObject);
begin
  ShowFormat(LfsJsFormatDefaults);
end;

function TfrmOptions.OwnAssistantShown: boolean;
begin
  Result := cbAssistant.Text = OwnAssistant;
end;

// The user's own command line taken from the box: one line, whatever was pasted
procedure TfrmOptions.KeepOwnCommand;
begin
  if not mmAssistantCommand.ReadOnly then
    FOwnCommand := Trim(StringReplace(mmAssistantCommand.Text, #13#10, ' ', [rfReplaceAll]));
end;

// The assistant's command line; the user's own can be edited, and starts as the one shown before
procedure TfrmOptions.cbAssistantClick(Sender: TObject);
const
  Colors: array[boolean] of TColor = (clWindow, clBtnFace); // by ReadOnly
begin
  KeepOwnCommand;
  if not OwnAssistantShown then
    mmAssistantCommand.Text := AssistantCommand(cbAssistant.Text)
  else if FOwnCommand <> '' then
    mmAssistantCommand.Text := FOwnCommand;
  mmAssistantCommand.ReadOnly := not OwnAssistantShown;
  mmAssistantCommand.Color := Colors[mmAssistantCommand.ReadOnly];
end;

// A port only with an address: without one it is that of the LFS running here
procedure TfrmOptions.edtAddressChange(Sender: TObject);
begin
  edtPort.Enabled := Trim(edtAddress.Text) <> '';
  //lblPort.Enabled := edtPort.Enabled;
end;

// What the page shows kept for its server
procedure TfrmOptions.KeepServer;
begin
  if FShown < 0 then exit;
  with TServerKeys(FServers[FShown]).OnPage do
    begin
      Clear;
      Values['Address'] := Trim(edtAddress.Text);
      if edtPort.Enabled then Values['Port'] := Trim(edtPort.Text);
      Values['AdminPassword'] := edtAdminPassword.Text;
      if chkHost.Checked then Values['Host'] := BoolToStr(true, true);
      Values['IName'] := Trim(edtIName.Text);
      Values['UpdateRate'] := GetEnumName(TypeInfo(TLfsInSimUpdateRate), cbUpdateRate.ItemIndex);
    end;
end;

// Another server on the page; what was changed for the one before stays, until OK
procedure TfrmOptions.cbServerClick(Sender: TObject);
begin
  ListTypedName(cbServer.ItemIndex);
  KeepServer;
  FShown := cbServer.ItemIndex;
  btnRemoveServer.Enabled := cbServer.Enabled and (FServers.Count > 1);
  with TServerKeys(FServers[FShown]).OnPage do
    begin
      edtAddress.Text := Values['Address'];
      edtPort.Text := Values['Port'];
      if edtPort.Text = '' then edtPort.Text := IntToStr(LFS_INSIM_PORT);
      edtAdminPassword.Text := Values['AdminPassword'];
      chkHost.Checked := Values['Host'] <> '';
      edtIName.Text := Values['IName'];
      cbUpdateRate.ItemIndex := GetEnumValue(TypeInfo(TLfsInSimUpdateRate), Values['UpdateRate']);
    end;
  edtAddressChange(nil);
end;

// The list with the names as they are now, and one of the servers on the page
procedure TfrmOptions.ShowServer(Index: Integer);
var
  i: Integer;
begin
  KeepServer;
  FShown := -1;
  cbServer.Items.Clear;
  for i := 0 to FServers.Count - 1 do cbServer.Items.Add(TServerKeys(FServers[i]).Name);
  cbServer.ItemIndex := Index;
  cbServerClick(nil);
end;

// What is typed is the name of the server on the page
procedure TfrmOptions.cbServerChange(Sender: TObject);
begin
  if FShown >= 0 then TServerKeys(FServers[FShown]).Name := Trim(cbServer.Text);
end;

// A name typed since put into the list, too; Index is then on the page
procedure TfrmOptions.ListTypedName(Index: Integer);
begin
  if (FShown >= 0) and (cbServer.Items[FShown] <> TServerKeys(FServers[FShown]).Name) then ShowServer(Index);
end;

procedure TfrmOptions.cbServerDropDown(Sender: TObject);
begin
  ListTypedName(FShown);
end;

// One with the program's own settings, its name to be typed
procedure TfrmOptions.btnAddServerClick(Sender: TObject);
begin
  ShowServer(FShown);
  FInSim.UseOwnSettings;
  AddServer(LfsUniqueName('New server', cbServer.Items, ' '), '');
  ShowServer(FServers.Count - 1);
  cbServer.SetFocus;
  cbServer.SelectAll;
end;

procedure TfrmOptions.btnRemoveServerClick(Sender: TObject);
var
  Next: Integer;
begin
  FRemoved.Add(TServerKeys(FServers[FShown]).NameInFile);
  FServers.Delete(FShown);
  Next := Min(FShown, FServers.Count - 1);
  FShown := -1;
  ShowServer(Next);
  if not btnRemoveServer.Enabled then cbServer.SetFocus;
end;

// A server with the settings FInSim has now
procedure TfrmOptions.AddServer(const Name, NameInFile: string);
var
  Keys: TServerKeys;
begin
  Keys := TServerKeys.Create;
  FServers.Add(Keys);
  Keys.Name := Name;
  Keys.NameInFile := NameInFile;
  if not FInSim.FromLfs then
    begin
      Keys.InFile.Values['Address'] := FInSim.Address;
      Keys.InFile.Values['Port'] := IntToStr(FInSim.Port);
    end;
  Keys.InFile.Values['AdminPassword'] := string(FInSim.AdminPassword);
  if FInSim.Host then Keys.InFile.Values['Host'] := BoolToStr(true, true);
  Keys.InFile.Values['IName'] := FInSim.IName;
  Keys.InFile.Values['UpdateRate'] := GetEnumName(TypeInfo(TLfsInSimUpdateRate), Ord(FInSim.UpdateRate));
  Keys.OnPage.Assign(Keys.InFile);
end;

// The servers of the file and what it has for each, as the InSim reads them
procedure TfrmOptions.LoadConnection;
var
  i: Integer;
begin
  FServers := TObjectList.Create;
  FRemoved := TStringList.Create;
  FShown := -1;
  FInSim := TLfsInSim.Create(Self);
  FInSim.Assign(frmMain.LfsInSim1);
  FInSim.GetServers(cbServer.Items);
  for i := 0 to cbServer.Items.Count - 1 do
    begin
      FInSim.Server := cbServer.Items[i];
      FInSim.ReadConfigFile;
      AddServer(cbServer.Items[i], cbServer.Items[i]);
    end;
  // Neither another server nor another name while it is connected to one
  cbServer.Enabled := not frmMain.LfsInSim1.Active;
  btnAddServer.Enabled := cbServer.Enabled;
  ShowServer(Max(0, cbServer.Items.IndexOf(frmMain.LfsInSim1.Server)));
  lblConfigFile.Caption := Format('Kept in %s, which LfsUI Runner can read too. Each section [Server <name>] there is a server ' +
    'with its settings.', [FInSim.ConfigFileName]);
end;

// What changed written to the file, and the server chosen
procedure TfrmOptions.ApplyConnection;
var
  Old, New: TStringList;
  i, k: Integer;
begin
  KeepServer;
  Old := TStringList.Create;
  New := TStringList.Create;
  try
    for i := 0 to FServers.Count - 1 do
      begin
        Old.Add(TServerKeys(FServers[i]).NameInFile);
        New.Add(TServerKeys(FServers[i]).Name);
      end;
    for i := 0 to FRemoved.Count - 1 do
      begin
        Old.Add(FRemoved[i]);
        New.Add('');
      end;
    FInSim.ChangeServers(Old, New);
  finally
    New.Free;
    Old.Free;
  end;
  for i := 0 to FServers.Count - 1 do
    with TServerKeys(FServers[i]) do
      begin
        FInSim.Server := Name;
        for k := 0 to High(LfsServerKeys) do
          if OnPage.Values[LfsServerKeys[k]] <> InFile.Values[LfsServerKeys[k]] then
            FInSim.WriteConfigKey(LfsServerKeys[k], OnPage.Values[LfsServerKeys[k]]);
      end;
  if not frmMain.LfsInSim1.Active then frmMain.LfsInSim1.Server := TServerKeys(FServers[FShown]).Name;
end;

// The studio's options on the pages
procedure TfrmOptions.Load;
var
  Rate: TLfsInSimUpdateRate;
begin
  // 'Normal (every 30 ms)'
  for Rate := Low(Rate) to High(Rate) do
    cbUpdateRate.Items.Add(Format('%s (every %d ms)', [Copy(GetEnumName(TypeInfo(TLfsInSimUpdateRate), Ord(Rate)), 3,
      MaxInt), LfsInSimUpdateRateMs[Rate]]));
  FontDialog1.Font := frmMain.edCode.Font;
  ShowFont;
  udCompletion.Position := frmMain.edCode.CompletionChars;
  udRightMargin.Position := frmMain.edCode.RightMargin;
  ShowFormat(frmMain.FormatOptions);
  chkAutoCheck.Checked := frmMain.AutoCheck;
  chkNavigatorByName.Checked := frmMain.cbNavigator.SortByName;
  chkPauseOnErrors.Checked := frmMain.PauseOnErrors;
  chkOpenLast.Checked := frmMain.OpenLastProject;
  chkUpdates.Checked := frmMain.Updater.Daily;
  udRecent.Position := frmMain.RecentCount;
  cbStartPage.ItemIndex := Ord(frmMain.StartPage.Look);
  // Those installed; the first one when none was chosen, or the one chosen is gone
  FOwnCommand := frmMain.OwnAssistantCommand;
  FindAssistants(cbAssistant.Items);
  cbAssistant.Items.Add(OwnAssistant);
  cbAssistant.ItemIndex := Max(0, cbAssistant.Items.IndexOf(frmMain.Assistant));
  cbAssistantClick(nil);
  LoadConnection;
end;

// OK: a name of its own for every server, and a port LFS can have for one that is elsewhere; the first one without is
// shown
procedure TfrmOptions.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  Keys: TServerKeys;
  Port, i: Integer;

  procedure Wrong(Control: TWinControl; const Text: string);
  begin
    CanClose := false;
    ShowServer(i);
    pgcOptions.ActivePage := tsConnection;
    if Control.CanFocus then Control.SetFocus;
    Ask(Text, mtWarning, [mbOK]);
  end;

begin
  if ModalResult <> mrOk then exit;
  ShowServer(FShown);
  for i := 0 to FServers.Count - 1 do
    begin
      Keys := TServerKeys(FServers[i]);
      Port := StrToIntDef(Keys.OnPage.Values['Port'], 0);
      if not LfsServerNameFits(Keys.Name) or (cbServer.Items.IndexOf(Keys.Name) < i) then
        Wrong(cbServer, 'A server needs a name of its own, one a folder can have (without \ / : * ? " < > | ] or a dot ' +
          'at the end).')
      else if (Keys.OnPage.Values['Address'] <> '') and ((Port < 1) or (Port > 65535)) then
        Wrong(edtPort, 'The port is a number from 1 to 65535.');
      if not CanClose then exit;
    end;
end;

// The options applied; a file that cannot be written is told, the rest applied
procedure TfrmOptions.Apply;
begin
  frmMain.edCode.Font := FontDialog1.Font;
  frmMain.edCode.CompletionChars := udCompletion.Position;
  frmMain.edCode.RightMargin := udRightMargin.Position;
  frmMain.FormatOptions := GetFormat;
  frmMain.AutoCheck := chkAutoCheck.Checked;
  frmMain.cbNavigator.SortByName := chkNavigatorByName.Checked;
  frmMain.PauseOnErrors := chkPauseOnErrors.Checked;
  frmMain.OpenLastProject := chkOpenLast.Checked;
  frmMain.Updater.Daily := chkUpdates.Checked;
  frmMain.RecentCount := udRecent.Position;
  frmMain.StartPage.Look := TStartPageLook(cbStartPage.ItemIndex);
  KeepOwnCommand;
  frmMain.OwnAssistantCommand := FOwnCommand;
  // No command line is no choice: one installed later is taken
  if OwnAssistantShown and (FOwnCommand = '') then
    frmMain.Assistant := ''
  else
    frmMain.Assistant := cbAssistant.Text;
  try
    ApplyConnection;
  except
    on E: Exception do
      Ask(Format('The LFS connection could not be written to %s: %s', [FInSim.ConfigFileName, E.Message]), mtError,
        [mbOK]);
  end;
end;

end.
