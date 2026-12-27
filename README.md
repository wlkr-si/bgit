# bgit

> [!WARNING]
> **Do not use bgit on work you care about, and do not run it beside other repositories you care about.** A review on 2026-12-25 found that 0.3.0 can still lose work: `restore` run inside a folder with brackets in its name can overwrite a file in another folder, some mistyped `checkout`, `switch` and `branch` commands go ahead where Git refuses, and `snapshot` can delete repositories next to its target. [All of it is listed](docs/proof.md#what-is-wrong-in-030). Every download is withdrawn until it is fixed and checked again.

bgit runs many of Git's commands in the repositories you already have, and splits the big reading jobs between your cores. For the commands and options it knows, it prints what Git 2.56 prints, in English and apart from the [known differences](docs/proof.md#known-differences); for the rest it [stops and says so](#what-it-leaves-out). It does not have every command or flag yet, `merge` and `stash` among them. For those you use `git` in the same folder. It is written in [Blood](https://github.com/anomalyco/blood) and never calls `git`.

```sh
bgit log --stat -- drivers/net        # history, one path at a time
bgit log -S mutex_lock --oneline      # commits that added or removed some text
bgit blame HEAD -- MAINTAINERS        # who last changed each line
bgit diff v6.0 v6.1 --stat            # what changed between two versions
bgit status                           # what is not committed
bgit clone git@github.com:you/project
```

## How much faster

The Linux kernel, 1.5 million commits, on a six-core Intel i5-9500T with Git 2.56 and bgit 0.3.0:

| | git | bgit | faster |
| --- | ---: | ---: | ---: |
| `log` | 18.1 s | 3.8 s | 4.7x |
| `log --oneline` | 13.3 s | 3.8 s | 3.5x |
| `rev-list --count HEAD` | 11.2 s | 1.9 s | 5.9x |
| `log --author=torvalds` | 16.2 s | 3.7 s | 4.4x |
| `log -S mutex_lock v6.0..v6.1` | 5.7 s | 2.1 s | 2.7x |
| `log -p -2000` | 1.45 s | 0.29 s | 4.9x |
| `log -- MAINTAINERS` | 6.9 s | 2.3 s | 3.0x |
| `log -- kernel/sched` | 1.9 s | 2.0 s | 1.0x |
| `diff v6.0 v6.1` | 4.4 s | 0.66 s | 6.7x |
| `blame MAINTAINERS` | 44.9 s | 16.8 s | 2.7x |
| `status` | 150 ms | 69 ms | 2.2x |
| `log -20` | 5.8 ms | 9.8 ms | 0.6x |

Each is the middle of five runs, with the repository already in memory and no commit-graph file, which is how a new clone arrives. Git's commit-graph file helps both, and on most commands it helps bgit more: with one, `log -- kernel/sched` takes 0.30 s against 1.2 s. [bgit.wlkr.si](https://bgit.wlkr.si) shows 19.0 s and 4.0 s for `log`, because it replays a separate recording, in which each program writes to a file.

A command that stops after a few results can be far slower than Git, 45 times in the worst we have found: `log --oneline -100 -- tools` takes 1.8 s against 0.04 s. [Every number is here](docs/proof.md#speed), with where bgit is slower.

Adding the kernel's source, about 98,000 files, to a new repository takes 3.8 s against 24.1 s, with the same result.

On a small repository both take a few milliseconds and there is nothing to win.

`tools/bench REPOSITORY` times both on any repository on your machine.

Git does most of this work on one core. bgit reads the pack through memory, splits the work between cores and prints the answer in order. [docs/design.md](docs/design.md) explains how, including something Git does not do: indexing a pack from many places at once.

## The same answers

bgit prints the same bytes as Git, or a clear refusal: in English, for the commands and options it knows, and apart from the [known differences](docs/proof.md#known-differences). Reviews of `log`, `show`, `diff`, `blame` and `rev-list` compared more than 250,000 commands with Git 2.56 on Linux and Apple's Git 2.54 on a Mac while it was being fixed. If you find one that differs from those, it is a bug.

`tools/compare REPOSITORY` runs 59 commands through `git` and `bgit` and compares every byte. On git/git all 59 are the same. `tools/twins` runs more than 1,400 steps and checks through both and compares the files, the index, the branches and the reflog. `tools/kill` kills commands partway and checks that nothing is lost.

Versions 0.2.0 to 0.3.0 lost work all the same. [docs/proof.md](docs/proof.md) has what was wrong, how it was tested since, where the output still differs and what has not been tried.

## Install

There is no download at the moment: every version so far can lose work. If you have one, remove it.

To work on bgit you need [Blood 0.0.21](https://github.com/anomalyco/blood/releases/tag/v0.0.21) and Clang 16 or later:

```sh
git clone https://github.com/wlkr-si/bgit && cd bgit
tools/install        # builds it and puts it in ~/.local/bin
```

## Commands

| | |
| --- | --- |
| Look | `log` `show` `diff` `status` `blame` `rev-list` `grep` `shortlog` `describe` `reflog` |
| Ask | `rev-parse` `for-each-ref` `show-ref` `symbolic-ref` `tag` `ls-files` `ls-tree` `cat-file` `diff-tree` `diff-index` `diff-files` `name-rev` `config` `remote` `ls-remote` `var` `check-ignore` `check-attr` `check-ref-format` `check-mailmap` `count-objects` `whatchanged` |
| Merge | `merge` `rebase` `cherry-pick` `revert` `rerere` `merge-base` `merge-file` `merge-tree` |
| Change | `init` `clone` `add` `rm` `mv` `commit` `restore` `switch` `checkout` `branch` `clean` |
| Arrange | `tag` `config` `remote` `worktree` `notes` `reflog` |
| Patches | `format-patch` `apply` |
| Share | `fetch` `pull` `push` |
| Undo | `reset` `stash` |
| Tidy | `gc` |

For anything else, use `git` in the same folder. The two can take turns on one repository. When bgit meets a command, a flag or a kind of repository it does not know, it says so and changes nothing.

- **`gc` never removes a version.** It packs everything, reachable or not, into one pack, reads the new pack back and only then lets go of the old ones. It also writes the commit-graph file that `git` reads too.
- **`pull` fetches, then merges or rebases,** by the same flags and settings as Git, and asks which when you have not said. A merge or a rebase begun by `git` can be finished by bgit, and the other way round.
- **Your hooks run** where Git would run them: around `commit`, `switch`, `pull` and `push`.
- **`clone`, `fetch`, `pull` and `push`** use your own `ssh`, and `curl` for https. When a server wants a name and a password, bgit asks your credential helpers or `GIT_ASKPASS`, as Git does. It never asks at the terminal. A repository in a folder on this machine, or behind `file://`, is asked through bgit itself, so none of this needs Git to be installed. The other side of a push or a fetch can be bgit too, with `--upload-pack 'bgit upload-pack'` and `--receive-pack 'bgit receive-pack'`.

### What it leaves out

bgit stops at all of these, says so and touches nothing. Use `git` for them.

**What people meet first**

- **`submodule`, `am`, `range-diff`** and every other command that is not in the table above. bgit's own list of commands is `bgit commands`.
- **Moving `HEAD` by hand.** `symbolic-ref` only looks, and `ls-remote` reads only repositories on the same disk.
- **Patches:** changes to files that are not text in `format-patch` (`--no-binary` leaves them out), `format-patch --range-diff`, and `apply --3way` with `rerere` on.
- **Smaller things:** `clean -X` and `clean` with paths where Git would take a whole folder and more than was named, `reflog expire --stale-fix`, a pattern with an open `[` in `config`, and a path called `@` for `worktree`.
- **Looking:** `status -v`, `--submodule=diff`, `-m`, `rev-list --filter`, and `blame --ignore-rev` where the version it names changed lines that are shown.
- **Changing:** `add -p` and every other `-p` that asks piece by piece, `checkout -m`, `switch` and `restore` with `--recurse-submodules`, and `init --separate-git-dir` and `--shared`.
- **Merging and undoing:** `rebase --apply`, `merge -s resolve` and `-s subtree`, a merge of several branches that clash, a signed tag merged without `-m`, `reset -p`, `stash -p`, `stash export` and `import`, and an editor without a terminal unless `GIT_EDITOR` is set.
- **Sharing:** `pull --all` from several remotes at once, `clone --filter` and everything else about a partial copy, `push --signed`, bundle addresses, `git://` addresses, remote helpers such as `ext::`, and servers that only hand out files. `clone --recurse-submodules` works, and `fetch` and `pull` go into submodules as Git does by default. `pull --recurse-submodules` and `push --recurse-submodules=check` or `on-demand` stop.
- **Signing** when bringing back an old version: with `commit.gpgsign` on, `recover` stops. `commit` and `save` sign through your own `gpg`, `gpgsm` or `ssh-keygen`, as Git does.
- **Large file storage and other filters,** and `working-tree-encoding`. `clone` is the exception: it writes those files as they are stored and says how many.
- **While a conflict is open:** `diff` with `-C`, with a submodule in conflict that holds changes of its own, with a file in conflict that has other line endings than Git would write, and both sides at once (`--cc`) together with `-R`, `-W`, `-O`, `--relative`, `--word-diff` or `--ignore-blank-lines`.
- **Changing branch over a staged file** that would have to make way for a folder, or the other way round, and in a sparse checkout over a file Git does not know. Git goes on, and what was there is lost.
- **Patterns Git reads differently from one system to another,** in `--grep`, `--author` and `-G`: `\d`, `\w`, `\s`, `\b`, back references, a backslash inside `[ ]`, `[[:alpha:]]` and the other named groups (`[[:digit:]]` and `[[:xdigit:]]` work on Linux), and letters outside ASCII with `-i`. On a Mac, `-G` also stops at a changed line that is not UTF-8. `[0-9]` and `[A-Za-z_]` work everywhere.
- **Dates and formats it does not know in full,** such as `--since="last friday"` and `"a week ago"`. `today`, `"3 days ago"` and `"2020-07-01 12:00"` work. `%c`, `%x` and `%X` work only in the C locale.
- **Aliases that run a shell command** or start with an option such as `-c`. Your other aliases work.

**Kinds of repository**

- Making one in a folder that is itself a link, with `init`. The real path works.
- SHA-256 names, the `reftable` format, and changing anything where the index is a sparse one.
- Fetching into a partial clone.
- Replaced versions (`git replace`) and grafts. `fetch` and `push` work, and `pull` when a graft only changes older history.
- File, branch and tag names that are not UTF-8, commits in an encoding other than UTF-8, Latin-1, Latin-2 or Latin-9, and on a Mac new names spelled with separate accent marks.
- Files over 2 GiB, folders more than 200 deep, and the combined diff of a merge with more than 63 parents.

**Settings**

- `textconv`, your own diff drivers and external diff programs.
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

[Open an issue](https://github.com/wlkr-si/bgit/issues) with the command, what `git` printed and what `bgit` printed. bgit is young, and Blood is too: it is before 1.0 and a new release can break the build, so bgit pins one version.

Pull requests are welcome. [AGENTS.md](AGENTS.md) has the rules the code follows, for people and agents, and `tools/check` and `tools/compare` are the checks.

MIT. bgit is made by [WLKR.SI](https://wlkr.si) and is not an Anomaly project. It builds on Blood's own `git`, `walk`, `regex` and `http` packages, whose licence is in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md), as is the one for JGit, whose histogram comparing it follows.
