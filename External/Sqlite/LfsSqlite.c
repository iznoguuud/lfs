/*
 * LfsSqlite: SQLite databases behind a plain C API that Delphi 7 can call: LfsSqlite.dll, for
 * programs (TLfsDatabase, LfsSqlite.pas) and the scripts they run.
 *
 * - lfs_db_open opens a database file (UTF-8 name), made when it does not exist; it returns a
 *   handle even when it fails, with lfs_db_error giving why (then lfs_db_close it).
 * - lfs_db_run runs SQL text, every statement in it one after the other; the values (LfsCValue,
 *   LfsCInterop.h) are bound to their parameters (?) in order across the statements, and there must be
 *   as many as the parameters. It returns 1, or 0 with lfs_db_error giving the message (the
 *   statements before the failing one are done). Asked for rows, the rows of its statements are
 *   kept as JSON (lfs_db_rows): an array of objects, a column's name and value for each;
 *   lfs_db_changes gives the rows the run inserted, updated or deleted. lfs_db_each runs it the
 *   same way and gives each row to the host's callback instead, as values.
 * - JSON values: NULL is null, integers and reals are numbers (an integer beyond 2^53 loses
 *   digits), text is a string, a blob a string of its bytes in hex. The callback's: NULL undefined,
 *   integers LFSC_INTEGER (exact), reals numbers, text strings, blobs LFSC_BLOB. Undefined binds
 *   NULL, a boolean 0 / 1, a whole number or LFSC_INTEGER an integer, a string or JSON text, LFSC_BLOB
 *   a blob.
 * - The defensive mode is on and the schema is not trusted (no functions with side effects run
 *   from views or triggers); extensions do not load (SQLITE_OMIT_LOAD_EXTENSION). A restricted
 *   database (lfs_db_restrict, a script's) reaches no other file: ATTACH (and VACUUM INTO, which
 *   attaches its file) takes only a temporary database ('' or ':memory:').
 * - Speed: the database runs in WAL mode with synchronous NORMAL (a commit is no disk flush, about
 *   0.02 ms instead of 8: the host waits on the main thread; a power cut may lose the last
 *   commits, never the file's consistency; readers and the writer do not block each other). A
 *   text of one statement keeps it prepared (DB_CACHE of them, the least used replaced), so a
 *   query run again is not parsed and planned again; a cached statement is reset after each run
 *   (no read transaction left open).
 * - The time SQL has (datetime('now'), CURRENT_TIMESTAMP) is the host's (lfs_db_clock).
 */

#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <math.h>
#include "sqlite3.h"
#include "LfsCInterop.h"

#define DB_CACHE 32

/* A prepared statement kept for its text */
typedef struct DbCached {
    char *sql;          /* the text it was prepared from, NULL for an empty slot */
    int length;
    sqlite3_stmt *st;
    unsigned long long used; /* the run it was last used in */
} DbCached;

typedef struct LfsDb {
    sqlite3 *db;
    char *error;
    char *rows;    /* the last run's rows as JSON */
    size_t rows_length;
    size_t rows_capacity;
    int32_t changes;
    int restricted; /* ATTACH of temporary databases only */
    DbCached cache[DB_CACHE];
    unsigned long long runs;
} LfsDb;

/* A row for the host: Count columns, their Names and Values (valid during the call); Columns: the
 * first row of a statement (its columns may differ from the last one's). 0 stops the run. */
typedef int32_t (*LfsDbRowFunc)(void *user, int32_t count, const char *const *names, const LfsCValue *values,
                                int32_t columns);

/* Where a run's rows go: St's current row, Columns as above; 0 stops the run (out of memory, or the
 * host's callback) */
typedef int (*DbRowSink)(LfsDb *d, sqlite3_stmt *st, int columns, void *user);

/* The statement prepared for exactly this text, NULL for none */
static sqlite3_stmt *cache_find(LfsDb *d, const char *sql, int length)
{
    int i;
    for (i = 0; i < DB_CACHE; i++) {
        DbCached *c = &d->cache[i];
        if (c->sql && c->length == length && memcmp(c->sql, sql, (size_t)length) == 0) {
            c->used = d->runs;
            return c->st;
        }
    }
    return NULL;
}

