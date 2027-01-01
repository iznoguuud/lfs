{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptLayout;

{$INCLUDE .\LfsDefines.inc}

// A script's functions about the layout: the objects it places on the track, which are taken away as it unloads.

interface

uses
  Variants, Math, InSim, LfsCommands, LfsUI, LfsJs, LfsUIObjects, LfsUIScript, LfsUIScriptRun;

type
  TLfsUIScriptLayout = class(TLfsUIScriptPart)
  private
    FObjects: array of record // the script put into the layout (placeObject)
      Number: Integer;
      Info: ObjectInfo;
    end;
    FNumber: Integer; // the last one given
    FPutting: array of ObjectInfo; // to send when the script's call ends, all with FPutAction
    FPutAction: Byte;
    procedure Put(Action: Byte; const Info: ObjectInfo);
  public
    function Place(const Args: array of Variant): Integer;
    procedure Remove(const Args: array of Variant);
    // What the script's call placed and took away goes to LFS together, as it ends
    procedure Send;
    function Hit(const Packet: IS_OBH): Variant;
    // The track has no objects any more: another one, or cleared by somebody
    procedure Emptied;
    // The numbers begin at 1 again, as in a program just started
    procedure StartAnew;
  end;

implementation

{ TLfsUIScriptLayout }

procedure TLfsUIScriptLayout.StartAnew;
begin
  FNumber := 0;
end;

procedure TLfsUIScriptLayout.Emptied;
begin
  FObjects := nil;
end;

// Args: kind (a name of LfsUIObjectKinds, or LFS's number of any other), x, y, heading, then an object with color, z
// (metres: the ground is looked for from there down) or flags, LFS's byte; one of loadLayout has the others too, which
// say nothing new. The object's number, 0 when LFS is too old
function TLfsUIScriptLayout.Place(const Args: array of Variant): Integer;
const
  Fields: array[0..6] of string = ('color', 'z', 'flags', 'kind', 'x', 'y', 'heading');
  Highest = 60; // metres, as Zbyte reaches
  Most = 600; // objects of a project: ten packets as it ends, which LFS takes at once
var
  X, Y, Heading: Double;
  Info: ObjectInfo;
  Given: TLfsJsValues;
begin
  LfsUIPlaceArgs(Args, 'placeObject', X, Y, Heading);
  Info := LfsObjectAt(X, Y, Heading);
  Given := LfsJsOptions(LfsUIGivenArg(Args, 4), Fields, 'placeObject', 'color, z, flags');
  if VarIsNumeric(Args[0]) then
    Info.Index := EnsureRange(Round(Double(Args[0])), 0, 255)
  else
    LfsUIObjectSet(Info, VarToStr(Args[0]), VarToStr(Given[0]), 'placeObject');
  if not VarIsNull(Given[1]) then Info.Zbyte := Round(EnsureRange(Double(Given[1]), 0, Highest) * 4);
  if not VarIsNull(Given[2]) then Info.Flags := EnsureRange(Round(Double(Given[2])), 0, 255);
  Result := 0;
  if not FRun.Has('0.8', 'layout objects by these kinds', 'placeObject does') then exit;
  if Length(FObjects) >= Most then raise ELfsUI.CreateFmt('placeObject: a project has %d objects at most', [Most]);
  Inc(FNumber);
  Result := FNumber;
  SetLength(FObjects, Length(FObjects) + 1);
  FObjects[High(FObjects)].Number := Result;
  FObjects[High(FObjects)].Info := Info;
  Put(PMO_ADD_OBJECTS, Info);
end;

// Args: the number of an object (one not there any more: nothing), none for all of the script's
procedure TLfsUIScriptLayout.Remove(const Args: array of Variant);
var
  i, Kept: Integer;
begin
  Kept := 0;
  for i := 0 to High(FObjects) do
    if VarIsNull(LfsUIGivenArg(Args, 0)) or (FObjects[i].Number = Args[0]) then
      Put(PMO_DEL_OBJECTS, FObjects[i].Info)
    else
      begin
        FObjects[Kept] := FObjects[i];
        Inc(Kept);
      end;
  SetLength(FObjects, Kept);
end;

// Sent with the others of the script's call, in their order
procedure TLfsUIScriptLayout.Put(Action: Byte; const Info: ObjectInfo);
begin
  if Action <> FPutAction then Send;
  FPutAction := Action;
  SetLength(FPutting, Length(FPutting) + 1);
  FPutting[High(FPutting)] := Info;
end;

procedure TLfsUIScriptLayout.Send;
begin
  if (Length(FPutting) > 0) and (FRun.Game <> nil) then FRun.Game.Commands.PlaceObjects(FPutAction, FPutting);
  FPutting := nil;
end;

// The number of the object of the script a car hit, null for another one or one that was moved
function TLfsUIScriptLayout.Hit(const Packet: IS_OBH): Variant;
var
  i: Integer;
begin
  Result := LfsJsJson('null');
  for i := 0 to High(FObjects) do
    with FObjects[i] do
      if (Info.X = Packet.X) and (Info.Y = Packet.Y) and (Info.Index = Packet.Index) then Result := Number;
end;

end.
