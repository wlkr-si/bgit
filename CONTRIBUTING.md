# Contributing to bgit

Come in. bgit does most of an ordinary day with Git now, and there is plenty left. Take one of the [pieces below](#pieces-to-take-on) or an [open issue](https://github.com/wlkr-si/bgit/issues). Coding agents are welcome to do the work: point yours at [AGENTS.md](AGENTS.md) and a piece. bgit is made by [WLKR.SI](https://wlkr.si) with [Blood](https://github.com/anomalyco/blood), and is not an Anomaly project.

## The one rule

**The same bytes as Git, or a clear refusal.** Output that is nearly right is a bug. A flag or command that bgit does not know exits 2, and a repository, setting or file it does not handle exits 3. Both say so and change nothing. A half-finished feature is welcome as long as the other half still refuses.

And nobody's work may be lost. Try anything that writes on a made-up repository first.

## Set up

You need macOS 15 or later on Apple silicon, or Linux, with:

- `git`, `bash` and Python 3
- Clang 16 or later (on a Mac, the Xcode Command Line Tools)
- `curl`, and `diff` and `cmp` (the diffutils package, which some minimal systems lack)
- Blood 0.0.21. bgit pins this version, and a newer Blood may not build it.

This installs Blood 0.0.21 under `~/.blood` without changing which version you use elsewhere:

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version 0.0.21 --no-default
```

The installer ends by suggesting a change to your `PATH`. You do not need it here: the scripts in `tools/` find this version on their own.

Fork bgit on GitHub, then:

```sh
git clone https://github.com/YOUR-NAME/bgit && cd bgit
tools/check
```

`tools/check` fetches the packages, type checks, lints and builds `build/bgit`. The lint prints advice that is already there; it passes when the last line says `ok: built`.

## Prove it

There is no test suite. You run bgit beside `git` on real repositories and look at what each does.

```sh
tools/compare .                                  # 59 commands, every byte compared
tools/compare ../some-repo log --oneline -20     # or just one command of yours
tools/twins                                      # changes made through git and bgit in twin repositories
tools/kill                                       # commands killed partway, checking nothing is lost
tools/faults steps commit                        # one command broken at every single step (Linux)
tools/round ../some-repo                         # your last commit, built in a fresh clone, through all of the above
```

- bgit follows Git 2.56. Another `git` can differ in a few places on its own: with Git 2.55 and earlier, `blame` often shows ids one digit longer, and with Git 2.98 `tools/twins` ends `NOT PROVEN` on a few `status` and `clone` cases. [docs/proof.md](docs/proof.md#known-differences) lists them. If something differs, check `git --version` before the code.
- `tools/compare` only reads. Give it any repository with some history. [git/git](https://github.com/git/git) is a good one, with merges, renames and odd files.
- It compares what is printed to standard output, and whether both succeed. It does not compare messages, so check those yourself.
- `tools/twins` and `tools/kill` make their own throwaway repositories. Run them when your change writes anything: files, the index, objects or branches. If your command is new, give it steps of its own: a file in `tools/proof/twins/`, where `$G` stands for `git` or `bgit`. `tools/twins FILE` runs just yours, and `tools/twins --slow` adds the long cases. A check has to be able to fail: run it once with `--bgit` naming a program that does nothing.
- `tools/faults` kills (`steps`), interrupts (`signals`) or cuts the power on (`power`) each writing command at every step. It needs Linux and a C compiler, no root; `power` also needs libfuse 3. `tools/faults --help` says what each part does.
- `tools/round` runs `tools/check`, then the other checks side by side, and `compare` with `FRESH=1`. It prints how each ended and leaves the program and the logs in the folder it names. Point `TMPDIR` at memory if you can, with 3 GB free: `tools/faults` takes half as long there.
- A speed claim comes from `tools/bench REPOSITORY` on a quiet machine, next to the numbers for `git`.

## Pieces to take on

These are what people run into first. bgit refuses each of them today, so half a piece is welcome as long as the other half still refuses.

**Good first pieces**

| What | Where it goes |
| --- | --- |
| `ls-remote` of a server. bgit already asks a server for its branches when it fetches | `view/far.blood`, `cli/talk.blood` |
| `symbolic-ref HEAD refs/heads/NAME`, then `update-ref` | `view/refs.blood`, `core/refs.blood` |
| Dates such as `"a week ago"` and `"last friday"` | `core/when.blood` |
| `status -v` | `view/status.blood` |
| `log -m` | `view/words.blood`, `view/look.blood`, `core/combine.blood` |

**Larger ones**

| What | Where it goes |
| --- | --- |
| `add -p`, then `-p` in `reset`, `checkout`, `commit` and `stash`. The answers come on standard input, so it works without a terminal | `cli/add.blood`, `core/patch.blood` |
| `submodule`, starting with `status`, `init` and `update` | `cli/nested.blood`, `core/nested.blood` |
| `am`, which can use what `apply` and `format-patch` have | `core/mail.blood`, `core/sheet.blood`, `cli/mend.blood` |
| `bisect` | new |
| Filters, so that large file storage works | `core/attrs.blood`, `core/stage.blood`, `cli/weave.blood` |
| `textconv` and external diff programs | `core/patch.blood`, `view/diff.blood` |
| Aliases that run a shell command | `view/front.blood` |
| `clone --filter` and fetching a missing piece when it is needed | `cli/clone.blood`, `core/fetch.blood`, `core/vault.blood` |

**Where Git is faster**

| What | git | bgit | Where to look |
| --- | ---: | ---: | --- |
| `log --oneline -100 -- tools` in the Linux kernel | 43 ms | 85 ms | `core/same.blood`, `core/history.blood` |

And one that can mislead a script: `status` should write the file dates it has checked back into the index, as Git does, under the lock of the index and with its hook.

## Where things are

`core/` is the library, `view/` holds the commands that read, `cli/` is the full command and `reader/` is a second one that only reads. [docs/design.md](docs/design.md) says how it works and why, and ends with a table of which file does what. A new flag for `log`, `show`, `diff`, `status`, `blame` or `rev-list` goes into the table in `view/words.blood` and into `view/look.blood`, once it and its pairs have been compared with Git. A setting goes into the table in `core/settings.blood`. A new command is listed in `git_command` in `cli/main.blood` and in `cli/guide.blood`.

A few rules the code follows, all in [AGENTS.md](AGENTS.md): pure Blood, never run `git` from the program, no comments and no prompts.

## Send it

Say which piece you are taking, on its issue or in [a new one](https://github.com/wlkr-si/bgit/issues/new), so two people do not take the same. Then open a pull request with:

- what now works, and what still refuses
- the commands you ran and what they printed

Small is good. One flag done exactly is worth more than five done nearly. If you get stuck, or find bgit printing something `git` does not, [open an issue](https://github.com/wlkr-si/bgit/issues) with the command and both outputs.

bgit is MIT licensed, and so is what you send.
