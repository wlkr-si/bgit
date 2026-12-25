# bgit

> [!WARNING]
> **Do not use bgit on work you care about yet.** A review on 2026-12-24 found that versions 0.2.0 to 0.2.3 can lose data: `gc` can delete commits when a repository has a pack marked `.keep`, and `restore`, `switch`, `add` and `commit` can overwrite unsaved work in some situations. The downloads are withdrawn until it is fixed and checked again.

bgit runs Git's everyday commands on every core of your machine. It takes `git`'s own flags, prints `git`'s own output and works in the repositories you already have, so for those commands it can stand in for `git`, on the command line and in tools that call it. It is written in [Blood](https://github.com/anomalyco/blood) and never calls `git`.

```sh
bgit log --stat -- drivers/net        # history, one path at a time
bgit log -S mutex_lock --oneline      # commits that added or removed some text
bgit blame HEAD -- MAINTAINERS        # who last changed each line
bgit diff v6.0 v6.1 --stat            # what changed between two versions
bgit status                           # what is not committed
bgit clone git@github.com:you/project
```

## How much faster

The Linux kernel, 1.5 million commits:

| | git | bgit | 6 cores | 16 threads |
| --- | ---: | ---: | ---: | ---: |
| `log` | 17.8 s | 3.4 s | 5.2x | 10.4x |
| `log --oneline` | 13.2 s | 3.3 s | 4.0x | 8.1x |
| `rev-list --count HEAD` | 11.0 s | 1.9 s | 5.7x | 10.3x |
| `log --author=torvalds` | 16.0 s | 3.5 s | 4.5x | 8.4x |
| `log -S mutex_lock v6.0..v6.1` | 5.6 s | 2.0 s | 2.9x | 4.3x |
| `log -p -2000` | 1.34 s | 0.23 s | 6.0x | 8.8x |
| `log -- MAINTAINERS` | 6.4 s | 2.1 s | 3.1x | 5.6x |
| `log -- kernel/sched` | 1.8 s | 1.8 s | 1.0x | 1.9x |
| `diff v6.0 v6.1` | 4.4 s | 0.59 s | 7.5x | 13.0x |
| `blame MAINTAINERS` | 44.4 s | 15.9 s | 2.8x | 5.7x |
| `status` | 151 ms | 68 ms | 2.2x | 2.9x |
| `log -20` | 5.5 ms | 8.1 ms | 0.7x | 0.9x |

The times are from a six-core desktop with Git 2.56. The last column is an older 16-thread server with Git 2.43. Each is the middle of several runs, with the repository already in memory and no commit-graph file, which is how a new clone arrives. Git's commit-graph file helps both, and on most commands it helps bgit more: with one, `log -- kernel/sched` takes 0.28 s against 1.1 s. [Every number is here](docs/proof.md#speed).

Adding the kernel's 98,249 files to a new repository takes 3.4 s against 24.2 s, and leaves 345 MB on the disk instead of 726 MB, with the same commit id.

The more cores, the bigger the gap. On a small repository both take a few milliseconds and there is nothing to win.

`tools/bench REPOSITORY` times both on any repository on your machine.

Git does most of this work on one core. bgit reads the pack through memory, splits the work between cores and prints the answer in order. [docs/design.md](docs/design.md) explains how, including something Git does not do: indexing a pack from many places at once.

## The same answers

`tools/compare REPOSITORY` runs 59 commands through `git` and `bgit` and compares every byte. On git/git and Blood all 59 are the same, down to `log -p` over 83,337 commits in full colour, and so is the whole `log` of the Linux kernel, 30 million lines. Commands that change things are checked step by step in twin repositories: the same commit ids, index, branches, reflog and files, with `git fsck` clean after each step. They were also killed partway hundreds of times, and no commit was lost. [docs/proof.md](docs/proof.md) has what was run, what it showed and what has not been tried.

## Install

```sh
brew install wlkr-si/tap/bgit
```

Or, on a Mac with Apple silicon and macOS 15 or later:

```sh
curl -fsSL https://github.com/wlkr-si/bgit/releases/latest/download/bgit-macos-arm64.tar.gz | tar -xz bgit
```

On 64-bit Intel or AMD Linux with glibc 2.34 or later:

```sh
curl -fsSL https://github.com/wlkr-si/bgit/releases/latest/download/bgit-linux-x86_64.tar.gz | tar -xz bgit
```

Either `curl` line leaves a single program, `bgit`. Move it somewhere on your `PATH`.

