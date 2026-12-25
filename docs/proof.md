# Proof

This page is for deciding whether to trust bgit with your work: what was wrong, how it was looked for, what still differs from Git and what nobody has tried.

- **Versions 0.2.0 to 0.2.3 can lose work. Do not use them.** They were announced as safe, and they were not.
- What was found has since been fixed on `main`, and the last reviewer found nothing left there that loses work where Git would have kept it. [The statement is below](#what-the-last-reviewer-said).
- No drive has really lost power in these checks, and none of them ran on ext4, a common disk format on Linux. [What was never tried](#never-tried) has the rest.
- Where bgit cannot do what Git does, it should refuse and touch nothing. The [known differences](#known-differences) are where it does something else.

## What was wrong, and is fixed

The first review, on 2026-12-24, showed 15 ways in which 0.2.3 lost or damaged work, and suspected one more, which was real. Later reviews found more of the same kind, most of it in code those versions share. The worst first:

1. **`gc` deleted commits.** In a repository with a pack marked `.keep` it could delete the only copy of a commit, and then say that every version was still there.
2. **Files outside the folder were deleted or written.** `restore` and `switch` followed a linked folder out of the repository. A branch made by somebody else could write above your folder, or plant a hook that then ran.
3. **Edits were overwritten.** `switch` replaced edited files marked `skip-worktree` or `assume-unchanged`. `restore -- ''`, as an empty shell variable gives, put back every file. A staged file could be dropped by a change of branch.
4. **Commits were made without their files.** `add` of more than 100 files on a full disk said it had worked and saved nothing. A commit could lose files if `git gc` or `git repack` ran while the editor was open.
5. **Commits were damaged or wrong.** When a file became a folder, both stayed in the commit. A folder that could not be read was recorded as deleted. On a Mac, renaming `f` to `F` tracked both.
6. **Git's locks were taken too late or taken away.** A Git working at the same moment could lose what it had staged or committed.
7. **Branches were moved or deleted.** `fetch` could overwrite a local branch, one `+` in a push forced every branch in it, and branches in use in another worktree could be deleted.
8. **Settings were skipped or erased.** One letter that was not UTF-8 could cost you most of `.git/config`. A push could go to a server your settings had turned away from, and a commit could go unsigned when signing was on.
9. **An incomplete copy was accepted.** `clone` and `fetch` could take a history with a piece missing, and no later fetch would mend it.
10. **"Committed" was said too early.** In a recording of what had reached the disk, a power cut could leave an index Git cannot read, or a branch at its old version.
11. **Some output was wrong.** Every error in a terminal ended with exit code 0. `log .`, `--since=today` and `show -m` gave other answers than Git, and `show` crashed on a merge of 64 parents.

Some repairs brought new faults. One could make `gc` delete everything, and was on `main` for an hour and a half. None of those was in a release, and the reviews that followed went looking for them.

## How it was tested

Sixteen independent reviews in two days were asked to break bgit and to show every finding with a command. The reviewers were AI models, as the author was. None had made the repairs it checked. The first came from another company than the author. The later ones were the same model that first wrote bgit, so they are fresh eyes on the repairs, less so on the design. No outside person has reviewed it yet.

Git 2.56 on Linux and Apple's Git 2.54 on a Mac worked beside bgit, on made-up repositories and copies of public ones. The Linux disks were btrfs and memory. The Mac disks were APFS and HFS+, with disk images of ExFAT and FAT32.

**Is work kept?**

| What was tried | What happened |
| --- | --- |
| The same steps through both programs in twin repositories, comparing files, index, branches, reflog and output (`tools/twins`) | 1,417 of 1,417 on Linux and 1,392 of 1,392 on a Mac the same, or refused where a refusal is expected |
| Commands killed at random (`tools/kill`) | 218 and 222 kills in two runs, nothing lost |
| Commands that write to the folder stopped partway, or out of disk space: 30,464 cases | No text lost, and the next command could go on |
| Ctrl-C at random moments, 903 times | No lock left, and all 592 commits said to be made were there |
| Three bgit and one Git committing at once, half of the bgit runs interrupted | All 3,326 commits there |
| `gc` killed, failed or out of space at each step (1,962 runs), or with a Git command inside it (1,751 runs) | Nothing missing |
| `gc` of the Linux kernel, 12.2 million pieces, once, on an earlier build | Every piece kept |
| A power cut on a Mac, by copying a disk image at 582 moments during 21 commands | Every repository whole, and everything said to be done was there |
| A power cut on Linux, by replaying only what each command had flushed, 48 commands | After the repairs, everything said to be done was there, except the last reflog line |
| The server for an hour with mixed programs, 10 restarts and 6 kills | All 3,943 confirmed versions there |
| Files, addresses and branches made to do harm | 221 checks safe, none unsafe |
| 7,500 damaged or odd packs | What Git took, bgit took with the same content or refused. Two that Git refuses were taken, and are now refused |

**Is the output the same?**

- `tools/compare` runs 59 commands through both and compares every byte. On git/git, with 83,000 commits, 59 of 59 are the same.
- The review of `log`, `show`, `diff`, `blame` and `rev-list` compared 108,000 commands on 12 public projects and found about 20 causes of a different answer. Each is now fixed or refused.
- After that, 39,386 everyday commands gave 22,040 answers the same, 14,794 refusals, 2,552 that stop in both programs and none that differed. Nor did any of 10,260 random ones. **More than a third were refused:** bgit still lacks many of Git's options.
- The same reviewer is checking those repairs again. Until that is done, only those who made them have confirmed them.
- With `histogram`, `patience` and `minimal`, 114,542 file diffs from five public projects are the same with each. So are 104,000 commit diffs with moved lines in color.
- The text after `@@` is the same for all 28 languages Git 2.56 knows, on 100,000 made-up lines for each and in the history of 40 projects.

You can run all of this on your own repositories. [CONTRIBUTING.md](../CONTRIBUTING.md#prove-it) says how.

## What the last reviewer said

About everything that writes, on 2026-12-25, at commit [`9f04033`](https://github.com/wlkr-si/bgit/commit/9f04033). The server it speaks of is one that still runs version 0.1.0.

> **I have nothing left that loses work where Git would have kept it.** On a computer's own disk, kills, Ctrl-C, full disks, many programs at once and power cuts simulated from recordings of what was flushed took no commit that bgit said was made. No drive really lost power. A power cut can take the last line of the log, as with Git. On disks without hard links, such as ExFAT and FAT32 sticks, bgit leaves a lock behind after a `kill -9` more often than Git does, and names the file to delete; deleting it after a killed `commit -a` can make the next commit undo that change, as with Git, and the text stays in the history. In a rare moment there bgit can also make a Git command that runs beside it fail; no work was lost when it did. 0.3.0 may be released, and it may take over the server.

## What can still go wrong

- **A power cut can take the last line of the reflog,** as with Git. After `commit --amend` that can leave the replaced version without a name, and Git's own tidying may later remove it. A commit made by Git just before one by bgit is only as safe as Git left it.
- **USB sticks and other ExFAT or FAT disks.** They have no hard links, so after a `kill -9` bgit cannot prove that a lock is its own. It leaves it and names the file to delete. Of 120 commits killed at random, 54 on ExFAT and 64 on FAT32 left one, against 22 and 36 with Git. On other disks bgit clears its own locks.
- **Huge files need memory.** Git streams large files and bgit holds them. Adding five new files of 1.1 GB took 2.1 GB of memory against Git's 11 MB, and cloning five such files took 1.2 GB against 16 MB. Over plain `http` the whole answer is held as well. Files over 2 GiB are refused.
- **Some things are slower than in Git.**
  - Asking for a few results, such as `log -5 -- PATH` or `blame -L`: up to 13 times in [the table below](#where-bgit-is-slower).
  - Small commits, because bgit waits for the disk before it says "committed" and Git mostly does not. On a Mac, `commit` after `add` took 41 ms against 25, and `commit -a` of one file 50 ms against 26.
  - Changing branch on Linux with btrfs, about twice on a busy machine. Each file is written inside `.git` and moved into place, so a kill leaves no half-written file.
  - `gc` when the cores are busy. On git/git it took 3.9 s against 6.5 s, but 24 s of processor against 7 s.
- **`gc` beside other tidying.** When several Git tidyings overlap, Git can lose history to itself. With `bgit gc` beside them that happened in 1 of 160 hard runs, with `git gc` in 18 of 90, and with neither in 0 of 160.
- **An edit in the very instant `switch` replaces that file** is lost, as with Git.
- **Two machines or containers with the same host name** sharing one folder on a disk without working file locks can stop each other's commands. With different names, bgit leaves the other's locks alone.
- **A server that lists branches without end** fills the memory of the machine asking, as it does with Git.

## Never tried

- A drive that really loses power. Recordings and disk images stood in for it.
- A real USB stick or outside drive. Disk images stood in for them.
- ext4, ExFAT and FAT on Linux, and disks reached over a network.
- Windows, and Linux on ARM.
- Editors and other tools that call `git`, with bgit in its place.
- The server for more than an hour of steady use, or over a real slow line.
- `gc` on something as large as the kernel with the present build.

## Known differences

Refusals are bgit's own words and exit codes. A few have the wrong words: `:/text` is called not found, and the full path of a file in the folder is called outside the repository. What it refuses is in the [README](../README.md#what-it-leaves-out). Here is where it goes on and does something else than Git 2.56.

**What is printed**

- `gc` says what it packed. `clone` of a folder leaves out the last line, `done.`
- With a path, an excluded version and commit dates that run backwards, `log` and `rev-list` can list a commit more or fewer: 4 of 12,800 random ranges.
- In color, a blank line added at the end of a file can be marked as a mistake where Git leaves it alone, and a hunk heading that ends in a carriage return and a vertical tab is colored one byte further.
- C# hunk headings can differ on rare characters, such as superscript digits.
- bgit speaks English, as Git does in the C locale. In another language Git on Linux translates its words, month and day names and relative dates, and bgit does not, so `%a`, `%A`, `%b`, `%B`, `%h`, `%p` and `%r` in a date can differ too. Apple's Git is always English. `%c`, `%x` and `%X` are refused outside the C locale.
- A rename of a file that `.gitattributes` marks `-diff` or `binary` is scored as text: where only CRLF became LF, bgit can show a rename that Git does not.
- A damaged commit, with a date before 1970 or a broken author line, can be printed with other dates.
- In color, a hunk heading that starts with a no-break space can get a color code that Git leaves out.
- `status -z --long` answers, where Git refuses the pair.
- On a terminal, the code that clears the line comes after a server's words, not before.
- On a Mac, on a branch that holds two names the disk takes for one, `switch` can list the changed files differently.
- `fetch.output=compact`, `merge.stat=compact`, `color.advice`, `branch.sort` and `column.ui` for `branch` are ignored. The commit editor opens without Git's list of what is staged.

**What is done**

- A push in which one name is rejected sends nothing. Git sends the others.
- An amend that changes nothing, within a second of the commit, writes a reflog line that Git leaves out.
- `gc` never removes anything, and packs what nothing points to as well.
- When an ignore or attributes list is there but cannot be read, commands that would store or write by it refuse. Git often warns and goes on. `log` and `show` go on and say nothing.
- A hook that is not executable is skipped, as in Git, but without Git's hint.
- On a Mac, `restore` keeps the folder's spelling of a name, `Foo` for a saved `foo`. Git also changes the spelling.
- Where a link stands in a submodule's place, `status` answers and Git stops.
- `fetch`, `pull` and a `file://` clone from another person's folder need `safe.directory`, and are refused when that folder holds a link among its pieces.
- With a failing disk or an unreadable `HEAD`, a command can say that nothing was changed after its work was done. Nothing was broken in 7,056 such runs, and none said it had worked when it had not.
- A `branch -m` killed at one step leaves the branch's reflog aside until the next bgit command puts it back.

**Other versions of Git**

- Apple's Git 2.54 prints one more digit of each id in `blame`, reads `today` in `--since` as this moment, not midnight, and has fewer and older rules for hunk headings.
- Git 2.53 and earlier can show more changed lines with `histogram`.
- Git 2.98 has another hint in `status` during a merge, and leaves out some tags in a `clone` of a folder with `--single-branch` or `--depth`.

## Speed

The Linux kernel, 1,530,967 commits in a 6.7 GB pack. The repository was already in memory, git and bgit took turns, and each number is the middle run. `tools/bench` prints these tables.

**Six cores** (Intel i5-9500T, 2019, Git 2.56.0), 3 runs:

| | git | bgit | | git with a commit-graph | bgit with a commit-graph | |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `log` | 17,825 ms | 3,440 ms | 5.2x | 17,885 ms | 2,327 ms | 7.7x |
| `log --oneline` | 13,221 ms | 3,332 ms | 4.0x | 13,398 ms | 2,236 ms | 6.0x |
| `rev-list --count HEAD` | 11,016 ms | 1,949 ms | 5.7x | 924 ms | 290 ms | 3.2x |
| `log --author=torvalds` | 16,045 ms | 3,544 ms | 4.5x | 15,006 ms | 2,154 ms | 7.0x |
| `log -S mutex_lock v6.0..v6.1` | 5,572 ms | 1,951 ms | 2.9x | 4,643 ms | 1,260 ms | 3.7x |
| `log --stat -2000` | 1,006 ms | 217 ms | 4.6x | 1,073 ms | 220 ms | 4.9x |
| `log -p -2000` | 1,343 ms | 226 ms | 6.0x | 1,434 ms | 243 ms | 5.9x |
| `log -- MAINTAINERS` | 6,434 ms | 2,078 ms | 3.1x | 3,141 ms | 618 ms | 5.1x |
| `log -- kernel/sched` | 1,785 ms | 1,821 ms | 1.0x | 1,142 ms | 275 ms | 4.2x |
| `diff --stat v6.0 v6.1` | 2,586 ms | 541 ms | 4.8x | 2,583 ms | 549 ms | 4.7x |
| `diff v6.0 v6.1` | 4,444 ms | 591 ms | 7.5x | 4,371 ms | 593 ms | 7.4x |
| `blame MAINTAINERS` | 44,365 ms | 15,910 ms | 2.8x | 41,413 ms | 14,495 ms | 2.9x |
| `status` | 151 ms | 68 ms | 2.2x | 156 ms | 72 ms | 2.2x |
| `show HEAD` | 110 ms | 96 ms | 1.1x | 112 ms | 95 ms | 1.2x |
| `log -20` | 5.5 ms | 8.1 ms | 0.7x | 5.9 ms | 5.7 ms | 1.0x |

**Sixteen threads** (Intel Xeon X5570, 2009, Git 2.43.0), 5 runs:

| | git | bgit | | git with a commit-graph | bgit with a commit-graph | |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `log` | 33,736 ms | 3,255 ms | 10.4x | 33,167 ms | 2,150 ms | 15.4x |
| `log --oneline` | 24,810 ms | 3,053 ms | 8.1x | 23,824 ms | 1,938 ms | 12.3x |
| `rev-list --count HEAD` | 17,098 ms | 1,664 ms | 10.3x | 2,643 ms | 423 ms | 6.3x |
| `log --author=torvalds` | 25,792 ms | 3,085 ms | 8.4x | 24,121 ms | 1,931 ms | 12.5x |
| `log -S mutex_lock v6.0..v6.1` | 10,074 ms | 2,365 ms | 4.3x | 8,665 ms | 1,229 ms | 7.1x |
| `log --stat -2000` | 2,034 ms | 284 ms | 7.2x | 2,112 ms | 235 ms | 9.0x |
| `log -p -2000` | 2,551 ms | 289 ms | 8.8x | 2,545 ms | 241 ms | 10.6x |
| `log -- MAINTAINERS` | 10,657 ms | 1,901 ms | 5.6x | 5,352 ms | 706 ms | 7.6x |
| `log -- kernel/sched` | 2,979 ms | 1,591 ms | 1.9x | 1,870 ms | 355 ms | 5.3x |
| `diff --stat v6.0 v6.1` | 5,457 ms | 597 ms | 9.1x | 5,485 ms | 594 ms | 9.2x |
| `diff v6.0 v6.1` | 8,082 ms | 623 ms | 13.0x | 8,086 ms | 641 ms | 12.6x |
| `blame MAINTAINERS` | 76,206 ms | 13,441 ms | 5.7x | 77,096 ms | 12,564 ms | 6.1x |
| `status` | 231 ms | 79 ms | 2.9x | 235 ms | 81 ms | 2.9x |
| `show HEAD` | 153 ms | 133 ms | 1.2x | 161 ms | 134 ms | 1.2x |
| `log -20` | 7.5 ms | 8.6 ms | 0.9x | 8.2 ms | 7.7 ms | 1.1x |

### Where bgit is slower

A command that stops after a few results can take several times as long as Git. The same kernel without a commit-graph, sixteen threads (AMD Ryzen AI 7 PRO 450), Git 2.56.1, 5 runs, with a load of 6 to 13 from other work:

| | git | bgit |
| --- | ---: | ---: |
| `log -20` | 4 ms | 6 ms |
| `log -p \| head -100` | 3 ms | 10 ms |
| `log --oneline \| head -5` | 3 ms | 25 ms |
| `log --author=torvalds --oneline -20` | 4 ms | 8 ms |
| `log --author=Greg -5` | 111 ms | 933 ms |
| `log -S mutex_lock --oneline -5` | 82 ms | 103 ms |
| `log --oneline -5 -- MAINTAINERS` | 4 ms | 33 ms |
| `log --oneline -5 -- drivers/net` | 12 ms | 47 ms |
| `log --oneline -5 -- kernel/sched/core.c` | 17 ms | 32 ms |
| `log --oneline --no-merges -10 -- mm` | 20 ms | 46 ms |
| `log --oneline -20 -- '*.rst'` | 36 ms | 483 ms |
| `log --oneline -5 -- '*/Kconfig'` | 41 ms | 216 ms |
| `log --oneline -3 -- arch/alpha/kernel/time.c` | 410 ms | 1,089 ms |
| `blame -L 1,10 README` | 502 ms | 1,061 ms |
| `blame -L 100,120 kernel/sched/core.c` | 1,292 ms | 1,855 ms |

### Writing

On the six cores, 3 runs:

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `add -A` on the whole kernel source, 98,249 files, in a new repository | 24,204 ms | 3,416 ms | 7.1x |
| `commit` of all of it | 683 ms | 160 ms | 4.3x |
| Size of `.git` afterwards | 726 MB | 345 MB | |
| `gc` on git/git from six packs, 414,729 pieces | 12,692 ms | 8,077 ms | 1.6x |
| Size of its packs afterwards | 230 MB | 208 MB | |
