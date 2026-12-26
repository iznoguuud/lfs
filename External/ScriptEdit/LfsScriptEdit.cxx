// The lexer of LfsScriptEdit.dll: Lexilla's CreateLexer for the one lexer TLfsUIScriptEdit uses, cpp
// (JavaScript), in place of Lexilla.cxx, whose catalogue links every lexer. Another lexer needs its
// module here and its object in LfsScriptEdit.mak.

#include <cstring>

#include "ILexer.h"
#include "LexerModule.h"

extern const Lexilla::LexerModule lmCPP;

// The lexer of that name, nullptr for one this DLL has not
extern "C" Scintilla::ILexer5 *__stdcall CreateLexer(const char *name) {
	return std::strcmp(name, "cpp") == 0 ? lmCPP.Create() : nullptr;
}
