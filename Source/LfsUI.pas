{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUI;

interface

uses
  SysUtils, Classes, Contnrs, Graphics, Math, InSim, LfsTypes, LfsGame, Variants, XMLIntf;

type
  ELfsUI = class(Exception);

  // The standard interface colours of a button (ISB_C1, ISB_C2, ISB_C4), in their order
  TLfsButtonColor = (bcLightGrey, bcTitle, bcUnselected, bcSelected, bcOk, bcCancel,
    bcText, bcUnavailable);

  TLfsButtonAlign = (baCenter, baLeft, baRight);

  // Button IDs (ClickIDs 0 - CLICKID_MAX)
  TLfsUIClickIDs = set of Byte;

  TLfsUI = class;
  TLfsButton = class;

  TLfsButtonEvent = procedure(Sender: TObject; ClickID: Byte; CFlags: Byte; Text: string) of object;
  TLfsUIClickEvent = procedure(Sender: TObject; UCID, ClickID, CFlags, ReqI: Byte) of object;
  TLfsUITypeEvent = procedure(Sender: TObject; UCID, ClickID: Byte; const Text: string;
    ReqI: Byte) of object;
  TLfsUIPacketEvent = procedure(const Packet) of object;
  TLfsUIConnectionEvent = procedure(Sender: TObject; UCID: Byte) of object;
  TLfsButtonClickEvent = procedure(Sender: TLfsButton; UCID, CFlags: Byte) of object;
  TLfsButtonTypeEvent = procedure(Sender: TLfsButton; UCID: Byte; const Text: string) of object;

  TLfsButton = class
  private
    FFreeOnSend: boolean;
    FUI: TLfsUI;
    FReqI: Byte;
    FInst: Byte;
    FTypeIn: Byte;
    FClickID: Byte;
    FWidth: Byte;
    FHeight: Byte;
    FTop: Byte;
    FLeft: Byte;
    FStyle: Byte;
    FText: string;
    FCaption: string;
    FTag: Integer;
    FData: Pointer;
    FOnClick: TLfsButtonClickEvent;
    FOnType: TLfsButtonTypeEvent;
    function GetColor: TLfsButtonColor;
    procedure SetColor(const Value: TLfsButtonColor);
    function GetAlign: TLfsButtonAlign;
    procedure SetAlign(const Value: TLfsButtonAlign);
    function GetStyleFlag(const Index: Integer): boolean;
    procedure SetStyleFlag(const Index: Integer; const Value: boolean);
    function GetMaxChars: Byte;
    procedure SetMaxChars(const Value: Byte);
    function GetInitText: boolean;
    procedure SetInitText(const Value: boolean);
    function GetAlwaysOn: boolean;
    procedure SetAlwaysOn(const Value: boolean);
    function ManagedUI: TLfsUI;
  protected
    FUCID: Byte;
  public
    constructor Create(FreeOnSend: boolean);
    // The packet fields, the text, caption and Tag of Source (not its TLfsUI, connection,
    // handlers or Data)
    procedure Assign(Source: TLfsButton);
    // The fields from the attributes of an <element> of an XML layout (see TLfsUI.SendUI);
    // text and caption take the {name} placeholders of Args (name, value pairs)
    procedure ReadXML(Node: IXMLNode; const Args: array of Variant);
    // The fields as attributes of an <element>: id, left, top, width, height (half units),
    // bstyle, and text, typein, caption, inst, reqi and tag when not empty or the default
    procedure WriteXML(Node: IXMLNode);
    // For a button kept by a TLfsUI (Add, SendUI with Managed): shows it on its
    // connection, with every change made since
    procedure Send;
    // The button is UCID's (255: of any connection); it is on UCID's screen, its own or as one of every connection's
    function BelongsTo(UCID: Byte): boolean;
    function ShownOn(UCID: Byte): boolean;
    // Changes only the text on the screen
    procedure SendText;
    // Removes the button from the screen and frees it
    procedure Delete;
    // Packet fields
    property ClickID: Byte read FClickID write FClickID;
    property Width: Byte read FWidth write FWidth;
    property Height: Byte read FHeight write FHeight;
    property Top: Byte read FTop write FTop;
    property Left: Byte read FLeft write FLeft;
    property Style: Byte read FStyle write FStyle;
    property Text: string read FText write FText;
    property TypeIn: Byte read FTypeIn write FTypeIn;
    property Inst: Byte read FInst write FInst;
    property ReqI: Byte read FReqI write FReqI;
    property FreeOnSend: boolean read FFreeOnSend write FFreeOnSend;
    // The fields of Style, TypeIn and Inst one by one
    property Color: TLfsButtonColor read GetColor write SetColor;
    property Align: TLfsButtonAlign read GetAlign write SetAlign;
    property Clickable: boolean index ISB_CLICK read GetStyleFlag write SetStyleFlag;
    property Light: boolean index ISB_LIGHT read GetStyleFlag write SetStyleFlag;
    property Dark: boolean index ISB_DARK read GetStyleFlag write SetStyleFlag;
    property MaxChars: Byte read GetMaxChars write SetMaxChars;
    property InitText: boolean read GetInitText write SetInitText;
    property AlwaysOn: boolean read GetAlwaysOn write SetAlwaysOn;
    // Caption of the type-in dialog, sent ahead of the text
    property Caption: string read FCaption write FCaption;
    // The TLfsUI that keeps the button (nil if none) and its connection (0 = local,
    // 255 = all)
    property UI: TLfsUI read FUI;
    property UCID: Byte read FUCID;
    property Tag: Integer read FTag write FTag;
    property Data: Pointer read FData write FData;
    property OnClick: TLfsButtonClickEvent read FOnClick write FOnClick;
    property OnType: TLfsButtonTypeEvent read FOnType write FOnType;
  end;

  // A button on the screen of a connection, 255: of every one
  TLfsShownButton = class(TLfsButton)
  public
    constructor Create(ClickID, UCID: Byte);
  end;

  // The buttons on the screens of LFS (TLfsShownButton), as the packets a program sends have them
  TLfsShownButtons = class(TObjectList)
  private
    FPlaces: array[Byte, Byte] of TLfsShownButton; // by UCID and ClickID
  protected
    procedure Notify(Ptr: Pointer; Action: TListNotification); override;
  public
    // The one of a connection, or of every one for 255; nil for none
    function Shown(UCID: Byte; ClickID: Integer): TLfsShownButton;
    // A packet shows, changes or takes away buttons (IS_BTN, IS_BFN); any other one does nothing
    procedure Take(const Packet; Len: Integer);
    procedure TakeAway(UCID: Byte; First: Byte = 0; Last: Byte = 255);
  end;

  TLfsUI = class(TComponent, ILfsGameFollower)
  private
    FGame: TLfsBaseGame;
    FOnPacket: TLfsUIPacketEvent;
    FButtons: TList;
    FAutoRestore: boolean;
    FOnEvent: TLfsButtonEvent;
    FOnClick: TLfsUIClickEvent;
    FOnType: TLfsUITypeEvent;
    FOnClear: TLfsUIConnectionEvent;
    FOnRequest: TLfsUIConnectionEvent;
    procedure SetGame(const Value: TLfsBaseGame);
    function GetButton(Index: Integer): TLfsButton;
    function GetButtonCount: Integer;
    procedure Keep(Button: TLfsButton; UCID: Byte);
    procedure RemoveButtons(UCID, ClickID, ClickMax: Byte);
    procedure PostBFN(SubT: Byte; ClickID: Byte; ClickMax: Byte; UCID: Byte);
    procedure PostText(ClickID: Byte; const Text, Caption: string; UCID: Byte);
    procedure ProcessBFN(const Packet: IS_BFN);
    procedure ProcessBTC(const Packet: IS_BTC);
    procedure ProcessBTT(const Packet: IS_BTT);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure GamePacket(const Packet);
    procedure GameNotice(Notice: TLfsGameNotice; Data: Pointer);
    function GameNeeds: TLfsGameNeeds;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function CreateButton(FreeOnSend: boolean; ClickID: Byte; Left, Top, Width,
      Height: Byte; Style: Byte; Text: string = ''; TypeIn: byte = 0): TLfsButton;
    procedure SendUI(const Xml: string; const Args: array of Variant; UCID: Byte;
      Managed: boolean = false);
    procedure SendBTN(Button: TLfsButton; UCID: Byte);
    procedure SendBFN(SubT: Byte; ClickID: Byte; ClickMax: Byte; UCID: Byte);
    procedure SendText(ClickID: Byte; const Text: string; UCID: Byte);
    procedure DeleteButton(ClickID: Byte; UCID: Byte);
    procedure DeleteButtons(ClickID, ClickMax: Byte; UCID: Byte);
    procedure ClearButtons(UCID: Byte);
    // Takes every button of the connection off the screen for a while, keeping the managed
    // ones, as SHIFT+B does; RequestButtons brings them back
    procedure HideButtons(UCID: Byte);
    // Has everything that shows buttons on the connection through this game show them again
    // (the managed buttons with AutoRestore, OnRequest, the sessions of a TLfsUIProject), as LFS
    // does on SHIFT+B or SHIFT+I over a screen without buttons
    procedure RequestButtons(UCID: Byte);
    // Its game is connected
    function Connected: boolean;
    // Managed buttons
    function Add(UCID, ClickID: Byte; Left, Top, Width, Height: Byte; Style: Byte;
      const Text: string = ''; TypeIn: Byte = 0): TLfsButton;
    function Find(UCID, ClickID: Byte): TLfsButton;
    function FreeClickID(UCID: Byte; First: Byte = 0): Integer;
    procedure SendButtons(UCID: Byte);
    property Buttons[Index: Integer]: TLfsButton read GetButton;
    property ButtonCount: Integer read GetButtonCount;
    // Every packet of Game, behind what the buttons do with it (Game's OnPacket comes before)
    property OnPacket: TLfsUIPacketEvent read FOnPacket write FOnPacket;
  published
    // Where the buttons are shown
    property Game: TLfsBaseGame read FGame write SetGame;
    property AutoRestore: boolean read FAutoRestore write FAutoRestore default true;
    property OnEvent: TLfsButtonEvent read FOnEvent write FOnEvent;
    property OnClick: TLfsUIClickEvent read FOnClick write FOnClick;
    property OnType: TLfsUITypeEvent read FOnType write FOnType;
    property OnClear: TLfsUIConnectionEvent read FOnClear write FOnClear;
    property OnRequest: TLfsUIConnectionEvent read FOnRequest write FOnRequest;
  end;

  // What LFS shows of each ClickID on one connection (or on every one, 255), so that it is
  // sent only what changed
  TLfsUIShown = class
  private
    FShape: array[0..CLICKID_MAX] of string; // place, size, style, type-in, inst; '' for none
    FText: array[0..CLICKID_MAX] of string; // text and caption
  public
    // Nothing shown: LFS took the buttons away (a disconnect, SHIFT+B or SHIFT+I)
    procedure Clear;
    // Has the connection show Buttons (TLfsButton, one per ClickID) and no others of those it
    // was given before: deletes those gone, sends those that changed, and only the text of
    // those whose text or caption alone changed
    procedure Show(UI: TLfsUI; UCID: Byte; Buttons: TList);
  end;

  // A value for a {name} placeholder that a list does not have: true when there is one
  TLfsPlaceholderLookup = function(const Name: string; var Value: string): boolean of object;

const
  LfsButtonColorNames: array[TLfsButtonColor] of string = ('lightgrey', 'title',
    'unselected', 'selected', 'ok', 'cancel', 'text', 'unavailable');
  LfsButtonAlignNames: array[TLfsButtonAlign] of string = ('center', 'left', 'right');
  // The text colours of the buttons (ISB_C1, ISB_C2, ISB_C4) as LFS draws them, the same on
  // every background (measured on its screen)
  LfsButtonColors: array[TLfsButtonColor] of TColor = ($00C9C9C9, $0056FFDB, $00000000,
    $00FFFFFF, $004BB476, $001C62D3, $00000000, $00707272);
  LfsUIScreenUnits = 200; // LFS places buttons on a 200 x 200 grid
  // The attributes of an <element> naming its handlers (SendUI, Managed) or actions (TLfsUIProject)
  LfsUIOnClickAttr = 'onclick';
  LfsUIOnTypeAttr = 'ontype';

// Where LFS puts its button grid on a screen of Width x Height pixels: ScaleX, ScaleY pixels
// per unit across and down, unit 0 OffsetX pixels from the left. The units span the height,
// and the width up to that of a 16:9 area, centred.
procedure LfsUIScreenScale(Width, Height: Double; var ScaleX, ScaleY, OffsetX: Double);

// Template with each {name} replaced by its value: from Values (name=value, any case), else
// from Lookup; a name neither has stays as it is written
function LfsExpandPlaceholders(const Template: string; Values: TStrings;
  Lookup: TLfsPlaceholderLookup = nil): string;

// The packet (IS_BTN) that shows a button on the screen of a connection, 255: of every one
function LfsButtonPacket(Button: TLfsButton; UCID: Byte): AnsiString;

// The value of name=value in List (any case of the name); false when List has none
function LfsFindValue(List: TStrings; const Name: string; var Value: string): boolean;

// An XML attribute; empty when the node has none
function LfsAttr(Node: IXMLNode; const Name: string): string;
// An XML attribute that is true for 1, true or yes; Default when the node has none
function LfsAttrBool(Node: IXMLNode; const Name: string; Default: boolean): boolean;
// An empty XML document whose nodes are written indented
function LfsNewXMLDocument: IXMLDocument;
// Doc as XML 1.0 in UTF-8: the bytes of its file
function LfsXMLBytes(Doc: IXMLDocument): AnsiString;
// Saves Doc to a file (LfsWriteFile: at once, the old one kept as Backup when that is given)
procedure LfsSaveXMLDocument(Doc: IXMLDocument; const FileName: string; const Backup: string = '');

// The lowest ClickID from First that is not in Used; -1 when every one is
function LfsFreeClickID(const Used: TLfsUIClickIDs; First: Integer = 0): Integer;

// The mouse button and the keys of a click as CFlags of IS_BTC; and these as a text, as in 'right+ctrl'
function LfsClickFlags(Right, Ctrl, Shift: boolean): Byte;
function LfsClickFlagsText(CFlags: Byte): string;
// What LFS tells of a click on Button on the screen of UCID, and of a Text (LFS's, each ^ of it a letter) typed in it, as
// much as it takes. An exception for one that is not to click, or not to type in
function LfsButtonClick(Button: TLfsButton; UCID, CFlags: Byte): IS_BTC;
function LfsButtonTyped(Button: TLfsButton; UCID: Byte; const Text: string): IS_BTT;

// The published method Name of the owner of Component (the form), as an event handler;
// nil for no name, raising ELfsUI for one the owner does not have
function LfsOwnerMethod(Component: TComponent; const Name: string): TMethod;

implementation

uses
  XMLDoc;

procedure LfsUIScreenScale(Width, Height: Double; var ScaleX, ScaleY, OffsetX: Double);
begin
  ScaleY := Height / LfsUIScreenUnits;
  ScaleX := Min(Width / LfsUIScreenUnits, ScaleY * 16 / 9);
  OffsetX := (Width - LfsUIScreenUnits * ScaleX) / 2;
end;

// A button function packet
function BFNPacket(SubT, ClickID, ClickMax, UCID: Byte): IS_BFN;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.ReqI := 1;
  Result.SubT := SubT;
  Result.UCID := UCID;
  Result.ClickID := ClickID;
  Result.ClickMax := ClickMax;
end;

function LfsExpandPlaceholders(const Template: string; Values: TStrings;
  Lookup: TLfsPlaceholderLookup = nil): string;

  function ValueOf(Name: string; var Value: string): boolean;
  begin
    Name := Trim(Name);
    Result := Assigned(Values) and LfsFindValue(Values, Name, Value);
    if not Result and Assigned(Lookup) then Result := Lookup(Name, Value);
  end;

var
  i, j: Integer;
  Value: string;
begin
  Result := '';
  i := 1;
  while i <= Length(Template) do
    begin
      if Template[i] = '{' then
        begin
          j := i + 1;
          while (j <= Length(Template)) and (Template[j] <> '{') and (Template[j] <> '}') do
            Inc(j);
          if (j <= Length(Template)) and (Template[j] = '}') and
            ValueOf(Copy(Template, i + 1, j - i - 1), Value) then
            begin
              Result := Result + Value;
              i := j + 1;
              continue;
            end;
        end;
      Result := Result + Template[i];
      Inc(i);
    end;
end;

// Args: name, value pairs; a name may be written with its braces, and anything from an '='
// on is left out
function ReplacePlaceholders(const Template: string; const Args: array of variant): string;
var
  i: Integer;
  Name: string;
  Values: TStringList;
begin
  if Odd(Length(Args)) then
    raise Exception.Create('Args array must have an even number of elements');
  Values := TStringList.Create;
  try
    for i := 0 to Length(Args) div 2 - 1 do
      begin
        Name := VarToStr(Args[i * 2]);
        if Pos('=', Name) > 0 then Name := Copy(Name, 1, Pos('=', Name) - 1);
        Name := Trim(Name);
        if (Name <> '') and (Name[1] = '{') then Delete(Name, 1, 1);
        if (Name <> '') and (Name[Length(Name)] = '}') then Delete(Name, Length(Name), 1);
        Values.Add(Trim(Name) + '=' + VarToStr(Args[i * 2 + 1]));
      end;
    Result := LfsExpandPlaceholders(Template, Values);
  finally
    Values.Free;
  end;
end;

function LfsClickFlags(Right, Ctrl, Shift: boolean): Byte;
begin
  if Right then Result := ISB_RMB else Result := ISB_LMB;
  if Ctrl then Result := Result or ISB_CTRL;
  if Shift then Result := Result or ISB_SHIFT;
end;

function LfsClickFlagsText(CFlags: Byte): string;
begin
  if CFlags and ISB_RMB <> 0 then Result := 'right' else Result := 'left';
  if CFlags and ISB_CTRL <> 0 then Result := Result + '+ctrl';
  if CFlags and ISB_SHIFT <> 0 then Result := Result + '+shift';
end;

function LfsButtonClick(Button: TLfsButton; UCID, CFlags: Byte): IS_BTC;
begin
  if not Button.Clickable then raise Exception.CreateFmt('Button %d is not one to click', [Button.ClickID]);
  FillChar(Result, SizeOf(Result), 0);
  Result.Size := SizeOf(Result) div 4;
  Result._Type := ISP_BTC;
  Result.ReqI := Button.ReqI;
  Result.UCID := UCID;
  Result.ClickID := Button.ClickID;
  Result.CFlags := CFlags;
end;

function LfsButtonTyped(Button: TLfsButton; UCID: Byte; const Text: string): IS_BTT;
begin
  if Button.MaxChars = 0 then raise Exception.CreateFmt('Button %d is not one to type in', [Button.ClickID]);
  FillChar(Result, SizeOf(Result), 0);
  Result.Size := SizeOf(Result) div 4;
  Result._Type := ISP_BTT;
  Result.ReqI := Button.ReqI;
  Result.UCID := UCID;
  Result.ClickID := Button.ClickID;
  Result.TypeIn := Button.TypeIn;
  LfsSetStr(Result.Text, LfsToLiteral(LfsFromWide(Copy(LfsTextToWide(Text), 1, Button.MaxChars))));
end;

function LfsOwnerMethod(Component: TComponent; const Name: string): TMethod;
begin
  Result.Data := Component.Owner;
  Result.Code := nil;
  if Name = '' then exit;
  if Assigned(Component.Owner) then
    Result.Code := Component.Owner.MethodAddress(Name);
  if Result.Code = nil then
    raise ELfsUI.CreateFmt('%s: the owner has no published method %s', [Component.Name, Name]);
end;

procedure CheckClickID(ClickID: Byte);
begin
  if ClickID > CLICKID_MAX then
    raise ELfsUI.CreateFmt('Button ClickID %d is above %d', [ClickID, CLICKID_MAX]);
end;

procedure SetBits(var Field: Byte; Mask: Byte; Value: boolean);
begin
  if Value then
    Field := Field or Mask
  else
    Field := Field and not Mask;
end;

// Text field of an IS_BTN (LFS text, LfsSetStr): a caption goes ahead of the text between two zeros
function ButtonText(Button: TLfsButton): string;
begin
  Result := Button.Text;
  if Button.Caption <> '' then
    Result := #0 + Button.Caption + #0 + Result;
end;

function LfsFindValue(List: TStrings; const Name: string; var Value: string): boolean;
var
  i: Integer;
begin
  i := List.IndexOfName(Name);
  Result := i >= 0;
  if Result then Value := List.ValueFromIndex[i];
end;

function LfsAttr(Node: IXMLNode; const Name: string): string;
begin
  if Node.HasAttribute(Name) then
    Result := Node.Attributes[Name]
  else
    Result := '';
end;

function AttrInt(Node: IXMLNode; const Name: string; Default: Integer): Integer;
begin
  Result := StrToIntDef(LfsAttr(Node, Name), Default);
end;

function LfsNewXMLDocument: IXMLDocument;
begin
  Result := TXMLDocument.Create(nil);
  Result.Options := Result.Options + [doNodeAutoIndent];
end;

function LfsXMLBytes(Doc: IXMLDocument): AnsiString;
var
  Stream: TMemoryStream;
begin
  Doc.Version := '1.0';
  Doc.Encoding := 'UTF-8';
  Stream := TMemoryStream.Create;
  try
    Doc.SaveToStream(Stream);
    SetString(Result, PAnsiChar(Stream.Memory), Stream.Size);
  finally
    Stream.Free;
  end;
end;

procedure LfsSaveXMLDocument(Doc: IXMLDocument; const FileName, Backup: string);
begin
  LfsWriteFile(FileName, LfsXMLBytes(Doc), Backup);
end;

function LfsFreeClickID(const Used: TLfsUIClickIDs; First: Integer = 0): Integer;
var
  i: Integer;
begin
  for i := First to CLICKID_MAX do
    if not (i in Used) then
      begin
        Result := i;
        exit;
      end;
  Result := -1;
end;

function LfsAttrBool(Node: IXMLNode; const Name: string; Default: boolean): boolean;
var
  Value: string;
begin
  if not Node.HasAttribute(Name) then
    begin
      Result := Default;
      exit;
    end;
  Value := LowerCase(LfsAttr(Node, Name));
  Result := (Value = '1') or (Value = 'true') or (Value = 'yes');
end;

// A colour by its name (LfsButtonColorNames) or its number
function ColorOf(const Value: string): TLfsButtonColor;
var
  i: Integer;
begin
  i := LfsNameIndex(Value, LfsButtonColorNames);
  if i >= 0 then
    Result := TLfsButtonColor(i)
  else
    Result := TLfsButtonColor(StrToIntDef(Value, 0) and ISB_COLOR);
end;

{ TLfsButton }

constructor TLfsButton.Create(FreeOnSend: boolean);
begin
  inherited Create;
  FFreeOnSend := FreeOnSend;
  FReqI := 1;
end;

procedure TLfsButton.Assign(Source: TLfsButton);
begin
  FClickID := Source.FClickID;
  FLeft := Source.FLeft;
  FTop := Source.FTop;
  FWidth := Source.FWidth;
  FHeight := Source.FHeight;
  FStyle := Source.FStyle;
  FTypeIn := Source.FTypeIn;
  FInst := Source.FInst;
  FReqI := Source.FReqI;
  FText := Source.FText;
  FCaption := Source.FCaption;
  FTag := Source.FTag;
end;

procedure TLfsButton.ReadXML(Node: IXMLNode; const Args: array of Variant);
var
  i: Integer;
begin
  ClickID := AttrInt(Node, 'id', 0);
  Left := AttrInt(Node, 'left', 0) div 2;
  Top := AttrInt(Node, 'top', 0) div 2;
  Width := AttrInt(Node, 'width', 0) div 2;
  Height := AttrInt(Node, 'height', 0) div 2;
  Style := AttrInt(Node, 'bstyle', 0);
  Text := ReplacePlaceholders(LfsAttr(Node, 'text'), Args);
  TypeIn := AttrInt(Node, 'typein', 0);
  Caption := ReplacePlaceholders(LfsAttr(Node, 'caption'), Args);
  Inst := AttrInt(Node, 'inst', 0);
  ReqI := AttrInt(Node, 'reqi', 1);
  Tag := AttrInt(Node, 'tag', 0);
  if Node.HasAttribute('color') then
    Color := ColorOf(LfsAttr(Node, 'color'));
  // Another value (such as a number) leaves the alignment of bstyle
  i := LfsNameIndex(LfsAttr(Node, 'align'), LfsButtonAlignNames);
  if i >= 0 then Align := TLfsButtonAlign(i);
  Clickable := LfsAttrBool(Node, 'click', Clickable);
  Light := LfsAttrBool(Node, 'light', Light);
  Dark := LfsAttrBool(Node, 'dark', Dark);
  InitText := LfsAttrBool(Node, 'inittext', InitText);
  AlwaysOn := LfsAttrBool(Node, 'alwayson', AlwaysOn);
end;

procedure TLfsButton.WriteXML(Node: IXMLNode);
begin
  Node.Attributes['id'] := ClickID;
  Node.Attributes['left'] := Left * 2;
  Node.Attributes['top'] := Top * 2;
  Node.Attributes['width'] := Width * 2;
  Node.Attributes['height'] := Height * 2;
  Node.Attributes['bstyle'] := Style;
  if Text <> '' then Node.Attributes['text'] := Text;
  if TypeIn <> 0 then Node.Attributes['typein'] := TypeIn;
  if Caption <> '' then Node.Attributes['caption'] := Caption;
  if Inst <> 0 then Node.Attributes['inst'] := Inst;
  if ReqI <> 1 then Node.Attributes['reqi'] := ReqI;
  if Tag <> 0 then Node.Attributes['tag'] := Tag;
end;

{ TLfsShownButton }

constructor TLfsShownButton.Create(ClickID, UCID: Byte);
begin
  inherited Create(false);
  Self.ClickID := ClickID;
  FUCID := UCID;
end;

{ TLfsShownButtons }

procedure TLfsShownButtons.Notify(Ptr: Pointer; Action: TListNotification);
begin
  if Action = lnAdded then
    FPlaces[TLfsShownButton(Ptr).UCID, TLfsShownButton(Ptr).ClickID] := Ptr
  else
    FPlaces[TLfsShownButton(Ptr).UCID, TLfsShownButton(Ptr).ClickID] := nil;
  inherited;
end;

function TLfsShownButtons.Shown(UCID: Byte; ClickID: Integer): TLfsShownButton;
begin
  if (ClickID < 0) or (ClickID > High(Byte)) then Result := nil else Result := FPlaces[UCID, ClickID];
end;

// Without a size only the text of a button shown changes
procedure TLfsShownButtons.Take(const Packet; Len: Integer);
var
  Button: TLfsShownButton;
  Bytes: AnsiString;
  Caption, Text: string;
begin
  case TLfsBuffer(Packet)[1] of
    ISP_BFN:
      with IS_BFN(Packet) do
        case SubT of
          BFN_DEL_BTN: TakeAway(UCID, ClickID, Max(ClickID, ClickMax));
          BFN_CLEAR: TakeAway(UCID);
        end;
    ISP_BTN:
      with IS_BTN(Packet) do
        begin
          SetString(Bytes, PAnsiChar(@TLfsBuffer(Packet)[SizeOf(IS_BTN)]), Len - SizeOf(IS_BTN));
          LfsButtonText(Bytes, Caption, Text);
          Button := Shown(UCID, ClickID);
          if (Button = nil) or (W <> 0) or (H <> 0) then
            begin
              if Button = nil then
                begin
                  Button := TLfsShownButton.Create(ClickID, UCID);
                  Add(Button);
                end;
              Button.Style := BStyle;
              Button.TypeIn := TypeIn;
              Button.Left := L;
              Button.Top := T;
              Button.Width := W;
              Button.Height := H;
            end;
          Button.Caption := Caption;
          Button.Text := Text;
          Button.ReqI := ReqI;
        end;
  end;
end;

procedure TLfsShownButtons.TakeAway(UCID, First, Last: Byte);
var
  Button: TLfsShownButton;
  i: Integer;
begin
  for i := Count - 1 downto 0 do
    begin
      Button := TLfsShownButton(Items[i]);
      if Button.BelongsTo(UCID) and (Button.ClickID >= First) and (Button.ClickID <= Last) then Delete(i);
    end;
end;

{ TLfsButton }
function TLfsButton.BelongsTo(UCID: Byte): boolean;
begin
  Result := (UCID = 255) or (FUCID = UCID);
end;

function TLfsButton.ShownOn(UCID: Byte): boolean;
begin
  Result := (FUCID = UCID) or (FUCID = 255);
end;

function TLfsButton.GetColor: TLfsButtonColor;
begin
  Result := TLfsButtonColor(FStyle and ISB_COLOR);
end;

procedure TLfsButton.SetColor(const Value: TLfsButtonColor);
begin
  FStyle := (FStyle and not ISB_COLOR) or Ord(Value);
end;

function TLfsButton.GetAlign: TLfsButtonAlign;
begin
  if FStyle and ISB_LEFT <> 0 then
    Result := baLeft
  else if FStyle and ISB_RIGHT <> 0 then
    Result := baRight
  else
    Result := baCenter;
end;

procedure TLfsButton.SetAlign(const Value: TLfsButtonAlign);
begin
  SetBits(FStyle, ISB_LEFT, Value = baLeft);
  SetBits(FStyle, ISB_RIGHT, Value = baRight);
end;

function TLfsButton.GetStyleFlag(const Index: Integer): boolean;
begin
  Result := FStyle and Index <> 0;
end;

procedure TLfsButton.SetStyleFlag(const Index: Integer; const Value: boolean);
begin
  SetBits(FStyle, Index, Value);
end;

function TLfsButton.GetMaxChars: Byte;
begin
  Result := FTypeIn and not TYPEIN_INIT;
end;

procedure TLfsButton.SetMaxChars(const Value: Byte);
begin
  FTypeIn := (FTypeIn and TYPEIN_INIT) or Min(Value, TYPEIN_MAX);
end;

function TLfsButton.GetInitText: boolean;
begin
  Result := FTypeIn and TYPEIN_INIT <> 0;
end;

procedure TLfsButton.SetInitText(const Value: boolean);
begin
  SetBits(FTypeIn, TYPEIN_INIT, Value);
end;

function TLfsButton.GetAlwaysOn: boolean;
begin
  Result := FInst and INST_ALWAYS_ON <> 0;
end;

procedure TLfsButton.SetAlwaysOn(const Value: boolean);
begin
  SetBits(FInst, INST_ALWAYS_ON, Value);
end;

function TLfsButton.ManagedUI: TLfsUI;
begin
  if FUI = nil then
    raise ELfsUI.Create('The button is not kept by a TLfsUI: send it with TLfsUI.SendBTN');
  Result := FUI;
end;

procedure TLfsButton.Send;
begin
  ManagedUI.SendBTN(Self, FUCID);
end;

procedure TLfsButton.SendText;
begin
  ManagedUI.SendText(FClickID, FText, FUCID);
end;

procedure TLfsButton.Delete;
begin
  // Frees this button
  ManagedUI.DeleteButton(FClickID, FUCID);
end;

{ TLfsUI }

constructor TLfsUI.Create(AOwner: TComponent);
begin
  inherited;
  FButtons := TList.Create;
  FAutoRestore := true;
end;

destructor TLfsUI.Destroy;
begin
  if Assigned(FButtons) then
    RemoveButtons(255, 0, 255);
  FreeAndNil(FButtons);
  inherited;
end;

function TLfsUI.CreateButton(FreeOnSend: boolean; ClickID: Byte; Left, Top, Width,
  Height: Byte; Style: Byte; Text: string = ''; TypeIn: byte = 0): TLfsButton;
begin
  Result := TLfsButton.Create(FreeOnSend);
  Result.ClickID := ClickID;
  Result.Left := Left;
  Result.Top := Top;
  Result.Width := Width;
  Result.Height := Height;
  Result.Style := Style;
  Result.Text := Text;
  Result.TypeIn := TypeIn;
end;

function LfsButtonPacket(Button: TLfsButton; UCID: Byte): AnsiString;
var
  Buffer: packed record
    Packet: IS_BTN;
    Text: array[0..BTN_TEXT_SIZE - 1] of AnsiChar; // zero terminated
  end;
  Len: Integer;
begin
  FillChar(Buffer, SizeOf(Buffer), 0);
  // Text plus its terminating zero, padded to a multiple of 4 bytes
  Len := SizeOf(IS_BTN) + (LfsSetStr(Buffer.Text, ButtonText(Button)) + 1 + 3) and not 3;
  Buffer.Packet.Size := Len div 4;
  Buffer.Packet._Type := ISP_BTN;
  // LFS returns ReqI in IS_BTC and IS_BTT and needs it non-zero
  Buffer.Packet.ReqI := Max(Button.ReqI, 1);
  Buffer.Packet.UCID := UCID;
  Buffer.Packet.ClickID := Button.ClickID;
  Buffer.Packet.Inst := Button.Inst;
  Buffer.Packet.BStyle := Button.Style;
  Buffer.Packet.TypeIn := Button.TypeIn;
  Buffer.Packet.L := Button.Left;
  Buffer.Packet.T := Button.Top;
  Buffer.Packet.W := Button.Width;
  Buffer.Packet.H := Button.Height;
  SetString(Result, PAnsiChar(@Buffer), Len);
end;

procedure TLfsUI.SendBTN(Button: TLfsButton; UCID: Byte);
var
  Packet: AnsiString;
begin
  try
    CheckClickID(Button.ClickID);
    Packet := LfsButtonPacket(Button, UCID);
    if Assigned(Game) then Game.Send(ISP_BTN, PAnsiChar(Packet)^, Length(Packet));
  finally
    if Button.FreeOnSend then Button.Free;
  end;
end;

// Zero width and height: LFS changes only the text of the button with this ClickID
procedure TLfsUI.SendText(ClickID: Byte; const Text: string; UCID: Byte);
var
  i: Integer;
  Button: TLfsButton;
  Caption: string;
begin
  Caption := '';
  for i := 0 to FButtons.Count - 1 do
    begin
      Button := FButtons[i];
      if (Button.ClickID = ClickID) and Button.BelongsTo(UCID) then
        begin
          Button.Text := Text;
          // The caption is part of the text field
          Caption := Button.Caption;
        end;
    end;
  PostText(ClickID, Text, Caption, UCID);
end;

// The packet only: a button of no size changes the text (and caption) of the one shown
procedure TLfsUI.PostText(ClickID: Byte; const Text, Caption: string; UCID: Byte);
var
  Update: TLfsButton;
begin
  Update := CreateButton(true, ClickID, 0, 0, 0, 0, 0, Text);
  Update.Caption := Caption;
  SendBTN(Update, UCID);
end;

// Layout of buttons in XML: an <element> per button, anywhere in the document. Position
// and size are in half units (0 - 400). Attributes: id, left, top, width, height, text,
// bstyle, typein, caption, inst, reqi, tag and, applied over bstyle, typein and inst:
// color (a name of LfsButtonColorNames or 0 - 7), align (left, center, right), click,
// light, dark, inittext, alwayson (1, true or yes). Text and caption take the {name}
// placeholders of Args (name, value pairs). Managed: the buttons are kept as by Add, with
// onclick and ontype naming published methods of the owner (a form) as their handlers.
procedure TLfsUI.SendUI(const Xml: string; const Args: array of Variant; UCID: Byte;
  Managed: boolean = false);

  procedure ReadEvents(Button: TLfsButton; Node: IXMLNode);
  var
    Click: TLfsButtonClickEvent;
    Typed: TLfsButtonTypeEvent;
  begin
    TMethod(Click) := LfsOwnerMethod(Self, LfsAttr(Node, LfsUIOnClickAttr));
    TMethod(Typed) := LfsOwnerMethod(Self, LfsAttr(Node, LfsUIOnTypeAttr));
    Button.OnClick := Click;
    Button.OnType := Typed;
  end;

  procedure Enumerate(Node: IXMLNode);
  var
    i: Integer;
    Button: TLfsButton;
  begin
    if Node.NodeName = 'element' then
      begin
        Button := TLfsButton.Create(true);
        try
          Button.ReadXML(Node, Args);
          if Managed then
            begin
              ReadEvents(Button, Node);
              Keep(Button, UCID);
            end;
        except
          Button.Free;
          raise;
        end;
        SendBTN(Button, UCID);
      end;
    for i := 0 to Node.ChildNodes.Count - 1 do
      Enumerate(Node.ChildNodes[i]);
  end;

var
  XMLDoc: IXMLDocument;
  XMLStream: TStringStream;
  RootNode: IXMLNode;
begin
  XMLDoc := TXMLDocument.Create(nil);
  try
    XMLStream := TStringStream.Create(Xml);
    try
      XMLStream.Position := 0;
      XMLDoc.LoadFromStream(XMLStream);
      RootNode := XMLDoc.DocumentElement;
      if Assigned(RootNode) then Enumerate(RootNode);
    finally
      XMLStream.Free;
    end;
  finally
    XMLDoc := nil;
  end;
end;

// The packet only, the managed buttons untouched
procedure TLfsUI.PostBFN(SubT: Byte; ClickID: Byte; ClickMax: Byte; UCID: Byte);
var
  Packet: IS_BFN;
begin
  Packet := BFNPacket(SubT, ClickID, ClickMax, UCID);
  if Assigned(Game) then
    Game.Send(ISP_BFN, Packet, SizeOf(Packet));
end;

procedure TLfsUI.SendBFN(SubT: Byte; ClickID: Byte;
  ClickMax: Byte; UCID: Byte);
begin
  PostBFN(SubT, ClickID, ClickMax, UCID);
  // The managed buttons follow the screen; ClickMax counts when above ClickID
  case SubT of
    BFN_DEL_BTN: RemoveButtons(UCID, ClickID, Max(ClickID, ClickMax));
    BFN_CLEAR: RemoveButtons(UCID, 0, 255);
  end;
end;

procedure TLfsUI.DeleteButton(ClickID: Byte; UCID: Byte);
begin
  SendBFN(BFN_DEL_BTN, ClickID, 0, UCID);
end;

procedure TLfsUI.DeleteButtons(ClickID, ClickMax: Byte; UCID: Byte);
begin
  SendBFN(BFN_DEL_BTN, ClickID, ClickMax, UCID);
end;

procedure TLfsUI.ClearButtons(UCID: Byte);
begin
  SendBFN(BFN_CLEAR, 0, 0, UCID);
end;

procedure TLfsUI.HideButtons(UCID: Byte);
begin
  PostBFN(BFN_CLEAR, 0, 0, UCID);
end;

procedure TLfsUI.RequestButtons(UCID: Byte);
var
  Packet: IS_BFN;
begin
  if Game = nil then exit;
  Packet := BFNPacket(BFN_REQUEST, 0, 0, UCID);
  Game.Deliver(ISP_BFN, Packet, SizeOf(Packet));
end;

function TLfsUI.Connected: boolean;
begin
  Result := Assigned(Game) and Game.Active;
end;

// A managed button: kept until it is deleted, its connection leaves (IS_CNL) or Game
// disconnects (local and all-connection buttons stay and are shown again on connecting,
// with AutoRestore). Replaces the managed button with this ClickID on the connection. Not
// sent: set it up, then call its Send.
function TLfsUI.Add(UCID, ClickID: Byte; Left, Top, Width, Height: Byte; Style: Byte;
  const Text: string = ''; TypeIn: Byte = 0): TLfsButton;
begin
  CheckClickID(ClickID);
  Result := CreateButton(false, ClickID, Left, Top, Width, Height, Style, Text, TypeIn);
  Keep(Result, UCID);
end;

procedure TLfsUI.Keep(Button: TLfsButton; UCID: Byte);
begin
  CheckClickID(Button.ClickID);
  RemoveButtons(UCID, Button.ClickID, Button.ClickID);
  Button.FreeOnSend := false;
  Button.FUI := Self;
  Button.FUCID := UCID;
  FButtons.Add(Button);
end;

// The managed button a click or text of the connection belongs to: its own, else the one
// shown on every connection
function TLfsUI.Find(UCID, ClickID: Byte): TLfsButton;
var
  i: Integer;
  Button: TLfsButton;
begin
  Result := nil;
  for i := 0 to FButtons.Count - 1 do
    begin
      Button := FButtons[i];
      if Button.ClickID <> ClickID then continue;
      if Button.FUCID = UCID then
        begin
          Result := Button;
          exit;
        end;
      if Button.FUCID = 255 then
        Result := Button;
    end;
end;

// The first ClickID from First that no managed button uses on the connection (255: on
// any); -1 when every one is used
function TLfsUI.FreeClickID(UCID: Byte; First: Byte = 0): Integer;
var
  Used: TLfsUIClickIDs;
  i: Integer;
  Button: TLfsButton;
begin
  Used := [];
  for i := 0 to FButtons.Count - 1 do
    begin
      Button := FButtons[i];
      if (UCID = 255) or Button.ShownOn(UCID) then
        Include(Used, Button.ClickID);
    end;
  Result := LfsFreeClickID(Used, First);
end;

// Shows the managed buttons of the connection again, with those of every connection;
// 255: every managed button on its own connection
procedure TLfsUI.SendButtons(UCID: Byte);
var
  i: Integer;
  Button: TLfsButton;
begin
  for i := 0 to FButtons.Count - 1 do
    begin
      Button := FButtons[i];
      if UCID = 255 then
        SendBTN(Button, Button.FUCID)
      else if Button.ShownOn(UCID) then
        SendBTN(Button, UCID);
    end;
end;

// Frees the managed buttons from ClickID to ClickMax of the connection (255: of every one)
procedure TLfsUI.RemoveButtons(UCID, ClickID, ClickMax: Byte);
var
  i: Integer;
  Button: TLfsButton;
begin
  for i := FButtons.Count - 1 downto 0 do
    begin
      Button := FButtons[i];
      if Button.BelongsTo(UCID) and (Button.ClickID >= ClickID) and (Button.ClickID <= ClickMax) then
        begin
          FButtons.Delete(i);
          Button.Free;
        end;
    end;
end;

function TLfsUI.GetButton(Index: Integer): TLfsButton;
begin
  Result := FButtons[Index];
end;

function TLfsUI.GetButtonCount: Integer;
begin
  Result := FButtons.Count;
end;

procedure TLfsUI.ProcessBFN(const Packet: IS_BFN);
begin
  case Packet.SubT of
    // SHIFT+I (host buttons) or SHIFT+B (local buttons) took them off the screen
    BFN_USER_CLEAR:
      if Assigned(FOnClear) then FOnClear(Self, Packet.UCID);
    // SHIFT+I or SHIFT+B while no buttons are on the screen
    BFN_REQUEST:
      begin
        if FAutoRestore then SendButtons(Packet.UCID);
        if Assigned(FOnRequest) then FOnRequest(Self, Packet.UCID);
      end;
  end;
end;

// A handler may delete the button, so only the packet is used after it
procedure TLfsUI.ProcessBTC(const Packet: IS_BTC);
var
  Button: TLfsButton;
begin
  Button := Find(Packet.UCID, Packet.ClickID);
  if Assigned(Button) and Assigned(Button.OnClick) then
    Button.OnClick(Button, Packet.UCID, Packet.CFlags);
  if Assigned(FOnClick) then
    FOnClick(Self, Packet.UCID, Packet.ClickID, Packet.CFlags, Packet.ReqI);
  if Assigned(FOnEvent) then
    FOnEvent(Self, Packet.ClickID, Packet.CFlags, '');
end;

procedure TLfsUI.ProcessBTT(const Packet: IS_BTT);
var
  Button: TLfsButton;
  Text: string;
begin
  Text := LfsStr(Packet.Text);
  Button := Find(Packet.UCID, Packet.ClickID);
  if Assigned(Button) and Assigned(Button.OnType) then
    Button.OnType(Button, Packet.UCID, Text);
  if Assigned(FOnType) then
    FOnType(Self, Packet.UCID, Packet.ClickID, Text, Packet.ReqI);
  if Assigned(FOnEvent) then
    FOnEvent(Self, Packet.ClickID, 0, Text);
end;

procedure TLfsUI.GamePacket(const Packet);
var
  Connection: Byte;
begin
  case TByteArray(Packet)[1] of
    // Disconnected: LFS took the buttons away; the next connection ids mean other people
    ISP_NONE:
      for Connection := 1 to 254 do
        RemoveButtons(Connection, 0, CLICKID_MAX);
    ISP_VER:
      if FAutoRestore then SendButtons(255);
    // A new connection (not a reply to TINY_NCN) gets the buttons of every connection
    ISP_NCN:
      if FAutoRestore and (IS_NCN(Packet).ReqI = 0) then
        SendButtons(IS_NCN(Packet).UCID);
    ISP_CNL: RemoveButtons(IS_CNL(Packet).UCID, 0, CLICKID_MAX);
    ISP_BFN: ProcessBFN(IS_BFN(Packet));
    ISP_BTC: ProcessBTC(IS_BTC(Packet));
    ISP_BTT: ProcessBTT(IS_BTT(Packet));
  end;
  if Assigned(FOnPacket) then FOnPacket(Packet);
end;

procedure TLfsUI.GameNotice(Notice: TLfsGameNotice; Data: Pointer);
begin
end;

function TLfsUI.GameNeeds: TLfsGameNeeds;
begin
  Result := [];
end;

procedure TLfsUI.SetGame(const Value: TLfsBaseGame);
begin
  LfsFollowGame(Self, FGame, Value);
  FGame := Value;
end;

procedure TLfsUI.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FGame) then FGame := nil;
end;

