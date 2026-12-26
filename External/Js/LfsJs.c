/*
 * LfsJs: a JavaScript engine (quickjs-ng) behind a plain C API that Delphi 7 can call, with a
 * debugger.
 *
 * QuickJS passes and returns its values by value (8 bytes NaN-boxed on 32-bit, a 16-byte struct
 * on 64-bit) and keeps much of its API inline in its header: a Delphi program cannot call it.
 * Here everything is a handle, an int, a double or UTF-8 text; every function is cdecl.
 * Values (LfsCValue, LfsCInterop.h) are undefined, booleans, numbers, strings, and JSON: an array or a
 * plain object of the script goes to the host as its JSON text, and JSON text from the host
 * comes into the script as the value it writes.
 * The host's databases are another DLL's, LfsSqlite.dll (LfsSqlite.c, lfs_db_*), with the same values.
 *
 * - An engine (ljs_create) is one runtime with one context, with a memory limit and a time limit
 *   for each call from the host (an endless loop is stopped with an error, not left running on
 *   the host's thread).
 * - Host functions (ljs_add_function) are globals of the script that all call the host's one
 *   callback, with their id and their arguments as LfsCValue.
 * - ljs_run runs code at global level (the script's main code: its functions and variables stay),
 *   or only compiles it; ljs_has tells whether a global function exists; ljs_call calls
 *   one by name. They return 1, or 0 with ljs_error giving "message (line N)". The promise jobs a
 *   run or a call queues (a then's callbacks, the rest of an async function) run before it returns
 *   (ljs_run_jobs): no event loop would run them later. A promise rejected by then that nothing handles (an error in
 *   an async function) leaves its error in ljs_error too, though they return 1 with the result (ljs_take_rejection).
 * - The debugger (ljs_debug_*): quickjs-ng has none, so External/Js/quickjs-debug.patch gives the
 *   interpreter a hook (before each opcode, at a 'debugger' statement, where an error is thrown)
 *   and this file includes the patched quickjs.c, to read its frames. While a debugger is
 *   attached, a new line of a frame is a place to stop: a breakpoint's line, the end of a step
 *   (into: any new line; over: one in the same frame or a caller; out: one in a caller; none at
 *   a function's head, before its first line), a
 *   'debugger' statement, an error thrown (when asked) or a pause asked for. Then the host's pause
 *   callback runs, the script waiting (the time limit too) for its command; meanwhile the host can
 *   read the frames, a frame's variables, the script's globals, and evaluate an expression in a
 *   frame (its variables readable by name).
 *   Code the host runs as its own (LJS_RUN_HOST: functions it gives the script, written in JavaScript) is gone
 *   past: no line of it is a place to stop, and an error thrown in it is one of the script's line that called it.
 *   ljs_run_file runs such code of a file: an error thrown in it names the file and its line too, "message (file line M)
 *   (line N)".
 */

#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <windows.h>
#include "quickjs.c"
#include "LfsCInterop.h"

/* The name scripts are compiled under: an error's line is found after it in the stack */
#define SCRIPT_NAME "script"
/* ... and the host's own code */
#define HOST_NAME "host"

/* What ljs_run does with the code: */
enum { LJS_RUN = 0, LJS_RUN_HOST = 1, LJS_COMPILE = 2 };

/* Why a pause: */
enum { LJS_PAUSE_BREAKPOINT = 0, LJS_PAUSE_STEP = 1, LJS_PAUSE_DEBUGGER = 2, LJS_PAUSE_ERROR = 3,
       LJS_PAUSE_REQUEST = 4 };
/* What the host says to do after it: */
enum { LJS_CONTINUE = 0, LJS_STEP_INTO = 1, LJS_STEP_OVER = 2, LJS_STEP_OUT = 3, LJS_STOP = 4 };
/* The kinds of variables: */
enum { LJS_VAR_ARGUMENT = 0, LJS_VAR_LOCAL = 1, LJS_VAR_CLOSURE = 2, LJS_VAR_GLOBAL = 3 };

#define LJS_MAX_DEPTH 256      /* frames the debugger follows */
#define LJS_TEXT_MAX 300       /* a value shown is cut there */

/* The host: the function Id called with Argc values; returns 0, or non-zero with an error
 * message in Result (thrown in the script as an Error) */
typedef int (*LjsHostFunc)(void *user, int32_t id, int32_t argc, const LfsCValue *argv,
                           LfsCValue *result);
/* The debugger stopped: Reason (LJS_PAUSE_x) at Line, Text an error's; returns LJS_x, the command */
typedef int (*LjsPauseFunc)(void *user, int32_t reason, int32_t line, const char *text);
/* A variable: its kind (LJS_VAR_x), name and value as text */
typedef void (*LjsVarFunc)(void *user, int32_t kind, const char *name, const char *value);

/* A function's lines: the bytecode position where each line starts */
typedef struct LjsLines {
    JSFunctionBytecode *b;
    const uint8_t *code;
    int count;
    uint32_t *pc;
    int *line;
} LjsLines;

/* A promise rejected with Reason, not handled yet */
typedef struct LjsRejection {
    JSValue promise, reason;
} LjsRejection;

typedef struct LjsEngine {
    JSRuntime *rt;
    JSContext *ctx;
    LjsHostFunc host;
    void *user;
    uint32_t time_limit; /* ms per call from the host, 0 for none */
    ULONGLONG deadline;  /* of the call running, 0 for none */
    int depth;           /* calls from the host running (host functions may call back in) */
    int timed_out;
    char *error;         /* the last error */
    char *result_text;   /* the text of ljs_call's last result */
    LjsRejection *rejections;
    int rejection_count;
    JSAtom script_name;  /* SCRIPT_NAME: the file of the script's functions */
    /* the debugger */
    LjsPauseFunc pause;  /* attached: not NULL */
    int *breakpoints;
    int breakpoint_count;
    int pause_on_errors;
    int pause_requested;
    int mode;            /* LJS_CONTINUE, or the step running */
    int step_depth;      /* the depth of the frame the step started in */
    JSStackFrame *frames[LJS_MAX_DEPTH]; /* the frames followed, by depth, and their last lines */
    int frame_lines[LJS_MAX_DEPTH];
    JSStackFrame *last_sf;
    int last_depth;
    int paused;
    JSStackFrame *pause_sf; /* while paused: the frame stopped in, and its line */
    int pause_line;
    JSStackFrame *last_pause_sf; /* the last place it stopped (a 'debugger' there: no second stop) */
    int last_pause_line;
    LjsLines *lines;
    int lines_count;
    JSAtom *baseline;    /* JavaScript's globals and the host's functions: the script's are the others */
    int baseline_count;
    char *text;          /* a value or a name for the host, until the next */
} LjsEngine;

