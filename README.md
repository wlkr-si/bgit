# bgit

Git's everyday commands, written in [Blood](https://github.com/anomalyco/blood), with the big reading jobs split between your cores. bgit works in the repositories you already have, takes Git's own flags and prints what Git 2.56 prints. When it meets something it does not do, it [stops and says so](#what-it-leaves-out), and you use `git` in the same folder. It never calls `git` itself.

```sh
bgit log --graph --oneline            # history
bgit blame MAINTAINERS                # who last changed each line
bgit commit -am "Fix the lock"        # record a change
bgit rebase main                      # put your commits on top of another branch
bgit stash                            # put changes aside
bgit pull                             # fetch, then merge or rebase
```

**It is young.** The version before this one, 0.3.0, could lose work: `restore` could overwrite a file in another folder, and some mistyped commands went ahead where Git refuses. It was withdrawn the day it came out, and much of bgit has been rebuilt since. [docs/proof.md](docs/proof.md) says what was wrong, what was checked this time and what nobody has tried. Keep a copy of anything you cannot replace.

## How it compares with Git

Git has its own test suite. We put bgit in front of Git and ran it on Linux with Git 2.56.1. **Of the 32,333 checks that pass with Git, 32,191 pass with bgit in front.** bgit answered 104,207 of the calls itself and handed 13,625, about one in nine, to Git because it does not do them. So the first number says that bgit rarely gives a wrong answer, and the second how much it still leaves to Git. The 142 checks that differ are sorted by cause in the [known differences](docs/proof.md#known-differences).

Every merge of two branches in the histories of Git, Kubernetes and Linux was also done again with both programs: 201,662 merges, none different.

If you find something that differs and is not listed, it is a bug.

## How much faster

The Linux kernel, 1.5 million commits, on a six-core Intel i5-9500T with Git 2.56 and bgit 0.4.0:

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `log` | 19.9 s | 4.2 s | 4.7x |
| `log --oneline` | 14.9 s | 2.5 s | 6.0x |
| `log --graph --oneline -2000` | 14.7 s | 5.1 s | 2.9x |
| `log -p -2000` | 1.45 s | 0.30 s | 4.8x |
| `log -- MAINTAINERS` | 7.6 s | 2.5 s | 3.1x |
| `diff v6.0 v6.1` | 5.6 s | 1.4 s | 4.0x |
| `blame MAINTAINERS` | 45.3 s | 18.7 s | 2.4x |
| `add -A`, the kernel's source in a new repository | 24.1 s | 3.9 s | 6.3x |
| `merge-base v5.0 v6.1` | 3.2 s | 0.84 s | 3.8x |
| `status` | 150 ms | 74 ms | 2.0x |
| `grep mutex_lock` | 373 ms | 246 ms | 1.5x |
| `shortlog -sn v6.0..v6.1` | 1.05 s | 0.90 s | 1.2x |
| `log -- kernel/sched` | 2.2 s | 2.2 s | 1.0x |
| `log -20` | 5.7 ms | 7.5 ms | 0.8x |
| `log --oneline -100 -- tools` | 43 ms | 85 ms | 0.5x |

Each is the middle of five runs, with the repository already in memory and no commit-graph file, which is how a new clone arrives.

**Git is faster** at the last two: a short `log`, and the last hundred commits of one folder. A small merge on a disk is slower too, 12 ms against 4 ms with `merge-tree`, because bgit waits until what it wrote is on the disk. On a small repository both take a few milliseconds and there is nothing to win. [Every number is here](docs/proof.md#speed).

`tools/bench REPOSITORY` times both on any repository on your machine. [bgit.wlkr.si](https://bgit.wlkr.si) replays a recording of the same program, written to a file, so its times differ a little.

Git does most of this work on one core. bgit reads the pack through memory, splits the work between cores and prints the answer in order. [docs/design.md](docs/design.md) explains how, including something Git does not do: indexing a pack from many places at once.

## Check it yourself

```sh
tools/compare REPOSITORY     # 59 commands through git and bgit, every byte compared
tools/twins                  # the same changes through both, then files, index, branches and reflog compared
tools/kill                   # commands killed partway, checking that nothing is lost
```

## Install

```sh
brew install wlkr-si/tap/bgit
```

Or, on a Mac with Apple silicon and macOS 15 or later:

```sh
curl -fsSL https://github.com/wlkr-si/bgit/releases/latest/download/bgit-macos-arm64.tar.gz | tar -xz bgit
```

On 64-bit Intel or AMD Linux with glibc 2.34 or later, such as Ubuntu 22.04, Debian 12 or Red Hat 9:

```sh
curl -fsSL https://github.com/wlkr-si/bgit/releases/latest/download/bgit-linux-x86_64.tar.gz | tar -xz bgit
```

Either `curl` line leaves a single program, `bgit`. Move it somewhere on your `PATH`. The checksums are in `SHA256SUMS.txt` beside each [release](https://github.com/wlkr-si/bgit/releases/latest).

To build it yourself you need [Blood 0.0.21](https://github.com/anomalyco/blood/releases/tag/v0.0.21) and Clang 16 or later:

```sh
git clone https://github.com/wlkr-si/bgit && cd bgit
tools/install        # builds it and puts it in ~/.local/bin
```

## Commands

| | |
| --- | --- |
| Look | `log` `show` `diff` `status` `blame` `grep` `shortlog` `describe` `reflog` |
| Change | `init` `clone` `add` `rm` `mv` `commit` `restore` `switch` `checkout` `branch` `tag` `clean` |
| Merge | `merge` `rebase` `cherry-pick` `revert` `rerere` `merge-base` `merge-file` `merge-tree` |
| Undo | `reset` `stash` |
| Share | `fetch` `pull` `push` `remote` |
| Arrange | `config` `worktree` `notes` `gc` |
| Patches | `format-patch` `apply` |
| For scripts | `rev-list` `rev-parse` `for-each-ref` `show-ref` `symbolic-ref` `ls-files` `ls-tree` `cat-file` `diff-tree` `diff-index` `diff-files` `name-rev` `ls-remote` `verify-tag` `var` `check-ignore` `check-attr` `check-ref-format` `check-mailmap` `count-objects` `whatchanged` |

For anything else, use `git` in the same folder. The two can take turns on one repository. When bgit meets a command, a flag or a kind of repository it does not know, it says so and changes nothing.

- **`gc` never removes a version.** It packs everything, reachable or not, into one pack, reads the new pack back and only then lets go of the old ones. It also writes the commit-graph file that `git` reads too.
- **`pull` fetches, then merges or rebases,** by the same flags and settings as Git, and asks which when you have not said. A merge or a rebase begun by `git` can be finished by bgit, and the other way round.
- **Your hooks run** where Git would run them: around `commit`, `switch`, `pull` and `push`.
- **`clone`, `fetch`, `pull` and `push`** use your own `ssh`, and `curl` for https. When a server wants a name and a password, bgit asks your credential helpers or `GIT_ASKPASS`, as Git does. It never asks at the terminal. A repository in a folder on this machine, or behind `file://`, is asked through bgit itself, so none of this needs Git to be installed. The other side of a push or a fetch can be bgit too, with `--upload-pack 'bgit upload-pack'` and `--receive-pack 'bgit receive-pack'`.

### What it leaves out

bgit stops at all of these, says so and touches nothing. Use `git` for them.

**What people meet first**

- **`add -p`** and every other `-p` that asks piece by piece, in `commit`, `checkout`, `reset` and `stash`.
- **`submodule`, `bisect`, `am`, `range-diff`, `fsck`** and every other command that is not in the table above. `bgit commands` prints the list.
- **Large file storage and other filters,** `textconv`, your own diff drivers and `working-tree-encoding`. `clone` is the exception: it writes filtered files as they are stored and says how many.
- **`ls-remote` of a server.** It reads only repositories on the same disk.
- **Aliases that run a shell command** or start with an option such as `-c`. Your other aliases work.
- **Dates in words** such as `--since="last friday"` and `"a week ago"`. `today`, `"3 days ago"` and `"2020-07-01 12:00"` work.

Most of these are [pieces to take on](CONTRIBUTING.md#pieces-to-take-on).

**The rest**

- **Looking:** `status -v`, `log -m` and `--remerge-diff`, `--submodule=diff`, `rev-list --filter`, and `blame --ignore-rev` where the version it names changed lines that are shown.
- **Changing:** `checkout -m`, `switch` and `restore` with `--recurse-submodules`, `init --separate-git-dir` and `--shared`, `clean -X` and `clean` with paths where Git would take a whole folder and more than was named, and moving `HEAD` by hand with `symbolic-ref`.
- **Merging and undoing:** `rebase --apply`, `merge -s resolve` and `-s subtree`, a merge of several branches that clash, a merge driver that runs a program, a signed tag merged without `-m`, `stash export` and `import`, and an editor without a terminal unless `GIT_EDITOR` is set.
- **Sharing:** `pull --all`, `clone --filter` and everything else about a partial copy, `push --signed`, bundle addresses, `git://` addresses, remote helpers such as `ext::`, and servers that only hand out files. `clone --recurse-submodules` works, and `fetch` and `pull` go into submodules as Git does by default. `pull --recurse-submodules` and `push --recurse-submodules=check` or `on-demand` stop.
- **Patches:** changes to files that are not text in `format-patch` (`--no-binary` leaves them out), `format-patch --range-diff`, and `apply --3way` with `rerere` on.
- **Smaller things:** `reflog expire --stale-fix`, a pattern with an open `[` in `config`, a path called `@` for `worktree`, and `%c`, `%x` and `%X` in a date outside the C locale.
- **Signing** when bringing back an old version: with `commit.gpgsign` on, `recover` stops. `commit` and `save` sign through your own `gpg`, `gpgsm` or `ssh-keygen`, as Git does.
- **While a conflict is open:** `diff` with `-C`, with a submodule in conflict that holds changes of its own, with a file in conflict that has other line endings than Git would write or has a folder or a link in its place, and both sides at once, as plain `diff` shows them, together with `-R`, `-W`, `-a`, `-O`, `--relative`, `--word-diff`, `--ws-error-highlight` or `--ignore-blank-lines`.
- **Changing branch over a staged file** that would have to make way for a folder, or the other way round, and in a sparse checkout over a file Git does not know. Git goes on, and what was there is lost.
- **Patterns Git reads differently from one system to another,** in `--grep`, `--author` and `-G`: `\d`, `\w`, `\s`, `\b`, back references, a backslash inside `[ ]`, `[[:alpha:]]` and the other named groups (`[[:digit:]]` and `[[:xdigit:]]` work on Linux), and letters outside ASCII with `-i`. On a Mac, `-G` also stops at a changed line that is not UTF-8. `[0-9]` and `[A-Za-z_]` work everywhere.

**Kinds of repository**

- Making one in a folder that is itself a link, with `init`. The real path works.
- SHA-256 names, the `reftable` format, and changing anything where the index is a sparse one.
- Fetching into a partial clone.
- Replaced versions (`git replace`) and grafts. `fetch` and `push` work, and `pull` when a graft only changes older history.
- File, branch and tag names that are not UTF-8, commits in an encoding other than UTF-8, Latin-1, Latin-2 or Latin-9, and on a Mac new names spelled with separate accent marks.
- Files over 2 GiB, folders more than 200 deep, and the combined diff of a merge with more than 63 parents.

**Settings**

- External diff programs.
- `fetch.fsckObjects`, `core.sharedRepository`, `core.splitIndex`, `core.preferSymlinkRefs`, hooks named with `hook.NAME.event`, `push.negotiate`, `fetch.bundleURI`, `uploadpack.packObjectsHook`, `http.sslVersion` and `http.saveCookies`.
- Settings that change the output in a way bgit does not draw, such as `status.displayCommentPrefix`. bgit names the setting it stopped at.
- A settings file it cannot read the way Git would. Commands that write or send stop.

A few settings are ignored instead. They are in the [known differences](docs/proof.md#known-differences).

bgit does not check for forged SHA-1 collisions, as Git does. It has not been tried on Windows.

## Sync a folder through your own server

bgit is also a small private Git server and the commands to sync a folder through it, for someone with a few machines on [Tailscale](https://tailscale.com). There is no sign-in and there are no tokens: the server listens only inside Tailscale, and anything Tailscale lets in can read and write.

```sh
bgit init --server http://HOST:PORT/notes    # start keeping this folder
bgit save -m "What changed"                  # keep a version here
bgit send                                    # put it on the server
bgit receive                                 # bring newer versions here
bgit recover 1a2b3c4d notes.md               # bring an old version back
```

A forced change or a deleted branch keeps the version it replaced. [docs/server.md](docs/server.md) covers running it.

## For agents

`bgit skill` prints a short guide. `bgit commands --json` lists every command and exit code. A refusal ends with a code in brackets, such as `(conflict)`, and an exit code to match.

## Help

[Open an issue](https://github.com/wlkr-si/bgit/issues) with the command, what `git` printed and what `bgit` printed. Blood is before 1.0 and a new release can break the build, so bgit pins one version.

Pull requests are welcome, and [CONTRIBUTING.md](CONTRIBUTING.md) lists pieces to take on. [AGENTS.md](AGENTS.md) has the rules the code follows, for people and agents, and `tools/check` and `tools/compare` are the checks.

MIT. bgit is made by [WLKR.SI](https://wlkr.si) and is not an Anomaly project. It builds on Blood's own `git`, `walk`, `regex` and `http` packages, whose licence is in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md), as is the one for JGit, whose histogram comparing it follows.
