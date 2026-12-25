# Proof

What was run, and what it showed. Standard `git` 2.56 worked beside bgit to check every result, with personal settings switched off. The repositories that were changed were made up. The numbers are what the commands printed from 2026-12-23 to 2026-12-25.

## The same output as Git

`tools/compare REPOSITORY` runs 59 commands through both programs and compares every byte. You can run it on any repository.

| Repository | Result |
| --- | --- |
| [git/git](https://github.com/git/git), 83,337 commits, including `log -p` over all of them | 59 of 59 the same |
| The same, with uncommitted, staged, renamed, binary and oddly named files | 59 of 59 the same |
| [anomalyco/blood](https://github.com/anomalyco/blood) | 59 of 59 the same |

- **Merges.** The combined patches of 3,000 merges in git/git match, in colour and with less context too, and so does `show` on 437 merges one at a time.
- **Colour.** The whole coloured history of git/git, `log -p --color=always`, is the same: 14.7 million lines, with whitespace mistakes marked by the project's own rules.
- **Random flags.** A throwaway script put several thousand random combinations of flags, versions and paths through both programs on three repositories. Each difference they turned up was fixed and the script run again. In the last round, 2,400 commands got 1,055 answers and 1,345 refusals of a flag bgit does not know. Three answers differed. What is still open from them is under known differences.
- **A second round on the reading commands.** Random flags and settings, piped and on a terminal, from subfolders and linked working folders, on nine repositories: a shallow one, ones with octopus merges, submodules, odd encodings and dates, one with a commit-graph, git/git, OpenSSL and the Linux kernel. Each difference was fixed or is now refused. The later rounds still turned up one or two in every few thousand commands: the last, of 2,700, found one, since fixed.
- **A third round, after a review of the reading commands.** The review ran 108,000 commands and found about 20 causes of a different answer. Each is fixed, or the command is now refused. After that, 39,000 commands on 16 repositories, covering aliases, date forms, options and settings people use, got 22,000 answers the same, 14,800 refusals and 2,600 that stopped in both, with none different. Neither did 5,100 random commands on 19 repositories.
- **Ranges and dates.** 12,800 random ranges with paths on made-up repositories, some with commit dates running backwards. 4 differ, all of those with dates backwards.
- **Moved lines.** With every mode of `diff.colorMoved` and `diff.colorMovedWS`, 104,000 commit diffs from flask, redis, django, git and the Linux kernel are the same, with 900,000 lines marked as moved. So are release diffs up to Linux v6.0 to v6.1, where Git takes three minutes and bgit two seconds, and 370,000 diffs of made-up files with repeated, moved and re-indented blocks, CRLF and no last newline, except where the same diff without moved colors also differs, listed under known differences.
- **Blame.** 190 files of git/git picked at random, through all their renames: the same.
- **The other ways of comparing.** With `histogram`, `patience` and `minimal`, `log -p` and `--numstat` over 39,832 commits of flask, redis, django, git and the Linux kernel are the same, 114,542 file diffs with each, and so are `show` on 900 merges and `blame` on 610 files. So are 360,000 diffs of made-up files with repeated and moved lines, CRLF and no last newline. `histogram` is as Git 2.54 and later print it; Git 2.53 and earlier can show more lines changed for the same edit.
- **Uncommitted work.** `diff` between a folder with uncommitted changes and 29 older versions, six ways each: 174 of 174 the same.
- **An older Git.** On a Mac with Apple's Git 2.54, 57 of 59 match on Blood. Both differences are `blame`, where older versions of Git print one more digit of each commit id.
- **The Linux kernel.** 20 commands match, including the whole `log` (30 million lines), `log -p` over 5,000 commits, `diff v6.0 v6.1` and `blame` on `MAINTAINERS`.

## The same changes as Git

Twin repositories take the same steps, one through each program. After each step the commit ids, index, branches, reflog, files and `status` are compared and `git fsck --full --strict` runs on both.

| | Steps | Result |
| --- | ---: | --- |
| `add` and `commit`: merges, renames, modes, links, odd names, ignore rules | 27 | The same, except the wording of one refusal |
| `switch`, `checkout`, `restore` and `branch` | 28 | The same, except the exit code of three refusals |
| `clone`, `fetch`, `push` and `pull` over ssh: tags, deletions, forced changes, a folder put back to an earlier state | 17 | The same |
| Hooks around `commit`, `switch`, `checkout` and `push` | 9 | The same |
| `clone` from GitHub over https, from folders, with `--depth 1` and with `-b TAG` | 7 | The same files, index, branches and settings |

- This repository was first pushed to GitHub with `bgit push`, over ssh.
- `.idx` and `.rev` files are identical, byte for byte, to the ones Git writes for Blood, git/git and the 6.7 GB Linux pack.
- Adding and committing the whole Linux source tree, about 98,000 files, gives the same commit id.
- `git commit-graph verify` accepts the commit-graph file bgit writes.

## Nothing is lost

Every command below was killed at a random moment, then `git` checked what was left.

| What was tried | Result |
| --- | --- |
| `add` and `commit`, 150 rounds, 114 killed partway | All 187 confirmed versions still there. The files were never touched and the next run finished the job |
| `switch`, 150 rounds, 74 killed partway | Running it again finished the job every time |
| `gc`, 150 rounds, 150 killed partway | None of 16,740 pieces lost. A killed run can leave an unused file behind, at worst a pack without its index |
| The server, 150 kills, 146 during a push | All 157 confirmed versions still there |
| `save` and `receive`, 150 rounds, 293 kills | All 157 confirmed versions still there, and both folders the same after the next run |

The same checks passed on macOS with 60 rounds of each.

These were run on the first version of the server, whose code has not changed since:

| What was tried | Result |
| --- | --- |
| 8 copies send at the same moment, 40 times | 40 winners, 280 told no, server always at the winner |
| The power is cut, simulated by copying the disk as the drive had it, 200 times | None of the confirmed pushes lost and nothing damaged. A file written without flushing was gone in all 200, so the test does see loss |
| Random histories with folders put back to earlier states, merges, deletions and wrong clocks | 300 histories and 6,441 partial fetches, no faults |
| 12 bad repository names, 12 bad branch names, 15 bad file lists and 22 broken or oversized messages | All refused |
| 6,000 messages damaged at random | The program did not stop and no repository was faulted. Memory peaked at 128 MB |

A second AI model reviewed that version for two things only: who can get in, and what could lose data. It found one serious bug, in which a folder that went back to an earlier state could be copied with files missing. That and the smaller faults it found were fixed, and it confirmed the fixes. Nobody has reviewed the newer Git commands in this way yet.

## The working folder and the list of tracked files

After a second review, on Linux against git 2.56.1. After every step the files, the whole list of tracked files, `status` and the cached trees in that list were checked.

| What was tried | Result |
| --- | --- |
| Every mix of committed, other version, staged and folder states of one name that can be a file, a folder or a link: 6,370 changes of branch, and 3,185 each of `restore`, `checkout` of paths, `switch -f` and `add` | The same as Git, or a refusal that touched nothing |
| Made-up trees with made-up files of ignore patterns, 15,000 of them, about 1.3 million paths | `status` and `add -A` the same |
| The same for `.gitattributes`, 17,500 of them | The same bytes stored by `add` and written by `restore` |

Where Git itself lets something go, bgit does the same:

- A file staged as new, then deleted from the folder, where the other version has a folder of that name: `switch` and `pull` drop the staged copy.
- `restore .` empties a file that is only marked with `add -N`.

Where Git carries on and bgit stops instead, touching nothing:

- A staged file that would be dropped or left beside a folder of the same name by a change of branch.
- Ignored files that would be overwritten by the other version, or deleted to put a file where their folder is.
- Unsaved files that `restore` or `checkout` would delete to put a file or a folder in their place.
- `status` and `diff` when a submodule has changes inside.

`switch`, `checkout`, `restore`, `add`, `status` and `branch` were also run through more than 400 made-up situations and every line they print was compared, on both output and error, with the exit code and what they left behind: the same as git 2.56.1, or a refusal that touched nothing. That run uses no settings of its own beyond the ones a situation names.

On a Mac, a saved file, link, folder or submodule was replaced by a file, link, folder or repository whose name differs only in capitals or accents, or not at all, and `status`, the kinds of `add`, `commit -a`, `restore` and `switch` were run on each: 640 cases. bgit did the same as Git or refused and touched nothing, apart from the two spelling differences listed under known differences.

A kill between writing the list of tracked files and moving `HEAD` leaves the new list beside the old `HEAD`, as a killed `git switch` does, and `status` then shows the difference as staged. Running the same command again finishes it.

## Repositories and servers made by somebody else

Made-up repositories, servers and addresses built to do harm were put in front of bgit. These were found and fixed:

- `switch` and `pull` wrote the names a branch held before checking them, so a branch could write above the folder or put a hook in `.git` and have it run.
- On a Mac, a link and a folder whose names differ only as `É` and `é` let files be written through the link, outside the folder.
- A server could name its branch so that `clone` wrote outside the repository.
- A config that includes itself, a `.gitattributes` or `.gitignore` linked to `/dev/zero`, and an attributes pattern with many stars used all the memory or never finished.
- A repository owned by another user was used, hooks and ssh command included. bgit now refuses it unless `safe.directory` allows it.
- Server messages could control the terminal, 200,000 nested folders crashed it, and `curl` read `[1-40]` in an address as forty addresses.

After the fixes, on Linux:

| What was tried | Result |
| --- | --- |
| 4,000 repositories, each with one file under `.git` or one ignore, attributes or mailmap file damaged at random | No crash, no hang, no run on memory |
| 1,500 damaged messages to the server | It kept answering, peak memory 74 MB, and `git fsck` passed |
| A 1 MB message that unpacks to 1 GB, sent to the server | Refused, peak memory 74 MB |

Two limits remain. The server holds each push in memory, up to 512 MB for each of 128 connections, with no limit on the total. A server that lists branches without end fills the memory of the machine asking, as it does with `git`.

## Copies and folders

A later review put made-up servers and folders in front of `clone`, `fetch` and `pull`. These were found and fixed:

- `clone` took a history with a piece missing and said nothing, and no later `fetch` could mend it.
- A folder owned by somebody else was cloned, sharing pieces its owner could still change, and a link planted among the pieces was copied.
- A server could redirect the second request and have it sent on to another address.
- A password in an address was written into `FETCH_HEAD`, and an address holding `#`, `;` or a space at its end read back differently.
- A server's words reached the terminal without `remote:` in front.
- The ownership rule refused settings Git accepts, and `safe.bareRepository` was ignored.

Three things are still worse or stricter than Git:

- bgit holds each file in memory while unpacking it, where Git streams large ones, so a clone needs at least as much memory as its largest file. Cloning a pack of 2 MB that holds one 1.9 GB file took 1.9 GB against Git's 11 MB. Files over 2 GiB are refused.
- Files over 32 MB are unpacked and written a few at a time: at most 512 MB of them together, or one larger file alone. A clone of five files of 1.1 GB peaked at 1.2 GB, where it used 3.3 GB before this limit and Git used 16 MB. Smaller files are unpacked on every core, so long chains of changes to middling files can still hold a few GB. What arrives over the network is mapped from the disk and counts too: eight files of 400 MB that do not compress away peaked at 1.6 GB, Git at 385 MB.
- `add` and `commit -a` share the same limit, and so do `status` and `diff` for large changed files. Adding five new files of 1.1 GB that do not compress peaked at 2.1 GB, where it passed 8 GB and was stopped before, and Git used 11 MB. Forty files of 60 MB took 0.8 GB against 5.2 GB before. It can be slower: six text files of 300 MB were added in 14 s, where it took 7 s before and Git took 22 s. `save` refuses files over 64 MB.
- `fetch`, `pull` and a `file://` clone from another person's folder are refused unless `safe.directory` names it, though Git allows them. So is any folder with a link among its pieces.
- Checking that a copy is whole makes a clone over a network slower than it was. It was still faster than `git clone` where tried, on a busy machine, so no figure is given here.

## Hunk headings

The text after `@@` in a patch comes from the diff driver `.gitattributes` names. bgit has all 28 that Git 2.56 has, written from what Git prints and compared with it on Linux, byte for byte:

| What was compared | Result |
| --- | --- |
| Made up lines, 100,000 for each driver, once in a UTF-8 locale and once in the C locale | The same |
| Distinct lines from real projects, between 2,800 and 403,000 for each driver | The same |
| `log -p` over the history of real projects, three context sizes | The same hunk headings everywhere. From 900 hunks for Fountain, which few projects use, to over 10,000 for most |

Git 2.54 as Apple ships it has no `swift` driver and an older `scheme` one, and reads spaces and bytes outside ASCII differently, so bgit matches the newer Git there.

A driver you define yourself is refused. Git takes the letters outside English that a C# name may hold from the system's tables, and bgit from its own, so the two can differ on rare characters such as superscript digits.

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

**Where bgit is slower.** A command that stops after a few results can take several times as long as Git. The same kernel without a commit-graph, sixteen threads (AMD Ryzen AI 7 PRO 450), Git 2.56.1, 5 runs, with a load of 6 to 13 from other work:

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

**Writing**, on the six cores, 3 runs:

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `add -A` on the whole kernel source, 98,249 files, in a new repository | 24,204 ms | 3,416 ms | 7.1x |
| `commit` of all of it | 683 ms | 160 ms | 4.3x |
| Size of `.git` afterwards | 726 MB | 345 MB | |
| `gc` on git/git from six packs, 414,729 pieces | 12,692 ms | 8,077 ms | 1.6x |
| Size of its packs afterwards | 230 MB | 208 MB | |

## Known differences

- `--since` and `--until` read dates as Git 2.56 does. Apple's Git 2.54 takes `today` to mean this moment rather than midnight, and before midday takes `yesterday noon`, or `noon` after a date, to be one day earlier.
- With a path and an excluded version, on history whose commit dates run backwards, `log` and `rev-list` can list a commit more or fewer than Git: 4 of 12,800 random ranges.
- On Linux with btrfs, changing branch is slower than Git, about twice on a busy machine. bgit writes each new file inside `.git` and then moves it into place, so a killed switch leaves no half-written or stray file, and btrfs does such a move slowly. It has not been timed on a quiet disk.
- In color, a blank line added at the end of a file can be marked as a mistake where Git leaves it alone: with `-U0`, one line in the last 20,000 commits of git/git, and in made-up files that end up holding nothing but blank lines.
- In color, a heading line of a hunk that ends in a carriage return and a vertical tab is colored one byte further than Git colors it. Seen only in made-up files.
- `status -z --long` answers, where Git refuses the pair.
- On a terminal, the code that clears the line comes after a server's words, as in Git 2.54. Git 2.56 puts it first.
- Refusals are bgit's own words and exit codes, not Git's.
- Where a list of what to leave out, or of how to store files, is there and cannot be read, bgit refuses, touching nothing: `add` and `save` for the first, and for the second every command that would store or write a file it governs. There means a file without permission, a link to one, to itself or into a folder that cannot be entered, a folder in its place, a pipe or socket, a disk error, more than 100 MB, or a `~name` path, which bgit does not expand. Git warns and carries on in some of these, stops or waits in others, and says nothing in the rest. A link to nothing is no list, as in Git. `status` and `diff` warn. `log` and `show` say nothing.
- A `.gitignore` or `.gitattributes` that is a link inside the repository is not read, as in Git, which warns; `add`, `save` and `status` warn the same for `.gitignore`, and `status` for `.gitattributes`.
- `switch` and `restore` refuse, before writing anything, a link whose target is not UTF-8, holds a zero byte or is too long for the system. Git makes the first, cuts the second short and leaves out the third.
- On a Mac, `restore` puts a file's saved text into the file as the folder now spells it, `Foo` for a saved `foo`. Git also gives it the saved spelling.
- On a Mac, on a branch that holds two names the disk takes for one, `switch` can list the changed files differently.
- Where a link stands in a submodule's place, Git stops and `status` in bgit reports it.
- On ExFAT and FAT, and on any disk without hard links, a run killed outright can leave its lock behind, as Git does, and the next run names the file to remove: of 120 commits killed at random with `kill -9`, 54 on ExFAT and 64 on FAT32 left one with bgit, and 22 and 36 with Git. Most are `index.lock` of `commit -a`, which holds it for most of its run. Ctrl-C has, seldom, left a branch lock behind a `pull` there. On other disks bgit clears its own.
- Against Git 2.98, `tools/twins` finds six differences: `status` during a merge tells you to `git commit` where Git now says `git merge --continue`, and `clone --single-branch` or `--depth` of a folder brings tags that Git no longer does.
- What bgit does not do at all is listed in the [README](../README.md#what-it-leaves-out).

## Not proven

- Windows, and Linux on ARM.
- A real power cut. What was tried instead is a recording of every write and flush of 35 commands, among them `add`, `commit`, `switch`, `gc`, `fetch`, `pull`, `clone`, `save`, the server and `snapshot`, replayed as far as each flush. No repository was left broken. The last reflog line and the name of the folder `clone` or `init` had just made could be lost, as they can with Git.
- `gc` on a repository of more than about 300 MB.
- A folder synced through the server that is much larger than 10 MB.