static void ljs_add_baseline(LjsEngine *e, JSAtom atom);

static void ljs_set_error(LjsEngine *e, const char *text)
{
    free(e->error);
    e->error = _strdup(text ? text : "");
}

static int ljs_interrupt(JSContext *ctx, void *opaque)
{
    LjsEngine *e = opaque;
    (void)ctx;
    if (e->deadline && GetTickCount64() > e->deadline) {
        e->timed_out = 1;
        return 1;
    }
    return 0;
}

/* The ':' of the number that ends at End, NULL when there is none after Start */
static const char *ljs_number_at_end(const char *start, const char *end)
{
    const char *p = end;
    while (p > start && p[-1] >= '0' && p[-1] <= '9') p--;
    return p > start && p < end && p[-1] == ':' ? p - 1 : NULL;
}

/* The next frame of an error's stack from *Text on ("    at f (file:12:5)", a syntax error's "    at file:12:5"),
 * *Text left after it: its line, its file in *File (*Length characters). 0 when there is none; a frame without a
 * line (a native function's) is gone past */
static int ljs_next_frame(const char **text, const char **file, size_t *length)
{
    while (**text) {
        const char *start = *text, *end = start + strcspn(start, "\n"), *p;
        *text = *end ? end + 1 : end;
        while (start < end && *start == ' ') start++;
        if (end - start < 3 || strncmp(start, "at ", 3)) continue;
        start += 3;
        if (end[-1] == ')') {
            end--;
            for (p = start; p + 1 < end; p++)
                if (p[0] == ' ' && p[1] == '(') {
                    start = p + 2;
                    break;
                }
        }
        /* The column, then the line */
        p = ljs_number_at_end(start, end);
        if (p) p = ljs_number_at_end(start, p);
        if (!p) continue;
        *file = start;
        *length = (size_t)(p - start);
        return atoi(p + 1);
    }
    return 0;
}

/* The line of an error in the code of Name, from its stack; 0 when it names none. Where: " (file line N)" when it was
 * thrown in a file that code called (ljs_run_file), else "" */
static int ljs_error_line(JSContext *ctx, JSValueConst error, const char *name, char *where, size_t size)
{
    JSValue stack;
    const char *text, *p, *file;
    size_t length;
    int line = 0;
    *where = 0;
    if (!JS_IsError(error)) return 0;
    stack = JS_GetPropertyStr(ctx, error, "stack");
    text = JS_ToCString(ctx, stack);
    if (text) {
        p = text;
        while ((line = ljs_next_frame(&p, &file, &length)) > 0) {
#define IS_FILE(n) (length == strlen(n) && !strncmp(file, n, length))
            if (IS_FILE(name)) break;
            if (!*where && *file != '<' && !IS_FILE(SCRIPT_NAME) && !IS_FILE(HOST_NAME) && length + 24 < size)
                snprintf(where, size, " (%.*s line %d)", (int)length, file, line);
#undef IS_FILE
        }
        JS_FreeCString(ctx, text);
    }
    JS_FreeValue(ctx, stack);
    return line;
}

/* An exception as text, malloc'ed: "Name: message (line N)", without the line when it names none of
 * the code of Name (an evaluation's), the file and its line before it for one thrown there */
static char *ljs_exception_text(JSContext *ctx, JSValueConst exc, const char *name)
{
    const char *text = JS_ToCString(ctx, exc);
    char where[LJS_TEXT_MAX];
    int line = ljs_error_line(ctx, exc, name, where, sizeof where);
    size_t size = (text ? strlen(text) : 0) + strlen(where) + 32;
    char *buf = malloc(size);
    if (line > 0)
        snprintf(buf, size, "%s%s (line %d)", text ? text : "error", where, line);
    else
        snprintf(buf, size, "%s%s", text ? text : "error", where);
    if (text) JS_FreeCString(ctx, text);
    return buf;
}

/* The pending exception as the error, its line that of the code of Name */
static void ljs_take_exception(LjsEngine *e, const char *name)
{
    JSValue exc = JS_GetException(e->ctx);
    if (e->timed_out) {
        char msg[96];
        snprintf(msg, sizeof msg, "the script ran longer than %u ms and was stopped", e->time_limit);
        JS_FreeValue(e->ctx, exc);
        ljs_set_error(e, msg);
        return;
    }
    free(e->error);
    e->error = ljs_exception_text(e->ctx, exc, name);
    JS_FreeValue(e->ctx, exc);
}

/* The rejections from First on forgotten */
static void ljs_drop_rejections(LjsEngine *e, int first)
{
    while (e->rejection_count > first) {
        LjsRejection *r = &e->rejections[--e->rejection_count];
        JS_FreeValue(e->ctx, r->promise);
        JS_FreeValue(e->ctx, r->reason);
    }
}

/* The engine tells of a promise rejected without a handler, and of one that gets its handler later */
static void ljs_rejection(JSContext *ctx, JSValueConst promise, JSValueConst reason, bool is_handled, void *opaque)
{
    LjsEngine *e = opaque;
    LjsRejection *list;
    int i;
    if (!is_handled) {
        list = realloc(e->rejections, (e->rejection_count + 1) * sizeof *list);
        if (!list) return;
        e->rejections = list;
        list[e->rejection_count].promise = JS_DupValue(ctx, promise);
        list[e->rejection_count++].reason = JS_DupValue(ctx, reason);
        return;
    }
    for (i = 0; i < e->rejection_count; i++)
        if (JS_VALUE_GET_PTR(e->rejections[i].promise) == JS_VALUE_GET_PTR(promise)) {
            JS_FreeValue(ctx, e->rejections[i].promise);
            JS_FreeValue(ctx, e->rejections[i].reason);
            e->rejections[i] = e->rejections[--e->rejection_count];
            return;
        }
}

/* At the end of the outermost call from the host, its promise jobs done: the reason of the first promise that nothing
 * handles is the error; the others are forgotten */