/* St kept for the text, in an empty slot or the least used one's (that one finalized); 1 when kept */
static int cache_add(LfsDb *d, const char *sql, int length, sqlite3_stmt *st)
{
    int i, slot = 0;
    char *copy = malloc((size_t)length);
    if (!copy) return 0;
    for (i = 0; i < DB_CACHE; i++) {
        if (!d->cache[i].sql) { slot = i; break; }
        if (d->cache[i].used < d->cache[slot].used) slot = i;
    }
    if (d->cache[slot].sql) {
        sqlite3_finalize(d->cache[slot].st);
        free(d->cache[slot].sql);
    }
    memcpy(copy, sql, (size_t)length);
    d->cache[slot].sql = copy;
    d->cache[slot].length = length;
    d->cache[slot].st = st;
    d->cache[slot].used = d->runs;
    return 1;
}

static void cache_clear(LfsDb *d)
{
    int i;
    for (i = 0; i < DB_CACHE; i++)
        if (d->cache[i].sql) {
            sqlite3_finalize(d->cache[i].st);
            free(d->cache[i].sql);
            d->cache[i].sql = NULL;
        }
}

/* A statement run: a cached one reset for the next run, another finalized */
static void db_done(sqlite3_stmt *st, int cached)
{
    if (cached) {
        sqlite3_reset(st);
        sqlite3_clear_bindings(st);
    } else {
        sqlite3_finalize(st);
    }
}

static void db_set_error(LfsDb *d, const char *text)
{
    free(d->error);
    d->error = _strdup(text ? text : "");
}

/* Restricted, only a temporary database attaches: no file is opened, written or made by the SQL. A
 * name that is no literal (a parameter, an expression) comes as NULL, its file unknown: refused. */
static int db_authorize(void *user, int action, const char *a, const char *b, const char *c, const char *d)
{
    (void)b; (void)c; (void)d;
    if (((LfsDb *)user)->restricted && action == SQLITE_ATTACH && !(a && (!a[0] || strcmp(a, ":memory:") == 0)))
        return SQLITE_DENY;
    return SQLITE_OK;
}

/* The rows' JSON, grown as it is written */
static int rows_add(LfsDb *d, const char *text, size_t length)
{
    size_t need = d->rows_length + length + 1;
    char *p;
    if (need > d->rows_capacity) {
        size_t capacity = d->rows_capacity ? d->rows_capacity : 256;
        while (capacity < need) capacity *= 2;
        p = realloc(d->rows, capacity);
        if (!p) return 0;
        d->rows = p;
        d->rows_capacity = capacity;
    }
    memcpy(d->rows + d->rows_length, text, length);
    d->rows_length += length;
    d->rows[d->rows_length] = 0;
    return 1;
}

static int rows_put(LfsDb *d, const char *text)
{
    return rows_add(d, text, strlen(text));
}

/* A JSON string of UTF-8 text: quotes, backslashes and control characters escaped */
static int rows_string(LfsDb *d, const unsigned char *text, int length)
{
    char esc[8];
    int i, start = 0;
    if (!rows_put(d, "\"")) return 0;
    for (i = 0; i < length; i++) {
        unsigned char ch = text[i];
        if (ch == '"' || ch == '\\' || ch < 0x20) {
            if (!rows_add(d, (const char *)text + start, (size_t)(i - start))) return 0;
            if (ch == '"') strcpy(esc, "\\\"");
            else if (ch == '\\') strcpy(esc, "\\\\");
            else if (ch == '\n') strcpy(esc, "\\n");
            else if (ch == '\r') strcpy(esc, "\\r");
            else if (ch == '\t') strcpy(esc, "\\t");
            else snprintf(esc, sizeof esc, "\\u%04x", ch);
            if (!rows_put(d, esc)) return 0;
            start = i + 1;
        }
    }
    if (!rows_add(d, (const char *)text + start, (size_t)(length - start))) return 0;
    return rows_put(d, "\"");
}

