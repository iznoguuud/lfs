{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUISettings;

{$INCLUDE .\LfsDefines.inc}

// The settings of a project of LfsUI Studio: constants of its script that whoever runs it may change without opening the
// script. A comment behind the constant, at the start of a line, makes it one:
//   const TOW_PRICE = 150; // setting: Price of a tow, $ [0 to 10000]
//   const TELL_ALL = true; // setting: Tell everybody who was towed
//   const LEVEL = "normal"; // setting: How hard it is [easy, normal, hard]
//   const KEY = ""; // secret: Your key
//   const WEB_DISCORD = false; // web: discord.com
// A secret is a setting whose value the log does not show.
// The last one is an address on the web the script wants to reach: false in every project, as only who runs it allows it.
// The value is a number, a text in quotes (without a quote or a \ in it) or true or false; in brackets at the end are
// the least and the most of a number, or the values there are to choose from.
// The values chosen are in a file in the project's data folder (LfsUISettingsFile), so a newer version of the project
// keeps them: a line NAME=value for each that is not the script's own. Applied gives the script with them, on the
// same lines.

interface

uses
  SysUtils, Classes, Contnrs, LfsTypes, LfsJs, LfsWeb;

const
  LfsUIProjectExt = '.lfsproj';

type
  TLfsUISettingKind = (stNumber, stText, stSwitch);

  TLfsUISetting = class
  private
    FName, FTitle, FOwn, FValue: string;
    FRead: string; // FValue as the file had it
    FKind: TLfsUISettingKind;
    FChoices: TStringList;
    FRange: string;
    FLeast, FMost: Double; // of FRange
    FHost: string;
    FSecret: boolean;
    function Parse(const Line, AMark: string; At: Integer): string;
    function ParseHost(MayAllow: boolean): string;
    function Limited(const Limits: string): boolean;
    function ChoiceOf(const Text: string; AnyCase: boolean = false): Integer;
    procedure SetValue(const Text: string);
  public
    constructor Create;
    destructor Destroy; override;
    // What a value can be: '0 to 10', 'easy, normal, hard', 'true or false', 'a number'; '' for any text
    function Allowed: string;
    // What a value must be, and is not: '0 to 10, not "11"'; '' when it can be taken
    function Problem(const Text: string): string;
    // The value a player means who typed Text: default for the script's own, on and off, a choice in any case, a text in
    // quotes or without them
    function Typed(const Text: string): string;
    // A value as Typed takes it for that one, whatever it is
    function Quoted(const Text: string): string;
    // Text, a value of it, for the log and the players: none of a secret, of an address on the web the host alone, as the
    // rest can be one
    function Shown(const Text: string): string;
    // A secret, or an address on the web: whoever runs the project chooses it, nobody in LFS
    function Guarded: boolean;
    // Two texts are the same value of it: 300 and 300.0
    function Same(const A, B: string): boolean;
    // Another value than the script's own was chosen
    function Changed: boolean;
    // The value as JavaScript
    function Literal: string;
    property Name: string read FName;
    // What the comment says it is
    property Title: string read FTitle;
    property Kind: TLfsUISettingKind read FKind;
    // The values there are, none: any
    property Choices: TStringList read FChoices;
    // '0 to 10000', '' for any
    property Range: string read FRange;
    // The address on the web that it allows, with its port when it is not 443; '' for any other setting
    property Host: string read FHost;
    // Not for the log
    property Secret: boolean read FSecret;
    // The script's own value
    property Own: string read FOwn;
    // The value chosen, the script's own at first; an exception for one with a Problem
    property Value: string read FValue write SetValue;
  end;

  TLfsUISettings = class
  private
    FScript: string;
    FItems: TObjectList;
    FProblems: TStringList;
    FFileName: string;
    function GetItem(Index: Integer): TLfsUISetting;
  public
    // MayAllow: the script's own value of an address may be true (a test's)
    constructor Create(const Script: string; MayAllow: boolean = false);
    destructor Destroy; override;
    function Count: Integer;
    // The setting of a constant, its name in any case; nil for none
    function Find(const Name: string): TLfsUISetting;
    // The values chosen, from their file (none: the script's own), and Save into it; no file for the script's own alone.
    // Save writes what was changed since Load: the rest is as the file has it by then, as the window, another program
    // and an admin in LFS can all change it
    procedure Load(const FileName: string);
    procedure Save;
    // The script with the values chosen
    function Applied: string;
    // Those that are not the script's own, as they are Shown: 'TOW_PRICE=300, ...', '' for none
    function Chosen: string;
    // How many those are
    function ChosenCount: Integer;
    // In their order in the script
    property Items[Index: Integer]: TLfsUISetting read GetItem; default;
    // What is wrong in the script's settings (with the line) and in the file's values, which are left out
    property Problems: TStringList read FProblems;
  end;

// The folder of what a project's script saves, <project>.data beside its file, with its backslash. A server
// (TLfsGame.DataName) has one of its own in it
function LfsUIDataFolder(const ProjectFile: string; const DataName: string = ''): string;
// The file of the values chosen in a data folder
function LfsUISettingsFile(const DataFolder: string): string;
// The lines a user's choices are kept in, written to their file; '': no file
procedure LfsUISaveChoices(const FileName, Text: string);
// Script with Literal as the value of its constant Name ('const NAME = ...;' at the start of a line, up to the first
// ; that is in no text); false without one
function LfsUISetConstant(var Script: string; const Name, Literal: string): boolean;

implementation

const
  SecretMark = '// secret:';
  WebMark = '// web:';
  Marks: array[0..2] of string = ('// setting:', SecretMark, WebMark);
  ConstWord = 'const ';
  AssignSign = ' = ';

function LfsUIDataFolder(const ProjectFile, DataName: string): string;
begin
  Result := ChangeFileExt(ProjectFile, '.data') + PathDelim;
  if DataName <> '' then Result := Result + DataName + PathDelim;
end;

function LfsUISettingsFile(const DataFolder: string): string;
begin
  Result := DataFolder + 'settings.ini'; // saveData's files are .json
end;

procedure LfsUISaveChoices(const FileName, Text: string);
begin
  if Text = '' then
    begin
      if FileExists(FileName) and not DeleteFile(FileName) then RaiseLastOSError;
      exit;
    end;
  ForceDirectories(ExtractFilePath(FileName));
  LfsWriteFile(FileName, LfsWideToUtf8(LfsToWide(Text)));
end;

function LfsUISetConstant(var Script: string; const Name, Literal: string): boolean;
var
  Head: string;
  Start, Stop: Integer;
  Quote: Char;
begin
  Head := #10 + ConstWord + Name + AssignSign;
  Start := Pos(Head, #10 + Script);
  Result := Start > 0;
  if not Result then exit;
  Inc(Start, Length(Head) - 1);
  Stop := Start;
  Quote := #0;
  while (Stop <= Length(Script)) and ((Quote <> #0) or (Script[Stop] <> ';')) do
    begin
      if Quote = #0 then
        begin
          if LfsCharIn(Script[Stop], ['"', '''', '`']) then Quote := Script[Stop];
        end
      else if Script[Stop] = '\' then
        Inc(Stop)
      else if Script[Stop] = Quote then
        Quote := #0;
      Inc(Stop);
    end;
  Script := Copy(Script, 1, Start - 1) + Literal + Copy(Script, Stop, MaxInt);
end;

// With a decimal point, whatever Windows' separator; no other form of a number
function TryNumber(const Text: string; out Value: Double): boolean;
var
  i, Code: Integer;
begin
  Value := 0;
  Result := Text <> '';
  for i := 1 to Length(Text) do
    if not LfsCharIn(Text[i], ['0'..'9', '.', '-']) then Result := false;
  if not Result then exit;
  Val(Text, Value, Code);
  Result := Code = 0;
end;

{ TLfsUISetting }

constructor TLfsUISetting.Create;
begin
  inherited;
  FChoices := TStringList.Create;
end;

destructor TLfsUISetting.Destroy;
begin
  FChoices.Free;
  inherited;
end;

// The address of a WebMark, in FTitle; what is wrong with it, '' for one
function TLfsUISetting.ParseHost(MayAllow: boolean): string;
begin
  FHost := LowerCase(FTitle);
  FTitle := Format('May reach %s on the web', [FHost]);
  if (FKind <> stSwitch) or (FOwn <> 'false') and not MayAllow then
    Result := FName + ': false in the project, as whoever runs it allows an address'
  else if (FHost = '') or (LfsWebHost('https://' + FHost) <> FHost) then
    Result := FName + ': the address is a host alone, ' + WebMark + ' discord.com'
  else
    Result := '';
end;

// Line of the script, with AMark at At; what is wrong with it, '' for a setting
function TLfsUISetting.Parse(const Line, AMark: string; At: Integer): string;
var
  Head: string;
  Number: Double;
  i: Integer;
begin
  Head := TrimRight(Copy(Line, 1, At - 1));
  i := Pos(AssignSign, Head);
  Result := 'a setting is a constant at the start of a line: const NAME = value; ' + AMark + ' what it is';
  if (Copy(Head, 1, Length(ConstWord)) <> ConstWord) or (i = 0) or (Head[Length(Head)] <> ';') then exit;
  FName := Copy(Head, Length(ConstWord) + 1, i - Length(ConstWord) - 1);
  FOwn := Copy(Head, i + Length(AssignSign), Length(Head) - i - Length(AssignSign));
  Result := Format('%s: a setting is a number, a text in quotes, true or false', [FName]);
  if (FOwn = 'true') or (FOwn = 'false') then
    FKind := stSwitch
  else if TryNumber(FOwn, Number) then
    FKind := stNumber
  else
    begin
      FKind := stText;
      if (Length(FOwn) < 2) or not LfsCharIn(FOwn[1], ['"', '''']) or (FOwn[Length(FOwn)] <> FOwn[1]) then exit;
      FOwn := Copy(FOwn, 2, Length(FOwn) - 2);
      if (Pos('"', FOwn) > 0) or (Pos('''', FOwn) > 0) or (Pos('\', FOwn) > 0) then exit;
    end;
  FTitle := Trim(Copy(Line, At + Length(AMark), MaxInt));
  i := LastDelimiter('[', FTitle);
  if (i > 0) and (FTitle[Length(FTitle)] = ']') then
    begin
      Result := Format('%s: in the brackets are the least and the most, [0 to 10], or values, [a, b]', [FName]);
      if not Limited(Copy(FTitle, i + 1, Length(FTitle) - i - 1)) then exit;
      FTitle := Trim(Copy(FTitle, 1, i - 1));
    end;
  Result := Format('%s: nothing says what the setting is', [FName]);
  if FTitle = '' then exit;
  FValue := FOwn;
  FRead := FOwn;
  Result := Problem(FOwn);
  if Result <> '' then Result := FName + ': ' + Result;
end;

// Limits: what the brackets hold; false when that is none
function TLfsUISetting.Limited(const Limits: string): boolean;
const
  ToWord = ' to ';
var
  Rest: string;
  Number: Double;
  i: Integer;
begin
  Result := false;
  if FKind = stSwitch then exit;
  i := Pos(ToWord, Limits);
  if (FKind = stNumber) and (i > 0) then
    begin
      FRange := Trim(Limits);
      Result := TryNumber(Trim(Copy(Limits, 1, i - 1)), FLeast) and
        TryNumber(Trim(Copy(Limits, i + Length(ToWord), MaxInt)), FMost) and (FLeast <= FMost);
      exit;
    end;
  Rest := Limits + ',';
  Result := true;
  while Rest <> '' do
    begin
      i := Pos(',', Rest);
      FChoices.Add(Trim(Copy(Rest, 1, i - 1)));
      Delete(Rest, 1, i);
      if (FKind = stNumber) and not TryNumber(FChoices[FChoices.Count - 1], Number) then Result := false;
    end;
end;

function TLfsUISetting.Same(const A, B: string): boolean;
var
  NumberA, NumberB: Double;
begin
  if (FKind = stNumber) and TryNumber(A, NumberA) and TryNumber(B, NumberB) then
    Result := NumberA = NumberB
  else
    Result := A = B;
end;

// The place of Text among the Choices, -1 for none of them
function TLfsUISetting.ChoiceOf(const Text: string; AnyCase: boolean): Integer;
begin
  Result := FChoices.Count - 1;
  while (Result >= 0) and not Same(FChoices[Result], Text) and not (AnyCase and SameText(FChoices[Result], Text)) do
    Dec(Result);
end;

function TLfsUISetting.Allowed: string;
var
  i: Integer;
begin
  Result := FRange;
  if FKind = stSwitch then Result := 'true or false';
  for i := 0 to FChoices.Count - 1 do
    begin
      if i > 0 then Result := Result + ', ';
      Result := Result + FChoices[i];
    end;
  if (Result = '') and (FKind = stNumber) then Result := 'a number';
end;

function TLfsUISetting.Problem(const Text: string): string;
var
  Number: Double;
  Fits: boolean;
begin
  case FKind of
    stNumber: Fits := TryNumber(Text, Number) and ((FRange = '') or (Number >= FLeast) and (Number <= FMost));
    stSwitch: Fits := (Text = 'true') or (Text = 'false');
  else
    Fits := true;
  end;
  if FChoices.Count > 0 then Fits := Fits and (ChoiceOf(Text) >= 0);
  if Fits then Result := '' else Result := Format('%s, not "%s"', [Allowed, Text]);
end;

function TLfsUISetting.Typed(const Text: string): string;
const
  Words: array[0..3, boolean] of string = (('false', 'true'), ('off', 'on'), ('no', 'yes'), ('0', '1'));
var
  Value: boolean;
  i: Integer;
begin
  Result := Trim(Text);
  i := ChoiceOf(Result, true);
  if i >= 0 then
    Result := FChoices[i]
  else if SameText(Result, 'default') then
    Result := FOwn
  else if FKind = stSwitch then
    begin
      for i := 0 to High(Words) do
        for Value := false to true do
          if SameText(Result, Words[i, Value]) then
            begin
              Result := Words[0, Value];
              exit;
            end;
    end
  else if (FKind = stText) and (Length(Result) > 1) and (Result[1] = '"') and (Result[Length(Result)] = '"') then
    Result := Copy(Result, 2, Length(Result) - 2);
end;

function TLfsUISetting.Quoted(const Text: string): string;
begin
  if (FKind = stText) and (FChoices.Count = 0) then Result := '"' + Text + '"' else Result := Text;
end;

function TLfsUISetting.Shown(const Text: string): string;
begin
  if FSecret then
    Result := '(not shown)'
  else if LfsWebHost(Text) <> '' then
    Result := 'https://' + LfsWebHost(Text) + '/...'
  else
    Result := Text;
end;

function TLfsUISetting.Guarded: boolean;
begin
  Result := FSecret or (FHost <> '');
end;

// A choice as the script has it
procedure TLfsUISetting.SetValue(const Text: string);
begin
  if Problem(Text) <> '' then raise Exception.CreateFmt('%s: %s', [FName, Problem(Text)]);
  if FChoices.Count > 0 then FValue := FChoices[ChoiceOf(Text)] else FValue := Text;
end;

function TLfsUISetting.Changed: boolean;
begin
  Result := not Same(FValue, FOwn);
end;

function TLfsUISetting.Literal: string;
var
  Quoted: TLfsUtf8;
  First: Integer;
begin
  Result := FValue;
  case FKind of
    // The digits as they were typed, but for zeros before them: 010 is an error in JavaScript
    stNumber:
      begin
        First := 1;
        if Result[1] = '-' then First := 2;
        while (First < Length(Result)) and (Result[First] = '0') and (Result[First + 1] <> '.') do
          Delete(Result, First, 1);
      end;
    stText:
      begin
        Quoted := LfsJsQuotedWide(LfsToWide(FValue));
        Result := LfsFromUtf8(PAnsiChar(Quoted), Length(Quoted));
      end;
  end;
end;

{ TLfsUISettings }

constructor TLfsUISettings.Create(const Script: string; MayAllow: boolean);
var
  Lines: TStringList;
  Setting: TLfsUISetting;
  Wrong: string;
  i, At, Which: Integer;
begin
  inherited Create;
  FScript := Script;
  FItems := TObjectList.Create;
  FProblems := TStringList.Create;
  Lines := TStringList.Create;
  try
    Lines.Text := Script;
    for i := 0 to Lines.Count - 1 do
      begin
        if Pos('// ', Lines[i]) = 0 then continue;
        Which := -1;
        repeat
          Inc(Which);
          At := Pos(Marks[Which], Lines[i]);
        until (At > 0) or (Which = High(Marks));
        if At = 0 then continue;
        Setting := TLfsUISetting.Create;
        Wrong := Setting.Parse(Lines[i], Marks[Which], At);
        Setting.FSecret := Marks[Which] = SecretMark;
        if (Wrong = '') and (Marks[Which] = WebMark) then Wrong := Setting.ParseHost(MayAllow);
        if Wrong = '' then
          FItems.Add(Setting)
        else
          begin
            FProblems.Add(Format('%s (line %d)', [Wrong, i + 1]));
            Setting.Free;
          end;
      end;
  finally
    Lines.Free;
  end;
end;

destructor TLfsUISettings.Destroy;
begin
  FProblems.Free;
  FItems.Free;
  inherited;
end;

function TLfsUISettings.Count: Integer;
begin
  Result := FItems.Count;
end;

function TLfsUISettings.GetItem(Index: Integer): TLfsUISetting;
begin
  Result := TLfsUISetting(FItems[Index]);
end;

function TLfsUISettings.Find(const Name: string): TLfsUISetting;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to Count - 1 do
    if (Items[i].Name = Name) or (Result = nil) and SameText(Items[i].Name, Name) then Result := Items[i];
end;

procedure TLfsUISettings.Load(const FileName: string);
var
  Lines: TStringList;
  Setting: TLfsUISetting;
  Wrong: string;
  i: Integer;
begin
  FFileName := FileName;
  Lines := TStringList.Create;
  try
    Lines.Text := LfsFromWide(LfsFileText(FileName));
    for i := 0 to Lines.Count - 1 do
      begin
        // Another line is a comment, or of a setting the project no longer has
        Setting := Find(Trim(Lines.Names[i]));
        if Setting = nil then continue;
        Wrong := Setting.Problem(Trim(Lines.ValueFromIndex[i]));
        if Wrong = '' then
          begin
            Setting.Value := Trim(Lines.ValueFromIndex[i]);
            Setting.FRead := Setting.Value;
          end
        else
          FProblems.Add(Format('%s: %s (%s). The project''s own value is taken',
            [Setting.Name, Wrong, ExtractFileName(FileName)]));
      end;
  finally
    Lines.Free;
  end;
end;

procedure TLfsUISettings.Save;
var
  Now: TLfsUISettings;
  Text: string;
  i: Integer;
begin
  // The same script has the same settings in the same order
  Now := TLfsUISettings.Create(FScript);
  try
    Now.Load(FFileName);
    for i := 0 to Now.Count - 1 do
      if Items[i].FValue = Items[i].FRead then Items[i].FValue := Now[i].FValue;
  finally
    Now.Free;
  end;
  Text := '';
  for i := 0 to Count - 1 do
    begin
      with Items[i] do
        if Changed then Text := Text + Format('; %s (%s in the project)'#13#10'%s=%s'#13#10, [FTitle, FOwn, FName, FValue]);
      Items[i].FRead := Items[i].FValue;
    end;
  LfsUISaveChoices(FFileName, Text);
end;

function TLfsUISettings.Applied: string;
var
  i: Integer;
begin
  Result := FScript;
  for i := 0 to Count - 1 do
    if Items[i].Changed then LfsUISetConstant(Result, Items[i].Name, Items[i].Literal);
end;

function TLfsUISettings.Chosen: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Count - 1 do
    if Items[i].Changed then
      begin
        if Result <> '' then Result := Result + ', ';
        Result := Result + Items[i].Name + '=' + Items[i].Shown(Items[i].Value);
      end;
end;

function TLfsUISettings.ChosenCount: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to Count - 1 do
    if Items[i].Changed then Inc(Result);
end;

end.