static void ljs_take_rejection(LjsEngine *e)
{
    if (e->depth != 1 || !e->rejection_count) return;
    JS_Throw(e->ctx, JS_DupValue(e->ctx, e->rejections[0].reason));
    ljs_take_exception(e, SCRIPT_NAME);
    ljs_drop_rejections(e, 0);
}

/* Entering from the host: the stack top is where the host calls from (the outermost call); a
 * time limit starts unless one runs (a call from a host function has its own: the host
 * function paused the caller's). Returns the deadline to restore on leaving. */
static ULONGLONG ljs_enter(LjsEngine *e)
{
    ULONGLONG previous = e->deadline;
    if (e->depth++ == 0) {
        JS_UpdateStackTop(e->rt);
        /* the frames of a new run are new */
        e->last_sf = NULL;
        e->last_pause_sf = NULL;
        memset(e->frames, 0, sizeof e->frames);
    }
    if (!e->deadline && e->time_limit) {
        e->timed_out = 0;
        e->deadline = GetTickCount64() + e->time_limit;
    }
    return previous;
}

static void ljs_leave(LjsEngine *e, ULONGLONG previous)
{
    /* Left by a call that failed */
    if (e->depth == 1) ljs_drop_rejections(e, 0);
    e->depth--;
    e->deadline = previous;
}

static JSValue ljs_to_js(JSContext *ctx, const LfsCValue *v)
{
    switch (v->kind) {
    case LFSC_BOOLEAN: return JS_NewBool(ctx, v->number != 0);
    case LFSC_NUMBER: return JS_NewNumber(ctx, v->number);
    case LFSC_STRING: return JS_NewStringLen(ctx, v->text ? v->text : "", v->text ? (size_t)v->length : 0);
    /* JSON text: the value it writes (an exception when it is no JSON); the text ends with a 0 */
    case LFSC_JSON: return JS_ParseJSON(ctx, v->text ? v->text : "null", v->text ? (size_t)v->length : 4, "<host>");
    default: return JS_UNDEFINED;
    }
}

/* An array or a plain object (not a function, a date, an error...): it goes as its JSON */
static int ljs_is_json(JSValueConst val)
{
    JSClassID id;
    if (!JS_IsObject(val)) return 0;
    id = JS_GetClassID(val);
    return id == JS_CLASS_OBJECT || id == JS_CLASS_ARRAY;
}

/* A script's value for the host; a string's or JSON's text is allocated with JS_ToCStringLen
 * (freed by ljs_free_from_js). A value JSON cannot write (a cycle) goes as its string. */
static void ljs_from_js(JSContext *ctx, JSValueConst val, LfsCValue *v)
{
    size_t len;
    JSValue json;
    memset(v, 0, sizeof *v);
    if (JS_IsUndefined(val) || JS_IsNull(val)) return;
    if (JS_IsBool(val)) {
        v->kind = LFSC_BOOLEAN;
        v->number = JS_ToBool(ctx, val);
    } else if (JS_IsNumber(val)) {
        v->kind = LFSC_NUMBER;
        JS_ToFloat64(ctx, &v->number, val);
    } else {
        if (ljs_is_json(val)) {
            json = JS_JSONStringify(ctx, val, JS_UNDEFINED, JS_UNDEFINED);
            if (JS_IsString(json)) {
                v->kind = LFSC_JSON;
                v->text = JS_ToCStringLen(ctx, &len, json);
                v->length = v->text ? (int32_t)len : 0;
                JS_FreeValue(ctx, json);
                return;
            }
            if (JS_IsException(json)) JS_FreeValue(ctx, JS_GetException(ctx));
            JS_FreeValue(ctx, json);
        }
        v->kind = LFSC_STRING;
        v->text = JS_ToCStringLen(ctx, &len, val);
        v->length = v->text ? (int32_t)len : 0;
    }
}

static void ljs_free_from_js(JSContext *ctx, LfsCValue *v)
{
    if ((v->kind == LFSC_STRING || v->kind == LFSC_JSON) && v->text) JS_FreeCString(ctx, v->text);
}

/* The time limit paused (the host's code runs, or the debugger waits): what was left of it */
static ULONGLONG ljs_pause_time(LjsEngine *e)
{
    ULONGLONG now, remaining = 0;
    if (e->deadline) {
        now = GetTickCount64();
        remaining = e->deadline > now ? e->deadline - now : 1;
        e->deadline = 0;
    }
    return remaining;
}

static void ljs_resume_time(LjsEngine *e, ULONGLONG remaining)
{
    if (remaining) e->deadline = GetTickCount64() + remaining;
}

/* A host function: its id is the magic */
static JSValue ljs_host_function(JSContext *ctx, JSValueConst this_val, int argc, JSValueConst *argv,
                                 int magic)
{
    LjsEngine *e = JS_GetContextOpaque(ctx);
    LfsCValue args[16], result;
    JSValue error;
    ULONGLONG remaining;
    int i, n = argc < 16 ? argc : 16, failed;
    (void)this_val;
    for (i = 0; i < n; i++) ljs_from_js(ctx, argv[i], &args[i]);
    memset(&result, 0, sizeof result);
    remaining = ljs_pause_time(e);
    failed = e->host(e->user, magic, n, args, &result);
    ljs_resume_time(e, remaining);
    for (i = 0; i < n; i++) ljs_free_from_js(ctx, &args[i]);
    if (failed) {
        error = JS_NewError(ctx);
        JS_SetPropertyStr(ctx, error, "message",
                          JS_NewStringLen(ctx, result.text ? result.text : "",
                                          result.text ? (size_t)result.length : 0));
        return JS_Throw(ctx, error);
    }
    return ljs_to_js(ctx, &result);
}