/* A column's value of the current row (text and blobs valid until the row changes) and its name */
static const char *db_column(sqlite3_stmt *st, int col, LfsCValue *v)
{
    const char *name = sqlite3_column_name(st, col);
    memset(v, 0, sizeof *v);
    switch (sqlite3_column_type(st, col)) {
    case SQLITE_INTEGER:
        v->kind = LFSC_INTEGER;
        v->integer = sqlite3_column_int64(st, col);
        break;
    case SQLITE_FLOAT:
        v->kind = LFSC_NUMBER;
        v->number = sqlite3_column_double(st, col);
        break;
    case SQLITE_TEXT:
        v->kind = LFSC_STRING;
        v->text = (const char *)sqlite3_column_text(st, col);
        v->length = sqlite3_column_bytes(st, col);
        break;
    case SQLITE_BLOB:
        v->kind = LFSC_BLOB;
        v->text = sqlite3_column_blob(st, col);
        v->length = sqlite3_column_bytes(st, col);
        break;
    default:
        v->kind = LFSC_UNDEFINED;
    }
    return name ? name : "";
}

/* A column's value as JSON */
static int rows_value(LfsDb *d, const LfsCValue *v)
{
    char num[40];
    int i;
    switch (v->kind) {
    case LFSC_INTEGER:
        snprintf(num, sizeof num, "%lld", (long long)v->integer);
        return rows_put(d, num);
    case LFSC_NUMBER:
        if (!isfinite(v->number)) return rows_put(d, "null");
        snprintf(num, sizeof num, "%.17g", v->number);
        return rows_put(d, num);
    case LFSC_STRING:
        return rows_string(d, (const unsigned char *)v->text, v->length);
    case LFSC_BLOB:
        if (!rows_put(d, "\"")) return 0;
        for (i = 0; i < v->length; i++) {
            snprintf(num, sizeof num, "%02x", (unsigned char)v->text[i]);
            if (!rows_add(d, num, 2)) return 0;
        }
        return rows_put(d, "\"");
    default:
        return rows_put(d, "null");
    }
}

/* The current row as a JSON object, after the rows before it (User: an int, 1 until the first row) */
static int rows_row(LfsDb *d, sqlite3_stmt *st, int columns, void *user)
{
    int col, count = sqlite3_column_count(st), *first = user;
    const char *name;
    LfsCValue v;
    (void)columns;
    if (!rows_put(d, *first ? "{" : ",{")) return 0;
    *first = 0;
    for (col = 0; col < count; col++) {
        name = db_column(st, col, &v);
        if (col > 0 && !rows_put(d, ",")) return 0;
        if (!rows_string(d, (const unsigned char *)name, (int)strlen(name))) return 0;
        if (!rows_put(d, ":") || !rows_value(d, &v)) return 0;
    }
    return rows_put(d, "}");
}

/* The host's callback and the arrays given to it, grown to the widest row */
typedef struct DbEach {
    LfsDbRowFunc f;
    void *user;
    const char **names;
    LfsCValue *values;
    int capacity;
} DbEach;

/* The current row to the host's callback */
static int each_row(LfsDb *d, sqlite3_stmt *st, int columns, void *user)
{
    DbEach *e = user;
    int col, count = sqlite3_column_count(st);
    (void)d;
    if (count > e->capacity) {
        const char **names = realloc(e->names, (size_t)count * sizeof *names);
        LfsCValue *values;
        if (!names) return 0;
        e->names = names;
        values = realloc(e->values, (size_t)count * sizeof *values);
        if (!values) return 0;
        e->values = values;
        e->capacity = count;
    }
    for (col = 0; col < count; col++)
        e->names[col] = db_column(st, col, &e->values[col]);
    return e->f(e->user, count, e->names, e->values, columns) != 0;
}

static int db_bind(sqlite3_stmt *st, int index, const LfsCValue *v)
{
    double x = v->number;
    switch (v->kind) {
    case LFSC_BOOLEAN:
        return sqlite3_bind_int(st, index, x != 0);
    case LFSC_NUMBER:
        if (x == floor(x) && x >= -9223372036854775808.0 && x < 9223372036854775808.0)
            return sqlite3_bind_int64(st, index, (sqlite3_int64)x);
        return sqlite3_bind_double(st, index, x);
    case LFSC_INTEGER:
        return sqlite3_bind_int64(st, index, v->integer);
    case LFSC_STRING:
    case LFSC_JSON:
        return sqlite3_bind_text(st, index, v->text ? v->text : "", v->text ? v->length : 0, SQLITE_TRANSIENT);
    case LFSC_BLOB:
        /* A blob of no bytes is one all the same, not NULL */
        if (!v->text || v->length == 0) return sqlite3_bind_zeroblob(st, index, 0);
        return sqlite3_bind_blob(st, index, v->text, v->length, SQLITE_TRANSIENT);
    default:
        return sqlite3_bind_null(st, index);
    }
}

