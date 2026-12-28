#define _GNU_SOURCE
#include <dirent.h>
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
#include <sys/wait.h>
#include <unistd.h>

static atomic_int count;
static int at = -2, how, reads, logfd = -1;
enum { FAIL = 1, KILL, FULL, RUN };

static void setup(void) {
  const char *who = getenv("FAULT_PROG"), *n = getenv("FAULT_AT"), *h = getenv("FAULT_HOW"), *log = getenv("FAULT_LOG"), *arg = getenv("FAULT_ARG");
  at = -1;
  if (!who || strcmp(who, program_invocation_short_name)) return;
  if (arg) {
    char line[4096]; int fd = syscall(SYS_openat, AT_FDCWD, "/proc/self/cmdline", O_RDONLY, 0); int k = syscall(SYS_read, fd, line, sizeof line - 1); syscall(SYS_close, fd);
    if (k <= 0 || !memmem(line, k, arg, strlen(arg))) return;
  }
  reads = getenv("FAULT_READS") != 0;
  how = !h ? 0 : !strcmp(h, "kill") ? KILL : !strcmp(h, "full") ? FULL : !strcmp(h, "run") ? RUN : FAIL;
  if (log) logfd = syscall(SYS_openat, AT_FDCWD, log, O_WRONLY | O_CREAT | O_APPEND, 0644);
  at = n ? atoi(n) : 0;
}

static int fault(const char *what, const char *a, const char *b, int grows) {
  if (at == -2) setup();
  if (at < 0) return 0;
  int k = atomic_fetch_add(&count, 1) + 1;
  if (logfd >= 0) { char s[900]; int n = snprintf(s, sizeof s, "%d %s %s %s\n", k, what, a ? a : "", b ? b : ""); syscall(SYS_write, logfd, s, n); }
  const char *part = getenv("FAULT_NAME");
  char line[900];
  snprintf(line, sizeof line, "%s %s ", what, a ? a : "");
  if (part && strstr(line, part)) { errno = EIO; return 1; }
  if (how == FULL && at > 0 && k >= at && grows) { errno = ENOSPC; return 1; }
  if (k != at) return 0;
  if (how == KILL) { syscall(SYS_kill, getpid(), SIGKILL); for (;;) pause(); }
  if (how == RUN) {
    pid_t p = syscall(SYS_fork);
    if (p == 0) { unsetenv("LD_PRELOAD"); execl("/bin/sh", "sh", "-c", getenv("FAULT_CMD"), (char *)0); _exit(127); }
    int s; while (syscall(SYS_wait4, p, &s, 0, 0) < 0 && errno == EINTR) {}
    return 0;
  }
  if (how == FAIL) { errno = EIO; return 1; }
  return 0;
}

static const char *name(int fd, char *out) {
  char p[40]; snprintf(p, sizeof p, "/proc/self/fd/%d", fd);
  int n = syscall(SYS_readlink, p, out, 511);
  out[n < 0 ? 0 : n] = 0;
  return out;
}
static int regular(int fd) { struct stat s; return syscall(SYS_fstat, fd, &s) == 0 && (S_ISREG(s.st_mode) || S_ISDIR(s.st_mode)); }
static int look(const char *a) { if (at == -2) setup(); return at >= 0 && reads && a && strstr(a, "objects"); }
#define REAL(f) static __typeof__(f) *real; if (!real) real = dlsym(RTLD_NEXT, #f)

int rename(const char *a, const char *b) { REAL(rename); return fault("rename", a, b, 0) ? -1 : real(a, b); }
int renameat(int x, const char *a, int y, const char *b) { REAL(renameat); return fault("renameat", a, b, 0) ? -1 : real(x, a, y, b); }
int link(const char *a, const char *b) { REAL(link); return fault("link", a, b, 1) ? -1 : real(a, b); }
int linkat(int x, const char *a, int y, const char *b, int f) { REAL(linkat); return fault("linkat", a, b, 1) ? -1 : real(x, a, y, b, f); }
int unlink(const char *a) { REAL(unlink); return fault("unlink", a, 0, 0) ? -1 : real(a); }
int unlinkat(int x, const char *a, int f) { REAL(unlinkat); return fault("unlinkat", a, 0, 0) ? -1 : real(x, a, f); }
int rmdir(const char *a) { REAL(rmdir); return fault("rmdir", a, 0, 0) ? -1 : real(a); }
int mkdir(const char *a, mode_t m) { REAL(mkdir); return fault("mkdir", a, 0, 1) ? -1 : real(a, m); }
int ftruncate(int fd, off_t n) { REAL(ftruncate); char s[512]; return fault("ftruncate", name(fd, s), 0, 0) ? -1 : real(fd, n); }
int fsync(int fd) { REAL(fsync); char s[512]; return fault("fsync", name(fd, s), 0, 0) ? -1 : real(fd); }
int fdatasync(int fd) { REAL(fdatasync); char s[512]; return fault("fdatasync", name(fd, s), 0, 0) ? -1 : real(fd); }
ssize_t write(int fd, const void *p, size_t n) { REAL(write); char s[512]; if (regular(fd) && fault("write", name(fd, s), 0, 1)) return -1; return real(fd, p, n); }
ssize_t pwrite(int fd, const void *p, size_t n, off_t o) { REAL(pwrite); char s[512]; if (fault("pwrite", name(fd, s), 0, 1)) return -1; return real(fd, p, n, o); }
int open(const char *a, int f, ...) { REAL(open); va_list v; va_start(v, f); mode_t m = (f & O_CREAT) ? va_arg(v, mode_t) : 0; va_end(v); if (((f & O_CREAT) || look(a)) && fault(f & O_CREAT ? "create" : "open", a, 0, f & O_CREAT)) return -1; return real(a, f, m); }
int openat(int d, const char *a, int f, ...) { REAL(openat); va_list v; va_start(v, f); mode_t m = (f & O_CREAT) ? va_arg(v, mode_t) : 0; va_end(v); if (((f & O_CREAT) || look(a)) && fault(f & O_CREAT ? "create" : "open", a, 0, f & O_CREAT)) return -1; return real(d, a, f, m); }
DIR *opendir(const char *a) { REAL(opendir); if (look(a) && fault("opendir", a, 0, 0)) return 0; return real(a); }