LFS_API LjsEngine *ljs_create(uint32_t memory_limit, uint32_t time_limit, LjsHostFunc host, void *user)
{
    LjsEngine *e = calloc(1, sizeof *e);
    if (!e) return NULL;
    e->rt = JS_NewRuntime();
    if (!e->rt) { free(e); return NULL; }
    if (memory_limit) JS_SetMemoryLimit(e->rt, memory_limit);
    /* Well within the host thread's stack (Delphi's main thread: 1 MB) */
    JS_SetMaxStackSize(e->rt, 256 * 1024);
    JS_SetInterruptHandler(e->rt, ljs_interrupt, e);
    JS_SetHostPromiseRejectionTracker(e->rt, ljs_rejection, e);
    e->ctx = JS_NewContext(e->rt);
    if (!e->ctx) { JS_FreeRuntime(e->rt); free(e); return NULL; }
    JS_SetContextOpaque(e->ctx, e);
    e->host = host;
    e->user = user;
    e->time_limit = time_limit;
    e->script_name = JS_NewAtom(e->ctx, SCRIPT_NAME);
    /* JavaScript's own globals: not the script's */
    {
        JSValue global = JS_GetGlobalObject(e->ctx);
        JSPropertyEnum *tab;
        uint32_t count, i;
        if (JS_GetOwnPropertyNames(e->ctx, &tab, &count, global, JS_GPN_STRING_MASK) == 0) {
            for (i = 0; i < count; i++) ljs_add_baseline(e, tab[i].atom);
            JS_FreePropertyEnum(e->ctx, tab, count);
        }
        JS_FreeValue(e->ctx, global);
    }
    return e;
}

static void ljs_free_debug(LjsEngine *e)
{
    int i;
    for (i = 0; i < e->lines_count; i++) {
        free(e->lines[i].pc);
        free(e->lines[i].line);
    }
    free(e->lines);
    e->lines = NULL;
    e->lines_count = 0;
}

/* A global that is not the script's (the debugger leaves it out) */
static void ljs_add_baseline(LjsEngine *e, JSAtom atom)
{
    e->baseline = realloc(e->baseline, (e->baseline_count + 1) * sizeof *e->baseline);
    e->baseline[e->baseline_count++] = JS_DupAtom(e->ctx, atom);
}

LFS_API void ljs_destroy(LjsEngine *e)
{
    int i;
    if (!e) return;
    e->rt->lfs_debug_hook = NULL;
    ljs_free_debug(e);
    for (i = 0; i < e->baseline_count; i++) JS_FreeAtom(e->ctx, e->baseline[i]);
    free(e->baseline);
    ljs_drop_rejections(e, 0);
    free(e->rejections);
    JS_FreeAtom(e->ctx, e->script_name);
    JS_FreeContext(e->ctx);
    JS_FreeRuntime(e->rt);
    free(e->breakpoints);
    free(e->error);
    free(e->result_text);
    free(e->text);
    free(e);
}

LFS_API const char *ljs_error(LjsEngine *e)
{
    return e && e->error ? e->error : "";
}

LFS_API int ljs_add_function(LjsEngine *e, const char *name, int32_t id, int32_t argc)
{
    JSValue global = JS_GetGlobalObject(e->ctx);
    JSAtom atom;
    int ok = JS_SetPropertyStr(e->ctx, global, name,
                               JS_NewCFunctionMagic(e->ctx, ljs_host_function, name, argc,
                                                    JS_CFUNC_generic_magic, id)) >= 0;
    JS_FreeValue(e->ctx, global);
    /* the host's functions are not the script's globals */
    atom = JS_NewAtom(e->ctx, name);
    ljs_add_baseline(e, atom);
    JS_FreeAtom(e->ctx, atom);
    return ok;
}

/* The promise jobs queued, run by the outermost call from the host (a call from a host function
 * leaves them to it), within its time limit. Returns 0 when one failed (the time or memory limit
 * stopped it; an error thrown in a callback rejects its promise): its error taken, the jobs
 * after it left queued for the next call. */
static int ljs_run_jobs(LjsEngine *e)
{
    JSContext *ctx;
    int r;
    if (e->depth != 1) return 1;
    while ((r = JS_ExecutePendingJob(e->rt, &ctx)) > 0) {}
    if (r < 0) {
        ljs_take_exception(e, SCRIPT_NAME);
        return 0;
    }
    return 1;
}

/* Source run as the code of Name, or only compiled (Flags) */
static int ljs_run_as(LjsEngine *e, const char *source, int32_t length, const char *name, int flags)
{
    JSValue r;
    ULONGLONG previous;
    int ok;
    previous = ljs_enter(e);
    r = JS_Eval(e->ctx, source, (size_t)length, name, JS_EVAL_TYPE_GLOBAL | flags);
    ok = !JS_IsException(r);
    if (ok) ljs_set_error(e, ""); else ljs_take_exception(e, name);
    if (ok) ok = ljs_run_jobs(e);
    if (ok) ljs_take_rejection(e);
    JS_FreeValue(e->ctx, r);
    ljs_leave(e, previous);
    return ok;
}

/* Source run, as the script's or the host's own code, or only compiled (How: LJS_RUN ...) */
LFS_API int ljs_run(LjsEngine *e, const char *source, int32_t length, int32_t how)
{
    return ljs_run_as(e, source, length, how == LJS_RUN_HOST ? HOST_NAME : SCRIPT_NAME,
                      how == LJS_COMPILE ? JS_EVAL_FLAG_COMPILE_ONLY : 0);
}

/* The source of the file Name run as the host's own code, errors naming the file */
LFS_API int ljs_run_file(LjsEngine *e, const char *source, int32_t length, const char *name)
{
    return ljs_run_as(e, source, length, name, 0);
}

static JSValue ljs_global_function(LjsEngine *e, const char *name)
{
    JSValue global = JS_GetGlobalObject(e->ctx);
    JSValue f = JS_GetPropertyStr(e->ctx, global, name);
    JS_FreeValue(e->ctx, global);
    if (!JS_IsFunction(e->ctx, f)) {
        JS_FreeValue(e->ctx, f);
        return JS_UNDEFINED;
    }
    return f;
}

LFS_API int ljs_has(LjsEngine *e, const char *name)
{
    JSValue f = ljs_global_function(e, name);
    int has = !JS_IsUndefined(f);
    JS_FreeValue(e->ctx, f);
    return has;
}

