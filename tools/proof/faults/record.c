#define FUSE_USE_VERSION 31
#define _GNU_SOURCE
#include <fuse.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <dirent.h>
#include <errno.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/time.h>
#include <pthread.h>

static char base[4096];
static int logfd;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;

static char *real(const char *p, char *out) { snprintf(out, 8192, "%s%s", base, p); return out; }
static unsigned long long ino_of(const char *full) { struct stat s; return lstat(full, &s) ? 0 : s.st_ino; }
static void say(const char *op, const char *a, const char *b, unsigned long long ino, long long off, const char *data, size_t len) {
  char head[9000];
  int n = snprintf(head, sizeof head, "%s\t%s\t%s\t%llu\t%lld\t%zu\n", op, a ? a : "", b ? b : "", ino, off, len);
  pthread_mutex_lock(&lock);
  if (write(logfd, head, n) != n) abort();
  size_t done = 0;
  while (done < len) { ssize_t w = write(logfd, data + done, len - done); if (w <= 0) abort(); done += w; }
  pthread_mutex_unlock(&lock);
}
#define CHECK(x) do { if ((x) == -1) return -errno; } while (0)

static void *f_init(struct fuse_conn_info *c, struct fuse_config *cfg) { cfg->use_ino = 1; cfg->hard_remove = 1; cfg->entry_timeout = 0; cfg->attr_timeout = 0; cfg->negative_timeout = 0; return NULL; }
static int f_getattr(const char *p, struct stat *st, struct fuse_file_info *fi) { char r[8192]; if (fi) CHECK(fstat(fi->fh, st)); else CHECK(lstat(real(p, r), st)); return 0; }
static int f_access(const char *p, int m) { char r[8192]; CHECK(access(real(p, r), m)); return 0; }
static int f_readlink(const char *p, char *b, size_t n) { char r[8192]; ssize_t k = readlink(real(p, r), b, n - 1); CHECK(k); b[k] = 0; return 0; }
static int f_readdir(const char *p, void *buf, fuse_fill_dir_t fill, off_t off, struct fuse_file_info *fi, enum fuse_readdir_flags fl) {
  char r[8192]; DIR *d = opendir(real(p, r)); if (!d) return -errno; struct dirent *e;
  while ((e = readdir(d))) { struct stat st = {0}; st.st_ino = e->d_ino; st.st_mode = e->d_type << 12; if (fill(buf, e->d_name, &st, 0, 0)) break; }
  closedir(d); return 0;
}
static int f_mkdir(const char *p, mode_t m) { char r[8192]; CHECK(mkdir(real(p, r), m)); say("mkdir", p, 0, ino_of(r), 0, 0, 0); return 0; }
static int f_unlink(const char *p) { char r[8192]; CHECK(unlink(real(p, r))); say("unlink", p, 0, 0, 0, 0, 0); return 0; }
static int f_rmdir(const char *p) { char r[8192]; CHECK(rmdir(real(p, r))); say("unlink", p, 0, 0, 0, 0, 0); return 0; }
static int f_symlink(const char *to, const char *p) { char r[8192]; CHECK(symlink(to, real(p, r))); say("symlink", p, to, ino_of(r), 0, 0, 0); return 0; }
static int f_rename(const char *a, const char *b, unsigned int flags) { char x[8192], y[8192]; if (flags) return -EINVAL; CHECK(rename(real(a, x), real(b, y))); say("rename", a, b, 0, 0, 0, 0); return 0; }
static int f_link(const char *a, const char *b) { char x[8192], y[8192]; CHECK(link(real(a, x), real(b, y))); say("link", a, b, ino_of(y), 0, 0, 0); return 0; }
static int f_chmod(const char *p, mode_t m, struct fuse_file_info *fi) { char r[8192]; CHECK(chmod(real(p, r), m)); say("chmod", p, 0, ino_of(r), m, 0, 0); return 0; }
static int f_truncate(const char *p, off_t n, struct fuse_file_info *fi) {
  char r[8192]; struct stat s;
  if (fi) { CHECK(ftruncate(fi->fh, n)); fstat(fi->fh, &s); } else { CHECK(truncate(real(p, r), n)); lstat(r, &s); }
  say("truncate", 0, 0, s.st_ino, n, 0, 0); return 0;
}
static int f_utimens(const char *p, const struct timespec tv[2], struct fuse_file_info *fi) { char r[8192]; CHECK(utimensat(0, real(p, r), tv, AT_SYMLINK_NOFOLLOW)); return 0; }
static int f_open(const char *p, struct fuse_file_info *fi) {
  char r[8192]; int fd = open(real(p, r), fi->flags & ~O_APPEND); CHECK(fd); fi->fh = fd;
  if (fi->flags & O_TRUNC) { struct stat s; fstat(fd, &s); say("truncate", 0, 0, s.st_ino, 0, 0, 0); }
  return 0;
}
static int f_create(const char *p, mode_t m, struct fuse_file_info *fi) {
  char r[8192]; int fresh = access(real(p, r), F_OK) != 0; int fd = open(r, fi->flags & ~O_APPEND, m); CHECK(fd); fi->fh = fd; struct stat s; fstat(fd, &s);
  if (fresh) say("create", p, 0, s.st_ino, s.st_mode & 07777, 0, 0); else if (fi->flags & O_TRUNC) say("truncate", 0, 0, s.st_ino, 0, 0, 0);
  return 0;
}
static int f_read(const char *p, char *b, size_t n, off_t o, struct fuse_file_info *fi) { ssize_t k = pread(fi->fh, b, n, o); CHECK(k); return k; }
static int f_write(const char *p, const char *b, size_t n, off_t o, struct fuse_file_info *fi) {
  ssize_t k = pwrite(fi->fh, b, n, o); CHECK(k); struct stat s; fstat(fi->fh, &s); say("write", 0, 0, s.st_ino, o, b, k); return k;
}
static int f_statfs(const char *p, struct statvfs *v) { CHECK(statvfs(base, v)); return 0; }
static int f_release(const char *p, struct fuse_file_info *fi) { close(fi->fh); return 0; }
static int f_fsync(const char *p, int only, struct fuse_file_info *fi) { struct stat s; fstat(fi->fh, &s); say("fsync", 0, 0, s.st_ino, 0, 0, 0); return 0; }
static int f_fsyncdir(const char *p, int only, struct fuse_file_info *fi) { char r[8192]; say("fsyncdir", p, 0, ino_of(real(p, r)), 0, 0, 0); return 0; }

static const struct fuse_operations ops = {
  .init = f_init, .getattr = f_getattr, .access = f_access, .readlink = f_readlink, .readdir = f_readdir, .mkdir = f_mkdir,
  .unlink = f_unlink, .rmdir = f_rmdir, .symlink = f_symlink, .rename = f_rename, .link = f_link, .chmod = f_chmod, .truncate = f_truncate,
  .utimens = f_utimens, .open = f_open, .create = f_create, .read = f_read, .write = f_write, .statfs = f_statfs, .release = f_release,
  .fsync = f_fsync, .fsyncdir = f_fsyncdir,
};

int main(int argc, char **argv) {
  if (argc != 4) return 2;
  if (!realpath(argv[1], base)) return 2;
  logfd = open(argv[3], O_WRONLY | O_CREAT | O_APPEND, 0644);
  char *args[] = { argv[0], argv[2], "-f", "-s" };
  return fuse_main(4, args, &ops, NULL);
}
