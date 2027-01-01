{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsSound;

{$INCLUDE .\LfsDefines.inc}

// TLfsSounds: what the player at this computer hears of a program.
// - WAV files (whole numbers of 8 to 32 bits, or floating point) and tones, several at once: Windows mixes them.
// - A voice, Windows' own speech (SAPI): what is said waits for what was said before it, or takes its place.
// What cannot be heard is no exception: the functions give why, '' when all is well. It needs a message loop, which
// frees a sound that has ended.

interface

uses
  Windows, Messages, SysUtils, Classes, Contnrs, Variants, ActiveX, ComObj, Math, MMSystem, LfsTypes;

type
  TLfsSounds = class
  private
    FWindow: HWND;
    FPlaying: TObjectList; // of TPlayedSound, the oldest first
    FVoice: Variant; // SAPI.SpVoice, Unassigned before the first text
    FComHeld: boolean;
    FVoices: TStringList; // language=the name of its voice, '' for none, as they were looked for
    FSpeaker: TObject; // whose text was said last
    procedure WndProc(var Message: TMessage);
    function VoiceOf(const Language: string): string;
    procedure OpenVoice;
    procedure Speak(const Xml: WideString; Flags: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    // Volume: 0 to 1. Owner: for Stop
    function PlayFile(Owner: TObject; const FileName: string; const Volume: Double): string;
    function PlayTone(Owner: TObject; const Hz, Ms, Volume: Double): string;
    // Windows' speech loaded, which takes a third of a second, before the first text needs it
    procedure Prepare;
    // Language: 'en', 'de' ..., '' for the voice chosen in Windows. Urgent: now, in the place of all that is said or
    // waits. Speed: 1 as Windows speaks, 0.33 to 3 times as fast
    function Say(Owner: TObject; const Text: WideString; const Language: string; Urgent: boolean;
      const Volume, Speed: Double): string;
    // The sounds of Owner end, and what it said last
    procedure Stop(Owner: TObject);
  end;

implementation

const
  MostSounds = 16; // at once: one more takes the place of the oldest
  MostWaiting = 10; // texts that wait to be said
  LargestFile = 20 shl 20; // bytes
  ToneRate = 44100;
  ToneLevel = 16000; // of 32767 at full volume
  ToneFade = 0.005; // s at either end, or it clicks

  // Of mmreg.h and sapi.h
  FORMAT_FLOAT = 3;
  FORMAT_EXTENSIBLE = $FFFE;
  SPEAK_ASYNC = 1;
  SPEAK_PURGE = 2;
  SPEAK_XML = 8;

type
  TSamples = array of SmallInt; // the channels in turn

  TPlayedSound = class
    Owner: TObject;
    Device: HWAVEOUT;
    Header: TWaveHdr;
    Samples: TSamples;
    destructor Destroy; override;
    function Start(Rate, Channels: Integer; Window: HWND): string;
  end;

// A text inside of XML
function Escaped(const Text: WideString): WideString;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(Text) do
    if Text[i] = '&' then Result := Result + '&amp;'
    else if Text[i] = '<' then Result := Result + '&lt;'
    else Result := Result + Text[i];
end;

{ TPlayedSound }

destructor TPlayedSound.Destroy;
begin
  if Device <> 0 then
    begin
      waveOutReset(Device);
      waveOutUnprepareHeader(Device, @Header, SizeOf(Header));
      waveOutClose(Device);
    end;
  inherited;
end;

function TPlayedSound.Start(Rate, Channels: Integer; Window: HWND): string;
var
  Format: TWaveFormatEx;
  Code: MMRESULT;
  Text: array[0..MAXERRORLENGTH] of Char;
begin
  FillChar(Format, SizeOf(Format), 0);
  Format.wFormatTag := WAVE_FORMAT_PCM;
  Format.nChannels := Channels;
  Format.nSamplesPerSec := Rate;
  Format.wBitsPerSample := 8 * SizeOf(SmallInt);
  Format.nBlockAlign := Channels * SizeOf(SmallInt);
  Format.nAvgBytesPerSec := Rate * Format.nBlockAlign;
  Code := waveOutOpen(@Device, WAVE_MAPPER, @Format, Window, 0, CALLBACK_WINDOW);
  if Code <> MMSYSERR_NOERROR then
    Device := 0
  else
    begin
      Header.lpData := Pointer(Samples);
      Header.dwBufferLength := Length(Samples) * SizeOf(SmallInt);
      Code := waveOutPrepareHeader(Device, @Header, SizeOf(Header));
      if Code = MMSYSERR_NOERROR then Code := waveOutWrite(Device, @Header, SizeOf(Header));
    end;
  Result := '';
  if Code = MMSYSERR_NOERROR then exit;
  waveOutGetErrorText(Code, Text, Length(Text));
  Result := Text;
end;

// The samples of a WAV file; '' or why there are none
function ReadWave(const FileName: string; out Samples: TSamples; out Rate, Channels: Integer): string;
type
  TChunk = packed record
    Name: array[0..3] of AnsiChar;
    Size: Cardinal;
  end;
  TFormat = packed record
    Tag, Channels: Word;
    Rate, BytesPerSec: Cardinal;
    Align, Bits: Word;
    ExtraSize, ValidBits: Word;
    Speakers: Cardinal;
    SubTag: Word; // the first of a GUID
  end;
var
  Stream: TMemoryStream;
  Chunk: TChunk;
  Format: TFormat;
  Data: PAnsiChar;
  Next: Int64;
  i, Width: Integer;
  Value: Single;
begin
  Result := 'it is no WAV file';
  Samples := nil;
  FillChar(Format, SizeOf(Format), 0);
  Stream := TMemoryStream.Create;
  try
    try
      with TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone) do
        try
          if Size > LargestFile then Result := 'it is larger than 20 MB';
        finally
          Free;
        end;
      if Result <> 'it is no WAV file' then exit;
      Stream.LoadFromFile(FileName);
    except
      on E: Exception do
        begin
          Result := E.Message;
          exit;
        end;
    end;
    if (Stream.Read(Chunk, SizeOf(Chunk)) < SizeOf(Chunk)) or (Chunk.Name <> 'RIFF') then exit;
    Stream.Position := 12; // behind 'WAVE'
    while Stream.Read(Chunk, SizeOf(Chunk)) = SizeOf(Chunk) do
      begin
        Next := Stream.Position + Chunk.Size + Chunk.Size and 1;
        if Chunk.Name = 'fmt ' then Stream.Read(Format, Min(Chunk.Size, SizeOf(Format)));
        if Chunk.Name = 'data' then break;
        if Next > Stream.Size then exit;
        Stream.Position := Next;
      end;
    if Format.Tag = FORMAT_EXTENSIBLE then Format.Tag := Format.SubTag;
    Width := Format.Bits div 8;
    if (Chunk.Name <> 'data') or (Format.Rate = 0) then exit;
    if not (Width in [1..4]) or not (Format.Channels in [1..2]) then exit;
    if not (Format.Tag in [WAVE_FORMAT_PCM, FORMAT_FLOAT]) or ((Format.Tag = FORMAT_FLOAT) and (Width <> 4)) then
      begin
        Result := 'its sound is packed: save it as PCM';
        exit;
      end;
    Data := PAnsiChar(Stream.Memory) + Stream.Position;
    // Not every program writes the size of what it recorded
    SetLength(Samples, Min(Int64(Chunk.Size), Stream.Size - Stream.Position) div (Width * Format.Channels) *
      Format.Channels);
    for i := 0 to High(Samples) do
      begin
        if Format.Tag = FORMAT_FLOAT then
          begin
            Move(Data^, Value, SizeOf(Value));
            if not (Abs(Value) <= 1) then Value := Ord(Value > 0) - Ord(Value < 0);
            Samples[i] := Round(Value * High(SmallInt));
          end
        else if Width = 1 then
          Samples[i] := (Ord(Data^) - 128) * 256
        else
          Samples[i] := PSmallInt(Data + Width - 2)^; // the upper two bytes
        Inc(Data, Width);
      end;
    Rate := Format.Rate;
    Channels := Format.Channels;
    if Samples <> nil then Result := '';
  finally
    Stream.Free;
  end;
end;

{ TLfsSounds }

constructor TLfsSounds.Create;
begin
  inherited;
  FPlaying := TObjectList.Create;
  FVoices := TStringList.Create;
  FWindow := LfsNewWindow(WndProc);
end;

destructor TLfsSounds.Destroy;
begin
  FPlaying.Free;
  FVoice := Unassigned;
  if FComHeld then CoUninitialize;
  FVoices.Free;
  if FWindow <> 0 then Classes.DeallocateHWnd(FWindow);
  inherited;
end;

procedure TLfsSounds.WndProc(var Message: TMessage);
var
  i: Integer;
begin
  if Message.Msg <> MM_WOM_DONE then
    begin
      Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
      exit;
    end;
  for i := FPlaying.Count - 1 downto 0 do
    if TPlayedSound(FPlaying[i]).Header.dwFlags and WHDR_DONE <> 0 then FPlaying.Delete(i);
end;

// Adds a sound to those that play. Sounds: FPlaying
function PlaySamples(Sounds: TObjectList; Owner: TObject; const Samples: TSamples; Rate, Channels: Integer;
  const Volume: Double; Window: HWND): string;
var
  Sound: TPlayedSound;
  i: Integer;
begin
  if Volume < 1 then
    for i := 0 to High(Samples) do
      Samples[i] := Round(Samples[i] * Max(Volume, 0));
  Sound := TPlayedSound.Create;
  Sound.Owner := Owner;
  Sound.Samples := Samples;
  Result := Sound.Start(Rate, Channels, Window);
  if Result <> '' then
    begin
      Sound.Free;
      exit;
    end;
  if Sounds.Count >= MostSounds then Sounds.Delete(0);
  Sounds.Add(Sound);
end;

function TLfsSounds.PlayFile(Owner: TObject; const FileName: string; const Volume: Double): string;
var
  Samples: TSamples;
  Rate, Channels: Integer;
begin
  Result := ReadWave(FileName, Samples, Rate, Channels);
  if Result = '' then Result := PlaySamples(FPlaying, Owner, Samples, Rate, Channels, Volume, FWindow);
end;

function TLfsSounds.PlayTone(Owner: TObject; const Hz, Ms, Volume: Double): string;
var
  Samples: TSamples;
  i: Integer;
  Fade: Double;
begin
  SetLength(Samples, Max(1, Round(Ms * ToneRate / 1000)));
  for i := 0 to High(Samples) do
    begin
      Fade := Min(1, Min(i, High(Samples) - i) / (ToneFade * ToneRate));
      Samples[i] := Round(ToneLevel * Fade * Sin(2 * Pi * Hz * i / ToneRate));
    end;
  Result := PlaySamples(FPlaying, Owner, Samples, ToneRate, 1, Volume, FWindow);
end;

// An exception without a speech of Windows'
procedure TLfsSounds.OpenVoice;
begin
  if not VarIsEmpty(FVoice) then exit;
  if not FComHeld then FComHeld := Succeeded(CoInitialize(nil));
  FVoice := CreateOleObject('SAPI.SpVoice');
end;

procedure TLfsSounds.Prepare;
begin
  try
    OpenVoice;
    VoiceOf('en');
  except
    // told when something is to be said
  end;
end;

procedure TLfsSounds.Speak(const Xml: WideString; Flags: Integer);
begin
  FVoice.Speak(Xml, Flags or SPEAK_ASYNC);
end;

// The name of a voice that speaks the language, in whatever country; '' for none
function TLfsSounds.VoiceOf(const Language: string): string;
var
  ToLcid: function(Name: PWideChar; Flags: DWORD): LCID; stdcall;
  Tokens, Token: Variant;
  Wanted, i: Integer;
  Spoken: string;
begin
  Result := '';
  i := FVoices.IndexOfName(Language);
  if i >= 0 then
    begin
      Result := Copy(FVoices[i], Length(Language) + 2, MaxInt);
      exit;
    end;
  Wanted := 0;
  @ToLcid := GetProcAddress(GetModuleHandle(kernel32), 'LocaleNameToLCID'); // Windows Vista's
  if Assigned(ToLcid) then Wanted := ToLcid(PWideChar(WideString(Language)), 0) and $3FF;
  if Wanted <> 0 then
    begin
      Tokens := FVoice.GetVoices('', '');
      for i := 0 to Tokens.Count - 1 do
        begin
          Token := Tokens.Item(i);
          Spoken := Token.GetAttribute('Language'); // '409;9', hexadecimal
          if Pos(';', Spoken) > 0 then SetLength(Spoken, Pos(';', Spoken) - 1);
          if StrToIntDef('$' + Spoken, 0) and $3FF <> Wanted then continue;
          Result := Token.GetAttribute('Name');
          break;
        end;
    end;
  FVoices.Add(Language + '=' + Result);
end;

function TLfsSounds.Say(Owner: TObject; const Text: WideString; const Language: string; Urgent: boolean;
  const Volume, Speed: Double): string;
const
  Flags: array[boolean] of Integer = (SPEAK_XML, SPEAK_XML or SPEAK_PURGE);
var
  Xml: WideString;
  Voice: string;
  Status: Variant;
begin
  Result := '';
  try
    OpenVoice;
    if not Urgent then
      begin
        Status := FVoice.Status;
        if Status.LastStreamNumberQueued - Status.CurrentStreamNumber >= MostWaiting then
          begin
            Result := Format('%d texts wait to be said already', [MostWaiting]);
            exit;
          end;
      end;
    // 10 is three times as fast, -10 a third
    Xml := WideFormat('<volume level="%d"><rate absspeed="%d">%s</rate></volume>',
      [Round(EnsureRange(Volume, 0, 1) * 100),
      Round(EnsureRange(10 * LogN(3, Max(Speed, 0.01)), -10, 10)), Escaped(Text)]);
    if Language <> '' then
      begin
        Voice := VoiceOf(Language);
        if Voice <> '' then Xml := WideFormat('<voice required="Name=%s">%s</voice>', [Voice, Xml])
        else Result := Format('Windows has no voice for the language %s: another one speaks', [Language]);
      end;
    Speak(Xml, Flags[Urgent]);
    FSpeaker := Owner;
  except
    on E: Exception do Result := 'Windows'' speech does not work here: ' + E.Message;
  end;
end;

procedure TLfsSounds.Stop(Owner: TObject);
var
  i: Integer;
begin
  for i := FPlaying.Count - 1 downto 0 do
    if TPlayedSound(FPlaying[i]).Owner = Owner then FPlaying.Delete(i);
  if VarIsEmpty(FVoice) or (FSpeaker <> Owner) then exit;
  FSpeaker := nil;
  try
    Speak('', SPEAK_PURGE);
  except
    // the voice's device is gone: nothing is heard any more
  end;
end;

end.