/* Nothing but blanks and semicolons from Text to End: no statement follows */
static int db_blank(const char *text, const char *end)
{
    for (; text < end; text++)
        if (!strchr(" \t\r\n;", *text)) return 0;
    return 1;
}

/* The time of SQL's 'now': the host's, ms since 1970 (UTC), in the place of Windows'. It is asked for through the default
 * VFS, so a copy of that with a clock of its own becomes the default one, for the databases opened from then on */
typedef double (*LfsDbClock)(void);

static LfsDbClock db_clock;

static int db_time(sqlite3_vfs *vfs, sqlite3_int64 *now)
{
    (void)vfs;
    /* ms of the Julian day, whose number is 2440587.5 at the start of 1970 */
    *now = (sqlite3_int64)db_clock() + 210866760000000LL;
    return SQLITE_OK;
}

LFS_API void lfs_db_clock(LfsDbClock clock)
{
    static sqlite3_vfs vfs;
    db_clock = clock;
    if (vfs.zName) return;
    if (sqlite3_initialize() != SQLITE_OK) return;
    vfs = *sqlite3_vfs_find(NULL);
    vfs.zName = "lfs";
    vfs.pNext = NULL;
    vfs.xCurrentTimeInt64 = db_time;
    sqlite3_vfs_register(&vfs, 1);
}

