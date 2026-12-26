{$R-}
// Hashes and checksums rely on integer arithmetic wrapping around, as the package compiles them
{$Q-}

{$IF CompilerVersion > 23}
{$DEFINE XE2_UP}
{$IFEND}

{$IF CompilerVersion >= 20}
{$HINTS OFF}
{$WARN UNIT_DEPRECATED OFF}
{$WARN SYMBOL_DEPRECATED OFF}
{$WARN IMPLICIT_STRING_CAST OFF}
{$WARN IMPLICIT_STRING_CAST_LOSS OFF}
{$IFEND}

