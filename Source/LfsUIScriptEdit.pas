{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIScriptEdit;

{$INCLUDE .\LfsDefines.inc}

// TLfsUIScriptEdit: a JavaScript editor (LfsUI Studio's script editor) on Scintilla: the control is
// the Scintilla window (LfsScriptEdit.dll beside the program, Scintilla with Lexilla's cpp lexer, built by
// External\ScriptEdit\build.ps1; loaded when the first editor is made). The cpp lexer colours the code as SyntaxHighlight
// says: keywords, strings (backquoted too), comments, numbers and Names (the host's functions,
// which a script calls); the rest is the Font.
// - The text is UTF-8 in Scintilla; Text converts it (LfsToUtf8, LfsFromUtf8); Lines gives it as
//   lines, SelStart and SelLength the selection in characters. Undo, the wheel, paste and the
//   clipboard are Scintilla's; FindText searches with Scintilla's search, SelText is the selection's text.
// - Margins: line numbers, and symbols: a click toggles a breakpoint (ToggleBreakpoint,
//   GetBreakpoints, OnBreakpointsChange; one switched off, SetBreakpointEnabled, is a ring).
//   Without Breakpoints a click sets none.
//   Markers for a breakpoint's line, the line a pause stopped at (ExecLine) and an error's line
//   (ErrorLine). Then the folds: blocks ({ ... }) and /* ... */
//   comments of several lines fold with a click on their box (Scintilla's own; runs of // lines do
//   not fold), or all at once (FoldAll); a line marked or gone to is unfolded.
// - RightMargin: a light vertical line after that many columns (Scintilla's edge line). TabWidth and UseTabs: an
//   indent level's columns, typed as spaces or tabs.
// - Zoom: the text larger or smaller than the Font; Ctrl+wheel changes it too (Scintilla's own).
// - Completion: Ctrl+Space, or by itself after CompletionChars letters of a word or after a dot,
//   lists JavaScript's keywords, global functions and objects, Names, the names of Signatures and
//   the script's own words; after a dot the members of what is before it (OnMembers, else
//   JavaScript's built-in objects' or the methods of its values, JsBuiltins). Typing a call's '('
//   shows its signatures, one per line (Signatures, the script's own function's, found as Go to a definition does, or
//   JavaScript's: 'Math.max(...values)', and for a value's method, whose kind is not known, each
//   kind's: 'string.indexOf(...)', 'array.indexOf(...)'), the argument the caret is in blue. Help has what the
//   functions are for, shown beside the completion list for the word chosen in it (not in a call's arguments, where the
//   call tip is). OnSignatures comes before either is shown, to bring Signatures and Help up to date.
// - Problems: AddProblem underlines the code of a line (an error red, a warning amber), its text in a tip while the
//   mouse rests on it. Where they are in the text, and the error line, shows over the vertical scroll bar.
//   Their texts are at the ends of the lines too (Scintilla's end of line annotations; UpdateLineNotes).
// - Bars beside the folds: the lines changed since ClearUndo (Scintilla's change history), in another colour once they
//   are saved (Modified set to false). They show over the scroll bar and in the small text too.
// - Search: FindText, ReplaceFound and ReplaceAll take a TLfsUISearch, plain or a regular expression; MarkMatches shows
//   all matches at once. The other places of a word selected are shown by themselves.
// - Several carets: EditCommand adds them (ecSelectNext, ecCaretBelow...), as Ctrl+Alt+click does; Alt+drag selects a
//   column. The commands on lines (ecMoveLinesUp, ecSortLines...) take a line's breakpoint along.
// - Typing: a bracket's or a quote's partner is put in with it (efAutoClose), a new line behind an opening bracket is
//   indented a level deeper, a closing bracket goes under its partner's line.
// - Panes over the text, windows of their own beside the editor's: the first lines of the blocks around the code in
//   view, at its top (efStickyLines), and the whole text in small at its right (efMinimap).
// - RenameName renames what the caret is on wherever the script means it, RenameLiterals the strings that name
//   something in calls ('show(ucid, "Shop")'). NamePlaces, WrittenPlaces and LiteralPlaces tell where those are.
// - Values: the mouse resting on a name (Scintilla's dwell) asks OnEvaluate for the value of the
//   names and dots ending there ('car.speed'; none after a call or an index, which could run
//   code), shown in a tip under it: the debugger's inspection while paused. ShowValues has those of the function
//   paused in at the ends of its lines.
// - Go to a definition: with Ctrl held, a name the script declares is drawn as a link under the
//   mouse, and a click selects its declaration (a function, class, let / const / var or parameter,
//   the innermost one whose scope holds the name; after a dot the first key, method or 'x.name ='
//   of that name). The script's code is read as tokens (comments and strings as the lexer styles
//   them left out, the expressions in a `${...}` kept), its scopes by its brackets. GetDeclarations lists what its top
//   level declares.
// - The editing keys (Ctrl+Z, Ctrl+C, Del...) stay the editor's: a form's or the application's
//   shortcuts do not take them.
// - Without LfsScriptEdit.dll (the IDE at design time, which runs from its own folder) it is an empty
//   box that keeps its text.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, LfsTypes;

const
  // To the editor itself: another word chosen in its completion list; its marks and its lines' notes to work out again
  WM_LISTTIP = WM_APP + 1;
  WM_SCROLLMARKS = WM_APP + 2;

type
  // How one kind of code is drawn: its colour, and the style added to the editor's font (a
  // bold font with Style [fsItalic] draws bold italic). Each kind has its own defaults: a value
  // is stored only when it differs from them.
  TLfsUISyntaxStyle = class(TPersistent)
  private
    FColor: TColor;
    FStyle: TFontStyles;
    FDefaultColor: TColor;
    FDarkColor: TColor;
    FDefaultStyle: TFontStyles;
    FOnChange: TNotifyEvent;
    procedure SetColor(const Value: TColor);
    procedure SetStyle(const Value: TFontStyles);
    function GetShown: TColor;
    function IsColorStored: boolean;
    function IsStyleStored: boolean;
  public
    constructor Create(AColor, ADarkColor: TColor; AStyle: TFontStyles);
    // Color, or what stands for a default one on a dark ground
    property Shown: TColor read GetShown;
    procedure Assign(Source: TPersistent); override;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    property Color: TColor read FColor write SetColor stored IsColorStored;
    property Style: TFontStyles read FStyle write SetStyle stored IsStyleStored;
  end;

  // How the code is drawn (TLfsUIScriptEdit.SyntaxHighlight), per kind; a change draws it again
  TLfsUISyntaxHighlight = class(TPersistent)
  private
    FKeyword: TLfsUISyntaxStyle;
    FStrings: TLfsUISyntaxStyle;
    FComment: TLfsUISyntaxStyle;
    FNumber: TLfsUISyntaxStyle;
    FName: TLfsUISyntaxStyle;
    FOnChange: TNotifyEvent;
    procedure SetKeyword(const Value: TLfsUISyntaxStyle);
    procedure SetStrings(const Value: TLfsUISyntaxStyle);
    procedure SetComment(const Value: TLfsUISyntaxStyle);
    procedure SetNumber(const Value: TLfsUISyntaxStyle);
    procedure SetName(const Value: TLfsUISyntaxStyle);
    procedure StyleChange(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    // Keywords (navy, bold), strings with backquoted strings (maroon), comments (green, italic),
    // numbers (teal), and the words of the editor's Names (purple)
    property Keyword: TLfsUISyntaxStyle read FKeyword write SetKeyword;
    property Strings: TLfsUISyntaxStyle read FStrings write SetStrings;
    property Comment: TLfsUISyntaxStyle read FComment write SetComment;
    property Number: TLfsUISyntaxStyle read FNumber write SetNumber;
    property Name: TLfsUISyntaxStyle read FName write SetName;
  end;

  // Scintilla's integers that are pointer sized (Sci_Position, uptr_t, sptr_t)
  {$IFDEF CPUX64}
  TSciInt = NativeInt;
  {$ELSE}
  TSciInt = Integer;
  {$ENDIF}

  // A piece of the text, in Scintilla's positions (Stop past its end; Start -1: none)
  TSciRange = record
    Start, Stop: TSciInt;
  end;

  TLfsUIScriptEdit = class;

  // A place in the text for each
  TSciRanges = array of TSciRange;

  // TLfsUIScriptEdit.EditCommand's commands. Those on lines are for the selected ones, else the caret's; ecSelectNext
  // selects the next place of the selected text too (first the word the caret is on), ecSelectPlaces all of them
  TLfsUIEditCommand = (ecUndo, ecRedo, ecCut, ecCopy, ecPaste, ecDelete, ecSelectAll,
    ecDuplicate, ecDeleteLines, ecMoveLinesUp, ecMoveLinesDown, ecJoinLines, ecSortLines,
    ecSelectNext, ecSelectPlaces, ecCaretAbove, ecCaretBelow);

  // What can be switched off (TLfsUIScriptEdit.Features): the partner of a bracket or a quote put in as it is typed;
  // the problems' texts at the ends of their lines; the values there (ShowValues); the first lines of the blocks around
  // the code in view kept at its top; the whole text in small at its right
  TLfsUIEditFeature = (efAutoClose, efProblemTexts, efLineValues, efStickyLines, efMinimap);
  TLfsUIEditFeatures = set of TLfsUIEditFeature;

  // What is searched for. RegExp: What is a regular expression, matched in one line, a whole word or not; what replaces
  // it can have its groups ('$1')
  TLfsUISearch = record
    What: string;
    MatchCase, WholeWord, RegExp: boolean;
  end;

  // A text kept with a line: the value of its variables, one of them another than at the last pause, a problem
  TLfsUINoteKind = (nkNewValue, nkValue, nkError, nkWarning);

  // What a line is marked for over the scroll bar and in the minimap, the later ones over the earlier: changed and saved
  // since, changed and not saved (these two in a strip of their own), a place of the selected word, a match of the
  // search, a problem
  TLfsUIMarkKind = (mkNone, mkSaved, mkChanged, mkPlace, mkMatch, mkWarning, mkError);
  TLfsUILineMark = record
    Line: Integer; // 0 based
    Kind: TLfsUIMarkKind;
  end;

  // TLfsUIScriptEdit.Lines: the editor's text as lines. Each change sets the text again (one undo
  // step); between BeginUpdate and EndUpdate the changes are made to a copy, set once at the end.
  TLfsUIScriptLinesChange = (lcPut, lcInsert, lcDelete);

  TLfsUIScriptLines = class(TStrings)
  private
    FEdit: TLfsUIScriptEdit;
    FBatch: TStringList; // while updating: the lines, as they are changed
    FDirty: boolean; // the batch changed: the text is set at the end
    procedure ChangeLine(Kind: TLfsUIScriptLinesChange; Index: Integer; const S: string);
  protected
    function Get(Index: Integer): string; override;
    function GetCount: Integer; override;
    function GetTextStr: string; override;
    procedure SetTextStr(const Value: string); override;
    procedure Put(Index: Integer; const S: string); override;
    procedure SetUpdateState(Updating: Boolean); override;
  public
    constructor Create(AEdit: TLfsUIScriptEdit);
    destructor Destroy; override;
    procedure Clear; override;
    procedure Delete(Index: Integer); override;
    procedure Insert(Index: Integer; const S: string); override;
  end;

  // The members of Expression (identifiers and dots, as 'a.b') for the list after a dot; none
  // added: JavaScript's built-in ones
  TLfsUIScriptMembersEvent = procedure(Sender: TObject; const Expression: string;
    Members: TStrings) of object;

  // The value of Expression (names and dots, as 'car.speed') as text, for the tip shown while the mouse
  // rests on it; left '' for none (not paused, or an error)
  TLfsUIScriptEvaluateEvent = procedure(Sender: TObject; const Expression: string; var Value: string) of object;

  TLfsUIScriptEdit = class(TWinControl)
  private
    FDirectFn: function(Ptr: Pointer; Msg: Cardinal; W: TSciInt; L: TSciInt): TSciInt; cdecl;
    FDirectPtr: Pointer;
    FText: string; // the text while there is no Scintilla window (none yet, or no LfsScriptEdit.dll)
    FNames: TStringList;
    FLines: TStrings; // a TLfsUIScriptLines
    FSyntaxHighlight: TLfsUISyntaxHighlight;
    FBorderStyle: TBorderStyle;
    FReadOnly: boolean;
    FExecLine: Integer;
    FErrorLine: Integer;
    FQuiet: boolean; // the window made with its text: no change
    FOnChange: TNotifyEvent;
    FOnBreakpointsChange: TNotifyEvent;
    FSignatures: TStringList;
    FHelp: TStrings;
    FNotes: array[TLfsUINoteKind] of TStringList; // texts, each with its MarkNote marker's handle (Objects)
    FNotesChanged: boolean; // they are not yet as the ends of the lines show them
    FValuesBefore: TStringList; // the values ShowValues had last, expression=value
    FFeatures: TLfsUIEditFeatures;
    FSearch: TLfsUISearch; // whose matches are marked (What '': none)
    FMatches: TSciRanges;
    FPlaceWord: string; // the word selected, whose other places are marked
    FPlaces: TSciRanges;
    FMarks: array of TLfsUILineMark; // all that is marked now (GatherMarks)
    FPartner: AnsiChar; // of the character being typed, to be put in behind it (#0: none)
    FPairDeleted: boolean; // Backspace took a pair: its WM_CHAR is still to come
    FCaretColumn: Integer; // where ecCaretAbove and ecCaretBelow go down from
    FAddedCaret: TSciInt; // the caret they put last
    FSticky: TWinControl; // TLfsUIStickyLines, made when first shown
    FMap: TWinControl; // TLfsUIScriptMap, made when first shown
    FMarksPosted: boolean; // WM_SCROLLMARKS is on its way
    FPoints: Integer; // the font's size as it was given
    FScaling: boolean; // in ChangeScale
    FNumbersWidth: TSciInt; // of the numbers' text in their margin
    FStyled: boolean; // all of the text has been given its styles since it was set (StyleAll)
    FCodeTip: TWinControl; // lines of the code: a fold's, the minimap's (TLfsUIScriptTip), made when first shown
    FCompletionChars: Integer;
    FRightMargin: Integer;
    FTabWidth: Integer;
    FUseTabs: boolean;
    FTip: TWinControl; // the call tip (TLfsUIScriptTip), made when first shown
    FTipStart: TSciInt; // the call tip shown: the position after its '('
    FListTip: TWinControl; // the help beside the completion list (TLfsUIScriptTip), made when first shown
    FListWord: string; // the word chosen in it
    FScrollMarks: TWinControl; // the marks over the scroll bar (TLfsUIScrollMarks), made when first shown
    FOnMembers: TLfsUIScriptMembersEvent;
    FOnSignatures: TNotifyEvent;
    FOnCaretChange: TNotifyEvent;
    FOnEvaluate: TLfsUIScriptEvaluateEvent;
    FValueTip: TWinControl; // the value under the mouse (TLfsUIScriptTip), made when first shown
    FConditions: TStringList; // breakpoints' conditions, each with its MarkCondition marker's handle (Objects)
    FLink: TSciRange; // the name drawn as a link (Ctrl held over it)
    FLinkWord: TSciRange; // the word last looked at for a link
    function Sci(Msg: Cardinal; W: TSciInt = 0; L: TSciInt = 0): TSciInt;
    function SciText(Msg: Cardinal; W: TSciInt; const S: string): TSciInt;
    function SciString(Msg: Cardinal; W: TSciInt; Len: Integer): string;
    procedure SetLexerProperty(const Name, Value: AnsiString);
    function HasScintilla: boolean;
    function GetText: string;
    procedure SetText(const Value: string);
    function GetModified: boolean;
    procedure SetModified(const Value: boolean);
    function GetLineCount: Integer;
    procedure SetLines(const Value: TStrings);
    function GetSelStart: Integer;
    procedure SetSelStart(const Value: Integer);
    function GetSelLength: Integer;
    procedure SetSelLength(const Value: Integer);
    function CharPos(From: TSciInt; Count: Integer): TSciInt;
    procedure SetNames(const Value: TStrings);
    function GetNames: TStrings;
    procedure SetSyntaxHighlight(const Value: TLfsUISyntaxHighlight);
    procedure SetBorderStyle(const Value: TBorderStyle);
    procedure SetReadOnly(const Value: boolean);
    procedure ApplyReadOnly;
    procedure SetRightMargin(const Value: Integer);
    procedure ApplyRightMargin;
    procedure SetTabWidth(const Value: Integer);
    procedure SetUseTabs(const Value: boolean);
    procedure ApplyIndent;
    procedure BreakpointsChanged;
    procedure SetExecLine(const Value: Integer);
    procedure SetErrorLine(const Value: Integer);
    procedure HighlightChange(Sender: TObject);
    procedure ApplyStyles;
    procedure ApplyNumbersWidth;
    function GetZoom: Integer;
    procedure SetZoom(const Value: Integer);
    procedure TextResized;
    procedure ApplyKeywords;
    procedure SetElementColor(Element: Integer; Color: TColor);
    procedure ShowCaretLine;
    procedure MarkLine(Line, Symbol, Background: Integer);
    procedure DefineFolds;
    procedure ApplyColors;
    procedure WMSysColorChange(var Message: TMessage); message WM_SYSCOLORCHANGE;
    procedure DefineBreakpointMark(Marker: Integer; Filled: boolean);
    procedure MarkBreakpoint(Line: Integer; Present, Enabled: boolean);
    function ConditionIndex(Line: Integer): Integer;
    procedure RemoveCondition(Line: Integer);
    function GetBreakpointCondition(Line: Integer): string;
    procedure SetBreakpointCondition(Line: Integer; const Value: string);
    procedure MatchBraces;
    procedure IndentNewLine;
    procedure SetSignatures(const Value: TStrings);
    function GetSignatures: TStrings;
    function TextBeforeCaret: TLfsUtf8;
    function LineStartOf(Pos: TSciInt): TSciInt;
    function ListShown: boolean;
    function InCode: boolean;
    procedure CharAdded(Ch: Integer);
    procedure AddWords(Words: TStrings);
    procedure AddMembers(const Chain: string; Members: TStrings);
    function ScriptSignature(NamePos: TSciInt): string;
    function SignatureOf(Dotted: boolean; const Chain, Name: string; NamePos: TSciInt): string;
    procedure WMListTip(var Message: TMessage); message WM_LISTTIP;
    procedure WMScrollMarks(var Message: TMessage); message WM_SCROLLMARKS;
    procedure ScrollMarksChanged;
    procedure GatherMarks;
    procedure UpdateScrollMarks;
    procedure SetFeatures(const Value: TLfsUIEditFeatures);
    procedure AddNote(Kind: TLfsUINoteKind; Line: Integer; const Text: string);
    procedure DeleteNotes(Kind: TLfsUINoteKind);
    function HandleLine(List: TStringList; Index: Integer): Integer;
    procedure UpdateLineNotes;
    procedure SetIndicator(Indicator: Integer; Start, Stop: TSciInt; Shown: boolean);
    procedure SetIndicators(Indicator: Integer; const Ranges: TSciRanges);
    procedure FindMatches;
    function WordSelected: boolean;
    procedure FindPlaces;
    procedure UpdatePanes;
    function OnScreen(Left, Right, Height: Integer): TRect;
    procedure UpdateMap;
    procedure UpdateSticky;
    procedure GetScopes(Line: Integer; Lines: TList);
    function PaneShown(Feature: TLfsUIEditFeature): boolean;
    procedure ShowCaretUnderSticky;
    procedure StyleAll;
    procedure DrawCode(Canvas: TCanvas; X, Y, Line, Skip: Integer);
    procedure ShowFoldTip(Y: Integer);
    procedure SelectedLines(out First, Last: Integer);
    procedure ReorderLines(First: Integer; Order: TList);
    procedure MoveLines(Step: Integer);
    procedure JoinLines;
    procedure SortLines;
    procedure SelectPlaces(All: boolean);
    procedure AddCaret(Step: Integer);
    function CharAt(Pos: TSciInt): AnsiChar;
    function StyleAt(Pos: TSciInt): Byte;
    function LineText(Line: Integer): string;
    function GutterWidth: Integer;
    procedure ShowCodeTip(const At: TPoint; Lines: TList; FromRight: boolean);
    function CanPair: boolean;
    function PartnerFor(Ch: Word): AnsiChar;
    function TypeOver(Ch: Word): boolean;
    function WrapSelection(Ch: Word): boolean;
    procedure PutPartner;
    procedure AlignCloser;
    procedure ReplaceLines(const Value: string);
    procedure ReplaceRange(Start, Stop: TSciInt; const By: string);
    function TextOf(Start, Stop: TSciInt): string;
    function SearchFor(const Search: TLfsUISearch; Start, Stop: TSciInt): boolean;
    function MatchesOf(const Search: TLfsUISearch; Limit: Integer = MaxInt; WithEmpty: boolean = false): TSciRanges;
    procedure ReplaceTarget(const Search: TLfsUISearch; const By: string);
    function ProblemAt(Pos: TSciInt): string;
    procedure ShowCallTip;
    procedure UpdateCallTip;
    procedure HideCallTip;
    function TipPointAt(Pos: TSciInt): TPoint;
    procedure ShowValueTip(Pos: TSciInt; Y: Integer);
    procedure HideValueTip;
    procedure SelectLines(First, Last: Integer);
    function DefinitionAt(Pos: TSciInt; out Word, Target: TSciRange): boolean;
    procedure DrawLink(const Range: TSciRange; Shown: boolean);
    procedure LinkAt(X, Y: Integer);
    procedure HideLink;
    procedure UpdateLink(Ctrl: boolean; X, Y: Integer);
    procedure UpdateLinkFromKeys;
    procedure RefreshCursor;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure WMLButtonDown(var Message: TWMLButtonDown); message WM_LBUTTONDOWN;
    procedure WMChar(var Message: TWMChar); message WM_CHAR;
    procedure WMSetCursor(var Message: TWMSetCursor); message WM_SETCURSOR;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
    procedure CNNotify(var Message: TWMNotify); message CN_NOTIFY;
    procedure CNCommand(var Message: TWMCommand); message CN_COMMAND;
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure WMNCPaint(var Message: TWMNCPaint); message WM_NCPAINT;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    function Px(Size: Integer): Integer;
    procedure ApplyMarginSizes;
    procedure SetCodeFont(Canvas: TCanvas; Points: Integer);
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure WMDpiChangedAfterParent(var Message: TMessage); message WM_DPICHANGED_AFTERPARENT;
    procedure CMColorChanged(var Message: TMessage); message CM_COLORCHANGED;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure CMShowingChanged(var Message: TMessage); message CM_SHOWINGCHANGED;
    procedure WMWindowPosChanged(var Message: TWMWindowPosChanged); message WM_WINDOWPOSCHANGED;
  protected
    {$IF CompilerVersion >= 31}
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    {$ELSE}
    procedure ChangeScale(M, D: Integer); override;
    {$IFEND}
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure DestroyWnd; override;
    procedure Change; dynamic;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // LfsScriptEdit.dll was loaded (else LoadError says why)
    class function Available: boolean;
    class function LoadError: string;
    // The editing commands; CanEditCommand: the command would do something
    procedure EditCommand(Command: TLfsUIEditCommand);
    function CanEditCommand(Command: TLfsUIEditCommand): boolean;
    // No steps to undo: the text as it is now is where undo stops
    procedure ClearUndo;
    // The whole text replaced by Value as one step to undo (a format, say), a change as typing is; the
    // caret on the line number it was on, the same first line shown, the breakpoints on the lines their code went to
    procedure ReplaceText(const Value: string);
    // Value put after the text as one step to undo, a change as typing is
    procedure AppendText(const Value: string);
    // The names the script declares at its top level, or only its functions ('function name(...)'), in their order,
    // each with the line it is on (1 based) as its Object
    procedure GetDeclarations(Items: TStrings; FunctionsOnly: boolean = false);
    // The place of the function Name in Signatures, -1 when it is none of them
    function SignatureIndex(const Name: string): Integer;
    // The caret on Line (1 based), in view, or (AtTop) a few lines below the view's top
    procedure GotoLine(Line: Integer; AtTop: boolean = false);
    // Search looked for from the selection (Down: from its end on, else from its start back), round past the text's
    // end (or start) once: found, it is selected and in view; false when the text has none
    function FindText(const Search: TLfsUISearch; Down: boolean = true): boolean;
    // The selection, when it is what Search finds there, replaced by By, selected; false when it is not
    function ReplaceFound(const Search: TLfsUISearch; const By: string): boolean;
    // What Search finds replaced by By everywhere, as one step to undo; how many times
    function ReplaceAll(const Search: TLfsUISearch; const By: string): Integer;
    // All that Search finds marked, also as the text changes, until another search (What '': none); how many
    function MarkMatches(const Search: TLfsUISearch): Integer;
    procedure ClearMatches;
    // Which of the matches marked is selected, from 1 (0: none)
    function MatchIndex: Integer;
    // The regular expression is one
    function ValidSearch(const Search: TLfsUISearch): boolean;
    // The selected text ('' for none)
    function SelText: string;
    // The selected lines, or the caret's, made comments ('// '), or code again when all of them are
    procedure ToggleComment;
    // The text there selected, unfolded and in view
    procedure SelectRange(Start, Stop: TSciInt);
    // The line Pos is on (1 based)
    function LineOf(Pos: TSciInt): Integer;
    // The place on the screen right under the caret, which is brought into view: for a menu
    function CaretPoint: TPoint;
    // The name at the caret that the script declares, '' for none; TopLevel: a function or variable of its top level
    function NameAtCaret(out TopLevel: boolean): string;
    // Where that name is declared and wherever it is meant, in their order
    function NamePlaces: TSciRanges;
    // The name at the caret, declared or not, '' for none; Member: one of an object's (behind a dot, a key, a method)
    function WordAtCaret(out Member: boolean): string;
    // Where a name the script does not declare is written: a Member, whatever object's, else one of the host's
    function WrittenPlaces(const Name: string; Member: boolean): TSciRanges;
    // That name renamed where it is declared and wherever it is meant, as one step to undo; in how many places
    function RenameName(const NewName: string): Integer;
    // The string the caret is in when it is an argument of a call of one of Calls ('show/1': the argument after the
    // first of show), '' for none
    function LiteralAtCaret(const Calls: array of string): string;
    // Where such strings say Name (any case)
    function LiteralPlaces(const Calls: array of string; const Name: string): TSciRanges;
    // Every such string that says Name made NewName, as one step to undo, or (Count) only counted; how many
    function RenameLiterals(const Calls: array of string; const Name, NewName: string; Count: boolean = false): Integer;
    // Lines (1 based) underlined for what is wrong in them, until the next ClearProblems; the marks move with the text
    procedure AddProblem(Line: Integer; IsError: boolean; const Text: string);
    procedure ClearProblems;
    // Paused at Line (1 based; 0: no more): the values (OnEvaluate's) of what the function around it names, at the ends
    // of its lines up to there (efLineValues)
    procedure ShowValues(Line: Integer);
    // The font, the indent, the right margin, the completion and the features as Source has them
    procedure TakeSettings(Source: TLfsUIScriptEdit);
    // The caret's line (1 based)
    function CaretLine: Integer;
    // Every top-level fold (the script's functions) folded, or (Expand) every fold unfolded
    procedure FoldAll(Expand: boolean);
    // There is room to zoom in, to zoom out
    function CanZoomIn: boolean;
    function CanZoomOut: boolean;
    // The completion list at the caret (Forced false: only as typing opens it by itself)
    procedure ShowCompletion(Forced: boolean = true);
    // A call's signature is shown under it
    function CallTipShown: boolean;
    // Breakpoints, by line (1 based): they move with the text as it is edited. One is on (a red dot, its line
    // shaded) or off (a ring: kept, not stopped at); a toggle sets one on, or removes one, on or off
    procedure ToggleBreakpoint(Line: Integer);
    function HasBreakpoint(Line: Integer): boolean;
    function BreakpointEnabled(Line: Integer): boolean;
    procedure SetBreakpointEnabled(Line: Integer; Value: boolean);
    // One as another was, on or off, with its condition; none on a line that has one, or that the text has not
    procedure SetBreakpoint(Line: Integer; Enabled: boolean; const Condition: string);
    // The lines of them all, on or off, in order, as Integers
    procedure GetBreakpoints(Lines: TList);
    procedure ClearBreakpoints;
    // A breakpoint's condition ('' for none: it always stops), kept on its line as the text is edited; gone with the
    // breakpoint
    property BreakpointCondition[Line: Integer]: string read GetBreakpointCondition write SetBreakpointCondition;
    property Text: string read GetText write SetText;
    property Modified: boolean read GetModified write SetModified;
    // Points added to the Font's size where the text is drawn, 0 for the Font as it is; kept within Scintilla's limits
    property Zoom: Integer read GetZoom write SetZoom;
    property LineCount: Integer read GetLineCount;
    // The selection, in characters from the start (a line break counts as its characters, CR LF two);
    // SelStart set: the caret there, nothing selected
    property SelStart: Integer read GetSelStart write SetSelStart;
    property SelLength: Integer read GetSelLength write SetSelLength;
    // The line a pause stopped at, marked and in view (0: none)
    property ExecLine: Integer read FExecLine write SetExecLine;
    // An error's line, marked (0: none)
    property ErrorLine: Integer read FErrorLine write SetErrorLine;
    // What the functions of Signatures are for, as 'name=text' (its lines split by #10)
    property Help: TStrings read FHelp;
    // Signatures and Help are about to be looked in: for functions that come and go
    property OnSignatures: TNotifyEvent read FOnSignatures write FOnSignatures;
    // The caret moved, or the selection changed
    property OnCaretChange: TNotifyEvent read FOnCaretChange write FOnCaretChange;
  published
    // The text as lines (in the form: the text it starts with)
    property Lines: TStrings read FLines write SetLines;
    // Words drawn as names (SyntaxHighlight.Name): the functions the host gives the script
    property Names: TStrings read GetNames write SetNames;
    // Functions as 'name(params)': their names in the completion list, their parameters shown
    // when a call to them is typed
    property Signatures: TStrings read GetSignatures write SetSignatures;
    // Letters of a word typed before the completion list opens by itself (0: only Ctrl+Space)
    property CompletionChars: Integer read FCompletionChars write FCompletionChars default 3;
    // A light vertical line after this many columns (0: none)
    property RightMargin: Integer read FRightMargin write SetRightMargin default 0;
    // Columns of an indent level (Tab, a new line) and of a tab
    property TabWidth: Integer read FTabWidth write SetTabWidth default 2;
    // Indents typed as tabs, else as spaces
    property UseTabs: boolean read FUseTabs write SetUseTabs default false;
    property Features: TLfsUIEditFeatures read FFeatures write SetFeatures default [efAutoClose..efMinimap];
    property SyntaxHighlight: TLfsUISyntaxHighlight read FSyntaxHighlight write SetSyntaxHighlight;
    property BorderStyle: TBorderStyle read FBorderStyle write SetBorderStyle default bsSingle;
    property ReadOnly: boolean read FReadOnly write SetReadOnly default false;
    property Align;
    property Anchors;
    property Color default clWindow;
    property Constraints;
    property Enabled;
    property Font;
    property ParentColor default false;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop default true;
    property Visible;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnBreakpointsChange: TNotifyEvent read FOnBreakpointsChange write FOnBreakpointsChange;
    property OnMembers: TLfsUIScriptMembersEvent read FOnMembers write FOnMembers;
    property OnEvaluate: TLfsUIScriptEvaluateEvent read FOnEvaluate write FOnEvaluate;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnKeyPress;
    property OnKeyUp;
  end;

// The functions Source declares at its top level (at the start of a line), as Signatures has them, added to Items
procedure LfsUIScriptFunctions(const Source: string; Items: TStrings);

implementation

uses
  Math, LfsCInterop, LfsControls;

const
  // Scintilla's messages, notifications and values (Scintilla.h, as d7studio's SdSciDefs has them)
  SCI_GETDIRECTFUNCTION = 2184;
  SCI_GETDIRECTPOINTER = 2185;
  SCI_SETTEXT = 2181;
  SCI_GETTEXT = 2182;
  SCI_GETTEXTLENGTH = 2183;
  SCI_GETLENGTH = 2006;
  SCI_GETSELECTIONSTART = 2143;
  SCI_GETSELECTIONEND = 2145;
  SCI_GETSELTEXT = 2161;
  SCI_GETTARGETSTART = 2191;
  SCI_GETTARGETEND = 2193;
  SCI_SEARCHINTARGET = 2197;
  SCI_SETSEARCHFLAGS = 2198;
  SCI_SETTARGETRANGE = 2686;
  SCFIND_WHOLEWORD = 2;
  SCFIND_MATCHCASE = 4;
  SCFIND_REGEXP = $00200000;
  SCFIND_CXX11REGEX = $00800000; // ECMAScript's expressions
  SCI_REPLACETARGETRE = 2195;
  SCI_SETSTATUS = 2382;
  SCI_GETSTATUS = 2383;
  SC_STATUS_WARN_REGEX = 1001;
  SCI_POSITIONAFTER = 2418;
  SCI_SETMULTIPLESELECTION = 2563;
  SCI_SETADDITIONALSELECTIONTYPING = 2565;
  SCI_SETMULTIPASTE = 2614;
  SC_MULTIPASTE_EACH = 1;
  SCI_AUTOCSETMULTI = 2636;
  SC_MULTIAUTOC_EACH = 1;
  SCI_SETVIRTUALSPACEOPTIONS = 2596;
  SCVS_RECTANGULARSELECTION = 1;
  SCI_GETSELECTIONS = 2570;
  SCI_ADDSELECTION = 2573;
  SCI_GETMAINSELECTION = 2575;
  SCI_SETSELECTIONNCARET = 2576;
  SCI_GETSELECTIONNCARET = 2577;
  SCI_SETSELECTIONNANCHOR = 2578;
  SCI_GETSELECTIONNSTART = 2585;
  SCI_GETSELECTIONNEND = 2587;
  SCI_GETSELECTIONMODE = 2423;
  SC_SEL_STREAM = 0;
  SCI_MULTIPLESELECTADDNEXT = 2688;
  SCI_MULTIPLESELECTADDEACH = 2689;
  SCI_GETANCHOR = 2009;
  SCI_GETCOLUMN = 2129;
  SCI_SCROLLCARET = 2169;
  SCI_SELECTIONDUPLICATE = 2469;
  SCI_LINEDELETE = 2338;
  SCI_GETOVERTYPE = 2187;
  SCI_GETREADONLY = 2140;
  SCI_SETCHANGEHISTORY = 2780;
  SC_CHANGE_HISTORY_DISABLED = 0;
  SC_CHANGE_HISTORY_ENABLED = 1;
  SC_CHANGE_HISTORY_MARKERS = 2;
  SC_MARKNUM_HISTORY_REVERTED_TO_ORIGIN = 21;
  SC_MARKNUM_HISTORY_SAVED = 22;
  SC_MARKNUM_HISTORY_REVERTED_TO_MODIFIED = 24;
  SC_MASK_HISTORY = $01E00000;
  SCI_SETINDENTATIONGUIDES = 2132;
  SC_IV_LOOKBOTH = 3;
  SCI_SETHIGHLIGHTGUIDE = 2134;
  STYLE_INDENTGUIDE = 37;
  STYLE_FOLDDISPLAYTEXT = 39;
  SCI_FOLDDISPLAYTEXTSETSTYLE = 2701;
  SC_FOLDDISPLAYTEXT_BOXED = 2;
  SCI_SETDEFAULTFOLDDISPLAYTEXT = 2722;
  SCI_GETLASTCHILD = 2224;
  SCI_GETFOLDPARENT = 2225;
  SCI_GETFOLDEXPANDED = 2230;
  SCI_DOCLINEFROMVISIBLE = 2221;
  SCI_LINESONSCREEN = 2370;
  SCI_SETMARGINRIGHT = 2157;
  SCI_GETMARGINRIGHT = 2158;
  SCI_GETENDSTYLED = 2028;
  SCI_STYLEGETFORE = 2481;
  SCI_STYLEGETBOLD = 2483;
  SCI_STYLEGETITALIC = 2484;
  SCI_EOLANNOTATIONSETTEXT = 2740;
  SCI_EOLANNOTATIONGETTEXT = 2741;
  SCI_EOLANNOTATIONSETSTYLE = 2742;
  SCI_EOLANNOTATIONCLEARALL = 2744;
  SCI_EOLANNOTATIONSETVISIBLE = 2745;
  EOLANNOTATION_STANDARD = 1;
  SCI_INDICSETALPHA = 2523;
  SCI_INDICSETOUTLINEALPHA = 2558;
  SCI_INDICSETUNDER = 2510;
  INDIC_HIDDEN = 5;
  INDIC_STRAIGHTBOX = 8;
  SCI_SETSEL = 2160;
  SCI_COUNTCHARACTERS = 2633;
  SCI_POSITIONRELATIVE = 2670;
  SCI_SETCODEPAGE = 2037;
  SC_CP_UTF8 = 65001;
  SCI_SETILEXER = 4033;
  SCI_SETKEYWORDS = 4005;
  SCI_SETPROPERTY = 4004;
  SCI_STYLESETFORE = 2051;
  SCI_STYLESETBACK = 2052;
  SCI_STYLESETBOLD = 2053;
  SCI_STYLESETITALIC = 2054;
  SCI_STYLESETSIZE = 2055;
  SCI_STYLESETFONT = 2056;
  SCI_STYLESETUNDERLINE = 2059;
  SCI_STYLESETCHARACTERSET = 2066;
  SCI_STYLECLEARALL = 2050;
  STYLE_DEFAULT = 32;
  STYLE_LINENUMBER = 33;
  STYLE_BRACELIGHT = 34;
  STYLE_BRACEBAD = 35;
  SCI_SETMARGINTYPEN = 2240;
  SCI_SETMARGINWIDTHN = 2242;
  SCI_GETMARGINWIDTHN = 2243;
  SCI_SETMARGINMASKN = 2244;
  SCI_SETMARGINSENSITIVEN = 2246;
  SCI_SETMARGINS = 2252;
  SC_MARGIN_SYMBOL = 0;
  SC_MARGIN_NUMBER = 1;
  SCI_MARKERDEFINE = 2040;
  SCI_MARKERSETFORE = 2041;
  SCI_MARKERSETBACK = 2042;
  SCI_MARKERADD = 2043;
  SCI_MARKERDELETE = 2044;
  SCI_MARKERDELETEALL = 2045;
  SCI_MARKERGET = 2046;
  SCI_MARKERNEXT = 2047;
  SC_MARK_SHORTARROW = 4;
  SC_MARK_BACKGROUND = 22;
  SCI_RGBAIMAGESETWIDTH = 2624;
  SCI_RGBAIMAGESETHEIGHT = 2625;
  SCI_MARKERDEFINERGBAIMAGE = 2626;
  SC_MARK_VLINE = 9;
  SC_MARK_LCORNER = 10;
  SC_MARK_TCORNER = 11;
  SC_MARK_BOXPLUS = 12;
  SC_MARK_BOXPLUSCONNECTED = 13;
  SC_MARK_BOXMINUS = 14;
  SC_MARK_BOXMINUSCONNECTED = 15;
  SC_MARKNUM_FOLDEREND = 25;
  SC_MARKNUM_FOLDEROPENMID = 26;
  SC_MARKNUM_FOLDERMIDTAIL = 27;
  SC_MARKNUM_FOLDERTAIL = 28;
  SC_MARKNUM_FOLDERSUB = 29;
  SC_MARKNUM_FOLDER = 30;
  SC_MARKNUM_FOLDEROPEN = 31;
  SC_MASK_FOLDERS = Integer($FE000000);
  SCI_MARKERENABLEHIGHLIGHT = 2293;
  SCI_MARKERSETBACKSELECTED = 2292;
  SCI_SETFOLDMARGINCOLOUR = 2290;
  SCI_SETFOLDMARGINHICOLOUR = 2291;
  SCI_SETAUTOMATICFOLD = 2663;
  SC_AUTOMATICFOLD_SHOW = 1;
  SC_AUTOMATICFOLD_CLICK = 2;
  SC_AUTOMATICFOLD_CHANGE = 4;
  SCI_SETFOLDFLAGS = 2233;
  SC_FOLDFLAG_LINEAFTER_CONTRACTED = 16;
  SCI_SETELEMENTCOLOUR = 2753;
  SCI_SETCARETFORE = 2069;
  SC_ELEMENT_SELECTION_BACK = 11;
  SC_ELEMENT_SELECTION_ADDITIONAL_BACK = 13;
  SC_ELEMENT_SELECTION_INACTIVE_BACK = 17;
  SC_ELEMENT_FOLD_LINE = 80;
  SCI_ENSUREVISIBLE = 2232;
  SCI_FOLDALL = 2662;
  SC_FOLDACTION_CONTRACT = 0;
  SC_FOLDACTION_EXPAND = 1;
  SCI_UNDO = 2176;
  SCI_REDO = 2011;
  SCI_CANUNDO = 2174;
  SCI_CANREDO = 2016;
  SCI_CUT = 2177;
  SCI_COPY = 2178;
  SCI_PASTE = 2179;
  SCI_CLEAR = 2180;
  SCI_SELECTALL = 2013;
  SCI_CANPASTE = 2173;
  SCI_GETSELECTIONEMPTY = 2650;
  SCI_EMPTYUNDOBUFFER = 2175;
  SCI_SETSAVEPOINT = 2014;
  SCI_GETMODIFY = 2159;
  SCI_GETCURRENTPOS = 2008;
  SCI_POSITIONFROMLINE = 2167;
  SCI_GETCURLINE = 2027;
  SCI_GETSTYLEAT = 2010;
  SCI_COLOURISE = 4003;
  SCI_AUTOCSHOW = 2100;
  SCI_AUTOCACTIVE = 2102;
  SCI_AUTOCSETIGNORECASE = 2115;
  SCI_AUTOCSETMAXHEIGHT = 2210;
  SCI_AUTOCSETCASEINSENSITIVEBEHAVIOUR = 2634;
  SC_CASEINSENSITIVEBEHAVIOUR_IGNORECASE = 1;
  SCI_AUTOCSETORDER = 2660;
  SCI_AUTOCSETOPTIONS = 2638;
  SC_AUTOCOMPLETE_FIXED_SIZE = 1;
  SC_ORDER_PERFORMSORT = 1;
  SCI_POINTXFROMPOSITION = 2164;
  SCI_TEXTHEIGHT = 2279;
  SCI_POINTYFROMPOSITION = 2165;
  SC_UPDATE_SELECTION = 2;
  SC_UPDATE_V_SCROLL = 4;
  SC_UPDATE_H_SCROLL = 8;
  SCI_GOTOLINE = 2024;
  SCI_GETLINECOUNT = 2154;
  SCI_LINEFROMPOSITION = 2166;
  SCI_ENSUREVISIBLEENFORCEPOLICY = 2234;
  SCI_SETREADONLY = 2171;
  SCI_SETTABWIDTH = 2036;
  SCI_SETUSETABS = 2124;
  SCI_TEXTWIDTH = 2276;
  SCI_SETCARETLINEVISIBLE = 2096;
  SCI_SETCARETLINEBACK = 2098;
  SCI_SETEDGECOLUMN = 2361;
  SCI_SETEDGEMODE = 2363;
  SCI_SETEDGECOLOUR = 2365;
  EDGE_NONE = 0;
  EDGE_LINE = 1;
  SCI_GETCHARAT = 2007;
  SCI_BRACEMATCH = 2353;
  SCI_BRACEHIGHLIGHT = 2351;
  SCI_BRACEBADLIGHT = 2352;
  SCI_GETLINEINDENTATION = 2127;
  SCI_SETLINEINDENTATION = 2126;
  SCI_GETLINEINDENTPOSITION = 2128;
  SCI_GOTOPOS = 2025;
  SCI_SETSCROLLWIDTHTRACKING = 2516;
  SCI_SETSCROLLWIDTH = 2274;
  SCI_GETSCROLLWIDTH = 2275;
  SCI_SETMODEVENTMASK = 2359;
  SC_MOD_INSERTTEXT = $1;
  SC_MOD_DELETETEXT = $2;
  SCI_USEPOPUP = 2371;
  SCI_TARGETWHOLEDOCUMENT = 2690;
  SCI_REPLACETARGET = 2194;
  SCI_APPENDTEXT = 2282;
  SCI_INSERTTEXT = 2003;
  SCI_DELETERANGE = 2645;
  SCI_FINDCOLUMN = 2456;
  SCI_GETLINEENDPOSITION = 2136;
  SCI_INDICATORVALUEAT = 2507;
  SCI_VISIBLEFROMDOCLINE = 2220;
  SCI_BEGINUNDOACTION = 2078;
  SCI_ENDUNDOACTION = 2079;
  SCI_GETFIRSTVISIBLELINE = 2152;
  SCI_SETFIRSTVISIBLELINE = 2613;
  SCI_SETXOFFSET = 2397;
  SCI_GETXOFFSET = 2398;
  SCI_CHARPOSITIONFROMPOINTCLOSE = 2562;
  SCI_POSITIONFROMPOINT = 2022;
  SCI_WORDSTARTPOSITION = 2266;
  SCI_WORDENDPOSITION = 2267;
  SCI_INDICSETSTYLE = 2080;
  SCI_INDICSETFORE = 2082;
  SCI_SETINDICATORCURRENT = 2500;
  SCI_INDICATORFILLRANGE = 2504;
  SCI_INDICATORCLEARRANGE = 2505;
  INDIC_PLAIN = 0;
  INDIC_SQUIGGLE = 1;
  INDIC_TEXTFORE = 17;
  SC_POPUP_ALL = 1;
  SCN_CHARADDED = 2001;
  SCN_UPDATEUI = 2007;
  SCN_MARGINCLICK = 2010;
  SCN_DWELLSTART = 2016;
  SCN_DWELLEND = 2017;
  SCN_ZOOM = 2018;
  SCN_AUTOCSELECTION = 2022;
  SCN_AUTOCCANCELLED = 2025;
  SCN_AUTOCCOMPLETED = 2030;
  SCN_AUTOCSELECTIONCHANGE = 2032;
  SCI_SETMOUSEDWELLTIME = 2264;
  SCI_SETZOOM = 2373;
  SCI_GETZOOM = 2374;
  // Where Scintilla's own zooming (Ctrl+wheel) ends; SCI_SETZOOM takes any number
  MinZoom = -10;
  MaxZoom = 60;
  DwellTime = 500; // ms the mouse rests before a value's tip
  SCEN_CHANGE = 768;
  // Lexilla's cpp lexer: its styles
  SCE_C_COMMENT = 1;
  SCE_C_COMMENTLINE = 2;
  SCE_C_COMMENTDOC = 3;
  SCE_C_NUMBER = 4;
  SCE_C_WORD = 5;
  SCE_C_STRING = 6;
  SCE_C_CHARACTER = 7;
  SCE_C_STRINGEOL = 12;
  SCE_C_REGEX = 14;
  SCE_C_COMMENTLINEDOC = 15;
  SCE_C_WORD2 = 16;
  SCE_C_COMMENTDOCKEYWORD = 17;
  SCE_C_COMMENTDOCKEYWORDERROR = 18;
  SCE_C_STRINGRAW = 20;
  SCE_C_ESCAPESEQUENCE = 27;

  // Margins and markers
  MarginNumbers = 0;
  MarginSymbols = 1;
  MarginChanges = 2;
  MarginFolds = 3;
  NumbersGap = 8; // pixels of the numbers' margin beside its text
  MarkBreak = 0; // a round dot in the symbol margin (an image: Scintilla's own circle is large and jagged)
  MarkExec = 1; // an arrow in the symbol margin
  MarkBreakLine = 2; // line backgrounds (the highest number present is drawn: an error's over a
  MarkExecLine = 3;  // pause's, a pause's over a breakpoint's)
  MarkErrorLine = 4;
  MarkBreakOff = 5; // a breakpoint switched off: a ring in the symbol margin, its line not shaded
  MarkCondition = 6; // a breakpoint's condition: an invisible marker, so that it moves with the line (FConditions)
  MarkNote = 7; // a line's note (FNotes), invisible too
  SC_MARK_EMPTY = 5;
  SCI_MARKERLINEFROMHANDLE = 2017;
  SCI_MARKERDELETEHANDLE = 2018;
  BreakMask = 1 shl MarkBreak;
  BreakOffMask = 1 shl MarkBreakOff;
  SymbolMarks = BreakMask or BreakOffMask or (1 shl MarkExec);
  // Indicators of a link (Ctrl over a declared name): its underline and its text's colour (the
  // container's, past the lexer's 0 to 7)
  IndicLinkLine = 8;
  IndicLinkText = 9;
  // ... and of a problem's line, by whether it is an error
  IndicProblem: array[boolean] of Integer = (10, 11);
  // ... of the other places of the selected word, of the matches of a search, and of a partner put in by itself (hidden:
  // the same character typed goes over it)
  IndicPlace = 12;
  IndicMatch = 13;
  IndicPartner = 14;
  MarkColors: array[TLfsUIMarkKind] of TColor = (clNone, $0000A000, $000080FF, $00A8A8A8, $00005CEA, $0000A0E0, clRed);
  ChangeKinds: array[boolean] of TLfsUIMarkKind = (mkChanged, mkSaved); // by whether the change is saved
  ProblemKinds: array[boolean] of TLfsUIMarkKind = (mkWarning, mkError);
  ProblemNotes: array[boolean] of TLfsUINoteKind = (nkWarning, nkError);
  // The styles of the notes, past the lexer's and Scintilla's own
  StyleNote = 41;
  // Characters at a line's end: of a problem's text, of a value, and of an object or an array, which leaves room for the
  // others
  NoteMax = 160;
  LineValueMax = 40;
  LineObjectMax = 20;
  MaxMatches = 5000; // marked at most
  LineComment = '//';

  JsKeywords = 'async await break case catch class const continue debugger default delete do else ' +
    'export extends false finally for function if import in instanceof let new null of return ' +
    'static super switch this throw true try typeof undefined var void while with yield';

  // Brackets and quotes that are put in with their partners
  PairOpeners = '([{''"`';
  PairClosers = ')]}''"`';
  Brackets = ['(', ')', '[', ']', '{', '}'];
  Closers = [')', ']', '}'];

  IdentChars = ['A'..'Z', 'a'..'z', '0'..'9', '_', '$'];
  Digits = ['0'..'9'];
  // Styles of text that is not code: no completion there
  NotCode = [SCE_C_COMMENT, SCE_C_COMMENTLINE, SCE_C_COMMENTDOC, SCE_C_STRING, SCE_C_CHARACTER,
    SCE_C_STRINGEOL, SCE_C_REGEX, SCE_C_COMMENTLINEDOC, SCE_C_COMMENTDOCKEYWORD,
    SCE_C_COMMENTDOCKEYWORDERROR, SCE_C_STRINGRAW];
  // ... that goes on in the next line
  NotCodeOverLines = [SCE_C_COMMENT, SCE_C_COMMENTDOC, SCE_C_COMMENTDOCKEYWORD, SCE_C_COMMENTDOCKEYWORDERROR,
    SCE_C_STRINGRAW];

type
  // JavaScript's built-in functions and values of one owner: '' the global ones (constructors
  // too), a name with a capital an object's own (Math.max), a name with a small letter the methods
  // and properties of a value of that kind (a string's indexOf). Members separated by ';', each
  // 'name(params)' (a function) or 'name' (a value); a parameter '...name' takes the rest. They
  // give the completion's names and the call tips.
  TJsBuiltins = record
    Owner: string;
    Members: string;
  end;

const
  JsBuiltins: array[0..18] of TJsBuiltins = (
    (Owner: ''; Members: 'parseInt(string, radix);parseFloat(string);isNaN(value);isFinite(value);' +
      'encodeURIComponent(uriComponent);decodeURIComponent(encodedURIComponent);encodeURI(uri);' +
      'decodeURI(encodedURI);' +
      'Date();Date(value);Date(year, monthIndex, day, hours, minutes, seconds, milliseconds);' +
      'Array(length);Array(...items);Map(iterable);Set(iterable);WeakMap(iterable);WeakSet(iterable);' +
      'RegExp(pattern, flags);Promise(executor);Error(message, options);TypeError(message, options);' +
      'RangeError(message, options);Number(value);String(value);Boolean(value);Object(value);' +
      'Symbol(description);BigInt(value)'),
    (Owner: 'Math'; Members: 'abs(x);acos(x);acosh(x);asin(x);asinh(x);atan(x);atan2(y, x);atanh(x);' +
      'cbrt(x);ceil(x);clz32(x);cos(x);cosh(x);exp(x);expm1(x);floor(x);fround(x);hypot(...values);' +
      'imul(a, b);log(x);log10(x);log1p(x);log2(x);max(...values);min(...values);pow(base, exponent);' +
      'random();round(x);sign(x);sin(x);sinh(x);sqrt(x);tan(x);tanh(x);trunc(x);' +
      'E;LN10;LN2;LOG10E;LOG2E;PI;SQRT1_2;SQRT2'),
    (Owner: 'JSON'; Members: 'parse(text, reviver);stringify(value, replacer, space)'),
    (Owner: 'Object'; Members: 'assign(target, ...sources);create(proto, propertiesObject);' +
      'defineProperties(obj, props);defineProperty(obj, prop, descriptor);entries(obj);freeze(obj);' +
      'fromEntries(iterable);getOwnPropertyDescriptor(obj, prop);getOwnPropertyDescriptors(obj);' +
      'getOwnPropertyNames(obj);getPrototypeOf(obj);groupBy(items, callbackFn);hasOwn(obj, prop);' +
      'is(value1, value2);isExtensible(obj);isFrozen(obj);isSealed(obj);keys(obj);' +
      'preventExtensions(obj);seal(obj);setPrototypeOf(obj, prototype);values(obj)'),
    (Owner: 'Number'; Members: 'isFinite(value);isInteger(value);isNaN(value);isSafeInteger(value);' +
      'parseFloat(string);parseInt(string, radix);EPSILON;MAX_SAFE_INTEGER;MAX_VALUE;' +
      'MIN_SAFE_INTEGER;MIN_VALUE;NaN;NEGATIVE_INFINITY;POSITIVE_INFINITY'),
    (Owner: 'Array'; Members: 'from(arrayLike, mapFn, thisArg);isArray(value);of(...items)'),
    (Owner: 'String'; Members: 'fromCharCode(...codes);fromCodePoint(...codePoints);' +
      'raw(strings, ...substitutions)'),
    (Owner: 'Date'; Members: 'now();parse(dateString);' +
      'UTC(year, monthIndex, day, hours, minutes, seconds, milliseconds)'),
    (Owner: 'Map'; Members: 'groupBy(items, callbackFn)'),
    (Owner: 'Promise'; Members: 'all(iterable);allSettled(iterable);any(iterable);race(iterable);' +
      'reject(reason);resolve(value);withResolvers()'),
    (Owner: 'string'; Members: 'at(index);charAt(index);charCodeAt(index);codePointAt(index);' +
      'concat(...strings);endsWith(searchString, endPosition);includes(searchString, position);' +
      'indexOf(searchString, position);lastIndexOf(searchString, position);' +
      'localeCompare(compareString, locales, options);match(regexp);matchAll(regexp);normalize(form);' +
      'padEnd(targetLength, padString);padStart(targetLength, padString);repeat(count);' +
      'replace(pattern, replacement);replaceAll(pattern, replacement);search(regexp);' +
      'slice(indexStart, indexEnd);split(separator, limit);startsWith(searchString, position);' +
      'substring(indexStart, indexEnd);toLowerCase();toUpperCase();trim();trimEnd();trimStart();length'),
    (Owner: 'array'; Members: 'at(index);concat(...values);entries();every(callbackFn, thisArg);' +
      'fill(value, start, end);filter(callbackFn, thisArg);find(callbackFn, thisArg);' +
      'findIndex(callbackFn, thisArg);findLast(callbackFn, thisArg);findLastIndex(callbackFn, thisArg);' +
      'flat(depth);flatMap(callbackFn, thisArg);forEach(callbackFn, thisArg);' +
      'includes(searchElement, fromIndex);indexOf(searchElement, fromIndex);join(separator);keys();' +
      'lastIndexOf(searchElement, fromIndex);map(callbackFn, thisArg);pop();push(...items);' +
      'reduce(callbackFn, initialValue);reduceRight(callbackFn, initialValue);reverse();shift();' +
      'slice(start, end);some(callbackFn, thisArg);sort(compareFn);splice(start, deleteCount, ...items);' +
      'toReversed();toSorted(compareFn);toSpliced(start, skipCount, ...items);unshift(...items);' +
      'values();with(index, value);length'),
    (Owner: 'number'; Members: 'toFixed(digits);toPrecision(precision);toExponential(fractionDigits);' +
      'toString(radix)'),
    (Owner: 'date'; Members: 'getTime();getFullYear();getMonth();getDate();getDay();getHours();' +
      'getMinutes();getSeconds();getMilliseconds();getTimezoneOffset();setTime(time);' +
      'setFullYear(year, monthIndex, day);setMonth(monthIndex, day);setDate(day);' +
      'setHours(hours, minutes, seconds, milliseconds);setMinutes(minutes, seconds, milliseconds);' +
      'setSeconds(seconds, milliseconds);setMilliseconds(milliseconds);toISOString();' +
      'toLocaleDateString(locales, options);toLocaleTimeString(locales, options)'),
    (Owner: 'map'; Members: 'get(key);set(key, value);has(key);delete(key);clear();' +
      'forEach(callbackFn, thisArg);keys();values();entries();size'),
    (Owner: 'set'; Members: 'add(value);has(value);delete(value);clear();forEach(callbackFn, thisArg);' +
      'keys();values();entries();size'),
    (Owner: 'regexp'; Members: 'test(string);exec(string);lastIndex'),
    (Owner: 'promise'; Members: 'then(onFulfilled, onRejected);catch(onRejected);finally(onFinally)'),
    (Owner: 'object'; Members: 'hasOwnProperty(prop);toString();valueOf()'));

type
  // SCNotification of Scintilla.h
  PSCNotification = ^TSCNotification;
  TSCNotification = record
    hwndFrom: HWND;
    idFrom: TSciInt;
    code: Cardinal;
    position: TSciInt;
    ch: Integer;
    modifiers: Integer;
    modificationType: Integer;
    text: PAnsiChar;
    length: TSciInt;
    linesAdded: TSciInt;
    message: Integer;
    wParam: TSciInt;
    lParam: TSciInt;
    line: TSciInt;
    foldLevelNow: Integer;
    foldLevelPrev: Integer;
    margin: Integer;
    listType: Integer;
    x: Integer;
    y: Integer;
    token: Integer;
    annotationLinesAdded: TSciInt;
    updated: Integer;
    listCompletionMethod: Integer;
    characterSource: Integer;
  end;

  TCreateLexer = function(Name: PAnsiChar): Pointer; stdcall;

var
  SciModule: HMODULE;
  CreateLexer: TCreateLexer;
  SciLoadTried: boolean;
  SciError: string;

// LfsScriptEdit.dll, once; kept for the life of the process
procedure LoadScintilla;
begin
  if SciLoadTried then exit;
  SciLoadTried := true;
  try
    LfsDllBind(SciModule, 'LfsScriptEdit.dll', 'the script editor needs it beside the program', Exception,
      ['CreateLexer'], [@@CreateLexer]);
  except
    on E: Exception do SciError := E.Message;
  end;
end;

// The program's windows are dark: clWindow is a ground for light text
function OnDark: boolean;
begin
  Result := LfsIsDark(clWindow);
end;

function SelectionColor: TColor;
begin
  if OnDark then Result := $774300 else Result := $FFD6AD;
end;

// A link, and the argument at the caret in a call tip
function AccentColor: TColor;
begin
  if OnDark then Result := $FFB04D else Result := $CC6600;
end;

{ TLfsUISyntaxStyle }

constructor TLfsUISyntaxStyle.Create(AColor, ADarkColor: TColor; AStyle: TFontStyles);
begin
  inherited Create;
  FColor := AColor;
  FStyle := AStyle;
  FDefaultColor := AColor;
  FDarkColor := ADarkColor;
  FDefaultStyle := AStyle;
end;

procedure TLfsUISyntaxStyle.Assign(Source: TPersistent);
begin
  if Source is TLfsUISyntaxStyle then
    begin
      FColor := TLfsUISyntaxStyle(Source).Color;
      FStyle := TLfsUISyntaxStyle(Source).Style;
      if Assigned(FOnChange) then FOnChange(Self);
    end
  else
    inherited;
end;

procedure TLfsUISyntaxStyle.SetColor(const Value: TColor);
begin
  if LfsChange(FColor, Value) and Assigned(FOnChange) then FOnChange(Self);
end;

procedure TLfsUISyntaxStyle.SetStyle(const Value: TFontStyles);
begin
  if Value = FStyle then exit;
  FStyle := Value;
  if Assigned(FOnChange) then FOnChange(Self);
end;

function TLfsUISyntaxStyle.GetShown: TColor;
begin
  if (FColor = FDefaultColor) and OnDark then Result := FDarkColor else Result := FColor;
end;

function TLfsUISyntaxStyle.IsColorStored: boolean;
begin
  Result := FColor <> FDefaultColor;
end;

function TLfsUISyntaxStyle.IsStyleStored: boolean;
begin
  Result := FStyle <> FDefaultStyle;
end;

{ TLfsUISyntaxHighlight }

constructor TLfsUISyntaxHighlight.Create;

  function Kind(Color, Dark: TColor; Style: TFontStyles): TLfsUISyntaxStyle;
  begin
    Result := TLfsUISyntaxStyle.Create(Color, Dark, Style);
    Result.OnChange := StyleChange;
  end;

begin
  inherited;
  // The dark ones are Visual Studio's
  FKeyword := Kind(clNavy, $D69C56, [fsBold]);
  FStrings := Kind(clMaroon, $859DD6, []);
  FComment := Kind(clGreen, $4AA657, [fsItalic]);
  FNumber := Kind(clTeal, $A8CEB5, []);
  FName := Kind(clPurple, $AADCDC, []);
end;

destructor TLfsUISyntaxHighlight.Destroy;
begin
  FKeyword.Free;
  FStrings.Free;
  FComment.Free;
  FNumber.Free;
  FName.Free;
  inherited;
end;

procedure TLfsUISyntaxHighlight.Assign(Source: TPersistent);
begin
  if Source is TLfsUISyntaxHighlight then
    with TLfsUISyntaxHighlight(Source) do
      begin
        Self.FKeyword.Assign(Keyword);
        Self.FStrings.Assign(Strings);
        Self.FComment.Assign(Comment);
        Self.FNumber.Assign(Number);
        Self.FName.Assign(Name);
      end
  else
    inherited;
end;

procedure TLfsUISyntaxHighlight.StyleChange(Sender: TObject);
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TLfsUISyntaxHighlight.SetKeyword(const Value: TLfsUISyntaxStyle);
begin
  FKeyword.Assign(Value);
end;

procedure TLfsUISyntaxHighlight.SetStrings(const Value: TLfsUISyntaxStyle);
begin
  FStrings.Assign(Value);
end;

procedure TLfsUISyntaxHighlight.SetComment(const Value: TLfsUISyntaxStyle);
begin
  FComment.Assign(Value);
end;

procedure TLfsUISyntaxHighlight.SetNumber(const Value: TLfsUISyntaxStyle);
begin
  FNumber.Assign(Value);
end;

procedure TLfsUISyntaxHighlight.SetName(const Value: TLfsUISyntaxStyle);
begin
  FName.Assign(Value);
end;

{ TLfsUIScriptLines }

constructor TLfsUIScriptLines.Create(AEdit: TLfsUIScriptEdit);
begin
  inherited Create;
  FEdit := AEdit;
end;

destructor TLfsUIScriptLines.Destroy;
begin
  FBatch.Free;
  inherited;
end;

// The outermost BeginUpdate takes the text's lines; the outermost EndUpdate sets the text when
// they changed. Every access goes through an update, so a lone one works on the text as it is.
procedure TLfsUIScriptLines.SetUpdateState(Updating: Boolean);
begin
  if Updating then
    begin
      FBatch := TStringList.Create;
      FBatch.Text := FEdit.Text;
      FDirty := false;
    end
  else
    try
      if FDirty then FEdit.Text := FBatch.Text;
    finally
      FreeAndNil(FBatch);
    end;
end;

function TLfsUIScriptLines.Get(Index: Integer): string;
begin
  BeginUpdate;
  try
    Result := FBatch[Index];
  finally
    EndUpdate;
  end;
end;

function TLfsUIScriptLines.GetCount: Integer;
begin
  BeginUpdate;
  try
    Result := FBatch.Count;
  finally
    EndUpdate;
  end;
end;

function TLfsUIScriptLines.GetTextStr: string;
begin
  if Assigned(FBatch) then Result := FBatch.Text else Result := FEdit.Text;
end;

procedure TLfsUIScriptLines.SetTextStr(const Value: string);
begin
  if Assigned(FBatch) then
    begin
      FBatch.Text := Value;
      FDirty := true;
    end
  else
    FEdit.Text := Value;
end;

// Line Index set to S, S inserted at Index, or line Index deleted
procedure TLfsUIScriptLines.ChangeLine(Kind: TLfsUIScriptLinesChange; Index: Integer; const S: string);
begin
  BeginUpdate;
  try
    case Kind of
      lcPut: FBatch[Index] := S;
      lcInsert: FBatch.Insert(Index, S);
      lcDelete: FBatch.Delete(Index);
    end;
    FDirty := true;
  finally
    EndUpdate;
  end;
end;

procedure TLfsUIScriptLines.Put(Index: Integer; const S: string);
begin
  ChangeLine(lcPut, Index, S);
end;

procedure TLfsUIScriptLines.Insert(Index: Integer; const S: string);
begin
  ChangeLine(lcInsert, Index, S);
end;

procedure TLfsUIScriptLines.Delete(Index: Integer);
begin
  ChangeLine(lcDelete, Index, '');
end;

procedure TLfsUIScriptLines.Clear;
begin
  SetTextStr('');
end;
{ TLfsUIScriptEdit }

constructor TLfsUIScriptEdit.Create(AOwner: TComponent);
var
  Kind: TLfsUINoteKind;
begin
  inherited;
  ControlStyle := ControlStyle - [csSetCaption];
  Width := 300;
  Height := 200;
  TabStop := true;
  ParentColor := false;
  Color := clWindow;
  FBorderStyle := bsSingle;
  FSyntaxHighlight := TLfsUISyntaxHighlight.Create;
  FSyntaxHighlight.OnChange := HighlightChange;
  FLines := TLfsUIScriptLines.Create(Self);
  FSignatures := TStringList.Create;
  FHelp := TStringList.Create;
  for Kind := Low(Kind) to High(Kind) do FNotes[Kind] := TStringList.Create;
  FValuesBefore := TStringList.Create;
  FFeatures := [Low(TLfsUIEditFeature)..High(TLfsUIEditFeature)];
  FAddedCaret := -1;
  FCompletionChars := 3;
  FTabWidth := 2;
  FNames := TStringList.Create;
  FNames.Sorted := true;
  FNames.CaseSensitive := true;
  FNames.Duplicates := dupIgnore;
  FNames.OnChange := HighlightChange;
  FLink.Start := -1;
  FLinkWord.Start := -1;
  FConditions := TStringList.Create;
end;

destructor TLfsUIScriptEdit.Destroy;
var
  Kind: TLfsUINoteKind;
begin
  FConditions.Free;
  FNames.Free;
  for Kind := Low(Kind) to High(Kind) do FNotes[Kind].Free;
  FValuesBefore.Free;
  FHelp.Free;
  FSignatures.Free;
  FLines.Free;
  FSyntaxHighlight.Free;
  inherited;
end;

class function TLfsUIScriptEdit.Available: boolean;
begin
  LoadScintilla;
  Result := SciModule <> 0;
end;

class function TLfsUIScriptEdit.LoadError: string;
begin
  LoadScintilla;
  Result := SciError;
end;

procedure TLfsUIScriptEdit.CreateParams(var Params: TCreateParams);
begin
  if not (csDesigning in ComponentState) then LoadScintilla;
  inherited;
  if SciModule <> 0 then
    begin
      CreateSubClass(Params, 'Scintilla');
      // CreateSubClass adds CS_HREDRAW and CS_VREDRAW: every resize (a splitter dragged) would repaint the whole
      // window; Scintilla repaints what a new size needs itself
      Params.WindowClass.style := Params.WindowClass.style and not (CS_HREDRAW or CS_VREDRAW);
    end;
  // A flat 1 px border (WMNCPaint), not the classic sunken edge
  if FBorderStyle = bsSingle then Params.Style := Params.Style or WS_BORDER;
  Params.ExStyle := Params.ExStyle and not WS_EX_CLIENTEDGE;
  Params.Style := Params.Style or WS_CLIPCHILDREN;
end;

function TLfsUIScriptEdit.HasScintilla: boolean;
begin
  Result := HandleAllocated and Assigned(FDirectFn);
end;

procedure TLfsUIScriptEdit.CreateWnd;
var
  IsError: boolean;
  Kind: TLfsUINoteKind;
  Marker: Integer;

  // A box behind the text in the colour of the marks
  procedure Box(Indicator: Integer; Kind: TLfsUIMarkKind);
  begin
    Sci(SCI_INDICSETSTYLE, Indicator, INDIC_STRAIGHTBOX);
    Sci(SCI_INDICSETFORE, Indicator, MarkColors[Kind]);
    Sci(SCI_INDICSETALPHA, Indicator, 70);
    Sci(SCI_INDICSETOUTLINEALPHA, Indicator, 160);
    Sci(SCI_INDICSETUNDER, Indicator, 1);
  end;

begin
  inherited;
  FDirectFn := nil;
  FDirectPtr := nil;
  FMarksPosted := false;
  FStyled := false;
  if SciModule = 0 then exit;
  @FDirectFn := Pointer(SendMessage(Handle, SCI_GETDIRECTFUNCTION, 0, 0));
  FDirectPtr := Pointer(SendMessage(Handle, SCI_GETDIRECTPOINTER, 0, 0));
  Sci(SCI_SETCODEPAGE, SC_CP_UTF8);
  // Changes to the text are told (SCEN_CHANGE: OnChange)
  Sci(SCI_SETMODEVENTMASK, SC_MOD_INSERTTEXT or SC_MOD_DELETETEXT);
  Sci(SCI_USEPOPUP, SC_POPUP_ALL);
  // Several carets, all typing; a column can go past the ends of its lines
  Sci(SCI_SETMULTIPLESELECTION, 1);
  Sci(SCI_SETADDITIONALSELECTIONTYPING, 1);
  Sci(SCI_SETMULTIPASTE, SC_MULTIPASTE_EACH);
  Sci(SCI_AUTOCSETMULTI, SC_MULTIAUTOC_EACH);
  Sci(SCI_SETVIRTUALSPACEOPTIONS, SCVS_RECTANGULARSELECTION);
  Sci(SCI_SETINDENTATIONGUIDES, SC_IV_LOOKBOTH);
  Sci(SCI_EOLANNOTATIONSETVISIBLE, EOLANNOTATION_STANDARD);
  ApplyIndent;
  ApplyRightMargin;
  Sci(SCI_SETSCROLLWIDTHTRACKING, 1);
  Sci(SCI_SETSCROLLWIDTH, 1);
  Sci(SCI_AUTOCSETIGNORECASE, 1);
  Sci(SCI_AUTOCSETCASEINSENSITIVEBEHAVIOUR, SC_CASEINSENSITIVEBEHAVIOUR_IGNORECASE);
  Sci(SCI_AUTOCSETORDER, SC_ORDER_PERFORMSORT);
  Sci(SCI_AUTOCSETMAXHEIGHT, 12);
  // A one-pixel border: the sizing frame of a resizable list shows as a thick grey band at its top
  Sci(SCI_AUTOCSETOPTIONS, SC_AUTOCOMPLETE_FIXED_SIZE);
  Sci(SCI_SETILEXER, 0, TSciInt(CreateLexer('cpp')));
  // `...` strings are strings (SCE_C_STRINGRAW)
  SetLexerProperty('lexer.cpp.backquoted.strings', '1');
  // Fold levels for the blocks and the /* */ comments of several lines; a blank line after a block
  // stays out of its fold
  SetLexerProperty('fold', '1');
  SetLexerProperty('fold.comment', '1');
  SetLexerProperty('fold.compact', '0');
  // Margins: numbers, then the symbols, where a click toggles a breakpoint, the bars of the lines changed, the folds
  Sci(SCI_SETMARGINS, 4);
  Sci(SCI_SETMARGINTYPEN, MarginNumbers, SC_MARGIN_NUMBER);
  Sci(SCI_SETMARGINMASKN, MarginNumbers, 0);
  Sci(SCI_SETMARGINTYPEN, MarginSymbols, SC_MARGIN_SYMBOL);
  Sci(SCI_SETMARGINMASKN, MarginSymbols, SymbolMarks);
  Sci(SCI_SETMARGINSENSITIVEN, MarginSymbols, 1);
  Sci(SCI_SETMARGINSENSITIVEN, MarginNumbers, 1);
  Sci(SCI_SETMARGINTYPEN, MarginChanges, SC_MARGIN_SYMBOL);
  Sci(SCI_SETMARGINMASKN, MarginChanges, SC_MASK_HISTORY);
  for Marker := SC_MARKNUM_HISTORY_REVERTED_TO_ORIGIN to SC_MARKNUM_HISTORY_REVERTED_TO_MODIFIED do
    begin
      Sci(SCI_MARKERSETFORE, Marker, MarkColors[ChangeKinds[Marker = SC_MARKNUM_HISTORY_SAVED]]);
      Sci(SCI_MARKERSETBACK, Marker, MarkColors[ChangeKinds[Marker = SC_MARKNUM_HISTORY_SAVED]]);
    end;
  ApplyMarginSizes;
  Sci(SCI_MARKERDEFINE, MarkCondition, SC_MARK_EMPTY);
  FConditions.Clear;
  Sci(SCI_MARKERDEFINE, MarkNote, SC_MARK_EMPTY);
  for Kind := Low(Kind) to High(Kind) do FNotes[Kind].Clear;
  Sci(SCI_MARKERDEFINE, MarkExec, SC_MARK_SHORTARROW);
  Sci(SCI_MARKERDEFINE, MarkBreakLine, SC_MARK_BACKGROUND);
  Sci(SCI_MARKERDEFINE, MarkErrorLine, SC_MARK_BACKGROUND);
  Sci(SCI_MARKERDEFINE, MarkExecLine, SC_MARK_BACKGROUND);
  Sci(SCI_INDICSETSTYLE, IndicLinkLine, INDIC_PLAIN);
  Sci(SCI_INDICSETSTYLE, IndicLinkText, INDIC_TEXTFORE);
  for IsError := false to true do
    begin
      Sci(SCI_INDICSETSTYLE, IndicProblem[IsError], INDIC_SQUIGGLE);
      Sci(SCI_INDICSETFORE, IndicProblem[IsError], ColorToRGB(MarkColors[ProblemKinds[IsError]]));
    end;
  Box(IndicPlace, mkPlace);
  Box(IndicMatch, mkMatch);
  Sci(SCI_INDICSETSTYLE, IndicPartner, INDIC_HIDDEN);
  Sci(SCI_SETMOUSEDWELLTIME, DwellTime);
  FLink.Start := -1;
  FLinkWord.Start := -1;
  ApplyKeywords;
  ApplyColors;
  FQuiet := true;
  try
    SetText(FText);
  finally
    FQuiet := false;
  end;
  ClearUndo;
  Sci(SCI_SETSAVEPOINT);
  MarkLine(FExecLine, MarkExec, MarkExecLine);
  MarkLine(FErrorLine, -1, MarkErrorLine);
end;

// A breakpoint's mark (Marker): Filled, a disc of BreakDiameter pixels, red with a one-pixel darker rim (a
// breakpoint); else a red ring of RingWidth pixels, nothing inside it (a breakpoint switched off); smoothed (each
// pixel's colour and opacity from 4 x 4 samples), in a BreakImage pixels square image (RGBA). The sizes: at 96 dpi
procedure TLfsUIScriptEdit.DefineBreakpointMark(Marker: Integer; Filled: boolean);
const
  BreakSize = 12;
  BreakDiameter = 10;
  RingWidth = 1.5;
  Samples = 4;
  Fill: array[0..2] of Byte = (220, 40, 40);
  Rim: array[0..2] of Byte = (150, 20, 20);
var
  Pixels: AnsiString;
  BreakImage, x, y, sx, sy, Outer, Inner, c: Integer;
  Scale, Centre, R, RInner, dx, dy, d: Single;
begin
  BreakImage := Px(BreakSize);
  Scale := BreakImage / BreakSize;
  SetLength(Pixels, BreakImage * BreakImage * 4);
  Centre := BreakImage / 2;
  R := BreakDiameter / 2 * Scale;
  if Filled then RInner := R - Scale else RInner := R - RingWidth * Scale;
  for y := 0 to BreakImage - 1 do
    for x := 0 to BreakImage - 1 do
      begin
        // Samples inside the disc, and inside it less the rim
        Outer := 0;
        Inner := 0;
        for sy := 0 to Samples - 1 do
          for sx := 0 to Samples - 1 do
            begin
              dx := x + (sx + 0.5) / Samples - Centre;
              dy := y + (sy + 0.5) / Samples - Centre;
              d := Sqrt(dx * dx + dy * dy);
              if d <= R then Inc(Outer);
              if d <= RInner then Inc(Inner);
            end;
        for c := 0 to 2 do
          if Outer = 0 then
            Pixels[(y * BreakImage + x) * 4 + c + 1] := #0
          else if Filled then
            Pixels[(y * BreakImage + x) * 4 + c + 1] := AnsiChar((Inner * Fill[c] + (Outer - Inner) * Rim[c]) div Outer)
          else
            Pixels[(y * BreakImage + x) * 4 + c + 1] := AnsiChar(Fill[c]);
        // The disc's coverage, or the ring's (the disc less its inside)
        if not Filled then Dec(Outer, Inner);
        Pixels[(y * BreakImage + x) * 4 + 4] := AnsiChar(Outer * 255 div (Samples * Samples));
      end;
  Sci(SCI_RGBAIMAGESETWIDTH, BreakImage);
  Sci(SCI_RGBAIMAGESETHEIGHT, BreakImage);
  Sci(SCI_MARKERDEFINERGBAIMAGE, Marker, TSciInt(PAnsiChar(Pixels)));
end;

// The fold margin: boxes with a tree (+ folded, - open) in the margins' grey, the block the caret
// is in drawn in the highlight colour (Scintilla's default red would read as a breakpoint or an
// error); Scintilla folds and unfolds on a click and unfolds hidden lines it must show
// (a change there, the caret going there); a light line (the frame's clBtnShadow, not the text's
// colour) under a folded block
procedure TLfsUIScriptEdit.DefineFolds;
const
  Markers: array[0..6] of array[0..1] of Integer = (
    (SC_MARKNUM_FOLDEROPEN, SC_MARK_BOXMINUS), (SC_MARKNUM_FOLDER, SC_MARK_BOXPLUS),
    (SC_MARKNUM_FOLDERSUB, SC_MARK_VLINE), (SC_MARKNUM_FOLDERTAIL, SC_MARK_LCORNER),
    (SC_MARKNUM_FOLDEREND, SC_MARK_BOXPLUSCONNECTED), (SC_MARKNUM_FOLDEROPENMID, SC_MARK_BOXMINUSCONNECTED),
    (SC_MARKNUM_FOLDERMIDTAIL, SC_MARK_TCORNER));
var
  i: Integer;
begin
  Sci(SCI_SETMARGINTYPEN, MarginFolds, SC_MARGIN_SYMBOL);
  Sci(SCI_SETMARGINMASKN, MarginFolds, SC_MASK_FOLDERS);
  Sci(SCI_SETMARGINSENSITIVEN, MarginFolds, 1);
  // The margin in the others' colour, not Scintilla's checkerboard
  Sci(SCI_SETFOLDMARGINCOLOUR, 1, ColorToRGB(clBtnFace));
  Sci(SCI_SETFOLDMARGINHICOLOUR, 1, ColorToRGB(clBtnFace));
  for i := Low(Markers) to High(Markers) do
    begin
      Sci(SCI_MARKERDEFINE, Markers[i][0], Markers[i][1]);
      Sci(SCI_MARKERSETFORE, Markers[i][0], ColorToRGB(clWindow));
      Sci(SCI_MARKERSETBACK, Markers[i][0], ColorToRGB(clGrayText));
      Sci(SCI_MARKERSETBACKSELECTED, Markers[i][0], ColorToRGB(clHighlight));
    end;
  Sci(SCI_MARKERENABLEHIGHLIGHT, 1);
  Sci(SCI_SETAUTOMATICFOLD, SC_AUTOMATICFOLD_SHOW or SC_AUTOMATICFOLD_CLICK or SC_AUTOMATICFOLD_CHANGE);
  Sci(SCI_SETFOLDFLAGS, SC_FOLDFLAG_LINEAFTER_CONTRACTED);
  // An element's colour carries an alpha byte: opaque
  SetElementColor(SC_ELEMENT_FOLD_LINE, clBtnShadow);
  // A box behind a folded line's text: the mouse resting on it shows what is folded (ShowFoldTip)
  Sci(SCI_FOLDDISPLAYTEXTSETSTYLE, SC_FOLDDISPLAYTEXT_BOXED);
  SciText(SCI_SETDEFAULTFOLDDISPLAYTEXT, 0, ' ... ');
end;

// The text kept while the window is made again (a property that recreates it)
procedure TLfsUIScriptEdit.DestroyWnd;
begin
  FreeAndNil(FTip);
  FreeAndNil(FValueTip);
  FreeAndNil(FCodeTip);
  if HasScintilla then FText := GetText;
  FDirectFn := nil;
  inherited;
end;

// A lexer property (both strings: a one-character literal would be a Char cast to a pointer)
procedure TLfsUIScriptEdit.SetLexerProperty(const Name, Value: AnsiString);
begin
  Sci(SCI_SETPROPERTY, TSciInt(PAnsiChar(Name)), TSciInt(PAnsiChar(Value)));
end;

function TLfsUIScriptEdit.Sci(Msg: Cardinal; W: TSciInt; L: TSciInt): TSciInt;
begin
  if Assigned(FDirectFn) then
    Result := FDirectFn(FDirectPtr, Msg, W, L)
  else if HandleAllocated then
    Result := SendMessage(Handle, Msg, W, L)
  else
    Result := 0;
end;

// A message whose lParam is text: S as UTF-8
function TLfsUIScriptEdit.SciText(Msg: Cardinal; W: TSciInt; const S: string): TSciInt;
var
  U: TLfsUtf8;
begin
  U := LfsToUtf8(S);
  Result := Sci(Msg, W, TSciInt(PAnsiChar(U)));
end;

// A message that writes Len bytes of UTF-8 text and its #0 into lParam: the text
function TLfsUIScriptEdit.SciString(Msg: Cardinal; W: TSciInt; Len: Integer): string;
var
  U: TLfsUtf8;
begin
  SetLength(U, Len + 1);
  Sci(Msg, W, TSciInt(PAnsiChar(U)));
  Result := LfsFromUtf8(PAnsiChar(U), Len);
end;

function TLfsUIScriptEdit.GetText: string;
var
  Len: Integer;
begin
  if not HasScintilla then
    begin
      Result := FText;
      exit;
    end;
  Len := Sci(SCI_GETTEXTLENGTH);
  Result := SciString(SCI_GETTEXT, Len + 1, Len);
end;

// Set by the program: also while the editor is read-only (a read-only Scintilla takes no text).
// One change (Scintilla tells two: the text removed, then the new one), none while FQuiet.
procedure TLfsUIScriptEdit.SetText(const Value: string);
var
  WasQuiet: boolean;
begin
  FText := Value;
  if HasScintilla then
    begin
      WasQuiet := FQuiet;
      FQuiet := true;
      // They are of the text before
      ShowValues(0);
      ClearProblems;
      Sci(SCI_SETREADONLY, 0);
      try
        SciText(SCI_SETTEXT, 0, Value);
        FStyled := false;
        // From its start, the scroll bars for this text: the width followed only grows, so it kept the last text's
        Sci(SCI_SETXOFFSET, 0);
        Sci(SCI_SETFIRSTVISIBLELINE, 0);
        Sci(SCI_SETSCROLLWIDTH, 1);
      finally
        ApplyReadOnly;
        FQuiet := WasQuiet;
      end;
    end;
  if not FQuiet then Change;
end;

function TLfsUIScriptEdit.GetModified: boolean;
begin
  Result := HasScintilla and (Sci(SCI_GETMODIFY) <> 0);
end;

procedure TLfsUIScriptEdit.SetModified(const Value: boolean);
begin
  if Value then exit;
  Sci(SCI_SETSAVEPOINT);
  ScrollMarksChanged;
end;

function TLfsUIScriptEdit.GetLineCount: Integer;
begin
  if HasScintilla then Result := Sci(SCI_GETLINECOUNT) else Result := 1;
end;

procedure TLfsUIScriptEdit.SetLines(const Value: TStrings);
begin
  FLines.Assign(Value);
end;

// The position Count characters after From (the end of the text past it)
function TLfsUIScriptEdit.CharPos(From: TSciInt; Count: Integer): TSciInt;
begin
  if Count <= 0 then
    Result := From
  else
    begin
      Result := Sci(SCI_POSITIONRELATIVE, From, Count);
      if Result = 0 then Result := Sci(SCI_GETLENGTH);
    end;
end;

function TLfsUIScriptEdit.GetSelStart: Integer;
begin
  if HasScintilla then Result := Sci(SCI_COUNTCHARACTERS, 0, Sci(SCI_GETSELECTIONSTART)) else Result := 0;
end;

procedure TLfsUIScriptEdit.SetSelStart(const Value: Integer);
var
  P: TSciInt;
begin
  if not HasScintilla then exit;
  P := CharPos(0, Value);
  Sci(SCI_SETSEL, P, P);
end;

function TLfsUIScriptEdit.GetSelLength: Integer;
begin
  if HasScintilla then
    Result := Sci(SCI_COUNTCHARACTERS, Sci(SCI_GETSELECTIONSTART), Sci(SCI_GETSELECTIONEND))
  else
    Result := 0;
end;

procedure TLfsUIScriptEdit.SetSelLength(const Value: Integer);
var
  P: TSciInt;
begin
  if not HasScintilla then exit;
  P := Sci(SCI_GETSELECTIONSTART);
  Sci(SCI_SETSEL, P, CharPos(P, Value));
end;

function TLfsUIScriptEdit.SelText: string;
var
  Len: Integer;
begin
  Result := '';
  if not HasScintilla then exit;
  Len := Sci(SCI_GETSELECTIONEND) - Sci(SCI_GETSELECTIONSTART);
  if Len > 0 then Result := SciString(SCI_GETSELTEXT, 0, Len);
end;

// Scintilla's search in a target range (backward when Start is past Stop), the match the target
function TLfsUIScriptEdit.SearchFor(const Search: TLfsUISearch; Start, Stop: TSciInt): boolean;
var
  Flags: TSciInt;
begin
  Flags := 0;
  if Search.MatchCase then Flags := Flags or SCFIND_MATCHCASE;
  if Search.RegExp then Flags := Flags or SCFIND_REGEXP or SCFIND_CXX11REGEX
  else if Search.WholeWord then Flags := Flags or SCFIND_WHOLEWORD;
  Sci(SCI_SETSEARCHFLAGS, Flags);
  Sci(SCI_SETTARGETRANGE, Start, Stop);
  Result := SciText(SCI_SEARCHINTARGET, Length(LfsToUtf8(Search.What)), Search.What) >= 0;
end;

function TLfsUIScriptEdit.ValidSearch(const Search: TLfsUISearch): boolean;
begin
  Sci(SCI_SETSTATUS, 0);
  SearchFor(Search, 0, 0);
  Result := Sci(SCI_GETSTATUS) <> SC_STATUS_WARN_REGEX;
  Sci(SCI_SETSTATUS, 0);
end;

// Where Search finds something, Limit at most; WithEmpty: places without a character too, which a regular expression can
// find ('^')
function TLfsUIScriptEdit.MatchesOf(const Search: TLfsUISearch; Limit: Integer; WithEmpty: boolean): TSciRanges;
var
  From, Len: TSciInt;
  n: Integer;
  Match: TSciRange;
begin
  Result := nil;
  if not HasScintilla or (Search.What = '') then exit;
  n := 0;
  From := 0;
  Len := Sci(SCI_GETLENGTH);
  while (From <= Len) and (n < Limit) and SearchFor(Search, From, Len) do
    begin
      Match.Start := Sci(SCI_GETTARGETSTART);
      Match.Stop := Sci(SCI_GETTARGETEND);
      if WithEmpty or (Match.Stop > Match.Start) then
        begin
          if n = Length(Result) then SetLength(Result, 2 * n + 16);
          Result[n] := Match;
          Inc(n);
        end;
      From := Match.Stop;
      if Match.Stop > Match.Start then continue;
      if From = Len then break;
      From := Sci(SCI_POSITIONAFTER, From);
    end;
  SetLength(Result, n);
end;

function TLfsUIScriptEdit.FindText(const Search: TLfsUISearch; Down: boolean): boolean;
var
  Start, Stop, Len: TSciInt;
begin
  Result := false;
  if not HasScintilla or (Search.What = '') then exit;
  Len := Sci(SCI_GETLENGTH);
  Start := Sci(SCI_GETSELECTIONSTART);
  Stop := Sci(SCI_GETSELECTIONEND);
  if Down then
    begin
      Result := SearchFor(Search, Stop, Len);
      // A place without a character is found again where it is
      if Result and (Start = Stop) and (Sci(SCI_GETTARGETEND) = Stop) then
        Result := (Stop < Len) and SearchFor(Search, Sci(SCI_POSITIONAFTER, Stop), Len);
      Result := Result or SearchFor(Search, 0, Stop);
    end
  else
    Result := SearchFor(Search, Start, 0) or SearchFor(Search, Len, Start);
  if Result then SelectRange(Sci(SCI_GETTARGETSTART), Sci(SCI_GETTARGETEND));
end;

// The target, what Search has just found, replaced: the groups of a regular expression are Scintilla's, '\1' there
procedure TLfsUIScriptEdit.ReplaceTarget(const Search: TLfsUISearch; const By: string);
var
  S: string;
  i: Integer;
begin
  S := By;
  if Search.RegExp then
    for i := 1 to Length(S) - 1 do
      if (S[i] = '$') and LfsCharIn(S[i + 1], Digits) then S[i] := '\';
  if Search.RegExp then SciText(SCI_REPLACETARGETRE, -1, S) else SciText(SCI_REPLACETARGET, -1, S);
end;

function TLfsUIScriptEdit.ReplaceFound(const Search: TLfsUISearch; const By: string): boolean;
var
  Start: TSciInt;
begin
  Result := false;
  if not HasScintilla or FReadOnly or (Search.What = '') then exit;
  Start := Sci(SCI_GETSELECTIONSTART);
  // Up to the text's end: an expression can look at what is behind its match
  Result := SearchFor(Search, Start, Sci(SCI_GETLENGTH)) and (Sci(SCI_GETTARGETSTART) = Start) and
    (Sci(SCI_GETTARGETEND) = Sci(SCI_GETSELECTIONEND));
  if not Result then exit;
  ReplaceTarget(Search, By);
  Sci(SCI_SETSEL, Start, Sci(SCI_GETTARGETEND));
end;

// From the last to the first: the places ahead stay where they are, and what is put in is not searched
function TLfsUIScriptEdit.ReplaceAll(const Search: TLfsUISearch; const By: string): Integer;
var
  Matches: TSciRanges;
  i: Integer;
begin
  Result := 0;
  if not HasScintilla or FReadOnly then exit;
  Matches := MatchesOf(Search, MaxInt, true);
  Sci(SCI_BEGINUNDOACTION);
  try
    for i := High(Matches) downto 0 do
      // Found again for its groups
      if SearchFor(Search, Matches[i].Start, Sci(SCI_GETLENGTH)) then
        begin
          ReplaceTarget(Search, By);
          Inc(Result);
        end;
  finally
    Sci(SCI_ENDUNDOACTION);
  end;
end;

// An indicator from Start to Stop, or none there
procedure TLfsUIScriptEdit.SetIndicator(Indicator: Integer; Start, Stop: TSciInt; Shown: boolean);
const
  Msgs: array[boolean] of Cardinal = (SCI_INDICATORCLEARRANGE, SCI_INDICATORFILLRANGE);
begin
  Sci(SCI_SETINDICATORCURRENT, Indicator);
  Sci(Msgs[Shown], Start, Stop - Start);
end;

// An indicator at the Ranges alone
procedure TLfsUIScriptEdit.SetIndicators(Indicator: Integer; const Ranges: TSciRanges);
var
  i: Integer;
begin
  SetIndicator(Indicator, 0, Sci(SCI_GETLENGTH), false);
  for i := 0 to High(Ranges) do SetIndicator(Indicator, Ranges[i].Start, Ranges[i].Stop, true);
end;

// The matches of FSearch in the text as it is now
procedure TLfsUIScriptEdit.FindMatches;
begin
  if (FSearch.What = '') and (FMatches = nil) then exit;
  FMatches := MatchesOf(FSearch, MaxMatches);
  SetIndicators(IndicMatch, FMatches);
end;

function TLfsUIScriptEdit.MarkMatches(const Search: TLfsUISearch): Integer;
begin
  FSearch := Search;
  FindMatches;
  FindPlaces;
  ScrollMarksChanged;
  Result := Length(FMatches);
end;

procedure TLfsUIScriptEdit.ClearMatches;
var
  None: TLfsUISearch;
begin
  None := FSearch;
  None.What := '';
  MarkMatches(None);
end;

function TLfsUIScriptEdit.MatchIndex: Integer;
begin
  Result := Length(FMatches);
  while (Result > 0) and ((FMatches[Result - 1].Start <> Sci(SCI_GETSELECTIONSTART)) or
    (FMatches[Result - 1].Stop <> Sci(SCI_GETSELECTIONEND))) do Dec(Result);
end;

// The selection (the main one of several) is a whole word
function TLfsUIScriptEdit.WordSelected: boolean;
var
  Start, Stop: TSciInt;
begin
  Start := Sci(SCI_GETSELECTIONSTART);
  Stop := Sci(SCI_GETSELECTIONEND);
  Result := (Stop > Start) and (Sci(SCI_WORDSTARTPOSITION, Stop, 1) = Start) and
    (Sci(SCI_WORDENDPOSITION, Start, 1) = Stop);
end;

// The other places of the word selected, when it is a whole one; not while a search shows its matches
procedure TLfsUIScriptEdit.FindPlaces;
var
  Word: TLfsUISearch;
begin
  Word.What := '';
  Word.MatchCase := true;
  Word.WholeWord := true;
  Word.RegExp := false;
  if (FSearch.What = '') and (Sci(SCI_GETSELECTIONS) = 1) and WordSelected then
    Word.What := SelText;
  if (Word.What = FPlaceWord) and (Word.What = '') then exit;
  FPlaceWord := Word.What;
  FPlaces := MatchesOf(Word, MaxMatches);
  // One is the selection itself
  if Length(FPlaces) < 2 then FPlaces := nil;
  SetIndicators(IndicPlace, FPlaces);
end;

procedure TLfsUIScriptEdit.ReplaceRange(Start, Stop: TSciInt; const By: string);
begin
  Sci(SCI_SETTARGETRANGE, Start, Stop);
  SciText(SCI_REPLACETARGET, -1, By);
end;

// The lines the selection touches, else the caret's (0 based)
procedure TLfsUIScriptEdit.SelectedLines(out First, Last: Integer);
begin
  First := Sci(SCI_LINEFROMPOSITION, Sci(SCI_GETSELECTIONSTART));
  Last := Sci(SCI_LINEFROMPOSITION, Sci(SCI_GETSELECTIONEND));
  // A selection that ends at a line's start has none of it
  if (Last > First) and (Sci(SCI_POSITIONFROMLINE, Last) = Sci(SCI_GETSELECTIONEND)) then Dec(Last);
end;

// The lines from First on in another order, as one step to undo (a replacement is one): Order has for each place the
// line, counted from First, that comes there. Their breakpoints go along
procedure TLfsUIScriptEdit.ReorderLines(First: Integer; Order: TList);
type
  TRow = record
    Text, Condition: string;
    HasBreak, Enabled: boolean;
  end;
var
  Rows: array of TRow;
  Text: string;
  i, Line: Integer;
begin
  SetLength(Rows, Order.Count);
  for i := 0 to High(Rows) do
    begin
      Line := First + i;
      Rows[i].Text := LineText(Line);
      Rows[i].HasBreak := HasBreakpoint(Line + 1);
      Rows[i].Enabled := BreakpointEnabled(Line + 1);
      Rows[i].Condition := BreakpointCondition[Line + 1];
      if Rows[i].HasBreak then ToggleBreakpoint(Line + 1);
    end;
  Text := '';
  for i := 0 to High(Rows) do
    begin
      if i > 0 then Text := Text + #13#10;
      Text := Text + Rows[Integer(Order[i])].Text;
    end;
  ReplaceRange(Sci(SCI_POSITIONFROMLINE, First), Sci(SCI_GETLINEENDPOSITION, First + High(Rows)), Text);
  for i := 0 to High(Rows) do
    with Rows[Integer(Order[i])] do
      if HasBreak then SetBreakpoint(First + i + 1, Enabled, Condition);
end;

// The selected lines a line up (Step -1) or down (1), selected as they were
procedure TLfsUIScriptEdit.MoveLines(Step: Integer);
var
  First, Last, From, i: Integer;
  Anchor, Caret: TSciInt;
  Order: TList;

  // A position in the lines moved, where they are then
  function Moved(Line, Offset: TSciInt): TSciInt;
  begin
    Result := Min(Sci(SCI_POSITIONFROMLINE, Line + Step) + Offset, Sci(SCI_GETLENGTH));
  end;

var
  AnchorLine, CaretLine: TSciInt;
begin
  SelectedLines(First, Last);
  if (First + Step < 0) or (Last + Step >= LineCount) then exit;
  Anchor := Sci(SCI_GETANCHOR);
  Caret := Sci(SCI_GETCURRENTPOS);
  AnchorLine := Sci(SCI_LINEFROMPOSITION, Anchor);
  CaretLine := Sci(SCI_LINEFROMPOSITION, Caret);
  Dec(Anchor, LineStartOf(Anchor));
  Dec(Caret, LineStartOf(Caret));
  From := Min(First, First + Step);
  Order := TList.Create;
  try
    for i := 0 to Last - First + 1 do Order.Add(Pointer(i));
    // The line beside them goes to their other side
    if Step < 0 then Order.Move(0, Order.Count - 1) else Order.Move(Order.Count - 1, 0);
    ReorderLines(From, Order);
  finally
    Order.Free;
  end;
  Sci(SCI_SETSEL, Moved(AnchorLine, Anchor), Moved(CaretLine, Caret));
end;

// The selected lines, or the caret's and the next, as one, with a space between them
procedure TLfsUIScriptEdit.JoinLines;
var
  First, Last, Line: Integer;
  Start, Stop, LineStart: TSciInt;
begin
  SelectedLines(First, Last);
  if Last = First then Inc(Last);
  if Last >= LineCount then exit;
  Start := 0;
  Sci(SCI_BEGINUNDOACTION);
  try
    for Line := Last - 1 downto First do
      begin
        LineStart := Sci(SCI_POSITIONFROMLINE, Line);
        Start := Sci(SCI_GETLINEENDPOSITION, Line);
        while (Start > LineStart) and (CharAt(Start - 1) in [' ', #9]) do Dec(Start);
        Stop := Sci(SCI_GETLINEINDENTPOSITION, Line + 1);
        if (Start > LineStart) and (Stop < Sci(SCI_GETLINEENDPOSITION, Line + 1)) then ReplaceRange(Start, Stop, ' ')
        else ReplaceRange(Start, Stop, '');
      end;
  finally
    Sci(SCI_ENDUNDOACTION);
  end;
  Sci(SCI_SETSEL, Start, Start);
end;

// By their text, then as they were
function CompareLines(List: TStringList; A, B: Integer): Integer;
begin
  Result := AnsiCompareText(List[A], List[B]);
  if Result = 0 then Result := Integer(List.Objects[A]) - Integer(List.Objects[B]);
end;

// The selected lines by their text, or the other way round when they are so already
procedure TLfsUIScriptEdit.SortLines;
var
  First, Last, i: Integer;
  Lines: TStringList;
  Order: TList;
  Sorted: boolean;
begin
  SelectedLines(First, Last);
  if Last = First then exit;
  Lines := TStringList.Create;
  Order := TList.Create;
  try
    for i := First to Last do
      Lines.AddObject(LineText(i), TObject(i - First));
    Lines.CustomSort(CompareLines);
    Sorted := true;
    for i := 0 to Lines.Count - 1 do
      begin
        if Integer(Lines.Objects[i]) <> i then Sorted := false;
        Order.Add(Lines.Objects[i]);
      end;
    if Sorted then
      for i := 0 to Order.Count - 1 do Order[i] := Pointer(Order.Count - 1 - i);
    ReorderLines(First, Order);
  finally
    Order.Free;
    Lines.Free;
  end;
  SelectLines(First, Last);
end;

// The next place of the selected text (All: every place) selected too; without a selection the word at the caret first
procedure TLfsUIScriptEdit.SelectPlaces(All: boolean);
const
  Messages: array[boolean] of Cardinal = (SCI_MULTIPLESELECTADDNEXT, SCI_MULTIPLESELECTADDEACH);
var
  Flags: TSciInt;
begin
  Flags := SCFIND_MATCHCASE;
  if (Sci(SCI_GETSELECTIONEMPTY) <> 0) or WordSelected then Flags := Flags or SCFIND_WHOLEWORD;
  Sci(SCI_SETSEARCHFLAGS, Flags);
  Sci(SCI_TARGETWHOLEDOCUMENT);
  if All and (Sci(SCI_GETSELECTIONEMPTY) <> 0) then Sci(Messages[false]);
  Sci(Messages[All]);
  Sci(SCI_SCROLLCARET);
end;

// One more caret on the line above (Step -1) or below (1), in the column of the first
procedure TLfsUIScriptEdit.AddCaret(Step: Integer);
var
  Caret: TSciInt;
  Line: Integer;
begin
  Caret := Sci(SCI_GETSELECTIONNCARET, Sci(SCI_GETMAINSELECTION));
  if (Caret <> FAddedCaret) or (Sci(SCI_GETSELECTIONS) = 1) then FCaretColumn := Sci(SCI_GETCOLUMN, Caret);
  Line := Sci(SCI_LINEFROMPOSITION, Caret) + Step;
  if (Line < 0) or (Line >= LineCount) then exit;
  FAddedCaret := Sci(SCI_FINDCOLUMN, Line, FCaretColumn);
  Sci(SCI_ADDSELECTION, FAddedCaret, FAddedCaret);
  Sci(SCI_SCROLLCARET);
end;

// The marks all in the column of the line least indented; empty lines are left out
procedure TLfsUIScriptEdit.ToggleComment;
var
  Line, First, Last, Column: Integer;
  Comment: boolean;
  All: TStringList;

  function CodeOf(Line: Integer): string;
  begin
    Result := Trim(All[Line]);
  end;

begin
  if not HasScintilla or FReadOnly then exit;
  All := TStringList.Create;
  Sci(SCI_BEGINUNDOACTION);
  try
    All.Text := Text;
    SelectedLines(First, Last);
    // The empty line after the last line's end is none of Lines
    if Last > All.Count - 1 then Last := All.Count - 1;
    Comment := false;
    Column := MaxInt;
    for Line := First to Last do
      if CodeOf(Line) <> '' then
        begin
          if Copy(CodeOf(Line), 1, Length(LineComment)) <> LineComment then Comment := true;
          if Sci(SCI_GETLINEINDENTATION, Line) < Column then Column := Sci(SCI_GETLINEINDENTATION, Line);
        end;
    if Column = MaxInt then exit;
    for Line := First to Last do
      if CodeOf(Line) = '' then
        continue
      else if Comment then
        SciText(SCI_INSERTTEXT, Sci(SCI_FINDCOLUMN, Line, Column), LineComment + ' ')
      else
        // The space after the mark with it
        Sci(SCI_DELETERANGE, Sci(SCI_GETLINEINDENTPOSITION, Line),
          Length(LineComment) + Ord(Copy(CodeOf(Line), Length(LineComment) + 1, 1) = ' '));
    // Scintilla drops the selection: the lines stay chosen, for the way back
    if Last > First then SelectLines(First, Last);
  finally
    Sci(SCI_ENDUNDOACTION);
    All.Free;
  end;
end;

// Start..Stop selected, its line unfolded and in view
procedure TLfsUIScriptEdit.SelectRange(Start, Stop: TSciInt);
begin
  Sci(SCI_ENSUREVISIBLEENFORCEPOLICY, Sci(SCI_LINEFROMPOSITION, Start));
  Sci(SCI_SETSEL, Start, Stop);
end;

procedure TLfsUIScriptEdit.SelectLines(First, Last: Integer);
begin
  Sci(SCI_SETSEL, Sci(SCI_POSITIONFROMLINE, First), Sci(SCI_GETLINEENDPOSITION, Last));
end;

procedure TLfsUIScriptEdit.EditCommand(Command: TLfsUIEditCommand);
const
  Messages: array[ecUndo..ecDeleteLines] of Cardinal = (SCI_UNDO, SCI_REDO, SCI_CUT, SCI_COPY, SCI_PASTE, SCI_CLEAR,
    SCI_SELECTALL, SCI_SELECTIONDUPLICATE, SCI_LINEDELETE);
begin
  if not HasScintilla then exit;
  case Command of
    ecMoveLinesUp: MoveLines(-1);
    ecMoveLinesDown: MoveLines(1);
    ecJoinLines: JoinLines;
    ecSortLines: SortLines;
    ecSelectNext, ecSelectPlaces: SelectPlaces(Command = ecSelectPlaces);
    ecCaretAbove: AddCaret(-1);
    ecCaretBelow: AddCaret(1);
  else
    Sci(Messages[Command]);
  end;
end;

function TLfsUIScriptEdit.CanEditCommand(Command: TLfsUIEditCommand): boolean;
var
  First, Last: Integer;
begin
  Result := false;
  if not HasScintilla then exit;
  SelectedLines(First, Last);
  case Command of
    ecUndo: Result := Sci(SCI_CANUNDO) <> 0;
    ecRedo: Result := Sci(SCI_CANREDO) <> 0;
    ecCut, ecDelete: Result := not FReadOnly and (Sci(SCI_GETSELECTIONEMPTY) = 0);
    ecCopy: Result := Sci(SCI_GETSELECTIONEMPTY) = 0;
    ecPaste: Result := Sci(SCI_CANPASTE) <> 0;
    ecDuplicate, ecDeleteLines: Result := not FReadOnly;
    ecMoveLinesUp: Result := not FReadOnly and (First > 0);
    ecMoveLinesDown: Result := not FReadOnly and (Last < LineCount - 1);
    ecJoinLines: Result := not FReadOnly and (First < LineCount - 1);
    ecSortLines: Result := not FReadOnly and (Last > First);
  else
    Result := Sci(SCI_GETLENGTH) > 0;
  end;
end;

// The lines are changed or not since then; Scintilla starts that anew only when there is nothing to undo
procedure TLfsUIScriptEdit.ClearUndo;
begin
  Sci(SCI_SETCHANGEHISTORY, SC_CHANGE_HISTORY_DISABLED);
  Sci(SCI_EMPTYUNDOBUFFER);
  Sci(SCI_SETCHANGEHISTORY, SC_CHANGE_HISTORY_ENABLED or SC_CHANGE_HISTORY_MARKERS);
  ScrollMarksChanged;
end;

// Text's lines, split at #10 alone: what is before it stays with them
procedure SplitLines(const Text: string; Lines: TStrings);
var
  P, Q: Integer;
begin
  P := 1;
  for Q := 1 to Length(Text) do
    if Text[Q] = #10 then
      begin
        Lines.Add(Copy(Text, P, Q - P));
        P := Q + 1;
      end;
  Lines.Add(Copy(Text, P, MaxInt));
end;

// The text made Value by changing only the lines that differ, so that the others are not marked as changed: what both
// have in the same order (the longest such lines) stays
procedure TLfsUIScriptEdit.ReplaceLines(const Value: string);
const
  MaxCells = 9000000; // of the table: past it all between the first and the last difference is replaced
var
  Old, New: TStringList;
  Same: array of array of Word; // the lines kept from Old[i], New[j] on
  Head, Tail, n, m, i, j, OldFrom, NewFrom: Integer;
  Changes: array of array[0..3] of Integer; // Old's from, past its end; New's

  procedure Change;
  begin
    if (OldFrom = i) and (NewFrom = j) then exit;
    SetLength(Changes, Length(Changes) + 1);
    Changes[High(Changes)][0] := Head + OldFrom;
    Changes[High(Changes)][1] := Head + i;
    Changes[High(Changes)][2] := Head + NewFrom;
    Changes[High(Changes)][3] := Head + j;
  end;

  procedure Apply(const Lines: array of Integer);
  var
    Stop: TSciInt;
    Text: string;
    k: Integer;
  begin
    if Lines[1] < Old.Count then Stop := Sci(SCI_POSITIONFROMLINE, Lines[1]) else Stop := Sci(SCI_GETLENGTH);
    Text := '';
    for k := Lines[2] to Lines[3] - 1 do
      begin
        Text := Text + New[k];
        if k < New.Count - 1 then Text := Text + #10;
      end;
    // The last line break stays when both have one: replaced, the line behind it would be marked too
    if (Lines[1] > Lines[0]) and (Lines[1] < Old.Count) and (Copy(Text, Length(Text) - 1, 2) = #13#10) then
      begin
        Stop := Sci(SCI_GETLINEENDPOSITION, Lines[1] - 1);
        SetLength(Text, Length(Text) - 2);
      end;
    ReplaceRange(Sci(SCI_POSITIONFROMLINE, Lines[0]), Stop, Text);
  end;

begin
  Old := TStringList.Create;
  New := TStringList.Create;
  try
    SplitLines(GetText, Old);
    SplitLines(Value, New);
    Head := 0;
    while (Head < Old.Count) and (Head < New.Count) and (Old[Head] = New[Head]) do Inc(Head);
    Tail := 0;
    while (Tail < Old.Count - Head) and (Tail < New.Count - Head) and
      (Old[Old.Count - 1 - Tail] = New[New.Count - 1 - Tail]) do Inc(Tail);
    n := Old.Count - Head - Tail;
    m := New.Count - Head - Tail;
    Changes := nil;
    OldFrom := 0;
    NewFrom := 0;
    i := 0;
    j := 0;
    if (n < High(Word)) and (m < High(Word)) and (Int64(n + 1) * (m + 1) <= MaxCells) then
      begin
        SetLength(Same, n + 1, m + 1);
        for i := n - 1 downto 0 do
          for j := m - 1 downto 0 do
            if Old[Head + i] = New[Head + j] then Same[i][j] := Same[i + 1][j + 1] + 1
            else Same[i][j] := Max(Same[i + 1][j], Same[i][j + 1]);
        i := 0;
        j := 0;
        while (i < n) and (j < m) do
          if Old[Head + i] = New[Head + j] then
            begin
              Change;
              Inc(i);
              Inc(j);
              OldFrom := i;
              NewFrom := j;
            end
          else if Same[i + 1][j] >= Same[i][j + 1] then
            Inc(i)
          else
            Inc(j);
      end;
    i := n;
    j := m;
    Change;
    // From the last to the first: the lines ahead keep their numbers. Not by lines Scintilla counts differently
    if Old.Count = LineCount then
      for i := High(Changes) downto 0 do Apply(Changes[i]);
  finally
    New.Free;
    Old.Free;
  end;
  // A last line that came or went has a line break too many or too few
  if GetText <> Value then ReplaceRange(0, Sci(SCI_GETLENGTH), Value);
end;

// A breakpoint finds its code again by how much of names and numbers is ahead of it: formatting leaves them as they are
procedure TLfsUIScriptEdit.ReplaceText(const Value: string);
type
  TKept = record
    Ahead: Integer; // characters of names and numbers before its line
    Enabled: boolean;
    Condition: string;
  end;

  function NamesIn(Row: Integer): Integer;
  var
    S: string;
    i: Integer;
  begin
    S := Lines[Row];
    Result := 0;
    for i := 1 to Length(S) do
      if LfsCharIn(S[i], IdentChars) then Inc(Result);
  end;

var
  Line, First: TSciInt;
  Marked: TList;
  Kept: array of TKept;
  i, Row, Ahead: Integer;
begin
  if not HasScintilla then
    begin
      SetText(Value);
      exit;
    end;
  Line := Sci(SCI_LINEFROMPOSITION, Sci(SCI_GETCURRENTPOS));
  First := Sci(SCI_GETFIRSTVISIBLELINE);
  Marked := TList.Create;
  try
    GetBreakpoints(Marked);
    SetLength(Kept, Marked.Count);
    Ahead := 0;
    Row := 0;
    for i := 0 to High(Kept) do
      begin
        while Row < Integer(Marked[i]) - 1 do
          begin
            Inc(Ahead, NamesIn(Row));
            Inc(Row);
          end;
        Kept[i].Ahead := Ahead;
        Kept[i].Enabled := BreakpointEnabled(Row + 1);
        Kept[i].Condition := BreakpointCondition[Row + 1];
      end;
  finally
    Marked.Free;
  end;
  if Kept <> nil then ClearBreakpoints;
  Sci(SCI_BEGINUNDOACTION);
  try
    ReplaceLines(Value);
  finally
    Sci(SCI_ENDUNDOACTION);
  end;
  Ahead := 0;
  i := 0;
  for Row := 0 to LineCount - 1 do
    begin
      if i > High(Kept) then break;
      Inc(Ahead, NamesIn(Row));
      if Ahead <= Kept[i].Ahead then continue;
      SetBreakpoint(Row + 1, Kept[i].Enabled, Kept[i].Condition);
      // More of them on what is one line now: the first one stays
      while (i <= High(Kept)) and (Ahead > Kept[i].Ahead) do Inc(i);
    end;
  Sci(SCI_GOTOLINE, Line);
  Sci(SCI_SETFIRSTVISIBLELINE, First);
end;

procedure TLfsUIScriptEdit.AppendText(const Value: string);
begin
  if HasScintilla then SciText(SCI_APPENDTEXT, Length(LfsToUtf8(Value)), Value) else SetText(FText + Value);
end;

procedure TLfsUIScriptEdit.GotoLine(Line: Integer; AtTop: boolean);
const
  Above = 3; // lines
begin
  if not HasScintilla or (Line < 1) then exit;
  Sci(SCI_ENSUREVISIBLEENFORCEPOLICY, Line - 1);
  Sci(SCI_GOTOLINE, Line - 1);
  if AtTop then Sci(SCI_SETFIRSTVISIBLELINE, Max(0, Sci(SCI_VISIBLEFROMDOCLINE, Line - 1) - Above));
end;

function TLfsUIScriptEdit.CaretLine: Integer;
begin
  if HasScintilla then Result := LineOf(Sci(SCI_GETCURRENTPOS)) else Result := 1;
end;

function TLfsUIScriptEdit.LineOf(Pos: TSciInt): Integer;
begin
  Result := Sci(SCI_LINEFROMPOSITION, Pos) + 1;
end;

// Scintilla styles the whole text first, so every fold is known; folding contracts the top level only
procedure TLfsUIScriptEdit.FoldAll(Expand: boolean);
const
  Actions: array[boolean] of Integer = (SC_FOLDACTION_CONTRACT, SC_FOLDACTION_EXPAND);
begin
  if HasScintilla then Sci(SCI_FOLDALL, Actions[Expand]);
end;

{ Breakpoints and marks }

procedure TLfsUIScriptEdit.BreakpointsChanged;
begin
  if Assigned(FOnBreakpointsChange) then FOnBreakpointsChange(Self);
end;

// A breakpoint's markers on Line (0 based): on, its dot and its line's background; off, its ring; or none
procedure TLfsUIScriptEdit.MarkBreakpoint(Line: Integer; Present, Enabled: boolean);
const
  Msgs: array[boolean] of Cardinal = (SCI_MARKERDELETE, SCI_MARKERADD);
begin
  Sci(Msgs[Present and Enabled], Line, MarkBreak);
  Sci(Msgs[Present and Enabled], Line, MarkBreakLine);
  Sci(Msgs[Present and not Enabled], Line, MarkBreakOff);
end;

// None: a breakpoint (on); one, on or off: none (its condition too)
procedure TLfsUIScriptEdit.ToggleBreakpoint(Line: Integer);
begin
  if not HasScintilla or (Line < 1) or (Line > LineCount) then exit;
  if HasBreakpoint(Line) then RemoveCondition(Line);
  MarkBreakpoint(Line - 1, not HasBreakpoint(Line), true);
  BreakpointsChanged;
end;

// The index in FConditions of Line's condition (-1: none); the conditions whose line went (deleted, or the text set
// again) dropped first
function TLfsUIScriptEdit.ConditionIndex(Line: Integer): Integer;
var
  i: Integer;
begin
  for i := FConditions.Count - 1 downto 0 do
    if HandleLine(FConditions, i) < 0 then FConditions.Delete(i);
  for Result := 0 to FConditions.Count - 1 do
    if HandleLine(FConditions, Result) = Line - 1 then exit;
  Result := -1;
end;

// The line (0 based) a text of List is kept with, by the handle of its marker (Objects); -1 when that is gone
function TLfsUIScriptEdit.HandleLine(List: TStringList; Index: Integer): Integer;
begin
  if HasScintilla then Result := Sci(SCI_MARKERLINEFROMHANDLE, TSciInt(List.Objects[Index])) else Result := -1;
end;

// Line's condition removed, its marker too (no change told)
procedure TLfsUIScriptEdit.RemoveCondition(Line: Integer);
var
  i: Integer;
begin
  i := ConditionIndex(Line);
  if i < 0 then exit;
  Sci(SCI_MARKERDELETEHANDLE, TSciInt(FConditions.Objects[i]));
  FConditions.Delete(i);
end;

function TLfsUIScriptEdit.GetBreakpointCondition(Line: Integer): string;
var
  i: Integer;
begin
  i := ConditionIndex(Line);
  if i < 0 then Result := '' else Result := FConditions[i];
end;

// Set only on a breakpoint's line; '' removes it
procedure TLfsUIScriptEdit.SetBreakpointCondition(Line: Integer; const Value: string);
begin
  if not HasBreakpoint(Line) or (GetBreakpointCondition(Line) = Trim(Value)) then exit;
  RemoveCondition(Line);
  if Trim(Value) <> '' then
    FConditions.AddObject(Trim(Value), TObject(Sci(SCI_MARKERADD, Line - 1, MarkCondition)));
  BreakpointsChanged;
end;

function TLfsUIScriptEdit.HasBreakpoint(Line: Integer): boolean;
begin
  Result := HasScintilla and (Sci(SCI_MARKERGET, Line - 1) and (BreakMask or BreakOffMask) <> 0);
end;

function TLfsUIScriptEdit.BreakpointEnabled(Line: Integer): boolean;
begin
  Result := HasScintilla and (Sci(SCI_MARKERGET, Line - 1) and BreakMask <> 0);
end;

procedure TLfsUIScriptEdit.SetBreakpointEnabled(Line: Integer; Value: boolean);
begin
  if not HasBreakpoint(Line) or (BreakpointEnabled(Line) = Value) then exit;
  MarkBreakpoint(Line - 1, true, Value);
  BreakpointsChanged;
end;

procedure TLfsUIScriptEdit.SetBreakpoint(Line: Integer; Enabled: boolean; const Condition: string);
begin
  if HasBreakpoint(Line) then exit;
  ToggleBreakpoint(Line);
  SetBreakpointEnabled(Line, Enabled);
  BreakpointCondition[Line] := Condition;
end;

procedure TLfsUIScriptEdit.GetBreakpoints(Lines: TList);
const
  Mask = BreakMask or BreakOffMask;
var
  Line: Integer;
begin
  Lines.Clear;
  if not HasScintilla then exit;
  Line := Sci(SCI_MARKERNEXT, 0, Mask);
  while Line >= 0 do
    begin
      Lines.Add(Pointer(Line + 1));
      Line := Sci(SCI_MARKERNEXT, Line + 1, Mask);
    end;
end;

procedure TLfsUIScriptEdit.ClearBreakpoints;
begin
  Sci(SCI_MARKERDELETEALL, MarkBreak);
  Sci(SCI_MARKERDELETEALL, MarkBreakLine);
  Sci(SCI_MARKERDELETEALL, MarkBreakOff);
  Sci(SCI_MARKERDELETEALL, MarkCondition);
  FConditions.Clear;
  BreakpointsChanged;
end;

// Opaque
procedure TLfsUIScriptEdit.SetElementColor(Element: Integer; Color: TColor);
begin
  Sci(SCI_SETELEMENTCOLOUR, Element, TSciInt(Cardinal(ColorToRGB(Color)) or $FF000000));
end;

// The caret's line shaded only while no pause or error line is marked: Scintilla draws it over
// marker backgrounds. Its colour is set each time it shows: Scintilla 5 forgets it when the line
// is hidden (SCI_SETCARETLINEVISIBLE 0) and shows it again in its default yellow.
procedure TLfsUIScriptEdit.ShowCaretLine;
begin
  if (FExecLine < 1) and (FErrorLine < 1) then
    begin
      Sci(SCI_SETCARETLINEVISIBLE, 1);
      Sci(SCI_SETCARETLINEBACK, ColorToRGB(LfsBlendColor(clWindow, clWindowText, 17 / 255)));
    end
  else
    Sci(SCI_SETCARETLINEVISIBLE, 0);
end;

// Line (1 based; 0: none) the only one with these markers (Symbol -1: none)
procedure TLfsUIScriptEdit.MarkLine(Line, Symbol, Background: Integer);
begin
  if not HasScintilla then exit;
  if Symbol >= 0 then Sci(SCI_MARKERDELETEALL, Symbol);
  Sci(SCI_MARKERDELETEALL, Background);
  ShowCaretLine;
  if Line < 1 then exit;
  if Symbol >= 0 then Sci(SCI_MARKERADD, Line - 1, Symbol);
  Sci(SCI_MARKERADD, Line - 1, Background);
  // Not hidden in a folded block
  Sci(SCI_ENSUREVISIBLE, Line - 1);
end;

procedure TLfsUIScriptEdit.SetExecLine(const Value: Integer);
begin
  FExecLine := Value;
  MarkLine(Value, MarkExec, MarkExecLine);
  if Value > 0 then GotoLine(Value);
end;

procedure TLfsUIScriptEdit.SetErrorLine(const Value: Integer);
begin
  FErrorLine := Value;
  MarkLine(Value, -1, MarkErrorLine);
  ScrollMarksChanged;
end;

{ Appearance }

procedure TLfsUIScriptEdit.HighlightChange(Sender: TObject);
begin
  if Sender = FNames then ApplyKeywords;
  ApplyStyles;
end;

procedure TLfsUIScriptEdit.ApplyKeywords;
var
  Words: string;
  i: Integer;
begin
  if not HasScintilla then exit;
  SciText(SCI_SETKEYWORDS, 0, JsKeywords);
  Words := '';
  for i := 0 to FNames.Count - 1 do
    Words := Words + FNames[i] + ' ';
  SciText(SCI_SETKEYWORDS, 1, Words);
end;

// All colours, by Windows' own: dark ones on a dark ground
procedure TLfsUIScriptEdit.ApplyColors;
const
  // Behind the lines of a breakpoint, an error and a pause; the selection without the focus; by OnDark
  LineColors: array[boolean, 0..3] of TColor = (($D7D7FF, $96BEFF, $96F3FF, $F1EBE5), ($2A2A5A, $1E3C6E, $1E4A50, $4A4A4A));
  // The list of completions, which Scintilla draws in Windows' colours: texts, ground, the chosen one's
  ListColors: array[0..3] of TColor = (clWindowText, clWindow, clHighlightText, clHighlight);
var
  i: Integer;
begin
  if not HasScintilla then exit;
  Sci(SCI_MARKERSETFORE, MarkExec, ColorToRGB(clBlack));
  Sci(SCI_MARKERSETBACK, MarkExec, RGB(255, 220, 0));
  Sci(SCI_MARKERSETBACK, MarkBreakLine, LineColors[OnDark, 0]);
  Sci(SCI_MARKERSETBACK, MarkErrorLine, LineColors[OnDark, 1]);
  Sci(SCI_MARKERSETBACK, MarkExecLine, LineColors[OnDark, 2]);
  DefineFolds;
  // The code selected keeps its colours; with several carets all selections look the same
  SetElementColor(SC_ELEMENT_SELECTION_BACK, SelectionColor);
  SetElementColor(SC_ELEMENT_SELECTION_ADDITIONAL_BACK, SelectionColor);
  SetElementColor(SC_ELEMENT_SELECTION_INACTIVE_BACK, LineColors[OnDark, 3]);
  if OnDark then
    for i := Low(ListColors) to High(ListColors) do SetElementColor(i, ListColors[i]);
  Sci(SCI_SETCARETFORE, ColorToRGB(clWindowText));
  Sci(SCI_INDICSETFORE, IndicLinkLine, AccentColor);
  Sci(SCI_INDICSETFORE, IndicLinkText, AccentColor);
  ApplyRightMargin;
  ApplyStyles;
end;

// The panes are painted by the colours of then; 1: the editor has taken them
procedure TLfsUIScriptEdit.WMSysColorChange(var Message: TMessage);
begin
  inherited;
  ApplyColors;
  Invalidate;
  Message.Result := 1;
end;

// The Font everywhere, then the kinds of code in their colours and styles (added to the font's)
procedure TLfsUIScriptEdit.ApplyStyles;

  procedure Draw(SciStyle: Integer; Color: TColor; Style: TFontStyles);
  begin
    Sci(SCI_STYLESETFORE, SciStyle, ColorToRGB(Color));
    Sci(SCI_STYLESETBOLD, SciStyle, Ord(fsBold in Style));
    Sci(SCI_STYLESETITALIC, SciStyle, Ord(fsItalic in Style));
    Sci(SCI_STYLESETUNDERLINE, SciStyle, Ord(fsUnderline in Style));
  end;

  procedure Kind(const SciStyles: array of Integer; Kind: TLfsUISyntaxStyle);
  var
    i: Integer;
  begin
    for i := Low(SciStyles) to High(SciStyles) do
      Draw(SciStyles[i], Kind.Shown, Font.Style + Kind.Style);
  end;

const
  // by OnDark; clNone: AccentColor
  NoteColors: array[boolean, TLfsUINoteKind] of TColor = ((clNone, clGrayText, clRed, $000070B0),
    (clNone, clGrayText, $007070FF, $0050B0E0));
var
  NoteColor: TColor;
  Back: TColor;
  Note: TLfsUINoteKind;
begin
  if not HasScintilla then exit;
  if Enabled then Back := Color else Back := clBtnFace;
  SciText(SCI_STYLESETFONT, STYLE_DEFAULT, Font.Name);
  Sci(SCI_STYLESETSIZE, STYLE_DEFAULT, Font.Size);
  Sci(SCI_STYLESETCHARACTERSET, STYLE_DEFAULT, Font.Charset);
  Sci(SCI_STYLESETBACK, STYLE_DEFAULT, ColorToRGB(Back));
  Draw(STYLE_DEFAULT, Font.Color, Font.Style);
  Sci(SCI_STYLECLEARALL);
  Draw(STYLE_LINENUMBER, clGrayText, Font.Style - [fsBold, fsItalic]);
  Sci(SCI_STYLESETBACK, STYLE_LINENUMBER, ColorToRGB(clBtnFace));
  if OnDark then Draw(STYLE_BRACELIGHT, $FF9F17, Font.Style + [fsBold])
  else Draw(STYLE_BRACELIGHT, clBlue, Font.Style + [fsBold]);
  Draw(STYLE_BRACEBAD, clRed, Font.Style + [fsBold]);
  Kind([SCE_C_WORD], FSyntaxHighlight.Keyword);
  Kind([SCE_C_STRING, SCE_C_CHARACTER, SCE_C_STRINGEOL, SCE_C_STRINGRAW, SCE_C_REGEX,
    SCE_C_ESCAPESEQUENCE], FSyntaxHighlight.Strings);
  Kind([SCE_C_COMMENT, SCE_C_COMMENTLINE, SCE_C_COMMENTDOC, SCE_C_COMMENTLINEDOC,
    SCE_C_COMMENTDOCKEYWORD, SCE_C_COMMENTDOCKEYWORDERROR], FSyntaxHighlight.Comment);
  Kind([SCE_C_NUMBER], FSyntaxHighlight.Number);
  Kind([SCE_C_WORD2], FSyntaxHighlight.Name);
  Draw(STYLE_INDENTGUIDE, LfsFaintLine, []);
  Draw(STYLE_FOLDDISPLAYTEXT, clGrayText, []);
  for Note := Low(Note) to High(Note) do
    begin
      NoteColor := NoteColors[OnDark, Note];
      if NoteColor = clNone then NoteColor := AccentColor;
      Draw(StyleNote + Ord(Note), LfsBlendColor(NoteColor, Back, 0.2), []);
    end;
  ShowCaretLine;
  ApplyNumbersWidth;
end;

// Size, in px at 96 dpi, for the DPI Scintilla draws the text for: its window's
function TLfsUIScriptEdit.Px(Size: Integer): Integer;
begin
  Result := MulDiv(Size, LfsWindowDpi(Handle), 96);
end;

// The numbers' margin as wide as "99999" and NumbersGap
procedure TLfsUIScriptEdit.ApplyNumbersWidth;
begin
  FNumbersWidth := SciText(SCI_TEXTWIDTH, STYLE_LINENUMBER, '99999');
  Sci(SCI_SETMARGINWIDTHN, MarginNumbers, FNumbersWidth + Px(NumbersGap));
end;

// What does not go by the font: the other margins, the breakpoints' marks
procedure TLfsUIScriptEdit.ApplyMarginSizes;
begin
  Sci(SCI_SETMARGINWIDTHN, MarginSymbols, Px(16));
  Sci(SCI_SETMARGINWIDTHN, MarginChanges, Px(4));
  // Scintilla's box is the margin's width (or the line's height less 2) less 1: 11 px at 96 dpi
  Sci(SCI_SETMARGINWIDTHN, MarginFolds, Px(12));
  DefineBreakpointMark(MarkBreak, true);
  DefineBreakpointMark(MarkBreakOff, false);
end;

// The Canvas' font: the editor's, of Points, as large as Scintilla draws it
procedure TLfsUIScriptEdit.SetCodeFont(Canvas: TCanvas; Points: Integer);
begin
  Canvas.Font := Font;
  Canvas.Font.Height := -MulDiv(Points, LfsWindowDpi(Handle), 72);
end;

function TLfsUIScriptEdit.GetZoom: Integer;
begin
  if HasScintilla then Result := Sci(SCI_GETZOOM) else Result := 0;
end;

procedure TLfsUIScriptEdit.SetZoom(const Value: Integer);
begin
  if HasScintilla then Sci(SCI_SETZOOM, EnsureRange(Value, MinZoom, MaxZoom));
end;

function TLfsUIScriptEdit.CanZoomIn: boolean;
begin
  Result := HasScintilla and (Zoom < MaxZoom);
end;

function TLfsUIScriptEdit.CanZoomOut: boolean;
begin
  Result := HasScintilla and (Zoom > MinZoom);
end;

// By Zoom, by Scintilla itself (Ctrl+wheel) or for another DPI: what goes by the text's size but does not follow it. The
// tips would not be under their code any more
procedure TLfsUIScriptEdit.TextResized;
var
  Before: TSciInt;
begin
  HideCallTip;
  HideValueTip;
  Before := Max(1, FNumbersWidth);
  ApplyNumbersWidth;
  // The width followed only grows: made smaller or larger as the text was. Not from the start again (1), which hides the
  // scroll bar until the next painting. Rounded down, as Scintilla makes up what is missing
  Sci(SCI_SETSCROLLWIDTH, Max(1, Sci(SCI_GETSCROLLWIDTH) * FNumbersWidth div Before));
end;

procedure TLfsUIScriptEdit.SetNames(const Value: TStrings);
begin
  FNames.Assign(Value);
end;

function TLfsUIScriptEdit.GetNames: TStrings;
begin
  Result := FNames;
end;

procedure TLfsUIScriptEdit.SetSyntaxHighlight(const Value: TLfsUISyntaxHighlight);
begin
  FSyntaxHighlight.Assign(Value);
end;

procedure TLfsUIScriptEdit.SetBorderStyle(const Value: TBorderStyle);
begin
  if Value = FBorderStyle then exit;
  FBorderStyle := Value;
  RecreateWnd;
end;

// Read-only as set, and while disabled
procedure TLfsUIScriptEdit.ApplyReadOnly;
begin
  Sci(SCI_SETREADONLY, Ord(FReadOnly or not Enabled));
end;

procedure TLfsUIScriptEdit.SetReadOnly(const Value: boolean);
begin
  FReadOnly := Value;
  ApplyReadOnly;
end;

procedure TLfsUIScriptEdit.ApplyRightMargin;
begin
  if FRightMargin <= 0 then
    begin
      Sci(SCI_SETEDGEMODE, EDGE_NONE);
      exit;
    end;
  Sci(SCI_SETEDGECOLOUR, LfsFaintLine);
  Sci(SCI_SETEDGECOLUMN, FRightMargin);
  Sci(SCI_SETEDGEMODE, EDGE_LINE);
end;

procedure TLfsUIScriptEdit.SetRightMargin(const Value: Integer);
begin
  FRightMargin := Value;
  ApplyRightMargin;
end;

// An indent level is a tab's width (SCI_SETINDENT 0), typed as spaces unless UseTabs
procedure TLfsUIScriptEdit.ApplyIndent;
begin
  Sci(SCI_SETUSETABS, Ord(FUseTabs));
  Sci(SCI_SETTABWIDTH, FTabWidth);
end;

procedure TLfsUIScriptEdit.SetTabWidth(const Value: Integer);
begin
  if Value > 0 then FTabWidth := Value;
  ApplyIndent;
end;

procedure TLfsUIScriptEdit.SetUseTabs(const Value: boolean);
begin
  FUseTabs := Value;
  ApplyIndent;
end;

procedure TLfsUIScriptEdit.SetFeatures(const Value: TLfsUIEditFeatures);
begin
  if Value = FFeatures then exit;
  FFeatures := Value;
  if not (efLineValues in FFeatures) then ShowValues(0);
  FNotesChanged := true;
  ScrollMarksChanged;
  UpdatePanes;
end;

procedure TLfsUIScriptEdit.TakeSettings(Source: TLfsUIScriptEdit);
begin
  Font := Source.Font;
  CompletionChars := Source.CompletionChars;
  RightMargin := Source.RightMargin;
  TabWidth := Source.TabWidth;
  UseTabs := Source.UseTabs;
  Features := Source.Features;
end;

procedure TLfsUIScriptEdit.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if not FScaling then FPoints := Font.Size;
  ApplyStyles;
end;

// Scintilla draws its text for the new DPI by itself. The font stays as it is with a VCL that does not follow the
// monitors, so nothing else tells of it
procedure TLfsUIScriptEdit.WMDpiChangedAfterParent(var Message: TMessage);
begin
  inherited;
  if not HasScintilla then exit;
  ApplyMarginSizes;
  TextResized;
  ScrollMarksChanged;
end;

// The font keeps its points: a VCL that scales its pixels can read others back from them (10 as 11, from 120 to 96 dpi),
// and they are what Scintilla and the settings go by
{$IF CompilerVersion >= 31}
procedure TLfsUIScriptEdit.ChangeScale(M, D: Integer; isDpiChange: Boolean);
{$ELSE}
procedure TLfsUIScriptEdit.ChangeScale(M, D: Integer);
{$IFEND}
begin
  // As a form is loaded the font is not given yet
  FScaling := (FPoints > 0) and not ParentFont and not (csLoading in ComponentState);
  try
    inherited;
    if FScaling then Font.Size := FPoints;
  finally
    FScaling := false;
  end;
end;

procedure TLfsUIScriptEdit.CMColorChanged(var Message: TMessage);
begin
  inherited;
  ApplyStyles;
end;

procedure TLfsUIScriptEdit.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  ApplyReadOnly;
  ApplyStyles;
end;

{ The call tip }

const
  TipInsetX = 6; // the text's distance from the tip's edge: the frame (1) and the padding
  TipInsetY = 4;
  ExNoActivate = $08000000; // WS_EX_NOACTIVATE
  FrameColor = clBtnShadow; // the flat frame of the tips

type
  // A call's signatures under it, one per line, in the editor's font and colours in a flat frame
  // as the editor's, the argument at the caret in blue; a popup that does not take the focus
  // (Scintilla's own tip has a raised frame and no room above the text)
  TLfsUIScriptTip = class(TCustomControl)
  private
    FEdit: TLfsUIScriptEdit;
    FLines: TStringList;
    FHigh: array of TPoint; // per line the part in blue: FLines[i][X..Y - 1]
    FCode: TList; // lines of the editor's code (0 based) in their place, drawn as it does (ShowCode); -1: more of them
    FIndent: Integer; // the columns all of them are indented by, not drawn
    procedure WMMouseActivate(var Message: TWMMouseActivate); message WM_MOUSEACTIVATE;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
  public
    constructor Create(AEdit: TLfsUIScriptEdit); reintroduce;
    destructor Destroy; override;
    procedure ShowAt(X, Y: Integer; const Text: string);
    procedure ShowCode(X, Y: Integer; Code: TList; FromRight: boolean);
    procedure SetHighlight(Line, AStart, AEnd: Integer);
    property Lines: TStringList read FLines;
  end;

constructor TLfsUIScriptTip.Create(AEdit: TLfsUIScriptEdit);
begin
  inherited Create(AEdit);
  // No flash of the background when another text takes the place of the one shown
  DoubleBuffered := true;
  FEdit := AEdit;
  FLines := TStringList.Create;
  FCode := TList.Create;
end;

destructor TLfsUIScriptTip.Destroy;
begin
  FCode.Free;
  FLines.Free;
  inherited;
end;

procedure TLfsUIScriptTip.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP;
  Params.ExStyle := WS_EX_TOOLWINDOW or ExNoActivate;
  // Owned by the editor's window: above it, and gone with it
  Params.WndParent := GetAncestor(FEdit.Handle, GA_ROOT);
end;

procedure TLfsUIScriptTip.WMMouseActivate(var Message: TWMMouseActivate);
begin
  Message.Result := MA_NOACTIVATE;
end;

// Text (its lines) at screen point X, Y (the text's own place), sized to it, nothing highlighted. The same text shown
// there is left as it is: it would flicker at every letter typed
procedure TLfsUIScriptTip.ShowAt(X, Y: Integer; const Text: string);
var
  i, Width: Integer;
  R: TRect;
begin
  if IsWindowVisible(Handle) and (Caption = Text) and GetWindowRect(Handle, R) and (R.Left = X - TipInsetX) and
    (R.Top = Y) then exit;
  FCode.Clear;
  FLines.Text := Text;
  if FLines.Count = 0 then FLines.Add('');
  SetLength(FHigh, FLines.Count);
  // Its text as its window's too: what screen readers (and tests) read
  Caption := Text;
  FEdit.SetCodeFont(Canvas, FEdit.Font.Size);
  Width := 0;
  for i := 0 to FLines.Count - 1 do
    begin
      FHigh[i] := Point(1, 1);
      if Canvas.TextWidth(FLines[i]) > Width then Width := Canvas.TextWidth(FLines[i]);
    end;
  SetWindowPos(Handle, HWND_TOP, X - TipInsetX, Y, Width + 2 * TipInsetX,
    FLines.Count * Canvas.TextHeight('Wg') + 2 * TipInsetY, SWP_SHOWWINDOW or SWP_NOACTIVATE);
  Invalidate;
end;

// Lines of the code, without the indent they have in common: their top left at the screen point X, Y, or (FromRight)
// their right side at X and their middle at Y, within the editor's height. What is wider than the room from the editor's
// gutter to its right side is cut off
procedure TLfsUIScriptTip.ShowCode(X, Y: Integer; Code: TList; FromRight: boolean);
const
  MaxColumns = 110;
var
  i, Line, Columns, Width, Height, Room: Integer;
  Stop: TSciInt;
  Shown: string;
  R: TRect;
begin
  FCode.Assign(Code);
  FIndent := MaxInt;
  Columns := 0;
  Shown := '';
  for i := 0 to FCode.Count - 1 do
    begin
      Line := Integer(FCode[i]);
      if Line < 0 then continue;
      Stop := FEdit.Sci(SCI_GETLINEENDPOSITION, Line);
      if FEdit.Sci(SCI_GETLINEINDENTPOSITION, Line) < Stop then
        FIndent := Min(FIndent, FEdit.Sci(SCI_GETLINEINDENTATION, Line));
      Columns := Max(Columns, FEdit.Sci(SCI_GETCOLUMN, Stop));
      Shown := Shown + FEdit.LineText(Line) + #13#10;
    end;
  if FIndent = MaxInt then FIndent := 0;
  Caption := Shown;
  FEdit.SetCodeFont(Canvas, FEdit.Font.Size);
  Width := EnsureRange(Columns - FIndent, 3, MaxColumns) * Canvas.TextWidth('0') + 2 * TipInsetX;
  Height := FCode.Count * Canvas.TextHeight('Wg') + 2 * TipInsetY;
  GetWindowRect(FEdit.Handle, R);
  if FromRight then Room := X - FEdit.ClientToScreen(Point(FEdit.GutterWidth, 0)).X else Room := R.Right - X;
  Width := Min(Width, Max(Room, 0));
  if FromRight then
    begin
      Dec(X, Width);
      Y := Max(R.Top, Min(Y - Height div 2, R.Bottom - Height));
    end;
  SetWindowPos(Handle, HWND_TOP, X, Y, Width, Height, SWP_SHOWWINDOW or SWP_NOACTIVATE);
  Invalidate;
end;

procedure TLfsUIScriptTip.SetHighlight(Line, AStart, AEnd: Integer);
begin
  if (Line < 0) or (Line > High(FHigh)) or (FHigh[Line].X = AStart) and (FHigh[Line].Y = AEnd) then exit;
  FHigh[Line] := Point(AStart, AEnd);
  Invalidate;
end;

procedure TLfsUIScriptTip.Paint;
var
  X, Y, i: Integer;

  procedure Part(const S: string; Color: TColor);
  begin
    if S = '' then exit;
    Canvas.Font.Color := Color;
    Canvas.TextOut(X, Y, S);
    Inc(X, Canvas.TextWidth(S));
  end;

begin
  Canvas.Brush.Color := FEdit.Color;
  Canvas.Pen.Color := FrameColor;
  Canvas.Rectangle(ClientRect);
  FEdit.SetCodeFont(Canvas, FEdit.Font.Size);
  Canvas.Brush.Style := bsClear;
  Y := TipInsetY;
  if FCode.Count > 0 then
    begin
      IntersectClipRect(Canvas.Handle, 1, 1, ClientWidth - 1, ClientHeight - 1);
      for i := 0 to FCode.Count - 1 do
        begin
          FEdit.SetCodeFont(Canvas, FEdit.Font.Size);
          if Integer(FCode[i]) >= 0 then FEdit.DrawCode(Canvas, TipInsetX, Y, Integer(FCode[i]), FIndent)
          else Canvas.TextOut(TipInsetX, Y, '...');
          Inc(Y, Canvas.TextHeight('Wg'));
        end;
      exit;
    end;
  for i := 0 to FLines.Count - 1 do
    begin
      X := TipInsetX;
      Part(Copy(FLines[i], 1, FHigh[i].X - 1), FEdit.Font.Color);
      Part(Copy(FLines[i], FHigh[i].X, FHigh[i].Y - FHigh[i].X), AccentColor);
      Part(Copy(FLines[i], FHigh[i].Y, MaxInt), FEdit.Font.Color);
      Inc(Y, Canvas.TextHeight('Wg'));
    end;
end;

// The text has styles, for what draws it itself. Once is enough: after an edit what is behind it keeps the styles it had
// until the editor shows it, as styling it again has the editor paint all it shows at every key
procedure TLfsUIScriptEdit.StyleAll;
begin
  if FStyled then exit;
  Sci(SCI_COLOURISE, Sci(SCI_GETENDSTYLED), -1);
  FStyled := true;
end;

// Line (0 based) as the editor draws it, in the Canvas' font with the styles' colours; without its first Skip columns,
// which are blanks
procedure TLfsUIScriptEdit.DrawCode(Canvas: TCanvas; X, Y, Line, Skip: Integer);
var
  P, Q, Stop: TSciInt;
  Style: Byte;
  Column, i: Integer;
  S, Part: string;
  Plain: TFontStyles;
begin
  P := Sci(SCI_POSITIONFROMLINE, Line);
  Stop := Sci(SCI_GETLINEENDPOSITION, Line);
  StyleAll;
  Plain := Canvas.Font.Style;
  Canvas.Brush.Style := bsClear;
  Column := 0;
  while P < Stop do
    begin
      Style := StyleAt(P);
      Q := P + 1;
      while (Q < Stop) and (StyleAt(Q) = Style) do Inc(Q);
      S := TextOf(P, Q);
      P := Q;
      Part := '';
      for i := 1 to Length(S) do
        if S[i] <> #9 then
          begin
            if Column >= Skip then Part := Part + S[i];
            Inc(Column);
          end
        else
          repeat
            if Column >= Skip then Part := Part + ' ';
            Inc(Column);
          until Column mod FTabWidth = 0;
      Canvas.Font.Color := TColor(Sci(SCI_STYLEGETFORE, Style));
      Canvas.Font.Style := [];
      if Sci(SCI_STYLEGETBOLD, Style) <> 0 then Canvas.Font.Style := [fsBold];
      if Sci(SCI_STYLEGETITALIC, Style) <> 0 then Canvas.Font.Style := Canvas.Font.Style + [fsItalic];
      Canvas.TextOut(X, Y, Part);
      Inc(X, Canvas.TextWidth(Part));
    end;
  Canvas.Font.Style := Plain;
end;

// One of Edit's tips, made when there is none yet
function TipOf(Edit: TLfsUIScriptEdit; var Tip: TWinControl): TLfsUIScriptTip;
begin
  if Tip = nil then Tip := TLfsUIScriptTip.Create(Edit);
  Result := TLfsUIScriptTip(Tip);
end;

// Tip with Text at the screen point At
procedure ShowTip(Edit: TLfsUIScriptEdit; var Tip: TWinControl; const At: TPoint; const Text: string);
begin
  TipOf(Edit, Tip).ShowAt(At.X, At.Y, Text);
end;

// The margins left of the text: the numbers, the symbols, the bars of the changed lines, the folds
function TLfsUIScriptEdit.GutterWidth: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := MarginNumbers to MarginFolds do Inc(Result, Sci(SCI_GETMARGINWIDTHN, i));
end;

// Lines of the code in their tip (TLfsUIScriptTip.ShowCode)
procedure TLfsUIScriptEdit.ShowCodeTip(const At: TPoint; Lines: TList; FromRight: boolean);
begin
  TipOf(Self, FCodeTip).ShowCode(At.X, At.Y, Lines, FromRight);
end;

// A tip (the call's, the value's) is made and shown
function TipShown(Tip: TWinControl): boolean;
begin
  Result := Assigned(Tip) and Tip.HandleAllocated and IsWindowVisible(Tip.Handle);
end;

procedure HideTip(Tip: TWinControl);
begin
  if TipShown(Tip) then ShowWindow(Tip.Handle, SW_HIDE);
end;

{ Completion and call tips }

procedure TLfsUIScriptEdit.SetSignatures(const Value: TStrings);
begin
  FSignatures.Assign(Value);
end;

function TLfsUIScriptEdit.GetSignatures: TStrings;
begin
  Result := FSignatures;
end;

// The parts of S, separated by Sep, added to Items
procedure AddSplit(const S: string; Sep: Char; Items: TStrings);
var
  P, Q: Integer;
begin
  P := 1;
  while P <= Length(S) do
    begin
      Q := P;
      while (Q <= Length(S)) and (S[Q] <> Sep) do Inc(Q);
      if Q > P then Items.Add(Copy(S, P, Q - P));
      P := Q + 1;
    end;
end;

// The name of a signature 'name(params)' ('' when it is none)
function SignatureName(const Signature: string): string;
begin
  Result := Copy(Signature, 1, Pos('(', Signature) - 1);
end;

// Owner of JsBuiltins is a kind of value (string, array...), not an object of its own (Math)
function IsValueOwner(const Owner: string): boolean;
begin
  Result := (Owner <> '') and LfsCharIn(Owner[1], ['a'..'z']);
end;

// The names of JsBuiltins' Members ('max' of 'max(...values)', 'PI') added to Items
procedure AddBuiltinNames(const Members: string; Items: TStrings);
var
  List: TStringList;
  i: Integer;
begin
  List := TStringList.Create;
  try
    AddSplit(Members, ';', List);
    for i := 0 to List.Count - 1 do
      if SignatureName(List[i]) <> '' then Items.Add(SignatureName(List[i])) else Items.Add(List[i]);
  finally
    List.Free;
  end;
end;

// Chain names an object of JsBuiltins (Math, JSON...)
function IsBuiltinObject(const Chain: string): boolean;
var
  i: Integer;
begin
  Result := false;
  if (Chain = '') or IsValueOwner(Chain) then exit;
  for i := Low(JsBuiltins) to High(JsBuiltins) do
    if JsBuiltins[i].Owner = Chain then Result := true;
end;

// The signatures of JavaScript's built-in function Name, one per line: a global one's (not
// Dotted: 'parseInt(string, radix)', each form of a constructor), else after a dot the object's
// own when Chain is one ('Math.max(...values)'), else a value's of every kind that has one
// ('string.indexOf(searchString, position)', 'array.indexOf(searchElement, fromIndex)': the
// value's kind is not known)
function BuiltinSignatures(Dotted: boolean; const Chain, Name: string): string;
var
  List: TStringList;
  i, j: Integer;
  OfObject, Take: boolean;
begin
  Result := '';
  OfObject := Dotted and IsBuiltinObject(Chain);
  List := TStringList.Create;
  try
    for i := Low(JsBuiltins) to High(JsBuiltins) do
      with JsBuiltins[i] do
        begin
          if not Dotted then Take := Owner = ''
          else if OfObject then Take := Owner = Chain
          else Take := IsValueOwner(Owner);
          if not Take then continue;
          List.Clear;
          AddSplit(Members, ';', List);
          for j := 0 to List.Count - 1 do
            if SignatureName(List[j]) = Name then
              begin
                if Result <> '' then Result := Result + #10;
                if Owner <> '' then Result := Result + Owner + '.';
                Result := Result + List[j];
              end;
        end;
  finally
    List.Free;
  end;
end;

function IsIdentifier(const S: string): boolean;
var
  i: Integer;
begin
  Result := (S <> '') and not LfsCharIn(S[1], Digits);
  for i := 1 to Length(S) do
    Result := Result and LfsCharIn(S[i], IdentChars);
end;

// The identifier S ends with, from Start (1 based)
function WordAtEnd(const S: TLfsUtf8; out Start: Integer): TLfsUtf8;
begin
  Start := Length(S) + 1;
  while (Start > 1) and (S[Start - 1] in IdentChars) do Dec(Start);
  Result := Copy(S, Start, MaxInt);
end;

// The identifiers and dots ending at S[Last] ('a.b' of 'x = a.b.'); '' when they are not that
function ChainEndingAt(const S: TLfsUtf8; Last: Integer): TLfsUtf8;
var
  i: Integer;
begin
  i := Last;
  while (i >= 1) and ((S[i] in IdentChars) or (S[i] = '.')) do Dec(i);
  Result := Copy(S, i + 1, Last - i);
  if (Result = '') or (Result[1] in Digits + ['.']) or (Result[Length(Result)] = '.') or
    (Pos('..', string(Result)) > 0) then
    Result := '';
end;

// The caret's line up to the caret, in UTF-8 (its positions are Scintilla's)
function TLfsUIScriptEdit.TextBeforeCaret: TLfsUtf8;
var
  Len, Caret: TSciInt;
begin
  Len := Sci(SCI_GETCURLINE);
  SetLength(Result, Len + 1);
  Caret := Sci(SCI_GETCURLINE, Len + 1, TSciInt(PAnsiChar(Result)));
  SetLength(Result, Caret);
end;

// The position where Pos's line starts
function TLfsUIScriptEdit.LineStartOf(Pos: TSciInt): TSciInt;
begin
  Result := Sci(SCI_POSITIONFROMLINE, Sci(SCI_LINEFROMPOSITION, Pos));
end;

// The completion list is open
function TLfsUIScriptEdit.ListShown: boolean;
begin
  Result := Sci(SCI_AUTOCACTIVE) <> 0;
end;

// The caret is in code, not in a comment or a string (the line styled up to it first)
function TLfsUIScriptEdit.InCode: boolean;
var
  Pos: TSciInt;
begin
  Pos := Sci(SCI_GETCURRENTPOS);
  Sci(SCI_COLOURISE, LineStartOf(Pos), Pos);
  Result := (Pos = 0) or not (StyleAt(Pos - 1) in NotCode) or
    // At a line's start the line break before it is looked at: a comment to its line's end has it
    (Pos = LineStartOf(Pos)) and not (StyleAt(Pos - 1) in NotCodeOverLines);
end;

{ Typing }

function TLfsUIScriptEdit.CharAt(Pos: TSciInt): AnsiChar;
begin
  Result := AnsiChar(Sci(SCI_GETCHARAT, Pos));
end;

function TLfsUIScriptEdit.StyleAt(Pos: TSciInt): Byte;
begin
  Result := Byte(Sci(SCI_GETSTYLEAT, Pos));
end;

// The partner of a bracket or a quote, #0 for none
function PartnerOf(Ch: Word): AnsiChar;
var
  i: Integer;
begin
  Result := #0;
  for i := 1 to Length(PairOpeners) do
    if Ord(PairOpeners[i]) = Ch then Result := AnsiChar(PairClosers[i]);
end;

// The partner to put in behind Ch, which is about to be typed at the caret: in code only, not ahead of more code, and a
// quote not behind a name (an apostrophe) or another quote; #0 for none
function TLfsUIScriptEdit.PartnerFor(Ch: Word): AnsiChar;
var
  Caret: TSciInt;
  Before: AnsiChar;
begin
  Result := #0;
  if (PartnerOf(Ch) = #0) or (Sci(SCI_GETSELECTIONEMPTY) = 0) then exit;
  Caret := Sci(SCI_GETCURRENTPOS);
  Before := CharAt(Caret - 1);
  // The '{' of a '${' in a template string is code
  if not InCode and not ((Ch = Ord('{')) and (Before = '$') and
    (StyleAt(Caret - 1) = SCE_C_STRINGRAW)) then exit;
  if not (CharAt(Caret) in [#0, #13, #10, ' ', #9, ')', ']', '}', ';', ',', '`']) then exit;
  if (Ord(PartnerOf(Ch)) = Ch) and ((Before in IdentChars) or (Ord(Before) = Ch)) then exit;
  Result := PartnerOf(Ch);
end;

// The partner put in by itself is at the caret and typed now: over it
function TLfsUIScriptEdit.TypeOver(Ch: Word): boolean;
var
  Caret: TSciInt;
begin
  Caret := Sci(SCI_GETCURRENTPOS);
  Result := (Sci(SCI_GETSELECTIONEMPTY) <> 0) and (Ord(CharAt(Caret)) = Ch) and
    (Sci(SCI_INDICATORVALUEAT, IndicPartner, Caret) <> 0);
  if not Result then exit;
  SetIndicator(IndicPartner, Caret, Caret + 1, false);
  Sci(SCI_GOTOPOS, Caret + 1);
end;

// A bracket or a quote typed over a selection goes around it
function TLfsUIScriptEdit.WrapSelection(Ch: Word): boolean;
var
  Start, Stop: TSciInt;
begin
  Result := (PartnerOf(Ch) <> #0) and (Sci(SCI_GETSELECTIONEMPTY) = 0) and
    (Sci(SCI_GETSELECTIONMODE) = SC_SEL_STREAM);
  if not Result then exit;
  Start := Sci(SCI_GETSELECTIONSTART);
  Stop := Sci(SCI_GETSELECTIONEND);
  Sci(SCI_BEGINUNDOACTION);
  try
    SciText(SCI_INSERTTEXT, Stop, string(PartnerOf(Ch)));
    SciText(SCI_INSERTTEXT, Start, string(AnsiChar(Ch)));
  finally
    Sci(SCI_ENDUNDOACTION);
  end;
  Sci(SCI_SETSEL, Start + 1, Stop + 1);
end;

// Partners are for one caret, in a text that can be changed, not typed over
function TLfsUIScriptEdit.CanPair: boolean;
begin
  Result := HasScintilla and (efAutoClose in FFeatures) and (Sci(SCI_GETREADONLY) = 0) and
    (Sci(SCI_GETOVERTYPE) = 0) and (Sci(SCI_GETSELECTIONS) = 1);
end;

procedure TLfsUIScriptEdit.WMChar(var Message: TWMChar);
begin
  FPartner := #0;
  // The key's character, which Scintilla would type: it has not seen the key
  if FPairDeleted and (Message.CharCode = VK_BACK) then
    begin
      FPairDeleted := false;
      exit;
    end;
  if CanPair then
    begin
      if TypeOver(Message.CharCode) or WrapSelection(Message.CharCode) then exit;
      FPartner := PartnerFor(Message.CharCode);
    end;
  inherited;
  FPartner := #0;
end;

// What was typed has its partner behind the caret
procedure TLfsUIScriptEdit.PutPartner;
var
  Caret: TSciInt;
begin
  Caret := Sci(SCI_GETCURRENTPOS);
  SciText(SCI_INSERTTEXT, Caret, string(FPartner));
  SetIndicator(IndicPartner, Caret, Caret + 1, true);
  FPartner := #0;
end;

// A closing bracket typed as the first of its line is indented as the line of its partner
procedure TLfsUIScriptEdit.AlignCloser;
var
  Pos, Match: TSciInt;
  Line: Integer;
begin
  Pos := Sci(SCI_GETCURRENTPOS) - 1;
  Line := Sci(SCI_LINEFROMPOSITION, Pos);
  if Sci(SCI_GETLINEINDENTPOSITION, Line) <> Pos then exit;
  Sci(SCI_COLOURISE, LineStartOf(Pos), Pos + 1);
  if StyleAt(Pos) in NotCode then exit;
  Match := Sci(SCI_BRACEMATCH, Pos, 0);
  if Match >= 0 then
    Sci(SCI_SETLINEINDENTATION, Line, Sci(SCI_GETLINEINDENTATION, Sci(SCI_LINEFROMPOSITION, Match)));
end;

procedure TLfsUIScriptEdit.CharAdded(Ch: Integer);
begin
  if FPartner <> #0 then PutPartner;
  if (Ch = 10) or (Ch = 13) then
    IndentNewLine
  else if Ch = Ord('(') then
    ShowCallTip
  else if (Ch < 128) and (AnsiChar(Ch) in Closers) then
    AlignCloser
  else if (FCompletionChars > 0) and not ListShown and
    ((Ch = Ord('.')) or ((Ch < 128) and (AnsiChar(Ch) in IdentChars))) then
    ShowCompletion(false);
end;

// JavaScript's keywords, global functions and objects, Names, the names of Signatures and the
// script's own words (not the one at the caret)
procedure TLfsUIScriptEdit.AddWords(Words: TStrings);
var
  i, P, Caret: Integer;
  T: string;
begin
  AddSplit(JsKeywords, ' ', Words);
  for i := Low(JsBuiltins) to High(JsBuiltins) do
    if JsBuiltins[i].Owner = '' then
      AddBuiltinNames(JsBuiltins[i].Members, Words)
    else if not IsValueOwner(JsBuiltins[i].Owner) then
      Words.Add(JsBuiltins[i].Owner);
  Words.AddStrings(FNames);
  for i := 0 to FSignatures.Count - 1 do
    if SignatureName(FSignatures[i]) <> '' then Words.Add(SignatureName(FSignatures[i]));
  T := Text;
  Caret := SelStart;
  P := 1;
  while P <= Length(T) do
    if LfsCharIn(T[P], IdentChars) then
      begin
        i := P;
        while (P <= Length(T)) and LfsCharIn(T[P], IdentChars) do Inc(P);
        if (P - i >= 2) and IsIdentifier(Copy(T, i, P - i)) and ((Caret < i - 1) or (Caret > P - 1)) then
          Words.Add(Copy(T, i, P - i));
      end
    else
      Inc(P);
end;

// The members of Chain: OnMembers', else a built-in object's, else those of every kind of value
procedure TLfsUIScriptEdit.AddMembers(const Chain: string; Members: TStrings);
var
  Found: TStringList;
  i: Integer;
  OfObject: boolean;
begin
  Found := TStringList.Create;
  try
    if Assigned(FOnMembers) then FOnMembers(Self, Chain, Found);
    if Found.Count = 0 then
      begin
        OfObject := IsBuiltinObject(Chain);
        for i := Low(JsBuiltins) to High(JsBuiltins) do
          if OfObject and (JsBuiltins[i].Owner = Chain) or not OfObject and IsValueOwner(JsBuiltins[i].Owner) then
            AddBuiltinNames(JsBuiltins[i].Members, Found);
      end;
    for i := 0 to Found.Count - 1 do
      if IsIdentifier(Found[i]) then Members.Add(Found[i]);
  finally
    Found.Free;
  end;
end;

procedure TLfsUIScriptEdit.ShowCompletion(Forced: boolean);
var
  S, Prefix, Chain, List: TLfsUtf8;
  Start, i: Integer;
  Words: TStringList;
begin
  if not HasScintilla or not (Forced or InCode) then exit;
  S := TextBeforeCaret;
  Prefix := WordAtEnd(S, Start);
  if (Prefix <> '') and not IsIdentifier(string(Prefix)) then exit;
  Chain := '';
  if (Start > 1) and (S[Start - 1] = '.') then
    begin
      Chain := ChainEndingAt(S, Start - 2);
      if Chain = '' then exit;
    end;
  // By itself: after a dot, or at the CompletionChars-th letter of a word
  if not Forced and ((Chain <> '') and (Prefix <> '') or (Chain = '') and (Length(Prefix) <> FCompletionChars)) then
    exit;
  Words := TStringList.Create;
  try
    Words.Sorted := true;
    Words.Duplicates := dupIgnore;
    Words.CaseSensitive := true;
    if (Chain = '') and Assigned(FOnSignatures) then FOnSignatures(Self);
    if Chain <> '' then AddMembers(string(Chain), Words) else AddWords(Words);
    List := '';
    for i := 0 to Words.Count - 1 do
      if (Words[i] <> string(Prefix)) and SameText(Copy(Words[i], 1, Length(Prefix)), string(Prefix)) then
        List := List + TLfsUtf8(Words[i]) + ' ';
    if List = '' then exit;
    SetLength(List, Length(List) - 1);
    Sci(SCI_AUTOCSHOW, Length(Prefix), TSciInt(PAnsiChar(List)));
  finally
    Words.Free;
  end;
end;

function TLfsUIScriptEdit.SignatureIndex(const Name: string): Integer;
begin
  Result := FSignatures.Count - 1;
  while (Result >= 0) and (SignatureName(FSignatures[Result]) <> Name) do Dec(Result);
end;

// The signature 'name(params)' at T[P]; '' when its brackets do not close. One written over several lines comes on
// one, without the comma after the last parameter
function SignatureAt(const T: string; P: Integer): string;
var
  i, Depth: Integer;
  NewLine: boolean;
begin
  Result := '';
  Depth := 0;
  NewLine := false;
  for i := P to Length(T) do
    begin
      if LfsCharIn(T[i], [#13, #10]) then NewLine := true;
      if NewLine and LfsCharIn(T[i], [#13, #10, #9, ' ']) then continue;
      if NewLine and (Result <> '') and (Result[Length(Result)] = ',') then
        if LfsCharIn(T[i], Closers) then SetLength(Result, Length(Result) - 1) else Result := Result + ' ';
      NewLine := false;
      Result := Result + T[i];
      if LfsCharIn(T[i], Brackets - Closers) then Inc(Depth);
      if LfsCharIn(T[i], Closers) then Dec(Depth);
      if (Depth = 0) and (T[i] = ')') then exit;
    end;
  Result := '';
end;

procedure LfsUIScriptFunctions(const Source: string; Items: TStrings);
const
  AsyncWord = 'async ';
  FunctionWord = 'function ';
var
  T, Signature: string;
  P, Start: Integer;
begin
  T := #10 + Source;
  for P := 1 to Length(T) do
    if T[P] = #10 then
      begin
        Start := P + 1;
        if Copy(T, Start, Length(AsyncWord)) = AsyncWord then Inc(Start, Length(AsyncWord));
        if Copy(T, Start, Length(FunctionWord)) <> FunctionWord then continue;
        Signature := SignatureAt(T, Start + Length(FunctionWord));
        if IsIdentifier(SignatureName(Signature)) then Items.Add(Signature);
      end;
end;

// The signatures of the function Name (at NamePos), one per line, called after Chain and a dot when Dotted:
// without a dot one of Signatures, else the script's own (ScriptSignature), else JavaScript's
// (BuiltinSignatures); after a dot JavaScript's, else the script's own
function TLfsUIScriptEdit.SignatureOf(Dotted: boolean; const Chain, Name: string; NamePos: TSciInt): string;
begin
  Result := '';
  if Name = '' then exit;
  if Dotted then
    begin
      Result := BuiltinSignatures(true, Chain, Name);
      if Result = '' then Result := ScriptSignature(NamePos);
      exit;
    end;
  if SignatureIndex(Name) >= 0 then
    begin
      Result := FSignatures[SignatureIndex(Name)];
      exit;
    end;
  Result := ScriptSignature(NamePos);
  if Result = '' then Result := BuiltinSignatures(false, '', Name);
end;

// A '(' typed after a function's name: its signatures in a tip
procedure TLfsUIScriptEdit.ShowCallTip;
var
  S: TLfsUtf8;
  Last, Start: Integer;
  Dotted: boolean;
  Name, Chain, Signature: string;
  NamePos: TSciInt;
begin
  if not InCode then exit;
  S := TextBeforeCaret;
  Last := Length(S) - 1;
  while (Last >= 1) and (S[Last] = ' ') do Dec(Last);
  Name := string(WordAtEnd(Copy(S, 1, Last), Start));
  Dotted := (Start > 1) and (S[Start - 1] = '.');
  Chain := '';
  if Dotted then Chain := string(ChainEndingAt(S, Start - 2));
  if not Dotted and Assigned(FOnSignatures) then FOnSignatures(Self);
  NamePos := LineStartOf(Sci(SCI_GETCURRENTPOS)) + Start - 1;
  Signature := SignatureOf(Dotted, Chain, Name, NamePos);
  if Signature = '' then exit;
  // Under the function's name, the signature's name under it (the object's under the object's:
  // 'Math.max')
  if (Chain <> '') and (Copy(Signature, 1, Length(Chain) + 1) = Chain + '.') then
    Dec(NamePos, Length(Chain) + 1);
  FTipStart := Sci(SCI_GETCURRENTPOS);
  ShowTip(Self, FTip, TipPointAt(NamePos), Signature);
  UpdateCallTip;
end;

// The place of parameter Arg (0 the first) in the signature S: S[Start..Finish - 1]; a rest
// parameter ('...items') takes every argument from its own on; none (1, 1) past the last
procedure ParamPlace(const S: string; Arg: Integer; out Start, Finish: Integer);
var
  i, P: Integer;

  // The ',' or ')' after S[From] (past the end when none)
  function ParamEnd(From: Integer): Integer;
  begin
    Result := From;
    while (Result <= Length(S)) and not LfsCharIn(S[Result], [',', ')']) do Inc(Result);
  end;

begin
  Start := 1;
  Finish := 1;
  P := Pos('(', S) + 1;
  for i := 1 to Arg do
    begin
      if Copy(S, P, 3) = '...' then break;
      P := ParamEnd(P);
      if (P > Length(S)) or (S[P] = ')') then exit;
      Inc(P);
      while (P <= Length(S)) and (S[P] = ' ') do Inc(P);
    end;
  Start := P;
  Finish := ParamEnd(P);
end;

// The argument the caret is in, blue in each of the tip's signatures; the tip goes when the caret
// leaves the call (before its '(', past its ')', to another line)
procedure TLfsUIScriptEdit.UpdateCallTip;
var
  Caret, LineStart: TSciInt;
  S: TLfsUtf8;
  Quote: AnsiChar;
  i, Depth, Arg, Start, Finish: Integer;
  Tip: TLfsUIScriptTip;
begin
  Caret := Sci(SCI_GETCURRENTPOS);
  LineStart := LineStartOf(Caret);
  if (Caret < FTipStart) or (FTipStart < LineStart) then
    begin
      HideCallTip;
      exit;
    end;
  S := TextBeforeCaret;
  Depth := 0;
  Arg := 0;
  Quote := #0;
  for i := FTipStart - LineStart + 1 to Length(S) do
    if Quote <> #0 then
      begin
        if S[i] = Quote then Quote := #0;
      end
    else
      case S[i] of
        '''', '"', '`': Quote := S[i];
        '(', '[', '{': Inc(Depth);
        ')', ']', '}':
          begin
            Dec(Depth);
            if Depth < 0 then
              begin
                HideCallTip;
                exit;
              end;
          end;
        ',': if Depth = 0 then Inc(Arg);
      end;
  Tip := TLfsUIScriptTip(FTip);
  for i := 0 to Tip.Lines.Count - 1 do
    begin
      ParamPlace(Tip.Lines[i], Arg, Start, Finish);
      Tip.SetHighlight(i, Start, Finish);
    end;
end;

// The screen point under the text at Pos, where a tip's text starts (the line's height below it, and a pixel)
function TLfsUIScriptEdit.TipPointAt(Pos: TSciInt): TPoint;
begin
  Result := ClientToScreen(Point(Sci(SCI_POINTXFROMPOSITION, 0, Pos),
    Sci(SCI_POINTYFROMPOSITION, 0, Pos) + Sci(SCI_TEXTHEIGHT, Sci(SCI_LINEFROMPOSITION, Pos)) + 1));
end;

function TLfsUIScriptEdit.CaretPoint: TPoint;
begin
  Sci(SCI_SCROLLCARET);
  Result := TipPointAt(Sci(SCI_GETCURRENTPOS));
end;

// The completion list's window (Scintilla's, a popup of this thread)
function FindList(Wnd: HWND; Found: LPARAM): BOOL; stdcall;
var
  Name: array[0..31] of Char;
begin
  GetClassName(Wnd, Name, Length(Name));
  Result := (Name <> string('ListBoxX')) or not IsWindowVisible(Wnd);
  if not Result then PHandle(Found)^ := Wnd;
end;

// What the word chosen in the completion list is for, at the list's right; nothing for one without help. Posted by the
// choice, which the list tells before it is on the screen
procedure TLfsUIScriptEdit.WMListTip(var Message: TMessage);
var
  List: HWND;
  R: TRect;
begin
  List := 0;
  // Not in a call's arguments: the call tip is there
  if ListShown and not CallTipShown and (SignatureIndex(FListWord) >= 0) and (FHelp.IndexOfName(FListWord) >= 0) then
    EnumThreadWindows(GetCurrentThreadId, @FindList, LPARAM(@List));
  if (List = 0) or not GetWindowRect(List, R) then
    begin
      HideTip(FListTip);
      exit;
    end;
  ShowTip(Self, FListTip, Point(R.Right + TipInsetX, R.Top),
    FSignatures[SignatureIndex(FListWord)] + #10 + FHelp.Values[FListWord]);
end;

function TLfsUIScriptEdit.CallTipShown: boolean;
begin
  Result := TipShown(FTip);
end;

procedure TLfsUIScriptEdit.HideCallTip;
begin
  HideTip(FTip);
end;

// The call tip goes with the focus
procedure TLfsUIScriptEdit.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited;
  HideCallTip;
  HideTip(FListTip);
  HideLink;
end;

{ Go to a definition }

type
  // A piece of the script's code: a word (a name, a keyword, a number) or an operator or a bracket
  TJsToken = record
    Text: string;
    Start, Stop: TSciInt; // Scintilla's positions, Stop past its end
    Word: boolean;
    Match: Integer; // a bracket's partner (its index; -1: none)
  end;
  TJsTokens = array of TJsToken;

const
  // Operators of several characters, each one token (the longest first)
  JsOperators: array[0..32] of AnsiString = ('>>>=', '===', '!==', '...', '**=', '<<=', '>>=', '>>>', '&&=',
    '||=', '??=', '=>', '==', '!=', '<=', '>=', '&&', '||', '??', '?.', '++', '--', '+=', '-=', '*=', '/=',
    '%=', '&=', '|=', '^=', '**', '<<', '>>');
  JsDeclarers: array[0..2] of string = ('let', 'const', 'var');
  // Words a statement starts with: no let / const / var before them declares a name after them
  JsStatementWords: array[0..16] of string = ('return', 'if', 'else', 'for', 'while', 'do', 'switch', 'case',
    'default', 'throw', 'try', 'catch', 'finally', 'break', 'continue', 'export', 'import');

function OneOf(const S: string; const Words: array of string): boolean;
var
  i: Integer;
begin
  for i := Low(Words) to High(Words) do
    if S = Words[i] then
      begin
        Result := true;
        exit;
      end;
  Result := false;
end;

function IsJsKeyword(const S: string): boolean;
begin
  Result := Pos(' ' + S + ' ', ' ' + JsKeywords + ' ') > 0;
end;

// A name a script may declare (no keyword)
function IsJsName(const T: TJsToken): boolean;
begin
  Result := T.Word and IsIdentifier(T.Text) and not IsJsKeyword(T.Text);
end;

function IsOpener(const S: string): boolean;
begin
  Result := (S = '(') or (S = '[') or (S = '{');
end;

function IsCloser(const S: string): boolean;
begin
  Result := (S = ')') or (S = ']') or (S = '}');
end;

// Token i's text ('' outside the tokens)
function Txt(const T: TJsTokens; i: Integer): string;
begin
  if (i >= 0) and (i <= High(T)) then Result := T[i].Text else Result := '';
end;

// The editor's code as tokens (the whole text styled first; comments and strings left out, but not what is in the
// ${...} of a template string), each bracket with its partner
function ScriptTokens(Edit: TLfsUIScriptEdit): TJsTokens;
var
  U: TLfsUtf8;
  Code: array of boolean;
  Open: array of Integer;
  Len, P, Q, n, k, Depth: Integer;

  function IsWordChar(i: Integer): boolean;
  begin
    Result := (i <= Len) and Code[i - 1] and ((U[i] in IdentChars) or (U[i] >= #128));
  end;

  // The expression of a '${' at U[At] is code, up to its '}', but for the strings in it
  procedure ReadExpression(At: Integer);
  var
    i, Braces: Integer;
    Quote: AnsiChar;
  begin
    Braces := 1;
    Quote := #0;
    i := At + 2;
    while (i <= Len) and (Edit.StyleAt(i - 1) = SCE_C_STRINGRAW) do
      begin
        if Quote <> #0 then
          begin
            if U[i] = '\' then Inc(i) else if U[i] = Quote then Quote := #0;
          end
        else
          begin
            case U[i] of
              '''', '"': Quote := U[i];
              '{': Inc(Braces);
              '}': Dec(Braces);
            end;
            if Braces = 0 then exit;
            if Quote = #0 then Code[i - 1] := true;
          end;
        Inc(i);
      end;
  end;

  // U[P..Stop - 1] a token
  procedure Add(Stop: Integer; IsWord: boolean);
  begin
    if n = Length(Result) then SetLength(Result, 2 * n + 64);
    Result[n].Text := LfsFromUtf8(PAnsiChar(@U[P]), Stop - P);
    Result[n].Start := P - 1;
    Result[n].Stop := Stop - 1;
    Result[n].Word := IsWord;
    Result[n].Match := -1;
    Inc(n);
  end;

begin
  Result := nil;
  n := 0;
  Len := Edit.Sci(SCI_GETLENGTH);
  Edit.Sci(SCI_COLOURISE, 0, -1);
  SetLength(U, Len + 1);
  Edit.Sci(SCI_GETTEXT, Len + 1, TSciInt(PAnsiChar(U)));
  SetLength(U, Len);
  SetLength(Code, Len);
  for P := 0 to Len - 1 do
    Code[P] := not (Edit.StyleAt(P) in NotCode);
  for P := 1 to Len - 1 do
    if (U[P] = '$') and (U[P + 1] = '{') and (Edit.StyleAt(P - 1) = SCE_C_STRINGRAW) and not Code[P] and
      ((P = 1) or (U[P - 1] <> '\')) then ReadExpression(P);
  P := 1;
  while P <= Len do
    if not Code[P - 1] or (U[P] <= ' ') then
      Inc(P)
    else if IsWordChar(P) then
      begin
        Q := P;
        while IsWordChar(Q) do Inc(Q);
        Add(Q, true);
        P := Q;
      end
    else
      begin
        Q := P + 1;
        for k := Low(JsOperators) to High(JsOperators) do
          if (P + Length(JsOperators[k]) - 1 <= Len) and
            CompareMem(@U[P], Pointer(JsOperators[k]), Length(JsOperators[k])) then
            begin
              Q := P + Length(JsOperators[k]);
              break;
            end;
        Add(Q, false);
        P := Q;
      end;
  SetLength(Result, n);
  SetLength(Open, n);
  Depth := 0;
  for k := 0 to n - 1 do
    if IsOpener(Result[k].Text) then
      begin
        Open[Depth] := k;
        Inc(Depth);
      end
    else if IsCloser(Result[k].Text) and (Depth > 0) then
      begin
        Dec(Depth);
        Result[k].Match := Open[Depth];
        Result[Open[Depth]].Match := k;
      end;
end;

// The innermost bracket around token i (-1: none)
function EnclosingOpener(const T: TJsTokens; i: Integer): Integer;
begin
  Result := i - 1;
  while Result >= 0 do
    begin
      // A bracket closed before i is skipped whole; an opener met is one around i
      if IsCloser(T[Result].Text) and (T[Result].Match >= 0) then
        Result := T[Result].Match
      else if IsOpener(T[Result].Text) then
        exit;
      Dec(Result);
    end;
end;

// The innermost '{' around token i (-1: none, the top level)
function EnclosingBlock(const T: TJsTokens; i: Integer): Integer;
begin
  Result := EnclosingOpener(T, i);
  while (Result >= 0) and (T[Result].Text <> '{') do Result := EnclosingOpener(T, Result);
end;

// The last token of the block opened at token b (the last token for the top level, b -1)
function BlockEnd(const T: TJsTokens; b: Integer): Integer;
begin
  if (b < 0) or (T[b].Match < 0) then Result := High(T) else Result := T[b].Match;
end;

// The last token of an arrow function's body, its '=>' token a
function ArrowEnd(const T: TJsTokens; a: Integer): Integer;
var
  k: Integer;
begin
  if Txt(T, a + 1) = '{' then
    begin
      Result := BlockEnd(T, a + 1);
      exit;
    end;
  // An expression: up to a ',' or ';' or a bracket closing around it
  k := a + 1;
  while k <= High(T) do
    begin
      if IsOpener(T[k].Text) and (T[k].Match >= 0) then
        k := T[k].Match
      else if (T[k].Text = ',') or (T[k].Text = ';') or IsCloser(T[k].Text) then
        begin
          Result := k - 1;
          exit;
        end;
      Inc(k);
    end;
  Result := High(T);
end;

// The '(' at token p opens parameters (of a function, a method, an arrow function, a catch): Lo..Hi
// the tokens they are seen in
function IsParameterList(const T: TJsTokens; p: Integer; out Lo, Hi: Integer): boolean;
var
  c: Integer;
  Before: string;
begin
  Result := false;
  c := T[p].Match;
  if c < 0 then exit;
  Before := Txt(T, p - 1);
  if Txt(T, c + 1) = '=>' then
    Hi := ArrowEnd(T, c + 1)
  else if (Txt(T, c + 1) = '{') and ((Before = 'function') or (Before = 'catch') or (Before = '*') or
    (p > 0) and IsJsName(T[p - 1])) then
    Hi := BlockEnd(T, c + 1)
  else
    exit;
  Lo := p;
  Result := true;
end;

// Token j is the name behind a 'function' or 'function*'
function IsFunctionName(const T: TJsTokens; j: Integer): boolean;
begin
  Result := (Txt(T, j - 1) = 'function') or (Txt(T, j - 1) = '*') and (Txt(T, j - 2) = 'function');
end;

// Token i is what a key stands ahead of ('{ key: i'; a key in quotes is no token), not the ':' of a '? :'
function IsBehindKey(const T: TJsTokens; i: Integer): boolean;
begin
  Result := (Txt(T, i - 1) = ':') and (OneOf(Txt(T, i - 2), [',', '{']) or OneOf(Txt(T, i - 3), [',', '{']));
end;

// Token j declares its name: a function's or a class's, a let / const / var (in a list, or
// destructured: '{ key: name }' the name, not its key), a parameter; Lo..Hi the tokens it is seen in
function IsDeclaration(const T: TJsTokens; j: Integer; out Lo, Hi: Integer): boolean;
var
  Prev, S: string;
  k: Integer;

  // Seen in the block around token At
  procedure InBlock(At: Integer);
  var
    b: Integer;
  begin
    b := EnclosingBlock(T, At);
    if b < 0 then Lo := 0 else Lo := b;
    Hi := BlockEnd(T, b);
    Result := true;
  end;

begin
  Result := false;
  if not IsJsName(T[j]) then exit;
  Prev := Txt(T, j - 1);
  if (Prev = '.') or (Prev = '?.') then exit;
  if IsFunctionName(T, j) or (Prev = 'class') then
    begin
      InBlock(j);
      exit;
    end;
  // name => ...
  if Txt(T, j + 1) = '=>' then
    begin
      Lo := j;
      Hi := ArrowEnd(T, j + 1);
      Result := true;
      exit;
    end;
  if OneOf(Prev, ['{', ',']) and (Txt(T, j + 1) = ':') then exit;
  if not (OneOf(Prev, JsDeclarers) or OneOf(Prev, [',', '(', '{', '[', '...']) or IsBehindKey(T, j)) then exit;
  // Back to the let / const / var or the '(' of parameters, over what is between ('= value', the other
  // names, a destructuring pattern's brackets)
  k := j - 1;
  while k >= 0 do
    begin
      S := T[k].Text;
      if OneOf(S, JsDeclarers) then
        begin
          InBlock(k);
          exit;
        end;
      if IsCloser(S) and (T[k].Match >= 0) then
        k := T[k].Match
      else if S = '(' then
        begin
          Result := IsParameterList(T, k, Lo, Hi);
          exit;
        end
      else if (S = '{') or (S = '[') then
        begin
          // A destructuring pattern starts after these; else an object or an array
          S := Txt(T, k - 1);
          if not (OneOf(S, JsDeclarers) or OneOf(S, [',', '(', '{', '['])) and
            not IsBehindKey(T, k) then exit;
        end
      else if (S = ';') or OneOf(S, JsStatementWords) then
        exit;
      Dec(k);
    end;
end;

// Token j defines a member of its name: a key ('name:' in an object), a method ('name(...) {' in a
// class or an object) or a property set ('x.name = ...')
function IsMemberDefinition(const T: TJsTokens; j: Integer): boolean;
var
  Prev, Next: string;
begin
  Prev := Txt(T, j - 1);
  Next := Txt(T, j + 1);
  Result := T[j].Word and IsIdentifier(T[j].Text) and (
    (Next = ':') and OneOf(Prev, ['{', ',']) or
    (Next = '(') and (T[j + 1].Match >= 0) and (Txt(T, T[j + 1].Match + 1) = '{') and
      OneOf(Prev, ['{', '}', ',', ';', 'get', 'set', 'static', 'async', '*']) or
    (Prev = '.') and (Next = '='));
end;

// Where token i's name is declared (a token index; -1: not in the script, or i is the declaration, a
// key or a method):
// after a dot the first definition of a member so named, else the declaration whose scope holds i,
// the innermost, of those the last before i, else the first after it (functions are hoisted, and a
// function may use a const declared below it)
function JsDefinition(const T: TJsTokens; i: Integer): Integer;
var
  j, Lo, Hi, Size: Integer;
  Prev: string;
begin
  Result := -1;
  if not IsJsName(T[i]) then exit;
  Prev := Txt(T, i - 1);
  if (Prev = '.') or (Prev = '?.') then
    begin
      for j := 0 to High(T) do
        if (j <> i) and (T[j].Text = T[i].Text) and IsMemberDefinition(T, j) then
          begin
            Result := j;
            exit;
          end;
      exit;
    end;
  // A key or a method is itself a definition (not of a variable so named)
  if IsMemberDefinition(T, i) then exit;
  Size := MaxInt;
  for j := 0 to High(T) do
    if (T[j].Text = T[i].Text) and IsDeclaration(T, j, Lo, Hi) and (Lo <= i) and (i <= Hi) and
      ((Hi - Lo < Size) or (Hi - Lo = Size) and (j <= i)) then
      begin
        Result := j;
        Size := Hi - Lo;
      end;
  if Result = i then Result := -1;
end;

// Token i declares its name for the whole script
function IsTopLevel(const T: TJsTokens; i: Integer): boolean;
var
  Lo, Hi: Integer;
begin
  Result := IsDeclaration(T, i, Lo, Hi) and (Lo = 0) and (Hi = High(T));
end;

procedure TLfsUIScriptEdit.GetDeclarations(Items: TStrings; FunctionsOnly: boolean);
var
  T: TJsTokens;
  j: Integer;
begin
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  for j := 0 to High(T) do
    if (not FunctionsOnly or IsFunctionName(T, j)) and IsTopLevel(T, j) then
      Items.AddObject(T[j].Text, TObject(LineOf(T[j].Start)));
end;

// The token Pos is in (-1: none, Pos -1 or between tokens, in a comment or a string)
function TokenAt(const T: TJsTokens; Pos: TSciInt): Integer;
var
  i: Integer;
begin
  Result := -1;
  if Pos >= 0 then
    for i := 0 to High(T) do
      begin
        if T[i].Start > Pos then exit;
        if Pos < T[i].Stop then
          begin
            Result := i;
            exit;
          end;
      end;
end;

// The parameters of the function token d defines, tokens First..Last with their brackets (one alone may have none):
// 'd(...) {', or a function or an arrow function given to it ('d = (...) =>', 'd: async x =>', 'd = function (...) {')
function FindParameters(const T: TJsTokens; d: Integer; out First, Last: Integer): boolean;
var
  Lo, Hi: Integer;
begin
  First := d + 1;
  if OneOf(Txt(T, First), ['=', ':']) then
    begin
      Inc(First);
      if Txt(T, First) = 'async' then Inc(First);
      if Txt(T, First) = 'function' then
        begin
          Inc(First);
          if Txt(T, First) = '*' then Inc(First);
          // A name of its own
          if Txt(T, First) <> '(' then Inc(First);
        end;
    end;
  Last := First;
  if Txt(T, First) = '(' then
    begin
      Last := T[First].Match;
      Result := IsParameterList(T, First, Lo, Hi);
    end
  else
    Result := (First > d + 1) and (Txt(T, First + 1) = '=>');
end;

// The signature of the script's function whose name is at NamePos, '' for none: by its declaration there; without
// one (a method kept by its name alone, '{ open }') any function so named
function TLfsUIScriptEdit.ScriptSignature(NamePos: TSciInt): string;
var
  T: TJsTokens;
  i, d, First, Last: Integer;
begin
  Result := '';
  T := ScriptTokens(Self);
  i := TokenAt(T, NamePos);
  if i < 0 then exit;
  d := JsDefinition(T, i);
  if d < 0 then
    begin
      d := High(T);
      while (d >= 0) and not ((T[d].Text = T[i].Text) and IsFunctionName(T, d)) do Dec(d);
    end;
  if (d < 0) or not FindParameters(T, d, First, Last) then exit;
  Result := TextOf(T[First].Start, T[Last].Stop);
  if First = Last then Result := '(' + Result + ')';
  Result := SignatureAt(T[i].Text + Result, 1);
end;

{ Renaming }

type
  // A string of the script's code: Start..Stop inside its quotes
  TJsLiteral = record
    Range: TSciRange;
    Text: string; // what it says (LiteralValue)
    Call: string; // 'show/1' for a whole argument, the second one, of a call of show; '' elsewhere
  end;
  TJsLiterals = array of TJsLiteral;

// A string's text without the backslashes ahead of its quotes and backslashes
function LiteralValue(const Text: string): string;
var
  i: Integer;
begin
  Result := '';
  i := 1;
  while i <= Length(Text) do
    begin
      if (Text[i] = '\') and (i < Length(Text)) and LfsCharIn(Text[i + 1], ['\', '''', '"']) then Inc(i);
      Result := Result + Text[i];
      Inc(i);
    end;
end;

// The strings in quotes, with the call each is a whole argument of
function ScriptLiterals(Edit: TLfsUIScriptEdit; const T: TJsTokens): TJsLiterals;
var
  Len, P, Q: TSciInt;
  Quote: Integer;
  Before: Integer; // the token before the string

  function IsString(At: TSciInt): boolean;
  begin
    Result := Edit.StyleAt(At) in [SCE_C_STRING, SCE_C_CHARACTER, SCE_C_ESCAPESEQUENCE];
  end;

  function CallAt: string;
  var
    Opener, Arg, j: Integer;
  begin
    Result := '';
    if (Txt(T, Before) <> '(') and (Txt(T, Before) <> ',') or
      (Txt(T, Before + 1) <> ')') and (Txt(T, Before + 1) <> ',') then exit;
    Opener := EnclosingOpener(T, Before + 1);
    // 'x.show(...)' is another one
    if (Txt(T, Opener) <> '(') or (Opener = 0) or not T[Opener - 1].Word or
      OneOf(Txt(T, Opener - 2), ['.', '?.']) then exit;
    Arg := 0;
    for j := Opener + 1 to Before do
      if (T[j].Text = ',') and (EnclosingOpener(T, j) = Opener) then Inc(Arg);
    Result := Format('%s/%d', [T[Opener - 1].Text, Arg]);
  end;

begin
  Result := nil;
  Len := Edit.Sci(SCI_GETLENGTH);
  P := 0;
  Before := -1;
  while P < Len do
    begin
      Quote := Ord(Edit.CharAt(P));
      if not IsString(P) or not (Quote in [Ord(''''), Ord('"')]) then
        begin
          Inc(P);
          continue;
        end;
      Q := P + 1;
      while (Q < Len) and IsString(Q) and (Ord(Edit.CharAt(Q)) <> Quote) do
        if Edit.CharAt(Q) = '\' then Inc(Q, 2) else Inc(Q);
      while (Before < High(T)) and (T[Before + 1].Start < P) do Inc(Before);
      SetLength(Result, Length(Result) + 1);
      with Result[High(Result)] do
        begin
          Range.Start := P + 1;
          Range.Stop := Q;
          Text := LiteralValue(Edit.TextOf(P + 1, Q));
          Call := CallAt;
        end;
      P := Q + 1;
    end;
end;

// A line's text (0 based), without its line break
function TLfsUIScriptEdit.LineText(Line: Integer): string;
begin
  Result := TextOf(Sci(SCI_POSITIONFROMLINE, Line), Sci(SCI_GETLINEENDPOSITION, Line));
end;

function TLfsUIScriptEdit.TextOf(Start, Stop: TSciInt): string;
var
  U: TLfsUtf8;
  i: Integer;
begin
  SetLength(U, Stop - Start);
  for i := 1 to Length(U) do U[i] := CharAt(Start + i - 1);
  Result := LfsFromUtf8(PAnsiChar(U), Length(U));
end;

// A name as a string of the script holds it, in either quotes (LiteralValue the other way)
function LiteralText(const Name: string): string;
begin
  Result := StringReplace(Name, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);
  Result := StringReplace(Result, '''', '\''', [rfReplaceAll]);
end;

function TLfsUIScriptEdit.LiteralAtCaret(const Calls: array of string): string;
var
  All: TJsLiterals;
  i: Integer;
  Caret: TSciInt;
begin
  Result := '';
  if not HasScintilla then exit;
  Caret := Sci(SCI_GETCURRENTPOS);
  All := ScriptLiterals(Self, ScriptTokens(Self));
  for i := 0 to High(All) do
    if (Caret >= All[i].Range.Start - 1) and (Caret <= All[i].Range.Stop + 1) and OneOf(All[i].Call, Calls) then
      Result := All[i].Text;
end;

procedure AddRange(var Ranges: TSciRanges; Start, Stop: TSciInt);
begin
  SetLength(Ranges, Length(Ranges) + 1);
  Ranges[High(Ranges)].Start := Start;
  Ranges[High(Ranges)].Stop := Stop;
end;

function TLfsUIScriptEdit.LiteralPlaces(const Calls: array of string; const Name: string): TSciRanges;
var
  All: TJsLiterals;
  i: Integer;
begin
  Result := nil;
  if not HasScintilla then exit;
  All := ScriptLiterals(Self, ScriptTokens(Self));
  for i := 0 to High(All) do
    if OneOf(All[i].Call, Calls) and SameText(All[i].Text, Name) then
      AddRange(Result, All[i].Range.Start, All[i].Range.Stop);
end;

// From the last to the first, as in RenameName: the places ahead stay where they are
function TLfsUIScriptEdit.RenameLiterals(const Calls: array of string; const Name, NewName: string;
  Count: boolean): Integer;
var
  Places: TSciRanges;
  i: Integer;
begin
  Places := LiteralPlaces(Calls, Name);
  Result := Length(Places);
  if Count or (Result = 0) then exit;
  Sci(SCI_BEGINUNDOACTION);
  try
    for i := High(Places) downto 0 do
      ReplaceRange(Places[i].Start, Places[i].Stop, LiteralText(NewName));
  finally
    Sci(SCI_ENDUNDOACTION);
  end;
end;

// The token of the word at the caret, behind its last letter too (-1: none)
function WordTokenAt(const T: TJsTokens; Caret: TSciInt): Integer;
begin
  Result := TokenAt(T, Caret);
  if (Result < 0) or not T[Result].Word then Result := TokenAt(T, Caret - 1);
  if (Result >= 0) and not T[Result].Word then Result := -1;
end;

// The token of the caret's name's declaration, -1 when the script has none
function DeclarationAt(const T: TJsTokens; Caret: TSciInt): Integer;
var
  i, Lo, Hi: Integer;
begin
  i := WordTokenAt(T, Caret);
  Result := -1;
  if i < 0 then exit;
  if IsDeclaration(T, i, Lo, Hi) then Result := i else Result := JsDefinition(T, i);
  // A member ('x.name', a key) may be another object's: not renamed
  if (Result >= 0) and not IsDeclaration(T, Result, Lo, Hi) then Result := -1;
end;

function IsBehindDot(const T: TJsTokens; i: Integer): boolean;
begin
  Result := OneOf(Txt(T, i - 1), ['.', '?.']);
end;

// Token i is the name token d declares, there or wherever it is meant
function Means(const T: TJsTokens; i, d: Integer): boolean;
begin
  Result := (i = d) or T[i].Word and (T[i].Text = T[d].Text) and not IsBehindDot(T, i) and (JsDefinition(T, i) = d);
end;

// Token i is a member of an object
function IsMember(const T: TJsTokens; i: Integer): boolean;
begin
  Result := IsBehindDot(T, i) or IsMemberDefinition(T, i);
end;

// 'name' alone between the commas or braces of an object or a pattern (not of a block: nothing is named in one so)
function IsShortKey(const T: TJsTokens; i: Integer): boolean;
begin
  Result := OneOf(Txt(T, i - 1), ['{', ',']) and OneOf(Txt(T, i + 1), ['}', ',', '=']) and
    (Txt(T, EnclosingOpener(T, i)) = '{') and (OneOf(Txt(T, EnclosingOpener(T, i) - 1),
      ['=', '(', ',', '[', 'return', 'const', 'let', 'var', '?', '...']) or
      // ':' is a case's too, whose block may start with an assignment
      (Txt(T, EnclosingOpener(T, i) - 1) = ':') and (Txt(T, i + 1) <> '='));
end;

function TLfsUIScriptEdit.NameAtCaret(out TopLevel: boolean): string;
var
  T: TJsTokens;
  d: Integer;
begin
  Result := '';
  TopLevel := false;
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  d := DeclarationAt(T, Sci(SCI_GETCURRENTPOS));
  if d < 0 then exit;
  Result := T[d].Text;
  TopLevel := IsTopLevel(T, d);
end;

function TLfsUIScriptEdit.NamePlaces: TSciRanges;
var
  T: TJsTokens;
  d, i: Integer;
begin
  Result := nil;
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  d := DeclarationAt(T, Sci(SCI_GETCURRENTPOS));
  if d < 0 then exit;
  for i := 0 to High(T) do
    if Means(T, i, d) then AddRange(Result, T[i].Start, T[i].Stop);
end;

function TLfsUIScriptEdit.WordAtCaret(out Member: boolean): string;
var
  T: TJsTokens;
  i: Integer;
begin
  Result := '';
  Member := false;
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  i := WordTokenAt(T, Sci(SCI_GETCURRENTPOS));
  if i < 0 then exit;
  // A member can be named as a keyword is ('map.delete')
  Member := IsMember(T, i);
  if Member or IsJsName(T[i]) then Result := T[i].Text;
end;

function TLfsUIScriptEdit.WrittenPlaces(const Name: string; Member: boolean): TSciRanges;
var
  T: TJsTokens;
  i, Lo, Hi: Integer;
begin
  Result := nil;
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  for i := 0 to High(T) do
    if T[i].Word and (T[i].Text = Name) and (Member and (IsMember(T, i) or IsShortKey(T, i)) or
      not Member and not IsMember(T, i) and (JsDefinition(T, i) < 0) and not IsDeclaration(T, i, Lo, Hi)) then
      AddRange(Result, T[i].Start, T[i].Stop);
end;

// A name used as a short key ('{ lap }') or pattern keeps its key: 'lap: newName'
function TLfsUIScriptEdit.RenameName(const NewName: string): Integer;
var
  T: TJsTokens;
  d, i: Integer;
  Name: string;
begin
  Result := 0;
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  d := DeclarationAt(T, Sci(SCI_GETCURRENTPOS));
  if d < 0 then exit;
  Name := T[d].Text;
  Sci(SCI_BEGINUNDOACTION);
  try
    for i := High(T) downto 0 do
      if Means(T, i, d) then
        begin
          if IsShortKey(T, i) then ReplaceRange(T[i].Start, T[i].Stop, Name + ': ' + NewName)
          else ReplaceRange(T[i].Start, T[i].Stop, NewName);
          Inc(Result);
        end;
  finally
    Sci(SCI_ENDUNDOACTION);
  end;
end;

// The word at Pos and its declaration in the script (false: Pos is not on a name declared there)
function TLfsUIScriptEdit.DefinitionAt(Pos: TSciInt; out Word, Target: TSciRange): boolean;
var
  T: TJsTokens;
  i, d: Integer;
begin
  Result := false;
  if not HasScintilla then exit;
  T := ScriptTokens(Self);
  i := TokenAt(T, Pos);
  if i < 0 then exit;
  d := JsDefinition(T, i);
  if d < 0 then exit;
  Word.Start := T[i].Start;
  Word.Stop := T[i].Stop;
  Target.Start := T[d].Start;
  Target.Stop := T[d].Stop;
  Result := true;
end;

// The link's underline and colour on Range, or off
procedure TLfsUIScriptEdit.DrawLink(const Range: TSciRange; Shown: boolean);
begin
  SetIndicator(IndicLinkLine, Range.Start, Range.Stop, Shown);
  SetIndicator(IndicLinkText, Range.Start, Range.Stop, Shown);
end;

procedure TLfsUIScriptEdit.HideLink;
begin
  if (FLink.Start >= 0) and HasScintilla then DrawLink(FLink, false);
  FLink.Start := -1;
  FLinkWord.Start := -1;
end;

// The word at client point X, Y a link when the script declares it (looked at again only when the
// mouse reaches another word)
procedure TLfsUIScriptEdit.LinkAt(X, Y: Integer);
var
  Pos: TSciInt;
  Word, Target: TSciRange;
begin
  Pos := Sci(SCI_CHARPOSITIONFROMPOINTCLOSE, X, Y);
  if Pos < 0 then
    begin
      HideLink;
      exit;
    end;
  Word.Start := Sci(SCI_WORDSTARTPOSITION, Pos, 1);
  Word.Stop := Sci(SCI_WORDENDPOSITION, Pos, 1);
  if (FLinkWord.Start = Word.Start) and (FLinkWord.Stop = Word.Stop) then exit;
  HideLink;
  FLinkWord := Word;
  if (Word.Stop > Word.Start) and DefinitionAt(Pos, Word, Target) then
    begin
      FLink := Word;
      DrawLink(FLink, true);
    end;
end;

// Ctrl held (alone, no button down): the name at client point X, Y a link; else none
procedure TLfsUIScriptEdit.UpdateLink(Ctrl: boolean; X, Y: Integer);
var
  Was: boolean;
begin
  if not HasScintilla then exit;
  Was := FLink.Start >= 0;
  if Ctrl then LinkAt(X, Y) else HideLink;
  if Was or (FLink.Start >= 0) then RefreshCursor;
end;

// Ctrl pressed or let go with the mouse still: the link as the keys and the mouse are now
procedure TLfsUIScriptEdit.UpdateLinkFromKeys;
var
  P: TPoint;
begin
  GetCursorPos(P);
  P := ScreenToClient(P);
  UpdateLink((GetKeyState(VK_CONTROL) < 0) and (GetKeyState(VK_SHIFT) >= 0) and (GetKeyState(VK_MENU) >= 0) and
    (GetKeyState(VK_LBUTTON) >= 0) and PtInRect(ClientRect, P), P.X, P.Y);
end;

// The mouse's cursor set again: a hand over a link, else Scintilla's
procedure TLfsUIScriptEdit.RefreshCursor;
begin
  SendMessage(Handle, WM_SETCURSOR, Handle, MakeLParam(HTCLIENT, WM_MOUSEMOVE));
end;

procedure TLfsUIScriptEdit.WMSetCursor(var Message: TWMSetCursor);
begin
  if (FLink.Start >= 0) and (Message.HitTest = HTCLIENT) then
    begin
      Windows.SetCursor(Screen.Cursors[crHandPoint]);
      Message.Result := 1;
    end
  else
    inherited;
end;

// After Scintilla's (which sets its cursor)
procedure TLfsUIScriptEdit.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  UpdateLink(Shift * [ssCtrl, ssShift, ssAlt, ssLeft, ssRight, ssMiddle] = [ssCtrl], X, Y);
end;

procedure TLfsUIScriptEdit.KeyDown(var Key: Word; Shift: TShiftState);
var
  Caret: TSciInt;
begin
  inherited;
  if Key in [VK_CONTROL, VK_SHIFT, VK_MENU] then UpdateLinkFromKeys;
  if not HasScintilla then exit;
  // Esc: the matches of the search are not marked any more
  if (Key = VK_ESCAPE) and (FSearch.What <> '') and not ListShown then ClearMatches;
  // Backspace between a bracket or a quote and the partner put in with it: both go
  Caret := Sci(SCI_GETCURRENTPOS);
  FPairDeleted := (Key = VK_BACK) and (Shift = []) and CanPair and (Sci(SCI_GETSELECTIONEMPTY) <> 0) and (Caret > 0) and
    (Sci(SCI_INDICATORVALUEAT, IndicPartner, Caret) <> 0) and
    (PartnerOf(Ord(CharAt(Caret - 1))) = CharAt(Caret));
  if not FPairDeleted then exit;
  Sci(SCI_DELETERANGE, Caret - 1, 2);
  Key := 0;
end;

procedure TLfsUIScriptEdit.KeyUp(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key in [VK_CONTROL, VK_SHIFT, VK_MENU] then UpdateLinkFromKeys;
end;

procedure TLfsUIScriptEdit.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  HideLink;
  HideValueTip;
end;

// Straight to Scintilla: the VCL writes its TShiftState over the message's keys before it passes it on, where ssCtrl is
// MK_SHIFT's bit (Ctrl would scroll across, not zoom)
procedure TLfsUIScriptEdit.WMMouseWheel(var Message: TWMMouseWheel);
begin
  if HasScintilla then DefaultHandler(Message) else inherited;
end;

// Ctrl+click on a name the script declares: its declaration selected (Scintilla gets no click); elsewhere it is a click,
// not Scintilla's one more caret, which Ctrl+Alt+click puts there
procedure TLfsUIScriptEdit.WMLButtonDown(var Message: TWMLButtonDown);
var
  Word, Target: TSciRange;
  Pos: TSciInt;
begin
  if not HasScintilla or (Message.Keys and (MK_CONTROL or MK_SHIFT) <> MK_CONTROL) then
    begin
      inherited;
      exit;
    end;
  if GetKeyState(VK_MENU) < 0 then
    begin
      Pos := Sci(SCI_POSITIONFROMPOINT, Message.XPos, Message.YPos);
      if CanFocus and not Focused then SetFocus;
      Sci(SCI_ADDSELECTION, Pos, Pos);
      Message.Result := 0;
      exit;
    end;
  Message.Keys := Message.Keys and not MK_CONTROL;
  if DefinitionAt(Sci(SCI_CHARPOSITIONFROMPOINTCLOSE, Message.XPos, Message.YPos), Word, Target) then
    begin
      HideLink;
      if CanFocus and not Focused then SetFocus;
      SelectRange(Target.Start, Target.Stop);
      RefreshCursor;
      Message.Result := 0;
    end
  else
    inherited;
end;

{ Values under the mouse }

const
  ValueTipMax = 200; // characters of a value's tip: the rest cut, with '...'

// The names and dots ending at token i ('car.speed' at 'speed', 'this.x'), First its first token; '' when token i
// is no name, or when the names follow a call or an index ('f().x', 'a[0].x': evaluating them could run the
// script's code)
function JsChainAt(const T: TJsTokens; i: Integer; out First: Integer): string;
var
  k: Integer;

  function IsPart(n: Integer): boolean;
  begin
    Result := IsJsName(T[n]) or (T[n].Text = 'this');
  end;

  function IsDot(n: Integer): boolean;
  begin
    Result := (n >= 0) and ((T[n].Text = '.') or (T[n].Text = '?.'));
  end;

begin
  Result := '';
  First := i;
  if not IsPart(i) then exit;
  while IsDot(First - 1) and (First >= 2) and IsPart(First - 2) do Dec(First, 2);
  if IsDot(First - 1) then exit;
  for k := First to i do
    Result := Result + T[k].Text;
end;

// S on one line, Max characters of it at most, then '...'
function OneLine(const S: string; Max: Integer): string;
var
  i: Integer;
begin
  Result := S;
  for i := 1 to Length(Result) do
    if LfsCharIn(Result[i], [#13, #10, #9]) then Result[i] := ' ';
  Result := LfsShortened(Result, Max);
end;

{ Notes at the ends of lines }

// Text kept with Line (0 based) as the text is edited, by a marker there
procedure TLfsUIScriptEdit.AddNote(Kind: TLfsUINoteKind; Line: Integer; const Text: string);
begin
  FNotes[Kind].AddObject(Text, TObject(Sci(SCI_MARKERADD, Line, MarkNote)));
  FNotesChanged := true;
  ScrollMarksChanged;
end;

procedure TLfsUIScriptEdit.DeleteNotes(Kind: TLfsUINoteKind);
var
  i: Integer;
begin
  if FNotes[Kind].Count = 0 then exit;
  for i := 0 to FNotes[Kind].Count - 1 do
    Sci(SCI_MARKERDELETEHANDLE, TSciInt(FNotes[Kind].Objects[i]));
  FNotes[Kind].Clear;
  FNotesChanged := true;
  ScrollMarksChanged;
end;

// The notes as they are now at the ends of their lines; of a line's the first, a value ahead of a problem
procedure TLfsUIScriptEdit.UpdateLineNotes;
var
  Kind: TLfsUINoteKind;
  i, Line: Integer;
begin
  if not FNotesChanged or not HasScintilla then exit;
  FNotesChanged := false;
  Sci(SCI_EOLANNOTATIONCLEARALL);
  for Kind := Low(Kind) to High(Kind) do
    if (Kind in [nkNewValue, nkValue]) or (efProblemTexts in FFeatures) then
      for i := 0 to FNotes[Kind].Count - 1 do
        begin
          Line := HandleLine(FNotes[Kind], i);
          if (Line < 0) or (Sci(SCI_EOLANNOTATIONGETTEXT, Line) > 0) then continue;
          SciText(SCI_EOLANNOTATIONSETTEXT, Line, '  ' + OneLine(FNotes[Kind][i], NoteMax));
          Sci(SCI_EOLANNOTATIONSETSTYLE, Line, StyleNote + Ord(Kind));
        end;
end;

// The tokens First..Last of the function around token i (its parameters too); false at the top level
function FunctionAround(const T: TJsTokens; i: Integer; out First, Last: Integer): boolean;
var
  k, Lo, Hi: Integer;
  Found: boolean;
begin
  Result := false;
  First := 0;
  Last := High(T);
  for k := 0 to Min(i, High(T)) do
    begin
      Found := false;
      if T[k].Text = '(' then
        Found := (Txt(T, k - 1) <> 'catch') and IsParameterList(T, k, Lo, Hi)
      else if T[k].Word and (Txt(T, k + 1) = '=>') then
        Found := IsDeclaration(T, k, Lo, Hi);
      if not Found or (Hi < i) or (Result and (Hi - Lo >= Last - First)) then continue;
      Result := true;
      First := Lo;
      Last := Hi;
    end;
end;

// Token i begins what has a value worth showing: a name the script declares, no function, class or constant in capitals,
// or this
function HasValue(const T: TJsTokens; i: Integer): boolean;
var
  d, Lo, Hi: Integer;
begin
  Result := T[i].Text = 'this';
  if Result then exit;
  if IsDeclaration(T, i, Lo, Hi) then d := i else d := JsDefinition(T, i);
  Result := (d >= 0) and not IsFunctionName(T, d) and (Txt(T, d - 1) <> 'class') and
    not ((Txt(T, d - 1) = 'const') and (T[d].Text = UpperCase(T[d].Text)) and (Length(T[d].Text) > 1));
end;

// Of the function's lines up to Line; at the top level of Line alone, as the lines before it may be of functions
procedure TLfsUIScriptEdit.ShowValues(Line: Integer);
const
  MaxValues = 5; // of a line
var
  T: TJsTokens;
  i, First, Last, Root, Row, Count: Integer;
  Stop: TSciInt;
  Known: TStringList; // expression=value of each asked for, '' for none
  Text, Expression, Value: string;
  Kind: TLfsUINoteKind;

  procedure PutRow;
  begin
    if Text <> '' then AddNote(Kind, Row, Text);
    Text := '';
    Count := 0;
    Kind := nkValue;
  end;

begin
  DeleteNotes(nkNewValue);
  DeleteNotes(nkValue);
  if not HasScintilla or (Line < 1) or (Line > LineCount) or not (efLineValues in FFeatures) or
    not Assigned(FOnEvaluate) then exit;
  T := ScriptTokens(Self);
  Stop := Sci(SCI_GETLINEENDPOSITION, Line - 1);
  i := High(T);
  while (i >= 0) and (T[i].Start >= Stop) do Dec(i);
  if i < 0 then exit;
  if not FunctionAround(T, i, First, Last) then
    begin
      First := i;
      while (First > 0) and (T[First - 1].Start >= Sci(SCI_POSITIONFROMLINE, Line - 1)) do Dec(First);
    end;
  Last := i;
  Known := TStringList.Create;
  try
    Known.CaseSensitive := true;
    Row := -1;
    Text := '';
    PutRow;
    for i := First to Last do
      begin
        if Sci(SCI_LINEFROMPOSITION, T[i].Start) <> Row then
          begin
            PutRow;
            Row := Sci(SCI_LINEFROMPOSITION, T[i].Start);
          end;
        // The last of names and dots; not a call's, nor a key
        if (Count = MaxValues) or OneOf(Txt(T, i + 1), ['.', '?.', '(']) or
          (Txt(T, i + 1) = ':') and OneOf(Txt(T, i - 1), ['{', ',']) then continue;
        Expression := JsChainAt(T, i, Root);
        if (Expression = '') or (Pos(', ' + Expression + ' = ', ', ' + Text) > 0) then continue;
        if Known.IndexOfName(Expression) < 0 then
          begin
            Value := '';
            if HasValue(T, Root) then FOnEvaluate(Self, Expression, Value);
            if (Value <> '') and LfsCharIn(Value[1], ['{', '[']) then Value := OneLine(Value, LineObjectMax);
            Known.Add(Expression + '=' + OneLine(Value, LineValueMax));
          end;
        Value := Known.Values[Expression];
        if Value = '' then continue;
        if Text <> '' then Text := Text + ', ';
        Text := Text + Expression + ' = ' + Value;
        Inc(Count);
        if (FValuesBefore.IndexOfName(Expression) >= 0) and (FValuesBefore.Values[Expression] <> Value) then
          Kind := nkNewValue;
      end;
    PutRow;
    FValuesBefore.Assign(Known);
  finally
    Known.Free;
  end;
end;

procedure TLfsUIScriptEdit.AddProblem(Line: Integer; IsError: boolean; const Text: string);
begin
  if not HasScintilla or (Line < 1) or (Line > LineCount) then exit;
  AddNote(ProblemNotes[IsError], Line - 1, Text);
  SetIndicator(IndicProblem[IsError], Sci(SCI_GETLINEINDENTPOSITION, Line - 1), Sci(SCI_GETLINEENDPOSITION, Line - 1),
    true);
end;

procedure TLfsUIScriptEdit.ClearProblems;
var
  IsError: boolean;
begin
  for IsError := false to true do
    begin
      DeleteNotes(ProblemNotes[IsError]);
      SetIndicators(IndicProblem[IsError], nil);
    end;
end;

// The problems of the line of Pos, a line each, when Pos is on their mark
function TLfsUIScriptEdit.ProblemAt(Pos: TSciInt): string;
var
  Kind: TLfsUINoteKind;
  i: Integer;
begin
  Result := '';
  if (Pos < 0) or (Sci(SCI_INDICATORVALUEAT, IndicProblem[false], Pos) = 0) and
    (Sci(SCI_INDICATORVALUEAT, IndicProblem[true], Pos) = 0) then exit;
  for Kind := nkError to nkWarning do
    for i := 0 to FNotes[Kind].Count - 1 do
      if HandleLine(FNotes[Kind], i) = Sci(SCI_LINEFROMPOSITION, Pos) then
        begin
          if Result <> '' then Result := Result + #10;
          Result := Result + FNotes[Kind][i];
        end;
end;

const
  FoldTipLines = 24;

// The mouse rests at the height Y on a line whose block is folded: the lines hidden, in a tip under it
procedure TLfsUIScriptEdit.ShowFoldTip(Y: Integer);
var
  Line, Last, i: Integer;
  Lines: TList;
begin
  Line := Sci(SCI_DOCLINEFROMVISIBLE, Sci(SCI_GETFIRSTVISIBLELINE) + Y div Sci(SCI_TEXTHEIGHT));
  if (Line >= LineCount) or (Sci(SCI_GETFOLDEXPANDED, Line) <> 0) then exit;
  Last := Sci(SCI_GETLASTCHILD, Line, -1);
  Lines := TList.Create;
  try
    for i := Line + 1 to Min(Last, Line + FoldTipLines) do Lines.Add(Pointer(i));
    if Lines.Count = 0 then exit;
    if Last > Line + FoldTipLines then Lines.Add(Pointer(-1));
    ShowCodeTip(TipPointAt(Sci(SCI_GETLINEINDENTPOSITION, Line)), Lines, false);
  finally
    Lines.Free;
  end;
end;

// The value of the names and dots ending at Pos (OnEvaluate's), in a tip under them: 'car.speed = 120'; without one
// the problems of the line, else what is folded in the one at the height Y
procedure TLfsUIScriptEdit.ShowValueTip(Pos: TSciInt; Y: Integer);
var
  T: TJsTokens;
  i, First: Integer;
  Expression, Value: string;
begin
  HideValueTip;
  if not HasScintilla then exit;
  Expression := '';
  Value := '';
  T := nil;
  First := 0;
  if Assigned(FOnEvaluate) then
    begin
      T := ScriptTokens(Self);
      i := TokenAt(T, Pos);
      if i >= 0 then Expression := JsChainAt(T, i, First);
      if Expression <> '' then FOnEvaluate(Self, Expression, Value);
    end;
  if Value = '' then
    begin
      Value := ProblemAt(Pos);
      if Value <> '' then
        ShowTip(Self, FValueTip, TipPointAt(Sci(SCI_GETLINEINDENTPOSITION, Sci(SCI_LINEFROMPOSITION, Pos))), Value)
      else
        ShowFoldTip(Y);
      exit;
    end;
  // Under the names, the expression in the tip under them, in the accent colour
  ShowTip(Self, FValueTip, TipPointAt(T[First].Start), Expression + ' = ' + OneLine(Value, ValueTipMax));
  TLfsUIScriptTip(FValueTip).SetHighlight(0, 1, Length(Expression) + 1);
end;

procedure TLfsUIScriptEdit.HideValueTip;
begin
  HideTip(FValueTip);
  HideTip(FCodeTip);
end;

{ The marks over the scroll bar }

type
  // A pane over a part of the editor, in a window of its own beside the editor's: the editor does not paint there (it
  // clips what lies over it), and the pane is not moved as it scrolls. The wheel is the editor's
  TLfsUIEditPane = class(TCustomControl)
  private
    FEdit: TLfsUIScriptEdit;
    FPlacing: boolean;
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  public
    constructor Create(AEdit: TLfsUIScriptEdit); reintroduce;
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    // At R, on the screen; hidden when that is empty
    procedure Place(R: TRect);
  end;

constructor TLfsUIEditPane.Create(AEdit: TLfsUIScriptEdit);
begin
  inherited Create(AEdit);
  FEdit := AEdit;
  Visible := false;
  TabStop := false;
  // Held by none of the parent's sides, a pane does not count for what a parent scrolls (a form's AutoScroll)
  Anchors := [];
end;

// By Place alone: the parent would move it as it is resized
procedure TLfsUIEditPane.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  if FPlacing then inherited;
end;

procedure TLfsUIEditPane.Place(R: TRect);
begin
  if IsRectEmpty(R) then
    begin
      Visible := false;
      exit;
    end;
  Parent := FEdit.Parent;
  // The editor's ground, for a frame round the parent that goes by what touches it
  Color := FEdit.Color;
  MapWindowPoints(0, Parent.Handle, R, 2);
  FPlacing := true;
  try
    if not EqualRect(R, BoundsRect) then BoundsRect := R;
  finally
    FPlacing := false;
  end;
  // Placed while its parent was about to be shown it has no window yet
  if Visible and not Showing then UpdateControlState;
  if Visible then exit;
  Visible := true;
  BringToFront;
end;

procedure TLfsUIEditPane.WMMouseWheel(var Message: TWMMouseWheel);
begin
  with TMessage(Message) do Result := SendMessage(FEdit.Handle, Msg, WParam, LParam);
end;

procedure TLfsUIEditPane.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

const
  StripKinds = [mkSaved, mkChanged]; // those with a strip of their own
  // A row of pixels or of lines, by what it is marked for
  RowMarks: array[TLfsUIMarkKind] of Char = ('0', '1', '2', '3', '4', '5', '6');
  ScrollMarkHeight = 3;
  ScrollMarkInset = 4; // from the bar's sides
  ScrollChangeWidth = 3; // of the strip of the changed lines, at the bar's left

type
  // Each row's RowMarks; those of changed lines (true) are apart from the others, beside which they are drawn
  TLfsUIMarkRows = array[boolean] of string;

procedure ClearRows(var Rows: TLfsUIMarkRows; Count: Integer);
var
  Changes: boolean;
begin
  for Changes := false to true do Rows[Changes] := StringOfChar(RowMarks[mkNone], Count);
end;

// Count rows from First on (0 based) marked, but where a later kind is
procedure MarkRows(var Rows: TLfsUIMarkRows; Kind: TLfsUIMarkKind; First, Count: Integer);
var
  Changes: boolean;
  i: Integer;
begin
  Changes := Kind in StripKinds;
  for i := Max(1, First + 1) to Min(Length(Rows[Changes]), First + Count) do
    if RowMarks[Kind] > Rows[Changes][i] then Rows[Changes][i] := RowMarks[Kind];
end;

// The colour of a row (0 based), clNone for one not marked
function RowColor(const Rows: TLfsUIMarkRows; Changes: boolean; Row: Integer): TColor;
begin
  Result := MarkColors[TLfsUIMarkKind(Ord(Rows[Changes][Row + 1]) - Ord(RowMarks[mkNone]))];
end;

type
  // The marks lie over the scroll bar in a pane cut to their shape: Windows draws the bar around it, whatever makes it
  // draw. The mouse goes through to the bar
  TLfsUIScrollMarks = class(TLfsUIEditPane)
  private
    FRows: TLfsUIMarkRows;
    function RowRect(Changes: boolean; Row: Integer): TRect;
    procedure CutToRows;
    procedure WMNCHitTest(var Message: TWMNCHitTest); message WM_NCHITTEST;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
  public
    procedure ShowRows(const At: TRect; const Rows: TLfsUIMarkRows);
  end;

// Rows at a place on the screen; hidden when there are none (that is empty then)
procedure TLfsUIScrollMarks.ShowRows(const At: TRect; const Rows: TLfsUIMarkRows);
var
  Before: TRect;
begin
  Before := BoundsRect;
  Place(At);
  if (Rows[false] = '') or (Rows[false] = FRows[false]) and (Rows[true] = FRows[true]) and
    EqualRect(Before, BoundsRect) then exit;
  FRows := Rows;
  if HandleAllocated then CutToRows;
  Invalidate;
end;

procedure TLfsUIScrollMarks.CreateWnd;
begin
  inherited;
  CutToRows;
end;

function TLfsUIScrollMarks.RowRect(Changes: boolean; Row: Integer): TRect;
begin
  if Changes then
    Result := Rect(0, Row, ScrollChangeWidth, Row + 1)
  else
    Result := Rect(ScrollMarkInset, Row, Width - ScrollMarkInset, Row + 1);
end;

procedure TLfsUIScrollMarks.CutToRows;
var
  Shape, Part: HRGN;
  Changes: boolean;
  Row: Integer;
begin
  Shape := CreateRectRgn(0, 0, 0, 0);
  for Changes := false to true do
    for Row := 0 to Length(FRows[Changes]) - 1 do
      if RowColor(FRows, Changes, Row) <> clNone then
        begin
          Part := CreateRectRgnIndirect(RowRect(Changes, Row));
          CombineRgn(Shape, Shape, Part, RGN_OR);
          DeleteObject(Part);
        end;
  // Shape is the window's from now on
  SetWindowRgn(Handle, Shape, true);
end;

procedure TLfsUIScrollMarks.Paint;
var
  Changes: boolean;
  Row: Integer;
begin
  for Changes := false to true do
    for Row := 0 to Length(FRows[Changes]) - 1 do
      if RowColor(FRows, Changes, Row) <> clNone then
        begin
          Canvas.Brush.Color := RowColor(FRows, Changes, Row);
          Canvas.FillRect(RowRect(Changes, Row));
        end;
end;
procedure TLfsUIScrollMarks.WMNCHitTest(var Message: TWMNCHitTest);
begin
  Message.Result := HTTRANSPARENT;
end;

// Soon the marks and the notes are worked out again, once for all of what changes now
procedure TLfsUIScriptEdit.ScrollMarksChanged;
begin
  if FMarksPosted or not HandleAllocated or (csDestroying in ComponentState) then exit;
  FMarksPosted := true;
  PostMessage(Handle, WM_SCROLLMARKS, 0, 0);
end;

procedure TLfsUIScriptEdit.WMScrollMarks(var Message: TMessage);
begin
  FMarksPosted := false;
  UpdateLineNotes;
  FindMatches;
  FindPlaces;
  UpdateScrollMarks;
  UpdatePanes;
end;

// Every line marked: those changed, of the matches and the places, the problems', which the text has moved with it, the error line
procedure TLfsUIScriptEdit.GatherMarks;
var
  n, i, Changes: Integer;
  IsError: boolean;

  procedure Add(Line: Integer; Kind: TLfsUIMarkKind);
  begin
    if Line < 0 then exit;
    if n = Length(FMarks) then SetLength(FMarks, 2 * n + 16);
    FMarks[n].Line := Line;
    FMarks[n].Kind := Kind;
    Inc(n);
  end;

  procedure AddRanges(const Ranges: TSciRanges; Kind: TLfsUIMarkKind);
  var
    k: Integer;
  begin
    for k := 0 to High(Ranges) do Add(Sci(SCI_LINEFROMPOSITION, Ranges[k].Start), Kind);
  end;

begin
  n := 0;
  if HasScintilla then
    begin
      for i := 0 to LineCount - 1 do
        begin
          // SCI_MARKERNEXT does not know these markers
          Changes := Sci(SCI_MARKERGET, i) and SC_MASK_HISTORY;
          if Changes <> 0 then Add(i, ChangeKinds[Changes = 1 shl SC_MARKNUM_HISTORY_SAVED]);
        end;
      AddRanges(FPlaces, mkPlace);
      AddRanges(FMatches, mkMatch);
      for IsError := false to true do
        for i := 0 to FNotes[ProblemNotes[IsError]].Count - 1 do
          Add(HandleLine(FNotes[ProblemNotes[IsError]], i), ProblemKinds[IsError]);
      Add(FErrorLine - 1, mkError);
    end;
  SetLength(FMarks, n);
end;

// Each marked line at its place in the whole text, as the bar's thumb shows the lines in view: a changed one as high as
// its share of the bar, the others a few pixels
procedure TLfsUIScriptEdit.UpdateScrollMarks;
var
  Place: TRect;
  Rows: TLfsUIMarkRows;
  Button, Tall, Lines, m, Line, First, Count: Integer;
begin
  GatherMarks;
  if (FScrollMarks = nil) and (FMarks = nil) then exit;
  if (FMarks = nil) or not Showing or not LfsVerticalBar(Handle, Place, Button) then
    SetRectEmpty(Place)
  else
    begin
      InflateRect(Place, 0, -Button);
      Tall := Place.Bottom - Place.Top;
      if Tall <= ScrollMarkHeight then
        SetRectEmpty(Place)
      else
        begin
          ClearRows(Rows, Tall);
          // Folded lines take no room in the bar
          Lines := Sci(SCI_VISIBLEFROMDOCLINE, LineCount);
          for m := 0 to High(FMarks) do
            begin
              Line := Sci(SCI_VISIBLEFROMDOCLINE, FMarks[m].Line);
              First := Min(Tall - ScrollMarkHeight, MulDiv(Line, Tall, Lines));
              Count := ScrollMarkHeight;
              if FMarks[m].Kind in StripKinds then Count := Max(Count, MulDiv(Line + 1, Tall, Lines) - First);
              MarkRows(Rows, FMarks[m].Kind, First, Count);
            end;
        end;
    end;
  if FScrollMarks = nil then
    begin
      if Rows[false] = '' then exit;
      FScrollMarks := TLfsUIScrollMarks.Create(Self);
    end;
  TLfsUIScrollMarks(FScrollMarks).ShowRows(Place, Rows);
end;
{ The panes over the text }

const
  MaxSticky = 5; // lines
  MapColumns = 100; // of a line drawn in the map, a pixel each at 96 dpi, as all here
  MapRow = 3; // a line's height: the two halves of a character and a gap
  MapPad = 4; // at its sides
  MapWidth = MapColumns + 2 * MapPad;
  MapShare = 4; // no map in an editor less than so many of its widths wide
  MapTipLines = 13;

type
  // The first lines of the blocks around the code in view; a click goes to one
  TLfsUIStickyLines = class(TLfsUIEditPane)
  private
    FLines: TList; // 0 based, the outer ones first
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AEdit: TLfsUIScriptEdit);
    destructor Destroy; override;
    function LineHeight: Integer;
  end;

  // The text in small: a character a dot or two in its colour, the marked lines in theirs, the code selected on the
  // selection's ground, the lines in view on a darker one, the box, the caret's on a darker one still. A text too long for it moves as the editor scrolls, so that the box goes from its top to its end.
  // A click brings the lines there into view, the box is dragged, and the mouse over it shows the code there in a tip.
  TLfsUIScriptMap = class(TLfsUIEditPane)
  private
    FPicture: TBitmap;
    // In lines as they are shown, folded ones left out: the text's, the map's height, its first one, the editor's first
    // one in view and how many are
    FTotal, FRows, FOrigin, FFirst, FInView: Integer;
    FGrab: Integer; // where the box is held, from its top; -1: it is not
    FTipRow: Integer; // the row whose code the tip shows, -1 for none
    function RowHeight: Integer;
    procedure Measure;
    procedure DrawRows;
    procedure ScrollTo(First: Integer);
    procedure HideCode;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AEdit: TLfsUIScriptEdit);
    destructor Destroy; override;
  end;

constructor TLfsUIStickyLines.Create(AEdit: TLfsUIScriptEdit);
begin
  inherited Create(AEdit);
  DoubleBuffered := true;
  Cursor := crHandPoint;
  FLines := TList.Create;
end;

destructor TLfsUIStickyLines.Destroy;
begin
  FLines.Free;
  inherited;
end;

function TLfsUIStickyLines.LineHeight: Integer;
begin
  Result := FEdit.Sci(SCI_TEXTHEIGHT);
end;

// The lines as the editor has them, scrolled across too, their numbers in its margin
procedure TLfsUIStickyLines.Paint;
var
  i, Line, Y, Margins, Numbers: Integer;
  Number: string;
begin
  Numbers := FEdit.Sci(SCI_GETMARGINWIDTHN, MarginNumbers);
  Margins := FEdit.GutterWidth;
  FEdit.SetCodeFont(Canvas, FEdit.Font.Size + FEdit.Zoom);
  Canvas.Brush.Color := FEdit.Color;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := clBtnFace;
  Canvas.FillRect(Rect(0, 0, Margins, ClientHeight));
  Canvas.Brush.Style := bsClear;
  for i := 0 to FLines.Count - 1 do
    begin
      Line := Integer(FLines[i]);
      Y := i * LineHeight;
      SelectClipRgn(Canvas.Handle, 0);
      Canvas.Font.Color := clGrayText;
      Number := IntToStr(Line + 1);
      Canvas.TextOut(Numbers - Canvas.TextWidth(Number) - FEdit.Px(NumbersGap) div 2, Y, Number);
      IntersectClipRect(Canvas.Handle, Margins, 0, ClientWidth, ClientHeight);
      FEdit.DrawCode(Canvas, FEdit.Sci(SCI_POINTXFROMPOSITION, 0, FEdit.Sci(SCI_POSITIONFROMLINE, Line)), Y, Line, 0);
    end;
  SelectClipRgn(Canvas.Handle, 0);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := clBtnShadow;
  Canvas.FillRect(Rect(0, ClientHeight - 1, ClientWidth, ClientHeight));
end;

procedure TLfsUIStickyLines.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row: Integer;
begin
  Row := Y div LineHeight;
  if (Button <> mbLeft) or (Row >= FLines.Count) then exit;
  if FEdit.CanFocus then FEdit.SetFocus;
  FEdit.GotoLine(Integer(FLines[Row]) + 1, true);
end;

constructor TLfsUIScriptMap.Create(AEdit: TLfsUIScriptEdit);
begin
  inherited Create(AEdit);
  FPicture := TBitmap.Create;
  FPicture.PixelFormat := pf32bit;
  FGrab := -1;
  FTipRow := -1;
end;

destructor TLfsUIScriptMap.Destroy;
begin
  FPicture.Free;
  inherited;
end;

function TLfsUIScriptMap.RowHeight: Integer;
begin
  Result := FEdit.Px(MapRow);
end;

procedure TLfsUIScriptMap.Measure;
begin
  FRows := Height div RowHeight;
  FTotal := FEdit.Sci(SCI_VISIBLEFROMDOCLINE, FEdit.LineCount);
  FFirst := FEdit.Sci(SCI_GETFIRSTVISIBLELINE);
  FInView := FEdit.Sci(SCI_LINESONSCREEN);
  FOrigin := 0;
  if (FTotal > FRows) and (FTotal > FInView) then
    FOrigin := Min(FTotal - FRows, MulDiv(FTotal - FRows, FFirst, FTotal - FInView));
end;

type
  PMapPixels = ^TMapPixels;
  TMapPixels = array[0..$FFFF] of Cardinal;

// A picture's pixel has its red and blue the other way round
function MapPixel(Color: TColor): Cardinal;
begin
  Color := ColorToRGB(Color);
  Result := GetRValue(Color) shl 16 or GetGValue(Color) shl 8 or GetBValue(Color);
end;

// Ink over Ground, Strength of 256 parts: red and blue at once, then green
function MapShade(Ground, Ink, Strength: Cardinal): Cardinal;
const
  RedBlue = $FF00FF;
  Green = $00FF00;
begin
  Result := ((Ground and RedBlue) * (256 - Strength) + (Ink and RedBlue) * Strength) shr 8 and RedBlue or
    ((Ground and Green) * (256 - Strength) + (Ink and Green) * Strength) shr 8 and Green;
end;

// At every key and scroll: the pixels are written directly, not by the canvas
procedure TLfsUIScriptMap.DrawRows;
const
  // How strong the upper and the lower half of a character are (of 256), by what it looks like
  Full = 150;
  Half = 64;
  Short = ['a', 'c', 'e', 'g', 'm'..'s', 'u'..'z', '+', '-', '=', '~'];
  Foot = ['.', ',', '_'];
  Head = ['''', '"', '`', '^', '*'];
var
  Inks: array[Byte] of Cardinal;
  Known: array[Byte] of boolean; // of Inks
  Marks: TLfsUIMarkRows;
  Mark: TColor;
  Selected: TSciRanges;
  First: PAnsiChar; // the picture's first row, and the bytes from one to the next
  Places: array[0..MapColumns] of Integer; // where each column begins, and the last one ends
  Stride, Tall, UpperTall, LowerTall: Integer;
  Row, Line, CaretRow, Column, m, i: Integer;
  P, Stop: TSciInt;
  Ch: AnsiChar;
  Style: Byte;
  Plain, InView, AtCaret, Ground, Upper, Lower: Cardinal;

  procedure Fill(Top, Count, Left, Wide: Integer; Pixel: Cardinal);
  var
    y, x: Integer;
    Pixels: PMapPixels;
  begin
    for y := Top to Top + Count - 1 do
      begin
        Pixels := PMapPixels(First + y * Stride);
        for x := Left to Left + Wide - 1 do Pixels[x] := Pixel;
      end;
  end;

  // What Range has of the line from P to Stop, a column more for its end
  procedure FillSelected(const Range: TSciRange);
  var
    Left, Right: Integer;
  begin
    if (Range.Start > Stop) or (Range.Stop <= P) then exit;
    Left := FEdit.Sci(SCI_GETCOLUMN, Max(Range.Start, P));
    Right := FEdit.Sci(SCI_GETCOLUMN, Min(Range.Stop, Stop));
    if Range.Stop > Stop then Inc(Right);
    Left := Min(Left, MapColumns);
    Fill(Row * Tall, Tall, Places[Left], Places[Min(Right, MapColumns)] - Places[Left], MapPixel(SelectionColor));
  end;

begin
  if FRows = 0 then exit;
  for i := 0 to MapColumns do Places[i] := FEdit.Px(MapPad + i);
  Tall := RowHeight;
  UpperTall := FEdit.Px(1);
  LowerTall := FEdit.Px(2) - UpperTall;
  First := FPicture.ScanLine[0];
  Stride := PAnsiChar(FPicture.ScanLine[1]) - First;
  Plain := MapPixel(FEdit.Color);
  InView := MapShade(Plain, MapPixel(FEdit.Font.Color), 26);
  AtCaret := MapShade(Plain, MapPixel(FEdit.Font.Color), 64);
  CaretRow := FEdit.Sci(SCI_VISIBLEFROMDOCLINE, FEdit.CaretLine - 1) - FOrigin;
  SetLength(Selected, FEdit.Sci(SCI_GETSELECTIONS));
  for i := 0 to High(Selected) do
    begin
      Selected[i].Start := FEdit.Sci(SCI_GETSELECTIONNSTART, i);
      Selected[i].Stop := FEdit.Sci(SCI_GETSELECTIONNEND, i);
    end;
  FillChar(Known, SizeOf(Known), 0);
  ClearRows(Marks, FRows);
  for m := 0 to High(FEdit.FMarks) do
    MarkRows(Marks, FEdit.FMarks[m].Kind, FEdit.Sci(SCI_VISIBLEFROMDOCLINE, FEdit.FMarks[m].Line) - FOrigin, 1);
  FEdit.StyleAll;
  for Row := 0 to Min(FRows, FTotal - FOrigin) - 1 do
    begin
      if (FOrigin + Row >= FFirst) and (FOrigin + Row < FFirst + FInView) then Ground := InView else Ground := Plain;
      if Row = CaretRow then Ground := AtCaret;
      Mark := RowColor(Marks, false, Row);
      if Mark <> clNone then Ground := MapShade(Ground, MapPixel(Mark), 128);
      if Ground <> Plain then Fill(Row * Tall, Tall, 0, FPicture.Width, Ground);
      // A changed line's strip, between the pane's edge and the text
      Mark := RowColor(Marks, true, Row);
      if Mark <> clNone then Fill(Row * Tall, Tall, 1, Places[0] - 2, MapPixel(Mark));
      Line := FEdit.Sci(SCI_DOCLINEFROMVISIBLE, FOrigin + Row);
      P := FEdit.Sci(SCI_POSITIONFROMLINE, Line);
      Stop := FEdit.Sci(SCI_GETLINEENDPOSITION, Line);
      for i := 0 to High(Selected) do FillSelected(Selected[i]);
      Column := 0;
      while (P < Stop) and (Column < MapColumns) do
        begin
          Ch := FEdit.CharAt(P);
          Inc(P);
          // The further bytes of a character
          if Ch in [#$80..#$BF] then continue;
          if Ch = #9 then
            begin
              Column := (Column div FEdit.TabWidth + 1) * FEdit.TabWidth;
              continue;
            end;
          Inc(Column);
          if Ch <= ' ' then continue;
          Style := FEdit.StyleAt(P - 1);
          if not Known[Style] then
            begin
              Inks[Style] := MapPixel(TColor(FEdit.Sci(SCI_STYLEGETFORE, Style)));
              Known[Style] := true;
            end;
          Upper := Full;
          Lower := Full;
          if Ch in Short then Upper := Half
          else if Ch in Foot then Upper := 0
          else if Ch in Head then Lower := 0;
          i := Places[Column - 1];
          Ground := PMapPixels(First + Row * Tall * Stride)[i];
          if Upper > 0 then
            Fill(Row * Tall, UpperTall, i, Places[Column] - i, MapShade(Ground, Inks[Style], Upper));
          if Lower > 0 then
            Fill(Row * Tall + UpperTall, LowerTall, i, Places[Column] - i, MapShade(Ground, Inks[Style], Lower));
        end;
    end;
end;

procedure TLfsUIScriptMap.Paint;
begin
  Measure;
  if (FPicture.Width <> Width) or (FPicture.Height <> Height) then
    begin
      FPicture.Width := Width;
      FPicture.Height := Height;
    end;
  FPicture.Canvas.Brush.Color := FEdit.Color;
  FPicture.Canvas.FillRect(ClientRect);
  GdiFlush;
  DrawRows;
  // The line between it and the text
  FPicture.Canvas.Brush.Color := clBtnFace;
  FPicture.Canvas.FillRect(Rect(0, 0, 1, Height));
  Canvas.Draw(0, 0, FPicture);
end;

procedure TLfsUIScriptMap.ScrollTo(First: Integer);
begin
  FEdit.Sci(SCI_SETFIRSTVISIBLELINE, EnsureRange(First, 0, Max(0, FTotal - FInView)));
end;

procedure TLfsUIScriptMap.HideCode;
begin
  FTipRow := -1;
  HideTip(FEdit.FCodeTip);
end;

// Beside the box the lines there come into the middle of the view; the box is held from then on
procedure TLfsUIScriptMap.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row: Integer;
begin
  if Button <> mbLeft then exit;
  HideCode;
  Measure;
  Row := FOrigin + Y div RowHeight;
  if (Row < FFirst) or (Row >= FFirst + FInView) then
    begin
      ScrollTo(Row - FInView div 2);
      Measure;
    end;
  FGrab := EnsureRange(Y - (FFirst - FOrigin) * RowHeight, 0, FInView * RowHeight);
end;

procedure TLfsUIScriptMap.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Way, Row, i: Integer;
  Lines: TList;
begin
  Measure;
  if FGrab >= 0 then
    begin
      // The box's way through the map is that of the view through the text
      Way := (Min(FRows, FTotal) - FInView) * RowHeight;
      if Way > 0 then ScrollTo(MulDiv(Y - FGrab, FTotal - FInView, Way));
      exit;
    end;
  Row := FOrigin + Y div RowHeight;
  if Row = FTipRow then exit;
  if Row >= FTotal then
    begin
      HideCode;
      exit;
    end;
  FTipRow := Row;
  Lines := TList.Create;
  try
    for i := Max(0, Row - MapTipLines div 2) to Min(FTotal - 1, Row + MapTipLines div 2) do
      Lines.Add(Pointer(FEdit.Sci(SCI_DOCLINEFROMVISIBLE, i)));
    FEdit.ShowCodeTip(ClientToScreen(Point(-FEdit.Px(MapPad), Y)), Lines, true);
  finally
    Lines.Free;
  end;
end;

procedure TLfsUIScriptMap.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FGrab := -1;
end;

procedure TLfsUIScriptMap.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  HideCode;
end;

function TLfsUIScriptEdit.PaneShown(Feature: TLfsUIEditFeature): boolean;
begin
  Result := (Feature in FFeatures) and HasScintilla and Showing and not (csDestroying in ComponentState);
end;

// A pane's place from the top of the text's area down
function TLfsUIScriptEdit.OnScreen(Left, Right, Height: Integer): TRect;
begin
  Result.TopLeft := ClientToScreen(Point(Left, 0));
  Result.BottomRight := ClientToScreen(Point(Right, Height));
end;

procedure TLfsUIScriptEdit.UpdatePanes;
begin
  UpdateMap;
  UpdateSticky;
end;

// The map at the right, painted again; the text ends where it begins
procedure TLfsUIScriptEdit.UpdateMap;
const
  NoMap = 1; // Scintilla's own margin
var
  R: TRect;
  Margin: Integer;
begin
  Margin := NoMap;
  if PaneShown(efMinimap) and (ClientWidth >= MapShare * Px(MapWidth)) then Margin := Px(MapWidth);
  if HasScintilla and (Sci(SCI_GETMARGINRIGHT) <> Margin) then Sci(SCI_SETMARGINRIGHT, 0, Margin);
  if (Margin <> NoMap) and (FMap = nil) then FMap := TLfsUIScriptMap.Create(Self);
  if FMap = nil then exit;
  SetRectEmpty(R);
  if Margin <> NoMap then R := OnScreen(ClientWidth - Margin, ClientWidth, ClientHeight);
  TLfsUIScriptMap(FMap).Place(R);
  FMap.Invalidate;
end;

// The first lines of the blocks around Line, the outer ones first; for one that starts with the ')' of its head the line
// where that head begins. Comments are none
procedure TLfsUIScriptEdit.GetScopes(Line: Integer; Lines: TList);
var
  Start: TSciInt;
  Head: Integer;
begin
  Lines.Clear;
  Line := Sci(SCI_GETFOLDPARENT, Line);
  while Line >= 0 do
    begin
      Head := Line;
      Start := Sci(SCI_GETLINEINDENTPOSITION, Line);
      if CharAt(Start) = ')' then
        begin
          Start := Sci(SCI_BRACEMATCH, Start, 0);
          if Start >= 0 then Head := Sci(SCI_LINEFROMPOSITION, Start);
        end;
      if not (StyleAt(Start) in [SCE_C_COMMENT, SCE_C_COMMENTDOC]) then
        Lines.Insert(0, Pointer(Head));
      Line := Sci(SCI_GETFOLDPARENT, Line);
    end;
end;

// The blocks around the first line that they leave in view; of too many the inner ones
procedure TLfsUIScriptEdit.UpdateSticky;
var
  Lines: TList;
  First, Rows: Integer;
  Pane: TLfsUIStickyLines;
  R: TRect;
begin
  Lines := TList.Create;
  try
    if PaneShown(efStickyLines) then
      begin
        First := Sci(SCI_GETFIRSTVISIBLELINE);
        Rows := 0;
        while First > 0 do
          begin
            GetScopes(Sci(SCI_DOCLINEFROMVISIBLE, First + Rows), Lines);
            if (Lines.Count <= Rows) or (Rows = MaxSticky) then break;
            Inc(Rows);
          end;
        while Lines.Count > MaxSticky do Lines.Delete(0);
      end;
    if FSticky = nil then
      begin
        if Lines.Count = 0 then exit;
        FSticky := TLfsUIStickyLines.Create(Self);
      end;
    Pane := TLfsUIStickyLines(FSticky);
    Pane.FLines.Assign(Lines);
    SetRectEmpty(R);
    if Lines.Count > 0 then
      R := OnScreen(0, ClientWidth - Sci(SCI_GETMARGINRIGHT), Lines.Count * Pane.LineHeight + 1);
    Pane.Place(R);
    Pane.Invalidate;
  finally
    Lines.Free;
  end;
end;

// The caret went to a line the sticky ones lie over: scrolled out from under them (not while the mouse selects)
procedure TLfsUIScriptEdit.ShowCaretUnderSticky;
var
  Rows, Y: Integer;
begin
  if (FSticky = nil) or not FSticky.Visible or (GetCapture = Handle) then exit;
  Rows := TLfsUIStickyLines(FSticky).FLines.Count;
  Y := Sci(SCI_POINTYFROMPOSITION, 0, Sci(SCI_GETCURRENTPOS));
  if (Y >= 0) and (Y < Rows * TLfsUIStickyLines(FSticky).LineHeight) then
    Sci(SCI_SETFIRSTVISIBLELINE, Sci(SCI_VISIBLEFROMDOCLINE, CaretLine - 1) - Rows);
end;

procedure TLfsUIScriptEdit.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FScrollMarks then FScrollMarks := nil;
  if AComponent = FSticky then FSticky := nil;
  if AComponent = FMap then FMap := nil;
end;

procedure TLfsUIScriptEdit.WMWindowPosChanged(var Message: TWMWindowPosChanged);
begin
  inherited;
  ScrollMarksChanged;
  UpdatePanes;
end;

{ Notifications and keys }

procedure TLfsUIScriptEdit.Change;
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TLfsUIScriptEdit.CNCommand(var Message: TWMCommand);
begin
  if Message.NotifyCode <> SCEN_CHANGE then exit;
  // The link's word may be another now
  HideLink;
  ScrollMarksChanged;
  if not FQuiet then Change;
end;

procedure TLfsUIScriptEdit.CNNotify(var Message: TWMNotify);
var
  N: PSCNotification;
  Selected, Scrolled: boolean;
begin
  N := PSCNotification(Message.NMHdr);
  case N.code of
    // The folds' clicks are Scintilla's (SC_AUTOMATICFOLD_CLICK)
    SCN_MARGINCLICK:
      if N.margin <> MarginFolds then ToggleBreakpoint(Sci(SCI_LINEFROMPOSITION, N.position) + 1);
    SCN_UPDATEUI:
      begin
        Selected := N.updated and SC_UPDATE_SELECTION <> 0;
        Scrolled := N.updated and (SC_UPDATE_V_SCROLL or SC_UPDATE_H_SCROLL) <> 0;
        MatchBraces;
        if Selected then FindPlaces;
        UpdateScrollMarks;
        UpdatePanes;
        if Selected then ShowCaretUnderSticky;
        // The list closes without a word when nothing in it starts as what is typed
        if not ListShown then HideTip(FListTip);
        // Scrolled: the tip would not be under its call any more
        if CallTipShown then
          if Scrolled then HideCallTip else UpdateCallTip;
        if Scrolled then HideValueTip;
        if Selected and Assigned(FOnCaretChange) then FOnCaretChange(Self);
      end;
    SCN_CHARADDED: CharAdded(N.ch);
    // The mouse rests on the text (a value's tip), and moves again or a key is pressed (the tip goes)
    SCN_DWELLSTART: ShowValueTip(N.position, N.y);
    SCN_DWELLEND: HideValueTip;
    SCN_ZOOM: TextResized;
    SCN_AUTOCSELECTIONCHANGE:
      begin
        FListWord := LfsFromUtf8(N.text, StrLen(N.text));
        PostMessage(Handle, WM_LISTTIP, 0, 0);
      end;
    SCN_AUTOCSELECTION, SCN_AUTOCCANCELLED, SCN_AUTOCCOMPLETED: HideTip(FListTip);
  end;
end;

// The brace at the caret (or before it) and its match lit, and the line down between those of a block; a brace without
// one marked
procedure TLfsUIScriptEdit.MatchBraces;
var
  Pos, Match: TSciInt;

  function IsBrace(P: TSciInt): boolean;
  begin
    Result := (P >= 0) and (CharAt(P) in Brackets);
  end;

  function LineIndent(P: TSciInt): TSciInt;
  begin
    Result := Sci(SCI_GETLINEINDENTATION, Sci(SCI_LINEFROMPOSITION, P));
  end;

begin
  Sci(SCI_SETHIGHLIGHTGUIDE, 0);
  Pos := Sci(SCI_GETCURRENTPOS);
  if not IsBrace(Pos) then Dec(Pos);
  if not IsBrace(Pos) then
    begin
      Sci(SCI_BRACEHIGHLIGHT, -1, -1);
      exit;
    end;
  Match := Sci(SCI_BRACEMATCH, Pos, 0);
  if Match < 0 then
    begin
      Sci(SCI_BRACEBADLIGHT, Pos);
      exit;
    end;
  Sci(SCI_BRACEHIGHLIGHT, Pos, Match);
  Sci(SCI_SETHIGHLIGHTGUIDE, Min(LineIndent(Pos), LineIndent(Match)));
end;

// A new line starts as indented as the one before, a level deeper when that ends with an opening bracket, whose partner
// behind the caret goes to a line of its own; at every caret
procedure TLfsUIScriptEdit.IndentNewLine;
var
  Line, Pos, Last: TSciInt;
  i, Count, Indent: Integer;
  Opened: boolean;
begin
  Count := Sci(SCI_GETSELECTIONS);
  for i := 0 to Count - 1 do
    begin
      Line := Sci(SCI_LINEFROMPOSITION, Sci(SCI_GETSELECTIONNCARET, i));
      if Line < 1 then continue;
      Indent := Sci(SCI_GETLINEINDENTATION, Line - 1);
      Last := Sci(SCI_GETLINEENDPOSITION, Line - 1) - 1;
      while (Last >= 0) and (CharAt(Last) in [' ', #9]) do Dec(Last);
      Sci(SCI_COLOURISE, LineStartOf(Max(0, Last)), Last + 1);
      Opened := (Last >= 0) and (CharAt(Last) in Brackets - Closers) and
        not (StyleAt(Last) in NotCode);
      Sci(SCI_SETLINEINDENTATION, Line, Indent + Ord(Opened) * FTabWidth);
      Pos := Sci(SCI_GETLINEINDENTPOSITION, Line);
      if Opened and (Count = 1) and (CharAt(Pos) = PartnerOf(Ord(CharAt(Last)))) then
        begin
          SciText(SCI_INSERTTEXT, Pos, #13#10);
          Sci(SCI_SETLINEINDENTATION, Line + 1, Indent);
          // An empty line has no indent but the one given to it
          Sci(SCI_SETLINEINDENTATION, Line, Indent + FTabWidth);
          Pos := Sci(SCI_GETLINEINDENTPOSITION, Line);
        end;
      Sci(SCI_SETSELECTIONNANCHOR, i, Pos);
      Sci(SCI_SETSELECTIONNCARET, i, Pos);
    end;
  Sci(SCI_SCROLLCARET);
end;

// The editing keys are the editor's: not a form's or the application's shortcuts
procedure TLfsUIScriptEdit.CNKeyDown(var Message: TWMKeyDown);
var
  Shift: TShiftState;
begin
  Shift := KeyDataToShiftState(Message.KeyData);
  // Ctrl+Space: the completion list (no space typed)
  if HasScintilla and (Message.CharCode = VK_SPACE) and (Shift * [ssCtrl, ssAlt, ssShift] = [ssCtrl]) then
    begin
      ShowCompletion;
      Message.Result := 1;
      exit;
    end;
  // The completion list's keys (Esc not the form's Cancel, Enter not its default), then Esc the
  // call tip's
  if HasScintilla and (Message.CharCode in [VK_ESCAPE, VK_RETURN, VK_TAB]) and ListShown then
    begin
      Message.Result := 0;
      exit;
    end;
  if (Message.CharCode = VK_ESCAPE) and CallTipShown then
    begin
      HideCallTip;
      Message.Result := 1;
      exit;
    end;
  if HasScintilla and (
    ((Shift * [ssCtrl, ssAlt] = [ssCtrl]) and
      (Message.CharCode in [Ord('Z'), Ord('Y'), Ord('X'), Ord('C'), Ord('V'), Ord('A'), Ord('D'),
        Ord('L'), Ord('T'), Ord('U'), VK_INSERT, VK_DELETE, VK_BACK, VK_HOME, VK_END, VK_LEFT,
        VK_RIGHT, VK_UP, VK_DOWN])) or
    ((Shift * [ssCtrl, ssAlt] = []) and (Message.CharCode in [VK_DELETE, VK_INSERT, VK_BACK]))) then
    Message.Result := 0
  else
    inherited;
end;

// Scintilla paints all of its window: no background filled first (TWinControl's, in the brush's colour, showed
// between the fill and Scintilla's painting: the editor flickered while it was resized)
procedure TLfsUIScriptEdit.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  if HasScintilla then Message.Result := 1 else inherited;
end;

// Scintilla leaves its scroll bars as they are while its window is hidden: once it is shown their ranges are worked out
// again (as after a new size) and their thumbs set, or a text set meanwhile has the bars of the one before
procedure TLfsUIScriptEdit.CMShowingChanged(var Message: TMessage);
begin
  inherited;
  ScrollMarksChanged;
  UpdatePanes;
  if not Showing or not HasScintilla then exit;
  Sci(WM_SIZE);
  SetScrollPos(Handle, SB_VERT, Sci(SCI_GETFIRSTVISIBLELINE), true);
  SetScrollPos(Handle, SB_HORZ, Sci(SCI_GETXOFFSET), true);
end;

procedure TLfsUIScriptEdit.WMNCPaint(var Message: TWMNCPaint);
begin
  inherited;
  if FBorderStyle = bsSingle then LfsPaintFrame(Self);
end;

procedure TLfsUIScriptEdit.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTARROWS or DLGC_WANTCHARS or DLGC_WANTTAB;
end;

end.