LFS_API LfsDb *lfs_db_open(const char *filename)
{
    LfsDb *d = calloc(1, sizeof *d);
    if (!d) return NULL;
    if (sqlite3_open_v2(filename, &d->db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, NULL) != SQLITE_OK) {
        db_set_error(d, d->db ? sqlite3_errmsg(d->db) : "out of memory");
        sqlite3_close(d->db);
        d->db = NULL;
        return d;
    }
    sqlite3_db_config(d->db, SQLITE_DBCONFIG_DEFENSIVE, 1, NULL);
    sqlite3_db_config(d->db, SQLITE_DBCONFIG_TRUSTED_SCHEMA, 0, NULL);
    sqlite3_set_authorizer(d->db, db_authorize, d);
    /* Another program writing the file: waited for a while, not failed at once */
    sqlite3_busy_timeout(d->db, 2000);
    /* Commits without a disk flush each (see above); a file that cannot have WAL keeps its journal */
    sqlite3_exec(d->db, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;", NULL, NULL, NULL);
    db_set_error(d, "");
    return d;
}

LFS_API void lfs_db_close(LfsDb *d)
{
    if (!d) return;
    cache_clear(d);
    sqlite3_close_v2(d->db);
    free(d->error);
    free(d->rows);
    free(d);
}

LFS_API const char *lfs_db_error(LfsDb *d)
{
    return d && d->error ? d->error : "";
}

/* Restricted: ATTACH (and VACUUM INTO) of temporary databases only */
LFS_API void lfs_db_restrict(LfsDb *d, int32_t restricted)
{
    if (d) d->restricted = restricted != 0;
}

/* A run failed with Text (St, when given, done with first): 0 */
static int db_fail(LfsDb *d, sqlite3_stmt *st, int cached, const char *text)
{
    db_set_error(d, text);
    if (st) db_done(st, cached);
    return 0;
}

/* Values given that are not as many as the parameters: the error */
static int db_count_fail(LfsDb *d, sqlite3_stmt *st, int cached, int32_t argc, int used)
{
    char msg[96];
    snprintf(msg, sizeof msg, "%d values given for %d parameters", argc, used);
    return db_fail(d, st, cached, msg);
}

/* SQL's statements run with the values, each row to Sink (none: no rows); 1, or 0 with the error */
static int db_run(LfsDb *d, const char *sql, int32_t length, int32_t argc, const LfsCValue *argv,
                  DbRowSink sink, void *user)
{
    const char *tail = sql, *end = sql + length;
    sqlite3_stmt *st;
    sqlite3_int64 before;
    int used = 0, count, i, rc, columns, cached, statements = 0;
    char msg[96];
    d->changes = 0;
    if (!d->db) return 0;
    d->runs++;
    before = sqlite3_total_changes64(d->db);
    while (tail < end) {
        /* A text of one statement prepared before: as it is */
        st = tail == sql ? cache_find(d, sql, length) : NULL;
        cached = st != NULL;
        if (cached) {
            tail = end;
        } else {
            rc = sqlite3_prepare_v2(d->db, tail, (int)(end - tail), &st, &tail);
            if (rc != SQLITE_OK) return db_fail(d, NULL, 0, sqlite3_errmsg(d->db));
            if (!st) continue; /* blanks or a comment */
            /* The text's only statement: kept for the next run of the same text */
            if (statements == 0 && db_blank(tail, end)) cached = cache_add(d, sql, length, st);
        }
        statements++;
        count = sqlite3_bind_parameter_count(st);
        if (used + count > argc) {
            snprintf(msg, sizeof msg, "the SQL has more parameters than the %d values given", argc);
            return db_fail(d, st, cached, msg);
        }
        for (i = 1; i <= count; i++)
            if (db_bind(st, i, &argv[used + i - 1]) != SQLITE_OK) return db_fail(d, st, cached, sqlite3_errmsg(d->db));
        used += count;
        /* The last statement, and values left over: not run */
        if (used < argc && db_blank(tail, end)) return db_count_fail(d, st, cached, argc, used);
        columns = 1;
        while ((rc = sqlite3_step(st)) == SQLITE_ROW)
            if (sink) {
                if (!sink(d, st, columns, user))
                    return db_fail(d, st, cached, "the rows were not taken (out of memory, or stopped by the program)");
                columns = 0;
            }
        if (rc != SQLITE_DONE) return db_fail(d, st, cached, sqlite3_errmsg(d->db));
        db_done(st, cached);
    }
    d->changes = (int32_t)(sqlite3_total_changes64(d->db) - before);
    if (used < argc) return db_count_fail(d, NULL, 0, argc, used);
    db_set_error(d, "");
    return 1;
}

LFS_API int lfs_db_run(LfsDb *d, const char *sql, int32_t length, int32_t argc, const LfsCValue *argv,
                       int32_t rows)
{
    int first = 1;
    d->rows_length = 0;
    if (d->rows) d->rows[0] = 0;
    if (!rows) return db_run(d, sql, length, argc, argv, NULL, NULL);
    if (!rows_put(d, "[")) goto memory;
    if (!db_run(d, sql, length, argc, argv, rows_row, &first)) return 0;
    if (!rows_put(d, "]")) goto memory;
    return 1;
memory:
    db_set_error(d, "out of memory");
    return 0;
}

LFS_API int lfs_db_each(LfsDb *d, const char *sql, int32_t length, int32_t argc, const LfsCValue *argv,
                        LfsDbRowFunc f, void *user)
{
    DbEach e;
    int ok;
    memset(&e, 0, sizeof e);
    e.f = f;
    e.user = user;
    ok = db_run(d, sql, length, argc, argv, f ? each_row : NULL, &e);
    free(e.names);
    free(e.values);
    return ok;
}

/* The JSON of the last run's rows, until the next run; Length its bytes */
LFS_API const char *lfs_db_rows(LfsDb *d, int32_t *length)
{
    *length = (int32_t)d->rows_length;
    return d->rows ? d->rows : "";
}

LFS_API int32_t lfs_db_changes(LfsDb *d)
{
    return d->changes;
}

/* The rowid of the last row inserted (0 for none) */
LFS_API int64_t lfs_db_last_id(LfsDb *d)
{
    return d->db ? sqlite3_last_insert_rowid(d->db) : 0;
}

/* 1 while a transaction is open (BEGIN without its COMMIT or ROLLBACK yet) */
LFS_API int32_t lfs_db_in_transaction(LfsDb *d)
{
    return d->db && !sqlite3_get_autocommit(d->db);
}
