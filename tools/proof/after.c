#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int rename(const char *a, const char *b) {
  static int (*real)(const char *, const char *);
  if (!real) real = dlsym(RTLD_NEXT, "rename");
  int r = real(a, b);
  const char *name = getenv("AFTER"), *run = getenv("RUN");
  size_t n = name ? strlen(name) : 0;
  if (r == 0 && run && n && strlen(b) >= n && !strcmp(b + strlen(b) - n, name)) {
    unsetenv("LD_PRELOAD");
    unsetenv("AFTER");
    if (system(run)) _exit(99);
  }
  return r;
}