LFS_API int ljs_call(LjsEngine *e, const char *name, int32_t argc, const LfsCValue *argv, LfsCValue *result)
{
    JSValue f, r, args[16];
    ULONGLONG previous;
    int i, n = argc < 16 ? argc : 16, ok;
    LfsCValue v;
    size_t len;
    memset(result, 0, sizeof *result);
    if (e->paused) {
        ljs_set_error(e, "the script is paused in the debugger");
        return 0;
    }
    f = ljs_global_function(e, name);
    if (JS_IsUndefined(f)) {
        char msg[300];
        snprintf(msg, sizeof msg, "the script has no function %s", name);
        ljs_set_error(e, msg);
        return 0;
    }
    for (i = 0; i < n; i++) {
        args[i] = ljs_to_js(e->ctx, &argv[i]);
        if (JS_IsException(args[i])) {
            /* An argument's JSON does not parse: no call */
            e->timed_out = 0;
            ljs_take_exception(e, SCRIPT_NAME);
            while (--i >= 0) JS_FreeValue(e->ctx, args[i]);
            JS_FreeValue(e->ctx, f);
            return 0;
        }
    }
    previous = ljs_enter(e);
    r = JS_Call(e->ctx, f, JS_UNDEFINED, n, args);
    ok = !JS_IsException(r);
    /* The error is taken before leaving: whether the time limit stopped it is still known */
    if (!ok) ljs_take_exception(e, SCRIPT_NAME);
    if (ok && !ljs_run_jobs(e)) {
        ok = 0;
        JS_FreeValue(e->ctx, r);
        r = JS_UNDEFINED;
    }
    if (ok) {
        ljs_set_error(e, "");
        ljs_take_rejection(e);
    }
    ljs_leave(e, previous);
    for (i = 0; i < n; i++) JS_FreeValue(e->ctx, args[i]);
    JS_FreeValue(e->ctx, f);
    if (ok) {
        ljs_from_js(e->ctx, r, &v);
        *result = v;
        if (v.kind == LFSC_STRING || v.kind == LFSC_JSON) {
            /* A copy that lives until the next call: the engine's string is freed now */
            len = (size_t)v.length;
            free(e->result_text);
            e->result_text = malloc(len + 1);
            memcpy(e->result_text, v.text, len);
            e->result_text[len] = 0;
            ljs_free_from_js(e->ctx, &v);
            result->text = e->result_text;
        }
    }
    JS_FreeValue(e->ctx, r);
    return ok;
}

/* ---------------------------------------------------------------------------------------------
 * The debugger
 */

/* A function's lines, decoded once from its pc2line table (as find_line_num reads it) */
static LjsLines *ljs_lines(LjsEngine *e, JSFunctionBytecode *b)
{
    LjsLines *l;
    const uint8_t *p, *p_end;
    uint32_t pc = 0, val;
    int line, ret, i, capacity = 16;
    int32_t v;
    unsigned int op;
    for (i = 0; i < e->lines_count; i++)
        if (e->lines[i].b == b && e->lines[i].code == b->byte_code_buf) return &e->lines[i];
    e->lines = realloc(e->lines, (e->lines_count + 1) * sizeof *e->lines);
    l = &e->lines[e->lines_count++];
    l->b = b;
    l->code = b->byte_code_buf;
    l->count = 0;
    l->pc = malloc(capacity * sizeof *l->pc);
    l->line = malloc(capacity * sizeof *l->line);
    p = b->pc2line_buf;
    if (!p) return l;
    p_end = p + b->pc2line_len;
    line = b->line_num;
    while (p < p_end) {
        op = *p++;
        if (op == 0) {
            ret = get_leb128(&val, p, p_end);
            if (ret < 0) break;
            pc += val;
            p += ret;
            ret = get_sleb128(&v, p, p_end);
            if (ret < 0) break;
            p += ret;
            line += v;
        } else {
            op -= PC2LINE_OP_FIRST;
            pc += (op / PC2LINE_RANGE);
            line += (op % PC2LINE_RANGE) + PC2LINE_BASE;
        }
        ret = get_sleb128(&v, p, p_end); /* the column, not used */
        if (ret < 0) break;
        p += ret;
        if (l->count == capacity) {
            capacity *= 2;
            l->pc = realloc(l->pc, capacity * sizeof *l->pc);
            l->line = realloc(l->line, capacity * sizeof *l->line);
        }
        l->pc[l->count] = pc;
        l->line[l->count] = line;
        l->count++;
    }
    return l;
}

/* The line of the bytecode position Pos of B: that of the last entry at or before it. Head (or NULL): Pos is before
 * the first entry, where a function makes its let and const and the functions declared in it: no line of its code */
static int ljs_line_at(LjsEngine *e, JSFunctionBytecode *b, uint32_t pos, int *head)
{
    LjsLines *l = ljs_lines(e, b);
    int lo = 0, hi = l->count - 1, mid, found = -1;
    while (lo <= hi) {
        mid = (lo + hi) / 2;
        if (l->pc[mid] <= pos) { found = mid; lo = mid + 1; } else hi = mid - 1;
    }
    if (head) *head = found < 0 && l->count > 0;
    return found >= 0 ? l->line[found] : b->line_num;
}

static int ljs_depth(JSStackFrame *sf)
{
    int depth = 0;
    while (sf) { depth++; sf = sf->prev_frame; }
    return depth;
}

static int ljs_is_breakpoint(LjsEngine *e, int line)
{
    int i;
    for (i = 0; i < e->breakpoint_count; i++)
        if (e->breakpoints[i] == line) return 1;
    return 0;
}

/* The script's code may run while the debugger reads (toJSON, getters): it does not stop then */
static void *ljs_quiet(LjsEngine *e)
{
    void *hook = (void *)e->rt->lfs_debug_hook;
    e->rt->lfs_debug_hook = NULL;
    return hook;
}

static void ljs_unquiet(LjsEngine *e, void *hook)
{
    e->rt->lfs_debug_hook = hook;
}

/* Stops at Line for Reason: the host says what next; non-zero: it said stop (thrown) */
static int ljs_stop_at(LjsEngine *e, JSContext *ctx, JSStackFrame *sf, int depth, int line,
                       int reason, const char *text)
{
    ULONGLONG remaining;
    int command;
    e->pause_requested = 0;
    e->paused = 1;
    e->pause_sf = sf;
    e->pause_line = line;
    e->last_pause_sf = sf;
    e->last_pause_line = line;
    remaining = ljs_pause_time(e);
    command = e->pause(e->user, reason, line, text ? text : "");
    ljs_resume_time(e, remaining);
    e->paused = 0;
    e->pause_sf = NULL;
    switch (command) {
    case LJS_STEP_INTO: case LJS_STEP_OVER: case LJS_STEP_OUT:
        e->mode = command;
        e->step_depth = depth;
        return 0;
    case LJS_STOP:
        e->mode = LJS_CONTINUE;
        JS_ThrowInternalError(ctx, "stopped by the debugger");
        /* not for a catch of the script: the call ends */
        JS_SetUncatchableError(ctx, ctx->rt->current_exception);
        return 1;
    default:
        e->mode = LJS_CONTINUE;
        return 0;
    }
}

