#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

static atomic_int count;
static int at = -2, sig, logfd = -1;

static void setup(void) {
  const char *n = getenv("SIGNAL_AT"), *s = getenv("SIGNAL_NO"), *log = getenv("SIGNAL_LOG");
  at = -1;
  if (strcmp("bgit", program_invocation_short_name)) return;
  at = n ? atoi(n) : 0;
  sig = s ? atoi(s) : SIGINT;
  if (log) logfd = syscall(SYS_openat, AT_FDCWD, log, O_WRONLY | O_CREAT | O_APPEND, 0644);
}

static void step(const char *what, const char *a) {
  if (at == -2) setup();
  if (at < 0) return;
  int k = atomic_fetch_add(&count, 1) + 1;
  if (logfd >= 0) { char s[900]; int n = snprintf(s, sizeof s, "%d %s %s\n", k, what, a ? a : ""); syscall(SYS_write, logfd, s, n); }
  if (k != at) return;
  int held = a && access(a, F_OK) == 0;
  syscall(SYS_kill, getpid(), sig);
  for (int i = 0; i < 3000 && !(held && access(a, F_OK)); i++) usleep(100);
}

#define REAL(f) static __typeof__(f) *real; if (!real) real = dlsym(RTLD_NEXT, #f)

int rename(const char *a, const char *b) { REAL(rename); step("rename", b); int r = real(a, b); step("renamed", b); return r; }
int link(const char *a, const char *b) { REAL(link); step("link", b); int r = real(a, b); step("linked", b); return r; }
int linkat(int x, const char *a, int y, const char *b, int f) { REAL(linkat); step("linkat", b); int r = real(x, a, y, b, f); step("linked", b); return r; }
int unlink(const char *a) { REAL(unlink); step("unlink", a); return real(a); }
int unlinkat(int x, const char *a, int f) { REAL(unlinkat); step("unlinkat", a); return real(x, a, f); }
int mkdir(const char *a, mode_t m) { REAL(mkdir); step("mkdir", a); return real(a, m); }
int ftruncate(int fd, off_t n) { REAL(ftruncate); step("ftruncate", 0); return real(fd, n); }
int fsync(int fd) { REAL(fsync); step("fsync", 0); return real(fd); }
int fdatasync(int fd) { REAL(fdatasync); step("fdatasync", 0); return real(fd); }
ssize_t write(int fd, const void *p, size_t n) { REAL(write); struct stat s; if (syscall(SYS_fstat, fd, &s) == 0 && S_ISREG(s.st_mode)) step("write", 0); return real(fd, p, n); }
ssize_t pwrite(int fd, const void *p, size_t n, off_t o) { REAL(pwrite); step("pwrite", 0); return real(fd, p, n, o); }
int open(const char *a, int f, ...) { REAL(open); va_list v; va_start(v, f); mode_t m = (f & O_CREAT) ? va_arg(v, mode_t) : 0; va_end(v); if (f & O_CREAT) step("open", a); return real(a, f, m); }
int openat(int d, const char *a, int f, ...) { REAL(openat); va_list v; va_start(v, f); mode_t m = (f & O_CREAT) ? va_arg(v, mode_t) : 0; va_end(v); if (f & O_CREAT) step("openat", a); return real(d, a, f, m); }