{ TLfsUIShown }

procedure TLfsUIShown.Clear;
var
  i: Integer;
begin
  for i := 0 to CLICKID_MAX do
    begin
      FShape[i] := '';
      FText[i] := '';
    end;
end;

procedure TLfsUIShown.Show(UI: TLfsUI; UCID: Byte; Buttons: TList);
var
  Shape, Text: array[0..CLICKID_MAX] of string;
  i, First: Integer;
  Button: TLfsButton;
begin
  for i := 0 to Buttons.Count - 1 do
    begin
      Button := Buttons[i];
      CheckClickID(Button.ClickID);
      Shape[Button.ClickID] := Format('%d,%d,%d,%d,%d,%d,%d', [Button.Left, Button.Top,
        Button.Width, Button.Height, Button.Style, Button.TypeIn, Button.Inst]);
      Text[Button.ClickID] := Button.Text + #0 + Button.Caption;
    end;
  // The buttons gone, a run of ClickIDs in one packet
  i := 0;
  while i <= CLICKID_MAX do
    begin
      if (FShape[i] <> '') and (Shape[i] = '') then
        begin
          First := i;
          while (i < CLICKID_MAX) and (FShape[i + 1] <> '') and (Shape[i + 1] = '') do
            Inc(i);
          UI.DeleteButtons(First, i, UCID);
        end;
      Inc(i);
    end;
  for i := 0 to Buttons.Count - 1 do
    begin
      Button := Buttons[i];
      if FShape[Button.ClickID] <> Shape[Button.ClickID] then
        UI.SendBTN(Button, UCID)
      else if FText[Button.ClickID] <> Text[Button.ClickID] then
        UI.PostText(Button.ClickID, Button.Text, Button.Caption, UCID);
    end;
  for i := 0 to CLICKID_MAX do
    begin
      FShape[i] := Shape[i];
      FText[i] := Text[i];
    end;
end;

end.
