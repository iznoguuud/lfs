{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptWeb;

{$INCLUDE .\LfsDefines.inc}

// A script's requests to addresses on the web (webRequest), only at the hosts its user allowed in the settings.

interface

uses
  SysUtils, Classes, Variants, LfsTypes, LfsUI, LfsJs, LfsWeb, LfsUISettings, LfsUIRecording,
  LfsUIScript, LfsUIScriptRun;

type
  TLfsUIScriptWeb = class(TLfsUIScriptPart)
  private
    FWeb: TLfsWeb; // nil before the first request
    FHosts: TStringList; // the addresses the script names, <host>=true for one that is allowed
    FAnswers: TStringList; // <name>=<status> of the last answer: what is asked again and again is logged once
    FOnRequest: TLfsUIToldEvent;
  public
    constructor Create(Run: TLfsUIScriptRun);
    destructor Destroy; override;
    // The hosts are those of the settings
    procedure TakeHosts(Settings: TLfsUISettings);
    procedure Request(const Name: string; const Url, Body: WideString; const Args: array of Variant);
    procedure Answered(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
    procedure Unloaded;
    // Set (by a test) it gets the requests, and none is sent: the request's name and { url, method, headers, body }
    property OnRequest: TLfsUIToldEvent read FOnRequest write FOnRequest;
  end;

implementation

{ TLfsUIScriptWeb }

constructor TLfsUIScriptWeb.Create(Run: TLfsUIScriptRun);
begin
  inherited;
  FHosts := TStringList.Create;
  FAnswers := TStringList.Create;
end;

destructor TLfsUIScriptWeb.Destroy;
begin
  FWeb.Free;
  FHosts.Free;
  FAnswers.Free;
  inherited;
end;

procedure TLfsUIScriptWeb.TakeHosts(Settings: TLfsUISettings);
var
  i: Integer;
begin
  FHosts.Clear;
  FAnswers.Clear;
  for i := 0 to Settings.Count - 1 do
    if Settings[i].Host <> '' then FHosts.Values[Settings[i].Host] := Settings[i].Value;
end;

// What is on its way is forgotten
procedure TLfsUIScriptWeb.Unloaded;
begin
  if Assigned(FWeb) then FWeb.Forget;
end;

// Args: name, url, body, method, headers. The body and its method: a text or an object, sent with POST, none with GET.
// Only the host is logged: the rest of an address can be a secret (Discord's webhooks are)
procedure TLfsUIScriptWeb.Request(const Name: string; const Url, Body: WideString;
  const Args: array of Variant);
var
  Host, Method, Headers, HeadersJson: string;
  Names: TStringList;
  Values: TLfsJsValues;
  i: Integer;
begin
  Host := LfsWebHost(Url);
  if Host = '' then raise ELfsUI.Create('webRequest: the address begins with https:// and has no spaces or name in it');
  if FHosts.Values[Host] = '' then
    raise ELfsUI.CreateFmt('webRequest: the script does not name %s: const WEB = false; // web: %0:s', [Host]);
  if FHosts.Values[Host] <> 'true' then
    raise ELfsUI.CreateFmt('webRequest: %s is not allowed in the project''s settings: ask for its constant first', [Host]);
  Method := UpperCase(VarToStr(LfsUIGivenArg(Args, 3)));
  if Method = '' then
    if Body = '' then Method := 'GET' else Method := 'POST';
  if LfsNameIndex(Method, LfsWebMethods) < 0 then
    raise ELfsUI.CreateFmt('webRequest: "%s" is none of %s', [Method, LfsNameList(LfsWebMethods)]);
  if Length(LfsWideToUtf8(Body)) > LfsWebBodyMax then raise ELfsUI.Create('webRequest: the body is larger than 1 MB');
  Headers := '';
  HeadersJson := VarToStr(LfsUIGivenArg(Args, 4));
  Names := TStringList.Create;
  try
    if Copy(HeadersJson, 1, 1) = '{' then Values := LfsJsFields(HeadersJson, Names);
    if (Names.IndexOf('Content-Type') < 0) and (Body <> '') then
      if (Body[1] = '{') or (Body[1] = '[') then
        Headers := 'Content-Type: application/json'
      else
        Headers := 'Content-Type: text/plain; charset=utf-8';
    for i := 0 to Names.Count - 1 do
      begin
        if (LastDelimiter(#13#10': ', Names[i]) > 0) or (LastDelimiter(#13#10, VarToStr(Values[i])) > 0) or
          SameText(Names[i], 'Host') then
          raise ELfsUI.CreateFmt('webRequest: the header %s cannot be sent', [Names[i]]);
        if Headers <> '' then Headers := Headers + #13#10;
        Headers := Headers + Names[i] + ': ' + VarToStr(Values[i]);
      end;
  finally
    Names.Free;
  end;
  if Assigned(FOnRequest) then
    begin
      if Copy(HeadersJson, 1, 1) <> '{' then HeadersJson := '{}';
      FOnRequest(Name, '{"url":' + LfsJsQuotedWide(Url) + ',"method":' + LfsJsQuoted(Method) + ',"headers":' +
        LfsToUtf8(HeadersJson) + ',"body":' + LfsJsQuotedWide(Body) + '}');
      exit;
    end;
  if FWeb = nil then
    begin
      FWeb := TLfsWeb.Create;
      FWeb.OnAnswer := Answered;
    end;
  FWeb.Send(Name, Url, Method, Headers, LfsWideToUtf8(Body));
  if FAnswers.Values[Name] = '' then FRun.Log(Format('Web: %s, to %s', [Name, Host]));
end;

procedure TLfsUIScriptWeb.Answered(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
begin
  if FAnswers.Values[Name] <> IntToStr(Status) then
    if Status = 0 then
      FRun.Log(Format('Web: %s, no answer: %s', [Name, LfsFromWide(Text)]), true, lkError)
    else
      FRun.Log(Format('Web: %s, answered %d', [Name, Status]));
  FAnswers.Values[Name] := IntToStr(Status);
  FRun.Tell(seWebAnswer, [Name, Status, Text]);
end;

end.
