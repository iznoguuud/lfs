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

unit LfsUIStudio_frmOptions;

// Tools > Options: the script editor's font, when its completion list opens and its right margin (Format's width),
// Format's options (Prettier's: the indent, also the editor's, quotes, semicolons, commas, braces, arrows, keys), whether
// the project is checked while it is edited, what the script editor shows and does by itself (its Features), the script
// debugger (whether an error pauses the script), the AI assistant (one of those installed or a command line, whether it
// works without asking) and the start (how many recent projects are kept, the start page's look, the last project opened).
// OK applies them. The theme is chosen in Tools > Theme. The servers have a window of their own
// (LfsUIStudio_frmInsimEdit), the recordings are an option of LfsUI Runner (LfsUIRunner_frmOptions).

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF} Dialogs,
  StdCtrls, ComCtrls, LfsJsFormat, LfsUIScriptEdit;

type
  TfrmOptions = class(TForm)
    pgcOptions: TPageControl;
    tsGeneral: TTabSheet;
    lblRecent: TLabel;
    lblStartPage: TLabel;
    edtRecent: TEdit;
    udRecent: TUpDown;
    cbStartPage: TComboBox;
    chkOpenLast: TCheckBox;
    chkUpdates: TCheckBox;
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
    chkProblemTexts: TCheckBox;
    chkAutoClose: TCheckBox;
    chkStickyLines: TCheckBox;
    chkMinimap: TCheckBox;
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
    chkLineValues: TCheckBox;
    tsAssistant: TTabSheet;
    lblAssistant: TLabel;
    lblAssistantCommand: TLabel;
    lblAssistantHelp: TLabel;
    cbAssistant: TComboBox;
    chkAssistantAuto: TCheckBox;
    mmAssistantCommand: TMemo;
    btnOK: TButton;
    btnCancel: TButton;
    FontDialog1: TFontDialog;
    procedure btnFontClick(Sender: TObject);
    procedure btnFormatDefaultsClick(Sender: TObject);
    procedure cbAssistantClick(Sender: TObject);
  private
    FOwnCommand: string; // the command line of OwnAssistant, while another one's is shown
    function FeatureBox(Feature: TLfsUIEditFeature): TCheckBox;
    function OwnAssistantShown: boolean;
    procedure KeepOwnCommand;
    procedure ShowFont;
    procedure ShowFormat(const Options: TLfsJsFormatOptions);
    function GetFormat: TLfsJsFormatOptions;
    procedure Load;
    procedure Apply;
  end;

// The options edited: true after OK, the options applied
function EditOptions: boolean;

implementation

uses
  StrUtils, Math, LfsUI_Common, LfsUIStudio_Assistant, LfsUIStudio_StartPage, LfsUIStudio_frmMain;

{$R *.dfm}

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

// The check box of a feature of the script editor
function TfrmOptions.FeatureBox(Feature: TLfsUIEditFeature): TCheckBox;
begin
  case Feature of
    efAutoClose: Result := chkAutoClose;
    efProblemTexts: Result := chkProblemTexts;
    efLineValues: Result := chkLineValues;
    efStickyLines: Result := chkStickyLines;
  else
    Result := chkMinimap;
  end;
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

// The assistant's command line, by the box for its mode too, which is off for one without a choice of modes; the user's
// own can be edited, and starts as the one shown before
procedure TfrmOptions.cbAssistantClick(Sender: TObject);
const
  Colors: array[boolean] of TColor = (clWindow, clBtnFace); // by ReadOnly
begin
  KeepOwnCommand;
  if not OwnAssistantShown then
    mmAssistantCommand.Text := AssistantCommand(cbAssistant.Text, chkAssistantAuto.Checked)
  else if FOwnCommand <> '' then
    mmAssistantCommand.Text := FOwnCommand;
  mmAssistantCommand.ReadOnly := not OwnAssistantShown;
  mmAssistantCommand.Color := Colors[mmAssistantCommand.ReadOnly];
  chkAssistantAuto.Enabled := HasAutoMode(cbAssistant.Text);
end;

// The studio's options on the pages
procedure TfrmOptions.Load;
var
  Feature: TLfsUIEditFeature;
begin
  FontDialog1.Font := frmMain.edCode.Font;
  ShowFont;
  udCompletion.Position := frmMain.edCode.CompletionChars;
  udRightMargin.Position := frmMain.edCode.RightMargin;
  for Feature := Low(Feature) to High(Feature) do
    FeatureBox(Feature).Checked := Feature in frmMain.edCode.Features;
  ShowFormat(frmMain.FormatOptions);
  chkAutoCheck.Checked := frmMain.AutoCheck;
  chkNavigatorByName.Checked := frmMain.cbNavigator.SortByName;
  chkPauseOnErrors.Checked := frmMain.PauseOnErrors;
  chkOpenLast.Checked := frmMain.OpenLastProject;
  chkUpdates.Checked := frmMain.Updater.Daily;
  udRecent.Position := frmMain.Recent.Max;
  cbStartPage.ItemIndex := Ord(frmMain.StartPage.Look);
  // Those installed; the first one when none was chosen, or the one chosen is gone
  FOwnCommand := frmMain.OwnAssistantCommand;
  chkAssistantAuto.Checked := frmMain.AssistantAuto;
  FindAssistants(cbAssistant.Items);
  cbAssistant.Items.Add(OwnAssistant);
  cbAssistant.ItemIndex := Max(0, cbAssistant.Items.IndexOf(frmMain.Assistant));
  cbAssistantClick(nil);
end;

procedure TfrmOptions.Apply;
var
  Feature: TLfsUIEditFeature;
  Features: TLfsUIEditFeatures;
begin
  frmMain.edCode.Font := FontDialog1.Font;
  frmMain.edCode.CompletionChars := udCompletion.Position;
  frmMain.edCode.RightMargin := udRightMargin.Position;
  Features := [];
  for Feature := Low(Feature) to High(Feature) do
    if FeatureBox(Feature).Checked then Include(Features, Feature);
  frmMain.edCode.Features := Features;
  frmMain.FormatOptions := GetFormat;
  frmMain.AutoCheck := chkAutoCheck.Checked;
  frmMain.cbNavigator.SortByName := chkNavigatorByName.Checked;
  frmMain.PauseOnErrors := chkPauseOnErrors.Checked;
  frmMain.OpenLastProject := chkOpenLast.Checked;
  frmMain.Updater.Daily := chkUpdates.Checked;
  frmMain.Recent.Max := udRecent.Position;
  frmMain.StartPage.Look := TStartPageLook(cbStartPage.ItemIndex);
  KeepOwnCommand;
  frmMain.OwnAssistantCommand := FOwnCommand;
  frmMain.AssistantAuto := chkAssistantAuto.Checked;
  // No command line is no choice: one installed later is taken
  if OwnAssistantShown and (FOwnCommand = '') then
    frmMain.Assistant := ''
  else
    frmMain.Assistant := cbAssistant.Text;
end;

end.