/* The interpreter's hook (External/Js/quickjs-debug.patch): before an opcode (reason 0), at a 'debugger'
 * statement (1), where an error is thrown (2) */
static int ljs_debug_hook(JSContext *ctx, void *opaque, JSFunctionBytecode *b, const uint8_t *pc,
                          int reason)
{
    LjsEngine *e = opaque;
    JSStackFrame *sf = ctx->rt->current_stack_frame;
    uint32_t pos = (uint32_t)(pc - b->byte_code_buf);
    int depth, line, head, stop, why, result;
    if (e->paused || !e->pause) return 0;
    if (b->filename != e->script_name) {
        /* the host's own code: its error is told in the frame of the script it goes on to */
        if (reason == 2) ctx->rt->lfs_debug_thrown = 1;
        return 0;
    }
    if (sf == e->last_sf) {
        depth = e->last_depth;
    } else {
        depth = ljs_depth(sf);
        e->last_sf = sf;
        e->last_depth = depth;
    }
    if (depth >= LJS_MAX_DEPTH) return 0;
    line = ljs_line_at(e, b, pos, &head);
    if (reason == 1) {
        /* a step that ended on this line stopped here already */
        if (sf == e->last_pause_sf && line == e->last_pause_line) return 0;
        return ljs_stop_at(e, ctx, sf, depth, line, LJS_PAUSE_DEBUGGER, NULL);
    }
    if (reason == 2) {
        JSValue exc;
        const char *text;
        if (!e->pause_on_errors) return 0;
        /* the error held while paused (an evaluation may throw its own), then pending again,
           unless Stop threw its own in its place; told once: putting it back is no new throw */
        exc = JS_GetException(ctx);
        text = JS_ToCString(ctx, exc);
        result = ljs_stop_at(e, ctx, sf, depth, line, LJS_PAUSE_ERROR, text);
        if (text) JS_FreeCString(ctx, text);
        if (result)
            JS_FreeValue(ctx, exc);
        else
            JS_Throw(ctx, exc);
        ctx->rt->lfs_debug_thrown = 0;
        return result;
    }
    /* A new line of a frame: a frame not followed yet (or a new call at the same place) starts
       with none */
    if (e->frames[depth] != sf || pos == 0) {
        e->frames[depth] = sf;
        e->frame_lines[depth] = -1;
    }
    /* A function's head is a place to stop only for a breakpoint on its line */
    if (head && !ljs_is_breakpoint(e, line)) return 0;
    if (line == e->frame_lines[depth]) return 0;
    e->frame_lines[depth] = line;
    stop = 0;
    why = LJS_PAUSE_STEP;
    if (e->pause_requested) { stop = 1; why = LJS_PAUSE_REQUEST; }
    else if (e->mode == LJS_STEP_INTO) stop = 1;
    else if (e->mode == LJS_STEP_OVER && depth <= e->step_depth) stop = 1;
    else if (e->mode == LJS_STEP_OUT && depth < e->step_depth) stop = 1;
    if (ljs_is_breakpoint(e, line)) { stop = 1; why = LJS_PAUSE_BREAKPOINT; }
    if (!stop) return 0;
    return ljs_stop_at(e, ctx, sf, depth, line, why, NULL);
}

/* The names of an object's own string properties */
static int ljs_names(JSContext *ctx, JSValueConst obj, JSPropertyEnum **tab, uint32_t *count)
{
    return JS_GetOwnPropertyNames(ctx, tab, count, obj, JS_GPN_STRING_MASK) == 0;
}

LFS_API void ljs_debug_start(LjsEngine *e, LjsPauseFunc pause)
{
    ljs_free_debug(e);
    e->pause = pause;
    e->mode = LJS_CONTINUE;
    e->pause_requested = 0;
    e->last_sf = NULL;
    memset(e->frames, 0, sizeof e->frames);
    e->rt->lfs_debug_opaque = e;
    e->rt->lfs_debug_hook = ljs_debug_hook;
}

LFS_API void ljs_debug_stop(LjsEngine *e)
{
    e->rt->lfs_debug_hook = NULL;
    e->pause = NULL;
    e->mode = LJS_CONTINUE;
}

LFS_API void ljs_debug_breakpoints(LjsEngine *e, const int32_t *lines, int32_t count)
{
    int i;
    free(e->breakpoints);
    e->breakpoints = count > 0 ? malloc(count * sizeof *e->breakpoints) : NULL;
    for (i = 0; i < count; i++) e->breakpoints[i] = lines[i];
    e->breakpoint_count = count > 0 ? count : 0;
}

LFS_API void ljs_debug_pause_on_errors(LjsEngine *e, int32_t on)
{
    e->pause_on_errors = on != 0;
}

/* The script stops at its next line */
LFS_API void ljs_debug_request_pause(LjsEngine *e)
{
    e->pause_requested = 1;
}

/* Text for the host, the engine's until the next (Len bytes of S, or a C string with Len -1) */
static const char *ljs_keep_text(LjsEngine *e, const char *s, size_t len)
{
    free(e->text);
    e->text = malloc(len + 1);
    memcpy(e->text, s, len);
    e->text[len] = 0;
    return e->text;
}

/* Text cut at LJS_TEXT_MAX bytes, at a character's start, with an ellipsis */
static void ljs_cut(char *s)
{
    size_t n = strlen(s);
    if (n <= LJS_TEXT_MAX) return;
    n = LJS_TEXT_MAX;
    while (n > 0 && ((unsigned char)s[n] & 0xC0) == 0x80) n--;
    memcpy(s + n, "\xE2\x80\xA6", 4);
}

/* A value as the debugger shows it, malloc'ed: a string quoted, an object or an array as JSON
 * (else as its toString), a function by its name, others as JavaScript writes them */
