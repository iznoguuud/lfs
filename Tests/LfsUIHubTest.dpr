{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

program LfsUIHubTest;

// Tests of the hub's list and of what is installed from it (LfsUIHub), without the web: lists made here, files given as
// they would come, in a folder of its own beside the program; and of versions compared (LfsUIRelease).
// Prints PASS / FAIL per check; the exit code is the number of failures. LfsJs.dll is needed beside it.
// dcc32 -U..\Source;..\Demos\LfsUIStudio LfsUIHubTest.dpr

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, ActiveX, LfsTypes, LfsUIProject, LfsUIRelease, LfsUIHub,
  LfsTestChecks in 'LfsTestChecks.pas';

const
  LF = #10;
  Address = 'https://raw.githubusercontent.com/iznoguuud/lfsui-hub/0/';

var
  Folder: string;

// A project's file as git gives it, with LF
function ProjectText(const Author, Version, Script: AnsiString): AnsiString;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + LF + '<project>' + LF;
  if Author <> '' then
    Result := Result + '  <about description="Counts laps" group="Tools" author="' + Author + '" version="' + Version +
      '" licence="MIT"/>' + LF;
  Result := Result + '  <script><![CDATA[' + LF + Script + LF + ']]></script>' + LF + '</project>' + LF;
end;

// The list with the one project counter, of Version, its file Text; Was: hashes of earlier ones
function ListText(const Version: string; const Text: AnsiString; const Was: string = '';
  const Url: string = Address): WideString;
begin
  Result := LfsToWide('{"format":1,"projects":[{"name":"counter","description":"Counts laps","group":"Tools",' +
    '"author":"Ann","version":"' + Version + '","licence":"MIT","commands":true,"web":["discord.com","a.org"],' +
    '"files":[{"url":"' + Url + 'counter.lfsproj","sha256":"' + Sha256(Text) + '","was":"' + Was + '"},' +
    '{"url":"' + Url + 'counter.md","sha256":"' + Sha256('# counter' + LF) + '"}]}]}');
end;

procedure WriteProject(const Text: AnsiString);
begin
  LfsWriteFile(Folder + 'counter.lfsproj', Text);
end;

function Error(Hub: TLfsUIHub; const Text: AnsiString): string;
begin
  Result := '';
  try
    Hub.Store(Hub[0], [Text, '# counter' + LF]);
  except
    on E: Exception do Result := E.Message;
  end;
end;

procedure CheckState(Hub: TLfsUIHub; const Name: string; State: TLfsUIHubState; const Here: string);
begin
  Check(Name, (Hub[0].State = State) and (Hub[0].Here = Here), Format('state %d, version "%s"',
    [Ord(Hub[0].State), Hub[0].Here]));
end;

procedure Clear;
var
  Files: TStringList;
  i: Integer;
begin
  Files := TStringList.Create;
  try
    LfsFindFiles(Folder + 'counter*.*', Files);
    for i := 0 to Files.Count - 1 do
      SysUtils.DeleteFile(Files[i]);
  finally
    Files.Free;
  end;
end;

procedure TestVersions;
begin
  Check('1.10 comes after 1.9', NewerVersion('1.10', '1.9'));
  Check('1.4 is 1.4.0.0', not NewerVersion('1.4', '1.4.0.0') and not NewerVersion('1.4.0.0', '1.4'));
  Check('an earlier one does not', not NewerVersion('1.9.9', '2.0'));
  Check('any comes after none', NewerVersion('1.0', ''));
end;

// What a project says of itself, read without the rest of its file where that can be
procedure TestAbout;
const
  Zoe = 'Zo'#$C3#$AB; // in UTF-8
var
  About: TStringList;

  // The version read of Text, with the author before it
  function Told(const Text: AnsiString): WideString;
  begin
    WriteProject(Text);
    try
      TLfsUIProject.ReadAbout(Folder + 'counter.lfsproj', About);
      Result := LfsToWide(About.Values['author'] + ' ' + About.Values['version']);
    except
      Result := 'refused';
    end;
  end;

var
  Whole: AnsiString;
  Expected: WideString;
  Project: TLfsUIProject;
begin
  About := TStringList.Create;
  try
    Whole := ProjectText(Zoe, '1.2', 'function onLap() {}');
    WriteProject(Whole);
    Project := TLfsUIProject.Create(nil);
    try
      Project.LoadFromFile(Folder + 'counter.lfsproj');
      Expected := LfsToWide(Project.About.Values['author'] + ' 1.2');
    finally
      Project.Free;
    end;
    Check('what a project says of itself', (Told(Whole) = Expected) and (About.Count = 5) and
      (About.Values['description'] = 'Counts laps'), About.CommaText);
    Check('... is read without the rest', Told(StringReplace(Whole, ']]></script>', '', [])) = Expected);
    Check('... with a sign of its end in it', Told(StringReplace(Whole, 'Counts laps', 'a /> b', [])) = Expected);
    Check('... far behind the beginning', Told(StringReplace(Whole, '  <about', '<!--' + StringOfChar('x', 5000) +
      '-->  <about', [])) = Expected);
    Check('one that says nothing', (Told(ProjectText('', '', '')) = ' ') and (About.Count = 0), About.CommaText);
    Check('another file is none', Told('<ui><about version="1"/></ui>') = 'refused');
  finally
    About.Free;
  end;
end;

procedure TestHub;
var
  Hub: TLfsUIHub;
  One, Two, Old: AnsiString;
  Problem: string;
begin
  One := ProjectText('Ann', '1.0', 'function onLap() {}');
  Two := ProjectText('Ann', '1.1', 'function onLap() { log("lap"); }');
  Old := ProjectText('', '', '// before it said who wrote it');
  Hub := TLfsUIHub.Create(Folder);
  try
    Hub.ReadList(ListText('1.0', One));
    Check('the list is read', (Hub.Count = 1) and (Hub[0]['web'] = 'discord.com, a.org') and
      (Hub[0]['commands'] = 'true') and (Hub[0].FileCount = 2), Hub[0]['web']);
    Check('its file, before it is there', Hub[0].FileName = Folder + 'counter.lfsproj', Hub[0].FileName);
    WriteProject(ProjectText('Ann', '0.9', ''));
    CheckState(Hub, 'a file that comes behind the list is looked at', hsOlder, '0.9');
    Clear;
    CheckState(Hub, '... once', hsOlder, '0.9');
    Hub.ReadList(ListText('1.0', One));
    CheckState(Hub, 'a project that is not here', hsNew, '');
    Check('another file than the list says is refused', Error(Hub, Two) <> '');
    Check('... and not written', not FileExists(Folder + 'counter.lfsproj'));
    Problem := Error(Hub, One);
    Check('it is installed', Problem = '', Problem);
    CheckState(Hub, '... and is there', hsThere, '1.0');
    Check('with CRLF, as the studio writes', Pos(#13#10, LfsFileBytes(Folder + 'counter.lfsproj')) > 0);
    Check('its readme too', LfsFileBytes(Folder + 'counter.md') = '# counter' + LF);
    Check('with the date of the program, for the setup',
      Abs(LfsFileTime(Folder + 'counter.lfsproj') - LfsFileTime(ParamStr(0))) < 3 / 86400);

    Hub.ReadList(ListText('1.1', Two, Copy(Sha256(One), 1, 16)));
    CheckState(Hub, 'a newer version', hsOlder, '1.0');
    Problem := Error(Hub, Two);
    CheckState(Hub, 'it is updated', hsThere, '1.1');
    Check('nothing is kept of one nobody changed', not FileExists(Folder + 'counter (changed).lfsproj'), Problem);

    WriteProject(ProjectText('Ann', '1.0', 'function onLap() {} // mine'));
    Hub.ReadList(ListText('1.1', Two, Copy(Sha256(One), 1, 16)));
    CheckState(Hub, 'an older one changed here', hsOlder, '1.0');
    Problem := Error(Hub, Two);
    Check('the changed one is kept', Pos('// mine', LfsFileBytes(Folder + 'counter (changed).lfsproj')) > 0, Problem);
    WriteProject(ProjectText('Ann', '1.0', 'function onLap() {} // mine again'));
    Hub.ReadList(ListText('1.1', Two));
    Error(Hub, Two);
    Check('... and a second one beside it',
      Pos('// mine again', LfsFileBytes(Folder + 'counter (changed 2).lfsproj')) > 0);

    WriteProject(ProjectText('Bob', '3.0', 'function onLap() {}'));
    Hub.ReadList(ListText('1.1', Two));
    CheckState(Hub, 'one of the same name by somebody else', hsOther, '3.0');
    Check('... is not replaced', (Error(Hub, Two) <> '') and
      (Pos('Bob', LfsFileBytes(Folder + 'counter.lfsproj')) > 0));
    WriteProject(Old);
    Hub.ReadList(ListText('1.1', Two, Copy(Sha256(Old), 1, 16)));
    CheckState(Hub, 'one the hub had before it named its author', hsOlder, '');
    WriteProject(Old + ' ');
    Hub.ReadList(ListText('1.1', Two, Copy(Sha256(Old), 1, 16)));
    CheckState(Hub, 'one that names none and the hub never had', hsOther, '');

    Problem := '';
    try
      Hub.ReadList(ListText('1.0', One, '', 'https://example.com/'));
    except
      on E: Exception do Problem := E.Message;
    end;
    Check('files from elsewhere are refused', Pos('counter is not in the hub', Problem) > 0, Problem);
    Problem := '';
    try
      Hub.ReadList('{"format":2}');
    except
      on E: Exception do Problem := E.Message;
    end;
    Check('a list of another format is refused', Pos('newer LfsUI', Problem) > 0, Problem);
  finally
    Hub.Free;
  end;
end;

begin
  CoInitialize(nil); // for reading XML
  Folder := ExtractFilePath(ParamStr(0)) + 'hubtest\';
  ForceDirectories(Folder);
  try
    Clear;
    TestVersions;
    TestAbout;
    TestHub;
    Clear;
    RemoveDir(Folder);
  except
    on E: Exception do Check('the tests run to their end', false, E.Message);
  end;
  Writeln(Failures, ' failed');
  Halt(Failures);
end.
