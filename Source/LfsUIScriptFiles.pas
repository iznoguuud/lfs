{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptFiles;

{$INCLUDE .\LfsDefines.inc}

// A script's functions about LFS's own files, which it can only read, and by their names alone: those in the project's
// data folder, then those LFS has. A test has nothing of LFS's.

interface

uses
  SysUtils, Classes, Variants, LfsTypes, LfsUI, LfsJs, LfsUIFiles, LfsUIScript, LfsUIScriptRun;

type
  TLfsUIScriptFiles = class(TLfsUIScriptPart)
  private
    FLfsFolder: string;
    // LFS's own folder, '' in a test: found once in a run, as Windows' list of processes takes some ms
    function LfsFolder: string;
    // The files Name of a kind, its extension given or not ('*': all), those that come first first
    procedure FindFiles(Kind: TLfsUIFileKind; const Name: string; Files: TStrings);
  public
    // The LFS connected to can be another one now
    procedure StartAnew;
    // Args: the name, then what the kind takes; null when there is no such file
    function Load(Kind: TLfsUIFileKind; const Name, Caller: string; const Args: array of Variant): Variant;
    // The files of a kind of LfsUIFileKinds, the newest first
    function List(const KindName: string): Variant;
  end;

implementation

procedure TLfsUIScriptFiles.StartAnew;
begin
  FLfsFolder := '';
end;

function TLfsUIScriptFiles.LfsFolder: string;
begin
  Result := '';
  if (FRun.Race.Game = nil) or FRun.Race.BuiltInCircuit then exit;
  if FLfsFolder = '' then FLfsFolder := FRun.Race.Game.FindLfsFolder;
  Result := FLfsFolder;
end;

procedure TLfsUIScriptFiles.FindFiles(Kind: TLfsUIFileKind; const Name: string; Files: TStrings);
var
  Place: Integer;
  FileName: string;
begin
  for Place := 0 to High(LfsUIFilePlaces) do
    if LfsUIFilePlaces[Place].Kind = Kind then
      begin
        FileName := Name;
        if not SameText(ExtractFileExt(Name), LfsUIFilePlaces[Place].Extension) then
          FileName := Name + LfsUIFilePlaces[Place].Extension;
        if FRun.HasDataFolder then
          begin
            LfsFindFiles(FRun.DataFolder + FileName, Files);
            if FRun.GivenFolder <> '' then LfsFindFiles(FRun.GivenFolder + FileName, Files);
          end;
        if LfsFolder <> '' then
          LfsFindFiles(LfsFolder + 'data\' + LfsUIFilePlaces[Place].Folder + '\' + FileName, Files);
      end;
end;

function TLfsUIScriptFiles.Load(Kind: TLfsUIFileKind; const Name, Caller: string;
  const Args: array of Variant): Variant;
const
  LapOptions: array[0..1] of string = ('every', 'wheels');
  LapEvery = 100; // ms
var
  Files: TStringList;
  Bytes: AnsiString;
  Json: TLfsUtf8;
  Given: TLfsJsValues;
  Most: Integer;
begin
  LfsUINeedPlainName(Name, Caller);
  Result := LfsJsJson('null');
  if Kind = fkLap then Given := LfsJsOptions(LfsUIGivenArg(Args, 1), LapOptions, Caller);
  if Kind = fkReplay then Most := LfsUIReplayBytes else Most := MaxInt;
  Files := TStringList.Create;
  try
    FindFiles(Kind, Name, Files);
    // LFS writes the replay of the race that goes on
    if Files.Count > 0 then Bytes := LfsFileBytes(Files[0], Most, fmShareDenyNone) else Bytes := '';
  finally
    Files.Free;
  end;
  if Bytes = '' then exit;
  try
    case Kind of
      fkLayout: Json := LfsUILayoutJson(Bytes);
      fkSetup: Json := LfsUISetupFileJson(Bytes, Caller);
      fkReplay: Json := LfsUIReplayJson(Bytes);
      fkLap: Json := LfsUILapJson(Bytes, LfsUINumberIn(Given[0], LapEvery, 1, 60000),
        not VarIsNull(Given[1]) and Boolean(Given[1]));
      fkTrackShape: Json := LfsUITrackShapeJson(Bytes);
      fkCarInfo: Json := LfsUICarInfoJson(Bytes);
    end;
  except
    on E: ELfsUI do raise ELfsUI.CreateFmt('%s: %s: %s', [Caller, LfsToText(Name), E.Message]);
  end;
  Result := LfsJsJson(Json);
end;

// The time goes first in the lines sorted, so many digits that their order is that of the numbers
function TLfsUIScriptFiles.List(const KindName: string): Variant;
const
  ExtensionLength = 4; // each has three letters
var
  Files, Names, Sorted: TStringList;
  Kind, i: Integer;
  Time, Size: Int64;
  Name: string;
  Json: TLfsUtf8;
begin
  Kind := LfsNameIndex(KindName, LfsUIFileKinds);
  if Kind < 0 then
    raise ELfsUI.CreateFmt('lfsFiles: "%s" is none of %s', [KindName, LfsNameList(LfsUIFileKinds)]);
  Files := TStringList.Create;
  Names := TStringList.Create;
  Sorted := TStringList.Create;
  try
    Names.Sorted := true;
    FindFiles(TLfsUIFileKind(Kind), '*', Files);
    for i := 0 to Files.Count - 1 do
      begin
        Name := ExtractFileName(Files[i]);
        // One of the project's stands before LFS's of the same name, as when it is loaded. Windows' masks take a longer
        // extension that begins as this one too
        if (Names.IndexOf(Name) >= 0) or (Length(ExtractFileExt(Name)) <> ExtensionLength) or
          not LfsFileInfo(Files[i], Time, Size) then continue;
        Names.Add(Name);
        Sorted.Add(Format('%.16d{"name":%s,"file":%s,"time":%d,"size":%d}', [Time,
          string(LfsJsQuotedWide(LfsToWide(LfsFileTitle(Name)))), string(LfsJsQuotedWide(LfsToWide(Name))), Time,
          Size]));
      end;
    Sorted.Sort;
    Json := '';
    for i := Sorted.Count - 1 downto 0 do
      Json := Json + ',' + TLfsUtf8(Copy(Sorted[i], 17, MaxInt));
    Result := LfsJsJson('[' + Copy(Json, 2, MaxInt) + ']');
  finally
    Sorted.Free;
    Names.Free;
    Files.Free;
  end;
end;

end.