static char *ljs_value_text(LjsEngine *e, JSValueConst v)
{
    JSContext *ctx = e->ctx;
    const char *s = NULL;
    char *out;
    JSValue json = JS_UNDEFINED;
    if (JS_VALUE_GET_TAG(v) == JS_TAG_UNINITIALIZED) return _strdup("(not set yet)");
    if (JS_IsFunction(ctx, v)) {
        const char *name = get_func_name(ctx, v);
        size_t n = (name ? strlen(name) : 0) + 16;
        out = malloc(n);
        snprintf(out, n, "function %s()", name ? name : "");
        if (name) JS_FreeCString(ctx, name);
        return out;
    }
    if (JS_IsString(v) || JS_IsObject(v)) {
        json = JS_JSONStringify(ctx, v, JS_UNDEFINED, JS_UNDEFINED);
        if (JS_IsException(json)) {
            JS_FreeValue(ctx, JS_GetException(ctx));
            json = JS_UNDEFINED;
        }
        if (!JS_IsUndefined(json)) s = JS_ToCString(ctx, json);
    }
    if (!s) {
        s = JS_ToCString(ctx, v);
        if (!s) {
            JS_FreeValue(ctx, JS_GetException(ctx));
            JS_FreeValue(ctx, json);
            return _strdup("?");
        }
    }
    out = malloc(strlen(s) + 4);
    strcpy(out, s);
    ljs_cut(out);
    JS_FreeCString(ctx, s);
    JS_FreeValue(ctx, json);
    return out;
}

/* The frame I of the paused stack (0 the one stopped in); NULL past the last */
static JSStackFrame *ljs_frame(LjsEngine *e, int i)
{
    JSStackFrame *sf = e->paused ? e->pause_sf : NULL;
    while (sf && i-- > 0) sf = sf->prev_frame;
    return sf;
}

/* A frame's bytecode function; NULL for a host (C) function's frame */
static JSFunctionBytecode *ljs_frame_code(JSStackFrame *sf)
{
    JSObject *p;
    if (JS_VALUE_GET_TAG(sf->cur_func) != JS_TAG_OBJECT) return NULL;
    p = JS_VALUE_GET_OBJ(sf->cur_func);
    if (!js_class_has_bytecode(p->class_id)) return NULL;
    return p->u.func.function_bytecode;
}

LFS_API int32_t ljs_debug_frame_count(LjsEngine *e)
{
    return e->paused ? ljs_depth(e->pause_sf) : 0;
}

/* Frame I's function name ("" for the script's main code), Line its line (0 for a host
 * function and the host's own code) */
LFS_API const char *ljs_debug_frame(LjsEngine *e, int32_t i, int32_t *line)
{
    JSStackFrame *sf = ljs_frame(e, i);
    JSFunctionBytecode *b;
    const char *name;
    void *hook;
    *line = 0;
    if (!sf) return "";
    b = ljs_frame_code(sf);
    if (b && b->filename == e->script_name) {
        if (i == 0)
            *line = e->pause_line;
        else if (sf->cur_pc)
            *line = ljs_line_at(e, b, (uint32_t)(sf->cur_pc - b->byte_code_buf) - 1, NULL);
    }
    hook = ljs_quiet(e);
    name = get_func_name(e->ctx, sf->cur_func);
    ljs_unquiet(e, hook);
    /* the engine names the main code <eval> */
    ljs_keep_text(e, name ? name : "", name && name[0] != '<' ? strlen(name) : 0);
    if (name) JS_FreeCString(e->ctx, name);
    return e->text;
}

/* A name the debugger shows (not the compiler's own, as <ret>) */
static int ljs_shown_name(const char *name)
{
    return name && name[0] && name[0] != '<' && strcmp(name, "this") != 0 &&
           strcmp(name, "new.target") != 0;
}

/* A name as a parameter can have it */
static int ljs_identifier(const char *s)
{
    if (!s || !(isalpha((unsigned char)*s) || *s == '_' || *s == '$')) return 0;
    for (s++; *s; s++)
        if (!(isalnum((unsigned char)*s) || *s == '_' || *s == '$')) return 0;
    return 1;
}

/* Each variable of Frame: closures', arguments, locals (the last of a name wins) */
typedef void (*LjsEachVar)(LjsEngine *e, void *user, int kind, JSAtom name, JSValueConst value);

static int ljs_each_variable(LjsEngine *e, int frame, LjsEachVar each, void *user)
{
    JSStackFrame *sf = ljs_frame(e, frame);
    JSFunctionBytecode *b;
    JSObject *p;
    int i;
    if (!sf) return 0;
    b = ljs_frame_code(sf);
    if (!b) return 1;
    p = JS_VALUE_GET_OBJ(sf->cur_func);
    for (i = 0; i < b->closure_var_count; i++) {
        JSVarRef *ref = p->u.func.var_refs ? p->u.func.var_refs[i] : NULL;
        if (ref) each(e, user, LJS_VAR_CLOSURE, b->closure_var[i].var_name, *ref->pvalue);
    }
    if (b->vardefs) {
        for (i = 0; i < b->arg_count; i++)
            each(e, user, LJS_VAR_ARGUMENT, b->vardefs[i].var_name,
                 i < sf->arg_count ? sf->arg_buf[i] : JS_UNDEFINED);
        for (i = 0; i < b->var_count; i++)
            each(e, user, LJS_VAR_LOCAL, b->vardefs[b->arg_count + i].var_name, sf->var_buf[i]);
    }
    return 1;
}

typedef struct LjsVarCall {
    LjsVarFunc f;
    void *user;
} LjsVarCall;

static void ljs_tell_variable(LjsEngine *e, void *user, int kind, JSAtom atom, JSValueConst value)
{
    LjsVarCall *call = user;
    const char *name = JS_AtomToCString(e->ctx, atom);
    if (ljs_shown_name(name)) {
        char *text = ljs_value_text(e, value);
        call->f(call->user, kind, name, text);
        free(text);
    }
    if (name) JS_FreeCString(e->ctx, name);
}

/* Frame's variables, each to F; 0 for no such frame */
LFS_API int32_t ljs_debug_variables(LjsEngine *e, int32_t frame, LjsVarFunc f, void *user)
{
    LjsVarCall call = { f, user };
    void *hook = ljs_quiet(e);
    ULONGLONG previous = ljs_enter(e);
    int ok = ljs_each_variable(e, frame, ljs_tell_variable, &call);
    ljs_leave(e, previous);
    ljs_unquiet(e, hook);
    return ok;
}

static int ljs_in_baseline(LjsEngine *e, JSAtom atom)
{
    int i;
    for (i = 0; i < e->baseline_count; i++)
        if (e->baseline[i] == atom) return 1;
    return 0;
}

/* The script's globals (its let and const, its var), each to F: not JavaScript's or the host's,
 * not its functions */
