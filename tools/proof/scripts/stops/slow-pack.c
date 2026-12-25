#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
static void wait_after(const char *b) { size_t n = strlen(b); if (n > 5 && !strcmp(b + n - 5, ".pack")) sleep(2); }
int rename(const char *a, const char *b) { static int (*real)(const char *, const char *); if (!real) real = dlsym(RTLD_NEXT, "rename"); int r = real(a, b); wait_after(b); return r; }
int renameat(int x, const char *a, int y, const char *b) { static int (*real)(int, const char *, int, const char *); if (!real) real = dlsym(RTLD_NEXT, "renameat"); int r = real(x, a, y, b); wait_after(b); return r; }
