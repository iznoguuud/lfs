{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsCInterop;

{$INCLUDE .\LfsDefines.inc}
// GetMXCSR / SetMXCSR (Win64) are the floating point setting of that platform
{$WARN SYMBOL_PLATFORM OFF}

// What the units calling LfsGame's C DLLs share (LfsJs: LfsJs.dll, LfsSqlite: LfsSqlite.dll):
// loading a DLL beside the program and its functions, the floating point setting C code expects
// (every exception masked: 1 / 0 is Infinity), and the values passed (LfsCValue of LfsCInterop.h).

interface

uses
  Windows, SysUtils, Variants, LfsTypes;

const
  // The kinds of TLfsCValue; LfsCJson: an object or an array as its JSON text; LfsCInteger (an Int64,
  // exact) and LfsCBlob (bytes) are the database's only
  LfsCUndefined = 0;
  LfsCBoolean = 1;
  LfsCNumber = 2;
  LfsCString = 3;
  LfsCJson = 4;
  LfsCInteger = 5;
  LfsCBlob = 6;

{$A8}
type
  // LfsCValue of LfsCInterop.h: the same layout on Win32 and Win64 (the Double aligned to 8).
  // Number holds a number, a boolean as 0 / 1, or for LfsCInteger the Int64 in its bytes
  // (LfsCInt64); Text UTF-8 or a blob's bytes, Length bytes.
  TLfsCValue = record
    Kind: Integer;
    Length: Integer;
    Number: Double;
    Text: PAnsiChar;
  end;
  PLfsCValue = ^TLfsCValue;

  // How values convert (a WideString always exactly): lcLfsText, strings are LFS text (as scripts have
  // them; else the program's strings, LfsToUtf8); lcWholeNumbers, a whole LfsCNumber comes as an Integer (JavaScript's
  // numbers); lcExact, an Int64 goes as LfsCInteger and a byte array as LfsCBlob (the database's)
  TLfsCConvert = (lcLfsText, lcWholeNumbers, lcExact);
  TLfsCConverts = set of TLfsCConvert;

// The DLL Name beside the program in Lib, loaded once (Lib 0: not yet) and kept for the life of the
// process, its functions Names put in Procs (the addresses of procedure variables, @@f, in the
// same order). Use tells what needs it, in the error (E) when it does not load; a function it lacks
// is an error too, and Lib stays 0.
procedure LfsDllBind(var Lib: HMODULE; const Name, Use: string; E: ExceptClass; const Names: array of string;
  const Procs: array of Pointer);
// UTF-8 text from a DLL as a string ('' for nil)
function LfsDllText(P: PAnsiChar): string;

// The floating point setting: the x87 control word on Win32, MXCSR on Win64
function LfsFloatState: Cardinal;
procedure LfsSetFloatState(Value: Cardinal);
// Value with every floating point exception masked
function LfsMaskedFloatState(Value: Cardinal): Cardinal;
// Every floating point exception masked while C code runs; the setting before, to give back
function LfsMaskFloats: Cardinal;

// The Int64 of an LfsCInteger value
function LfsCInt64(const L: TLfsCValue): Int64;
// L a value of Kind with Text (UTF-8 or bytes), which the caller keeps while the DLL reads it
procedure LfsCSetText(var L: TLfsCValue; Kind: Integer; const Text: TLfsUtf8);
// V as a value; a string's UTF-8 (a blob's bytes) kept in Text while the DLL reads it
procedure LfsToCValue(const V: Variant; var L: TLfsCValue; var Text: TLfsUtf8; Convert: TLfsCConverts);
// A value as a Variant: Null for undefined, a byte array for a blob
function LfsFromCValue(const L: TLfsCValue; Convert: TLfsCConverts): Variant;

implementation

procedure LfsDllBind(var Lib: HMODULE; const Name, Use: string; E: ExceptClass; const Names: array of string;
  const Procs: array of Pointer);
var
  Loaded: HMODULE;
  P: Pointer;
  i: Integer;
begin
  if Lib <> 0 then exit;
  Loaded := LoadLibrary(PChar(Name));
  if Loaded = 0 then
    raise E.CreateFmt('%s could not be loaded (%s): %s', [Name, SysErrorMessage(GetLastError), Use]);
  for i := 0 to High(Names) do
    begin
      P := GetProcAddress(Loaded, PChar(Names[i]));
      if P = nil then raise E.CreateFmt('%s has no %s: it is not the one this program needs', [Name, Names[i]]);
      PPointer(Procs[i])^ := P;
    end;
  Lib := Loaded;
end;

function LfsDllText(P: PAnsiChar): string;
begin
  if P = nil then Result := '' else Result := LfsFromUtf8(P, StrLen(P));
end;

function LfsFloatState: Cardinal;
begin
  {$IFDEF CPUX64}
  Result := GetMXCSR;
  {$ELSE}
  Result := Get8087CW;
  {$ENDIF}
end;

procedure LfsSetFloatState(Value: Cardinal);
begin
  {$IFDEF CPUX64}
  SetMXCSR(Value);
  {$ELSE}
  Set8087CW(Word(Value));
  {$ENDIF}
end;

function LfsMaskedFloatState(Value: Cardinal): Cardinal;
begin
  {$IFDEF CPUX64}
  Result := Value or $1F80;
  {$ELSE}
  Result := Value or $3F;
  {$ENDIF}
end;

function LfsMaskFloats: Cardinal;
begin
  Result := LfsFloatState;
  LfsSetFloatState(LfsMaskedFloatState(Result));
end;

function LfsCInt64(const L: TLfsCValue): Int64;
begin
  Move(L.Number, Result, SizeOf(Result));
end;

procedure LfsCSetText(var L: TLfsCValue; Kind: Integer; const Text: TLfsUtf8);
begin
  L.Kind := Kind;
  L.Text := PAnsiChar(Text);
  L.Length := Length(Text);
end;

// A Variant of bytes (VarArrayOf varByte, one dimension)
function IsByteArray(const V: Variant): boolean;
begin
  Result := (VarType(V) = varArray or varByte) and (VarArrayDimCount(V) = 1);
end;

procedure LfsToCValue(const V: Variant; var L: TLfsCValue; var Text: TLfsUtf8; Convert: TLfsCConverts);
var
  I: Int64;
  Count: Integer;
  P: Pointer;
begin
  FillChar(L, SizeOf(L), 0);
  if (lcExact in Convert) and IsByteArray(V) then
    begin
      Count := VarArrayHighBound(V, 1) - VarArrayLowBound(V, 1) + 1;
      SetLength(Text, Count);
      if Count > 0 then
        begin
          P := VarArrayLock(V);
          try
            Move(P^, Text[1], Count);
          finally
            VarArrayUnlock(V);
          end;
        end;
      LfsCSetText(L, LfsCBlob, Text);
      exit;
    end;
  case VarType(V) and varTypeMask of
    varEmpty, varNull:
      L.Kind := LfsCUndefined;
    varBoolean:
      begin
        L.Kind := LfsCBoolean;
        L.Number := Ord(Boolean(V));
      end;
    varInt64:
      if lcExact in Convert then
        begin
          L.Kind := LfsCInteger;
          I := V;
          Move(I, L.Number, SizeOf(I));
        end
      else
        begin
          L.Kind := LfsCNumber;
          L.Number := V;
        end;
    varSmallint, varInteger, varSingle, varDouble, varCurrency, varShortInt, varByte, varWord,
    varLongWord:
      begin
        L.Kind := LfsCNumber;
        L.Number := V;
      end;
  else
    if VarType(V) = varOleStr then
      Text := LfsWideToUtf8(WideString(V))
    else if lcLfsText in Convert then
      Text := LfsTextToUtf8(VarToStr(V))
    else
      Text := LfsToUtf8(VarToStr(V));
    LfsCSetText(L, LfsCString, Text);
  end;
end;

function LfsFromCValue(const L: TLfsCValue; Convert: TLfsCConverts): Variant;
var
  I: Int64;
  P: Pointer;
begin
  case L.Kind of
    LfsCBoolean: Result := L.Number <> 0;
    LfsCNumber:
      if (lcWholeNumbers in Convert) and (Frac(L.Number) = 0) and (L.Number >= -MaxInt - 1.0) and
        (L.Number <= MaxInt) then
        Result := Integer(Trunc(L.Number))
      else
        Result := L.Number;
    LfsCInteger:
      begin
        I := LfsCInt64(L);
        if (I >= -MaxInt - 1) and (I <= MaxInt) then Result := Integer(I) else Result := I;
      end;
    LfsCString, LfsCJson:
      if lcLfsText in Convert then
        Result := LfsTextFromUtf8(L.Text, L.Length)
      else
        Result := LfsFromUtf8(L.Text, L.Length);
    LfsCBlob:
      begin
        Result := VarArrayCreate([0, L.Length - 1], varByte);
        if L.Length > 0 then
          begin
            P := VarArrayLock(Result);
            try
              Move(L.Text^, P^, L.Length);
            finally
              VarArrayUnlock(Result);
            end;
          end;
      end;
  else
    Result := Null;
  end;
end;

end.
