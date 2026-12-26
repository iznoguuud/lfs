# LfsScriptEdit.dll: Scintilla with Lexilla's cpp lexer (LfsScriptEdit.cxx), from the objects of their own
# makefiles, which this one includes for their lists, flags and rules. Run by build.ps1 in the scratch tree
# with HERE, this folder, first in lexilla\src for the lexer's library, then in scintilla\win32:
#   nmake -f LfsScriptEdit.mak LEXER=1 ..\bin\LfsLexer.lib
#   nmake -f LfsScriptEdit.mak HERE=... ..\bin\LfsScriptEdit.dll

!IFDEF LEXER

!INCLUDE lexilla.mak

$(DIR_BIN)\LfsLexer.lib: $(LEXLIB_OBJS) $(DIR_O)\LexCPP.obj
	LIB -nologo -LTCG -OUT:$@ $**

!ELSE

!INCLUDE scintilla.mak

LEXILLA = ..\..\lexilla

$(DIR_O)\LfsScriptEdit.obj: "$(HERE)\LfsScriptEdit.cxx"
	$(CXX) $(CXXFLAGS) -I$(LEXILLA)/include -I$(LEXILLA)/lexlib -c $(NAME)$@ $**

# LfsScriptEditVersion.h: the versions of the sources, written by build.ps1
$(DIR_O)\LfsScriptEdit.res: "$(HERE)\LfsScriptEdit.rc" $(DIR_O)\LfsScriptEditVersion.h
	$(RC) -nologo -i$(DIR_O) -fo$@ "$(HERE)\LfsScriptEdit.rc"

# PDBALTPATH: the DLL names its .pdb without the folder, which is one of the computer it is built on
$(DIR_BIN)\LfsScriptEdit.dll: $(COMPONENT_OBJS) $(SHARED_OBJS) $(DIR_O)\LfsScriptEdit.obj $(DIR_O)\LfsScriptEdit.res $(LEXILLA)\bin\LfsLexer.lib
	$(LD) $(LDFLAGS) -PDBALTPATH:LfsScriptEdit.pdb -EXPORT:CreateLexer -DLL -OUT:$@ $** $(LIBS)

!ENDIF