To build it yourself you need [Blood 0.0.21](https://github.com/anomalyco/blood/releases/tag/v0.0.21) and Clang 16 or later:

```sh
git clone https://github.com/wlkr-si/bgit && cd bgit
tools/install        # builds it and puts it in ~/.local/bin
```

## Commands

| | |
| --- | --- |
| Look | `log` `show` `diff` `status` `blame` `rev-list` |
| Change | `init` `clone` `add` `commit` `restore` `switch` `checkout` `branch` |
| Share | `fetch` `pull` `push` |
| Tidy | `gc` |

For anything else, use `git` in the same folder. The two can take turns on one repository. When bgit meets a command, a flag or a kind of repository it does not know, it says so and changes nothing.

- **`gc` never removes a version.** It packs everything, reachable or not, into one pack, reads the new pack back and only then lets go of the old ones. It also writes the commit-graph file that `git` reads too.
- **`pull` only brings a branch forward.** bgit does not merge or rebase.
- **Your hooks run** where Git would run them: around `commit`, `switch`, `pull` and `push`.
- **`clone`, `fetch` and `push`** use your own `ssh`. Public https addresses go through `curl`. Pushing over https needs a password, which bgit does not handle.

### What it leaves out

- Merging, rebasing, stashing, making tags, submodule updates, worktree commands, `log --graph`, `--follow` and word diffs.
- Aliases that start with `!`, which run a shell command, and aliases that start with an option of `git` itself, such as `-c`. Your other aliases work.
- Of the options before the command, `-C`, `-c`, `--git-dir`, `--work-tree`, `--no-pager` and `--no-optional-locks` work. `--git-dir` and `--work-tree` must name the repository bgit would find from that folder, or a bare one.
- Git's other ways of comparing text. When your settings ask for `histogram` or `patience`, `diff`, `show`, `blame` and `log -p` stop and name the setting.
- Commit signing. If `commit.gpgsign` is on, `bgit commit` stops and says so.
- `textconv`, other diff drivers and external diff programs. Where Git would use one, bgit stops.
- Settings it cannot carry out. Where Git would stop on a settings file, bgit stops too. A command that writes or sends also stops when a settings file cannot be read, a setting bgit reads is not UTF-8 text, an `includeIf` condition is one bgit does not know, `core.sharedRepository` is set, or hooks are named with `hook.NAME.event`.
- Settings that would change what is printed in a way bgit does not draw, such as `diff.orderFile` or `status.displayCommentPrefix`. The command stops and names the setting.
- A few settings are ignored, so the output differs from Git's: `fetch.output=compact`, `merge.stat=compact` and `color.advice`.
- Your own colors in `color.diff`, `color.decorate`, `color.grep`, `color.status` and `color.branch` are used, and moved lines are colored as Git colors them with `diff.colorMoved`, `diff.colorMovedWS` and their flags. Coloring the status headings (`color.status.header`, `color.status.branch`), `color.branch.plain` and `diff.wsErrorHighlight` stops instead.
- Git filters, such as large file storage, and `working-tree-encoding`. Where Git would run one, `switch`, `restore`, `pull`, `add`, `status`, `diff` and `blame` stop and touch nothing. `clone` writes those files exactly as they are stored and says how many.
- SHA-256 repositories, partial clones, and split or sparse indexes.
- History with replaced versions (`git replace`) or grafts. Every command but `fetch` and `push` stops; `pull` goes on with a graft that only changes history behind where you are.
- `branch.sort`, `column.ui` and `column.branch` only change how a list looks, and `bgit branch` does not follow them: one branch a line, by name.
- The commit editor opens without Git's list of what is staged and what is not.
- `fetch.all` with more than one remote, `fetch.pruneTags` when pruning, and `pull` with `pull.rebase` set while there are changes not committed. bgit stops.
- `log -m` and `show -m` without `--first-parent`, the combined diff of a merge with more than 63 parents, and `blame` on uncommitted lines while a merge is not finished.
- A date or a format letter bgit does not know in full. It takes `today`, `yesterday`, counts such as `3 days ago` and dates such as `2020-07-01 12:00`, and stops at words it would have to guess, such as `a week ago` or `last friday`.
- Commits written in an encoding other than UTF-8, Latin-1, Latin-2 and Latin-9. `log`, `show`, `rev-list` and `blame` stop where they would print one.
- In a sparse checkout, `switch`, `pull`, the long `status` and adding a new file.
- The long `status` during a rebase or `git am`.
- `branch` can list, make, delete and rename with `-m` and `-M`. Its other flags, such as `-u` and `--contains`, stop.
- Changing branch during a merge, rebase, cherry-pick or revert.
- Changing branch when a staged file would have to make way, when the other version would overwrite an ignored file, or when ignored files would have to be deleted to put a file where their folder is. Git carries on in some of these.
- `status` and `diff` when a submodule holds changes of its own.
- Folders more than 200 deep.
- File names that are not UTF-8, and new names spelled with separate accent marks on a Mac.
- Files over 2 GiB.
- Git's check for forged SHA-1 collisions. bgit uses plain SHA-1.
- Windows. It has not been tried.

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

`bgit skill` prints a short guide. `bgit describe --json` lists every command and exit code. A refusal ends with a code in brackets, such as `(conflict)`, and an exit code to match.

## Help

[Open an issue](https://github.com/wlkr-si/bgit/issues) with the command, what `git` printed and what `bgit` printed. bgit is young, and Blood is too: it is before 1.0 and a new release can break the build, so bgit pins one version.

Pull requests are welcome. [AGENTS.md](AGENTS.md) has the rules the code follows, for people and agents, and `tools/check` and `tools/compare` are the checks.

MIT. bgit is made by [WLKR.SI](https://wlkr.si) and is not an Anomaly project. It builds on Blood's own `git`, `walk`, `regex` and `http` packages, whose licence is in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
