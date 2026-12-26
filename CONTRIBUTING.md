# Contributing to bgit

Come in. bgit has plenty left to do, and the [open issues](https://github.com/wlkr-si/bgit/issues) say what, where in the code it goes and how to prove it. Start with a [good first issue](https://github.com/wlkr-si/bgit/labels/good%20first%20issue) if you like. Coding agents are welcome to do the work: point yours at [AGENTS.md](AGENTS.md) and an issue. bgit is made by [WLKR.SI](https://wlkr.si) with [Blood](https://github.com/anomalyco/blood), and is not an Anomaly project.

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
```

- bgit follows Git 2.56. Another `git` can differ in a few places on its own: with Git 2.55 and earlier, `blame` often shows ids one digit longer, and with Git 2.98 `tools/twins` ends `NOT PROVEN` on a few `status` and `clone` cases. [docs/proof.md](docs/proof.md#known-differences) lists them. If something differs, check `git --version` before the code.
- `tools/compare` only reads. Give it any repository with some history. [git/git](https://github.com/git/git) is a good one, with merges, renames and odd files.
- It compares what is printed to standard output, not exit codes or messages, so check those yourself.
- `tools/twins` and `tools/kill` make their own throwaway repositories. Run them when your change writes anything: files, the index, objects or branches. If your command is new, give it steps of its own: a file in `tools/proof/twins/`, where `$G` stands for `git` or `bgit`. `tools/twins FILE` runs just yours, and `tools/twins --slow` adds the long cases.
- `tools/faults` kills (`steps`), interrupts (`signals`) or cuts the power on (`power`) each writing command at every step. It needs Linux and a C compiler, no root; `power` also needs libfuse 3. `tools/faults --help` says what each part does.
- A speed claim comes from `tools/bench REPOSITORY` on a quiet machine, next to the numbers for `git`.

## Where things are

`core/` is the library, `view/` holds the six reading commands, `cli/` is the full command and `reader/` is a second one that only reads. [docs/design.md](docs/design.md) says how it works and why, and ends with a table of which file does what. A new flag for a reading command goes into the table in `view/words.blood` and into `view/look.blood`, once it and its pairs have been compared with Git. A setting goes into the table in `core/settings.blood`. A new command is listed in `git_command` in `cli/main.blood` and in `cli/guide.blood`.

A few rules the code follows, all in [AGENTS.md](AGENTS.md): pure Blood, never run `git` from the program, no comments and no prompts.

## Send it

Say on the issue that you are taking it, so two people do not. Then open a pull request with:

- what now works, and what still refuses
- the commands you ran and what they printed

Small is good. One flag done exactly is worth more than five done nearly. If you get stuck, or find bgit printing something `git` does not, [open an issue](https://github.com/wlkr-si/bgit/issues) with the command and both outputs.

bgit is MIT licensed, and so is what you send.