LFS_API int32_t ljs_debug_globals(LjsEngine *e, LjsVarFunc f, void *user)
{
    JSContext *ctx = e->ctx;
    LjsVarCall call = { f, user };
    JSValueConst objs[2];
    JSPropertyEnum *tab;
    uint32_t count, i;
    int k;
    void *hook = ljs_quiet(e);
    ULONGLONG previous = ljs_enter(e);
    objs[0] = ctx->global_var_obj;
    objs[1] = ctx->global_obj;
    for (k = 0; k < 2; k++) {
        if (!ljs_names(ctx, objs[k], &tab, &count)) continue;
        for (i = 0; i < count; i++) {
            JSValue v;
            if (k == 1 && ljs_in_baseline(e, tab[i].atom)) continue;
            v = JS_GetProperty(ctx, objs[k], tab[i].atom);
            if (JS_IsException(v)) {
                JS_FreeValue(ctx, JS_GetException(ctx));
                continue;
            }
            if (!JS_IsFunction(ctx, v)) ljs_tell_variable(e, &call, LJS_VAR_GLOBAL, tab[i].atom, v);
            JS_FreeValue(ctx, v);
        }
        JS_FreePropertyEnum(ctx, tab, count);
    }
    ljs_leave(e, previous);
    ljs_unquiet(e, hook);
    return 1;
}

/* The names and values Expression sees in a frame: its variables, as the parameters of a
 * function around it */
typedef struct LjsScope {
    char *params;   /* "a,b,c" */
    size_t params_len;
    JSValue values[256];
    int count;
} LjsScope;

static void ljs_scope_variable(LjsEngine *e, void *user, int kind, JSAtom atom, JSValueConst value)
{
    LjsScope *s = user;
    const char *name = JS_AtomToCString(e->ctx, atom);
    size_t n;
    (void)kind;
    if (name && ljs_identifier(name) && s->count < 256 &&
        JS_VALUE_GET_TAG(value) != JS_TAG_UNINITIALIZED) {
        n = strlen(name);
        s->params = realloc(s->params, s->params_len + n + 2);
        if (s->count) s->params[s->params_len++] = ',';
        memcpy(s->params + s->params_len, name, n);
        s->params_len += n;
        s->params[s->params_len] = 0;
        s->values[s->count++] = JS_DupValue(e->ctx, value);
    }
    if (name) JS_FreeCString(e->ctx, name);
}

/* Expression evaluated in Frame (-1: at global level), its variables readable by name, as the
 * parameters of a function around it: its value, or JS_EXCEPTION */
static JSValue ljs_eval_in_frame(LjsEngine *e, int32_t frame, const char *expression)
{
    JSContext *ctx = e->ctx;
    LjsScope scope;
    char *source;
    size_t n;
    JSValue fn, r;
    int i, rejected = e->rejection_count;
    memset(&scope, 0, sizeof scope);
    scope.params = _strdup("");
    if (frame >= 0) ljs_each_variable(e, frame, ljs_scope_variable, &scope);
    n = strlen(scope.params) + strlen(expression) + 64;
    source = malloc(n);
    snprintf(source, n, "(function(%s) { return (%s\n); })", scope.params, expression);
    fn = JS_Eval(ctx, source, strlen(source), "<evaluate>", JS_EVAL_TYPE_GLOBAL);
    free(source);
    if (JS_IsException(fn))
        r = JS_EXCEPTION;
    else
        r = JS_Call(ctx, fn, JS_UNDEFINED, scope.count, scope.values);
    JS_FreeValue(ctx, fn);
    for (i = 0; i < scope.count; i++) JS_FreeValue(ctx, scope.values[i]);
    free(scope.params);
    /* What the expression rejects is no error of the script's */
    ljs_drop_rejections(e, rejected);
    return r;
}

/* Expression evaluated in Frame (-1: at global level); Result its value as text, or the error's;
 * 1 when it evaluated */
LFS_API int32_t ljs_debug_eval(LjsEngine *e, int32_t frame, const char *expression, const char **result)
{
    JSContext *ctx = e->ctx;
    void *hook = ljs_quiet(e);
    ULONGLONG previous = ljs_enter(e);
    JSValue r = ljs_eval_in_frame(e, frame, expression);
    int ok = !JS_IsException(r);
    JSValue exc = ok ? JS_UNDEFINED : JS_GetException(ctx);
    char *text = ok ? ljs_value_text(e, r) : ljs_exception_text(ctx, exc, SCRIPT_NAME);
    ljs_keep_text(e, text, strlen(text));
    free(text);
    JS_FreeValue(ctx, exc);
    JS_FreeValue(ctx, r);
    ljs_leave(e, previous);
    ljs_unquiet(e, hook);
    *result = e->text;
    return ok;
}

/* The property names of Expression's value in Frame (-1: at global level), its own and its
 * prototypes' up to Object.prototype (a primitive's: its wrapper's), each to F (kind 0, value "");
 * 0 when it does not evaluate */
LFS_API int32_t ljs_debug_members(LjsEngine *e, int32_t frame, const char *expression, LjsVarFunc f,
                                  void *user)
{
    JSContext *ctx = e->ctx;
    void *hook = ljs_quiet(e);
    ULONGLONG previous = ljs_enter(e);
    JSValue r = ljs_eval_in_frame(e, frame, expression);
    int ok = !JS_IsException(r);
    if (ok && !JS_IsUndefined(r) && !JS_IsNull(r)) {
        JSObject *last = JS_VALUE_GET_OBJ(ctx->class_proto[JS_CLASS_OBJECT]);
        JSValue p = JS_ToObject(ctx, r);
        while (JS_IsObject(p) && JS_VALUE_GET_OBJ(p) != last) {
            JSPropertyEnum *tab;
            uint32_t count, i;
            JSValue next;
            if (ljs_names(ctx, p, &tab, &count)) {
                for (i = 0; i < count; i++) {
                    const char *name = JS_AtomToCString(ctx, tab[i].atom);
                    if (name) {
                        f(user, 0, name, "");
                        JS_FreeCString(ctx, name);
                    }
                }
                JS_FreePropertyEnum(ctx, tab, count);
            }
            next = JS_GetPrototype(ctx, p);
            JS_FreeValue(ctx, p);
            p = next;
        }
        JS_FreeValue(ctx, p);
    }
    if (JS_HasException(ctx)) JS_FreeValue(ctx, JS_GetException(ctx));
    JS_FreeValue(ctx, r);
    ljs_leave(e, previous);
    ljs_unquiet(e, hook);
    return ok;
}
