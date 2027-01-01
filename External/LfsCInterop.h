/*
 * The values of LfsJs.dll (the JavaScript shim, LfsJs.c) and LfsSqlite.dll (the database,
 * LfsSqlite.c).
 */
#ifndef LFSCINTEROP_H
#define LFSCINTEROP_H

#include <stdint.h>

#define LFS_API __declspec(dllexport)

/* The kinds of a value; LFSC_JSON is an object or an array as its JSON text. LFSC_INTEGER (a 64-bit
 * integer, exact) and LFSC_BLOB (Length bytes at Text) are the database's only. */
enum { LFSC_UNDEFINED = 0, LFSC_BOOLEAN = 1, LFSC_NUMBER = 2, LFSC_STRING = 3, LFSC_JSON = 4, LFSC_INTEGER = 5,
       LFSC_BLOB = 6 };

/* A value between the host and the script or the database. Text is UTF-8 of Length bytes: the
 * script's arguments are valid during the callback, a result until the engine's next call. */
typedef struct LfsCValue {
    int32_t kind;
    int32_t length;
    union {
        double number;   /* a number, or a boolean as 0 / 1 */
        int64_t integer; /* LFSC_INTEGER */
    };
    const char *text;
} LfsCValue;

#endif
