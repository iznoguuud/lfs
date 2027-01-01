/*
 * The training run of LfsJs.dll's build (build.ps1; Train of Build-MinGWDll, ..\mingw.ps1): linked with the DLL's
 * code compiled with counters, it runs a script (train.js) as a program does. gcc then compiles the DLL by what was
 * counted: which branches are taken, what is called often.
 * The script has a function work, for what scripts do by themselves, and onCarUpdate, an event with an object.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "LfsCInterop.h"

typedef struct LjsEngine LjsEngine;
typedef int (*LjsHostFunc)(void *user, int32_t id, int32_t argc, const LfsCValue *argv, LfsCValue *result);

LjsEngine *ljs_create(uint32_t memory_limit, uint32_t time_limit, LjsHostFunc host, void *user);
void ljs_destroy(LjsEngine *e);
const char *ljs_error(LjsEngine *e);
int ljs_add_function(LjsEngine *e, const char *name, int32_t id, int32_t argc);
int ljs_run(LjsEngine *e, const char *source, int32_t length, int32_t how);
int ljs_call(LjsEngine *e, const char *name, int32_t argc, const LfsCValue *argv, LfsCValue *result);

enum { HOST_SPEED = 1, HOST_SHOW = 2 };
enum { WORK_CALLS = 60, EVENT_CALLS = 30000 };

static int host(void *user, int32_t id, int32_t argc, const LfsCValue *argv, LfsCValue *result)
{
    (void)user; (void)argc; (void)argv;
    if (id == HOST_SPEED) {
        result->kind = LFSC_NUMBER;
        result->number = 30.5;
    }
    return 0;
}

static char *read_file(const char *name, int32_t *length)
{
    FILE *f = fopen(name, "rb");
    char *text;
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    *length = (int32_t)ftell(f);
    rewind(f);
    text = calloc(1, *length + 1);
    if (fread(text, 1, *length, f) != (size_t)*length) *length = 0;
    fclose(f);
    return text;
}

int main(int argc, char **argv)
{
    int32_t length = 0, i;
    char *source = argc > 1 ? read_file(argv[1], &length) : NULL, info[200];
    LjsEngine *e;
    LfsCValue args[2], result;
    int ok;

    if (!source) {
        fprintf(stderr, "LfsJsTrain: no script\n");
        return 1;
    }
    e = ljs_create(64 << 20, 0, host, NULL);
    ljs_add_function(e, "carSpeed", HOST_SPEED, 1);
    ljs_add_function(e, "show", HOST_SHOW, 2);
    ok = ljs_run(e, source, length, 0);
    for (i = 0; ok && i < WORK_CALLS; i++) ok = ljs_call(e, "work", 0, NULL, &result);
    memset(args, 0, sizeof args);
    args[0].kind = LFSC_NUMBER;
    args[1].kind = LFSC_JSON;
    args[1].text = info;
    for (i = 0; ok && i < EVENT_CALLS; i++) {
        args[0].number = i % 40;
        args[1].length = snprintf(info, sizeof info,
            "{\"speed\":%d.%02d,\"x\":%d.5,\"y\":-%d.0625,\"z\":3.5,\"heading\":1.%04d,\"lap\":%d,\"inPit\":%s,"
            "\"name\":\"Driver %d\"}",
            i % 60, i % 100, i % 900, i % 700, i % 10000, i % 30, i % 7 ? "false" : "true", i % 40);
        ok = ljs_call(e, "onCarUpdate", 2, args, &result);
    }
    if (!ok) fprintf(stderr, "LfsJsTrain: %s\n", ljs_error(e));
    ljs_destroy(e);
    free(source);
    return !ok;
}
