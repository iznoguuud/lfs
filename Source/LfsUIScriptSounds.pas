{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptSounds;

{$INCLUDE .\LfsDefines.inc}

// What a script lets be heard at this computer (say, playSound), and the sounds LFS makes with a message.

interface

uses
  SysUtils, Classes, Variants, InSim, LfsTypes, LfsUI, LfsJs, LfsSound, LfsUIScript, LfsUIScriptValues, LfsUIScriptRun;

type
  TLfsUIScriptSounds = class(TLfsUIScriptPart)
  private
    FProblems: TStringList; // why sounds were not heard, each logged once
    FOnSound: TLfsUIToldEvent;
    function Target(const Name: string; const Json: TLfsUtf8): TLfsSounds;
    procedure NotHeard(const Text: string);
  public
    constructor Create(Run: TLfsUIScriptRun);
    destructor Destroy; override;
    // Source is loaded: the voice takes a while to be there
    procedure Prepare(const Source: string);
    function OfMessage(const Name: Variant): Byte;
    procedure Say(const Text: string; const Options: Variant);
    procedure Play(const FileName: string; const Options: Variant);
    // With it say and playSound are not heard but given here, by the function's name, what is said or played as JSON; so
    // is a message with a sound (sendMessage), which is sent all the same
    property OnSound: TLfsUIToldEvent read FOnSound write FOnSound;
  end;

implementation

{ TLfsUIScriptSounds }

constructor TLfsUIScriptSounds.Create(Run: TLfsUIScriptRun);
begin
  inherited;
  FProblems := TStringList.Create;
end;

destructor TLfsUIScriptSounds.Destroy;
begin
  FProblems.Free;
  inherited;
end;

procedure TLfsUIScriptSounds.Prepare(const Source: string);
begin
  FProblems.Clear;
  if (Pos('say(', Source) > 0) and not Assigned(FOnSound) then FRun.Shared.Sounds.Prepare;
end;

// SND_x of a name of LfsUIMessageSounds, Null: none
function TLfsUIScriptSounds.OfMessage(const Name: Variant): Byte;
var
  Index: Integer;
begin
  Result := SND_SILENT;
  if VarToStr(Name) = '' then exit;
  Index := LfsNameIndex(VarToStr(Name), LfsUIMessageSounds);
  if Index < 0 then
    raise ELfsUI.CreateFmt('sendMessage: the sound "%s" is none of %s', [VarToStr(Name), LfsNameList(LfsUIMessageSounds)]);
  Result := Index;
end;

// Where the function Name is heard; nil: nowhere, as OnSound was told of it
function TLfsUIScriptSounds.Target(const Name: string; const Json: TLfsUtf8): TLfsSounds;
begin
  Result := nil;
  if Assigned(FOnSound) then FOnSound(Name, Json) else Result := FRun.Shared.Sounds;
end;

// Why something is not heard ('' for nothing) is no error of the script: it is logged once
procedure TLfsUIScriptSounds.NotHeard(const Text: string);
begin
  if (Text = '') or (FProblems.IndexOf(Text) >= 0) then exit;
  FProblems.Add(Text);
  FRun.Log('Not heard as wanted: ' + Text, true, lkError);
end;

procedure TLfsUIScriptSounds.Say(const Text: string; const Options: Variant);
const
  Fields: array[0..3] of string = ('language', 'urgent', 'volume', 'speed');
  Bools: array[boolean] of TLfsUtf8 = ('false', 'true');
var
  Given: TLfsJsValues;
  Said: WideString;
  Language: string;
  Urgent: boolean;
  Volume, Speed: Double;
  Where: TLfsSounds;
begin
  Given := LfsJsOptions(Options, Fields, 'say');
  Said := LfsColorlessWide(Text);
  Language := VarToStr(Given[0]);
  Urgent := not VarIsNull(Given[1]) and Boolean(Given[1]);
  Volume := LfsUINumberIn(Given[2], 1, 0, 1);
  Speed := LfsUINumberIn(Given[3], 1, 1 / 3, 3);
  Where := Target('say', '{"text":' + LfsJsQuotedWide(Said) + ',"language":' + LfsJsQuoted(Language) +
    ',"urgent":' + Bools[Urgent] + ',"volume":' + LfsToUtf8(LfsJsNumber(Volume)) + ',"speed":' +
    LfsToUtf8(LfsJsNumber(Speed)) + '}');
  if Assigned(Where) then NotHeard(Where.Say(FRun, Said, Language, Urgent, Volume, Speed));
end;

// FileName '': the tone of Options
procedure TLfsUIScriptSounds.Play(const FileName: string; const Options: Variant);
const
  Fields: array[0..2] of string = ('volume', 'tone', 'ms');
var
  Given: TLfsJsValues;
  Volume, Hz, Ms: Double;
  Where: TLfsSounds;
  Problem, Path: string;
  VolumeJson: TLfsUtf8;
begin
  Given := LfsJsOptions(Options, Fields, 'playSound');
  Volume := LfsUINumberIn(Given[0], 1, 0, 1);
  VolumeJson := ',"volume":' + LfsToUtf8(LfsJsNumber(Volume)) + '}';
  if FileName = '' then
    begin
      if VarIsNull(Given[1]) then
        raise ELfsUI.Create('playSound takes the name of a file, or a tone: { tone: 880, ms: 120 }');
      Hz := LfsUINumberIn(Given[1], 0, 20, 20000);
      Ms := LfsUINumberIn(Given[2], 200, 1, 10000);
      Where := Target('playSound', '{"tone":' + LfsToUtf8(LfsJsNumber(Hz)) + ',"ms":' +
        LfsToUtf8(LfsJsNumber(Ms)) + VolumeJson);
      if Assigned(Where) then NotHeard(Where.PlayTone(FRun, Hz, Ms, Volume));
      exit;
    end;
  LfsUINeedPlainName(FileName, 'playSound');
  Where := Target('playSound', '{"file":' + LfsJsQuotedWide(LfsToWide(FileName)) + VolumeJson);
  if Where = nil then exit;
  Path := LfsFileInEither(FRun.DataFolder, FRun.GivenFolder, FileName);
  if FileExists(Path) then Problem := Where.PlayFile(FRun, Path, Volume) else Problem := 'there is no such file';
  if Problem <> '' then NotHeard(Format('%s, %s', [LfsToText(Path), Problem]));
end;

end.
