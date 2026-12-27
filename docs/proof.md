# Proof

This page is for deciding whether to trust bgit with your work: what was wrong, how it was looked for, what still differs from Git and what nobody has tried.

- **Every version so far, 0.2.0 to 0.3.0, can lose work. Do not use them.** They were announced as safe, and they were not.
- 0.3.0 was withdrawn on 2026-12-25, the day it came out, after another review. [What it found](#what-is-wrong-in-030) is not fixed yet. The reviewers before it had said they knew of nothing left that loses work, and [their statements below](#what-the-last-reviewers-said) turned out to be wrong.
- No drive has really lost power in these checks, and few of them ran on ext4, a common disk format on Linux. [What was never tried](#never-tried) has the rest.
- What bgit prints was checked as well. It may say "the same bytes as Git, or a clear refusal", with [the reviewer's words beside it](#what-the-last-reviewers-said) and a list of [known differences](#known-differences).

## What is wrong in 0.3.0

A model from another company than the author reviewed 0.3.0 on 2026-12-25 and showed 13 ways in which it does harm where Git does not. None is fixed yet. In each case Git refused, or kept what bgit lost.

1. **`gc`** can delete a pack whose index is wrong, though its contents are whole and Git leaves it for repair.
2. **`snapshot --to OUT`** deletes repositories it finds in `OUT.old` and `OUT.new`.
3. **`serve`** deletes a repository named `.new-…` in its folder when it starts, and a file named `.bgit-answer-…`.
4. **`snapshot`** can replace a good copy with an incomplete one and say it worked.
5. **`restore`** run inside a folder with brackets in its name, such as `[x]`, also overwrites the same file in `x`. `GIT_LITERAL_PATHSPECS` is not followed.
6. **`branch -M`** that fails because the source is locked has already replaced the destination and its reflog.
7. **Commands Git refuses go ahead:** `checkout HEAD typo -- FILE` overwrites FILE, `switch -B NAME`, a flag Git's `switch` does not have, resets NAME, and `branch -M -d NAME` deletes an unmerged branch.
8. **`receive` and `recover`** drop contents that were only staged, in files they had no reason to touch.
9. **`receive --dry-run`** moves the name that remembers the server's branch, so a later `git push --force-with-lease` can replace work it should have protected.
10. **A remote with its own fetch mapping** gives the wrong `@{u}`: wrong history, wrong contents from `restore`, and a branch deleted that Git keeps.
11. **`fetch --prune`** deletes the names of branches that still exist, when the mapping has a `*` in the middle.
12. **`switch -C`** in a new linked worktree with no commits can take a branch another worktree is using.
13. **`add`** with `core.filemode=false` records a file that replaced a link as a link.

## What was wrong before 0.3.0, and is fixed

The first review, on 2026-12-24, showed 15 ways in which 0.2.3 lost or damaged work, and suspected one more, which was real. Later reviews found more of the same kind, most of it in code those versions share. The worst first:

1. **`gc` deleted commits.** In a repository with a pack marked `.keep` it could delete the only copy of a commit, and then say that every version was still there.
2. **Files outside the folder were deleted or written.** `restore` and `switch` followed a linked folder out of the repository. A branch made by somebody else could write above your folder, or plant a hook that then ran.
3. **A folder nobody meant was changed.** A `clone` that failed could delete a full folder that was there before, when the way to it went through a folder that does not exist and back, as in `../typo/../work`. `snapshot --to` could replace one. `bgit -C typo commit`, with no folder of that name, committed in the repository around you.
4. **Edits were overwritten.** `switch` replaced edited files marked `skip-worktree` or `assume-unchanged`. `restore -- ''`, as an empty shell variable gives, put back every file. A staged file could be dropped by a change of branch.
5. **Commits were made without their files.** `add` of more than 100 files on a full disk said it had worked and saved nothing. A commit could lose files if `git gc` or `git repack` ran while the editor was open.
6. **Commits were damaged or wrong.** When a file became a folder, both stayed in the commit. A folder that could not be read was recorded as deleted. On a Mac, renaming `f` to `F` tracked both.
7. **Git's locks were taken too late or taken away.** A Git working at the same moment could lose what it had staged or committed.
8. **Branches were moved or deleted.** `fetch` could overwrite a local branch, one `+` in a push forced every branch in it, and branches in use in another worktree could be deleted.
9. **Settings were skipped or erased.** One letter that was not UTF-8 could cost you most of `.git/config`. A push could go to a server your settings had turned away from, and a commit could go unsigned when signing was on.
10. **An incomplete copy was accepted.** `clone` and `fetch` could take a history with a piece missing, and no later fetch would mend it.
11. **"Committed" was said too early.** In a recording of what had reached the disk, a power cut could leave an index Git cannot read, or a branch at its old version.
12. **Some output was wrong.** Every error in a terminal ended with exit code 0. `log .`, `--since=today`, `show -m`, some search patterns, and a `log` with two path patterns gave other answers than Git. `show` crashed on a merge of 64 parents.

Some repairs brought new faults. One could make `gc` delete everything, and was on `main` for an hour and a half. None of those was in a release, and the reviews that followed went looking for them.

## How it was tested

Sixteen independent reviews in two days were asked to break bgit and to show every finding with a command. The one of everything that writes took five looks, and the one of the commands that read took three. The reviewers were AI models, as the author was. None had made the repairs it checked. The first came from another company than the author. The later ones were the same model that first wrote bgit, so they are fresh eyes on the repairs, less so on the design. No outside person has reviewed it yet.

Git 2.56 on Linux and Apple's Git 2.54 on a Mac worked beside bgit, on made-up repositories and copies of public ones. The Linux disks were btrfs and memory, and `tools/twins` and `tools/kill` also ran on ext4 with the released 0.3.0. The Mac disks were APFS and HFS+, with disk images of ExFAT and FAT32.

**Is work kept?**

| What was tried | What happened |
| --- | --- |
| The same steps through both programs in twin repositories, comparing files, index, branches, reflog and output (`tools/twins`) | 1,484 of 1,484 on Linux the same, or refused where a refusal is expected. On a Mac 1,474 of 1,475: `blame` prints one letter less of an id than the older Git there |
| Commands killed at random (`tools/kill`) | 192 and 224 kills in two runs, nothing lost |
| Commands given a missing, empty, linked or otherwise odd place, with full repositories beside it: 7,453 runs | No repository or folder harmed that Git would have left alone |
| Commands that write to the folder stopped partway, or out of disk space: 30,464 cases | No text lost, and the next command could go on |
| Ctrl-C at random moments, 903 times | No lock left, and all 592 commits said to be made were there |
| Three bgit and one Git committing at once, half of the bgit runs interrupted | All 3,326 commits there |
| `gc` killed, failed or out of space at each step (1,962 runs), or with a Git command inside it (1,751 runs) | Nothing missing |
| `gc` of the Linux kernel, 12.2 million pieces, once, on an earlier build | Every piece kept |
| A power cut on a Mac, by copying a disk image at 582 moments during 21 commands | Every repository whole, and everything said to be done was there |
| A power cut on Linux, by replaying only what each command had flushed, 48 commands | After the repairs, everything said to be done was there, except the last reflog line |
| The server for an hour with mixed programs, 10 restarts and 6 kills | All 3,943 confirmed versions there |
| Files, addresses and branches made to do harm | 221 checks safe, none unsafe |
| 10,000 repositories with one file under `.git` damaged, 29 reading commands on each | 290,000 answers: 1 differed from Git's without a word, and nothing crashed. The version before that work gave 3,212 such answers, 274 of them crashes |
| The same with one of 31 writing commands on each of 9,903 repositories | In 72 bgit went on where Git stops or warns, or stopped after it had begun; each kind is a file the command does not need, a commit that was made and said so, or an index that was only refreshed |
| `gc` in 4,653 such repositories | It packed 2,947 and refused 1,706. Every piece that could be read before could be read after, with the same content |
| 7,500 damaged or odd packs | What Git took, bgit took with the same content or refused. Two that Git refuses were taken, and are now refused |

**Is the output the same?**

- `tools/compare` runs 59 commands through both and compares every byte. On git/git, with 83,000 commits, 59 of 59 are the same.
- The review of `log`, `show`, `diff`, `blame` and `rev-list` compared about 108,000 commands, then 95,000, then 70,000, on more than 30 public projects and on made-up repositories. It found about 20 causes of a different answer, then five that it had missed, then a handful more. Each is now fixed, refused or in the [known differences](#known-differences).
- In one of those sets, 39,386 everyday commands gave 22,040 answers the same, 14,794 refusals and 2,552 that stop in both programs. **More than a third were refused:** bgit still lacks many of Git's options.
- With `histogram`, `patience` and `minimal`, 114,542 file diffs from five public projects are the same with each. So are 104,000 commit diffs with moved lines in color.
- The text after `@@` is the same for all 28 languages Git 2.56 knows, on 100,000 made-up lines for each and in the history of 40 projects.

You can run all of this on your own repositories. [CONTRIBUTING.md](../CONTRIBUTING.md#prove-it) says how.

## What the last reviewers said

**Both spoke too soon.** The review of 2026-12-25 found [more](#what-is-wrong-in-030), so do not rely on the first statement. It is kept here as it was said.

**About everything that writes,** on 2026-12-25, at commit [`a8bb6bc`](https://github.com/wlkr-si/bgit/commit/a8bb6bc). The server it speaks of is one that still runs version 0.1.0.

> **I know of nothing in bgit that loses work where Git would have kept it, on a computer's own disk.** The four faults that made me say no at 94c0e0b are gone, and I looked for others like them in every place where bgit removes or writes a file. I have been wrong once: I said yes to 9f04033, and those faults were in it. Kills, Ctrl-C, full disks, many programs at once and power cuts simulated from recordings took no commit that bgit said was made. No drive really lost power. A power cut can take the last line of the log, as with Git. On disks without hard links, such as ExFAT and FAT32 sticks, bgit leaves a lock behind after a `kill -9` more often than Git does; deleting it after a killed `commit -a` can make the next commit undo that change, as with Git, and the text stays in the history. In a rare moment there bgit can also make a Git command that runs beside it fail; no work was lost when it did. bgit refuses to make a repository in a folder that is itself a link, where Git does it. 0.3.0 may be released, and it may take over the server if the server's data folder is not a link.

**About what `log`, `show`, `diff`, `blame` and `rev-list` print,** on 2026-12-25. At [`e218035`](https://github.com/wlkr-si/bgit/commit/e218035) the reviewer said "No, not yet", named what had to be fixed, refused or listed, and allowed these words once that was done and the reviewer's own checks showed nothing that is not listed:

> **Yes.** The page may say "the same bytes as Git, or a clear refusal", with these words beside it: "in English, for the commands and options bgit knows, and apart from the [known differences](https://github.com/wlkr-si/bgit/blob/main/docs/proof.md#known-differences). Checked against Git 2.56 on Linux and Apple's Git 2.54 on a Mac in more than 250,000 commands; if you find one that differs, it is a bug."

That was done at [`ae6f844`](https://github.com/wlkr-si/bgit/commit/ae6f844). The checks were run there by the one who made the repairs. The reviewer has not looked again.

The 250,000 are three rounds of that review, on three earlier builds, of `log`, `show`, `diff`, `blame` and `rev-list` only. Each round found differences, which were then fixed, refused or listed. It does not mean that 0.3.0 passed 250,000 commands of every kind.

## What can still go wrong

- **A commit made by Git just before one by bgit** is only as safe against a power cut as Git left it.
- **A command killed outright leaves its lock,** on every kind of disk, as with Git. bgit names the file to delete. Ctrl-C and an ordinary `kill` leave none.
- **Huge files need memory.** Git streams large files and bgit holds them. Adding five new files of 1.1 GB took 2.1 GB of memory against Git's 11 MB, and cloning five such files took 1.2 GB against 16 MB. Over plain `http` the whole answer is held as well. Files over 2 GiB are refused.
- **Some things are slower than in Git.**
  - Asking for a few results, such as `log -5 -- PATH` or `blame -L`: up to 45 times in [the tables below](#where-bgit-is-slower).
  - Small commits, because bgit waits for the disk before it says "committed" and Git mostly does not. On a Mac, `commit` after `add` took 41 ms against 25, and `commit -a` of one file 50 ms against 26. On six Linux cores with the whole kernel source, `commit -a` of one file took 143 ms against 115.
  - `gc` when the cores are busy. On git/git it took 3.9 s against 6.5 s, but 24 s of processor against 7 s.
- **`gc` beside other tidying.** When several Git tidyings overlap, Git can lose history to itself. With `bgit gc` beside them that happened in 1 of 160 hard runs, with `git gc` in 18 of 90, and with neither in 0 of 160.
- **An edit in the very instant `switch` replaces that file** is lost, as with Git.
- **A server that lists branches without end** fills the memory of the machine asking, as it does with Git.

## Never tried

- A drive that really loses power. Recordings and disk images stood in for it.
- A real USB stick or outside drive. Disk images stood in for them.
- ExFAT and FAT on Linux, and disks reached over a network. On ext4, power cuts and full disks.
- Windows, and Linux on ARM.
- Editors and other tools that call `git`, with bgit in its place.
- The server for more than an hour of steady use, or over a real slow line.
- `gc` on something as large as the kernel with the present build.

## Known differences

Refusals are bgit's own words and exit codes. What it refuses is in the [README](../README.md#what-it-leaves-out). Here is where it goes on and does something else than Git 2.56.

**What is printed**

- Language: bgit speaks English, as Git does in the C locale. On Linux Git translates its words, relative dates and the names of months and days, and bgit does not, so `%a`, `%A`, `%b`, `%B`, `%h`, `%p` and `%r` in a date can differ too. Apple's Git is always English.
- With a path, an excluded version and commit dates that run backwards, `log` and `rev-list` can list a commit more or fewer: 4 of 12,800 random ranges.
- With both a split and a sparse index, Git can stop at an index it wrote itself. bgit reads it.
- Git says on standard error that a sparse index was opened because files lie outside the sparse checkout. bgit says nothing.
- C# hunk headings can differ on rare characters, such as superscript digits.
- Color can differ in three rare places: a blank line added at the end of a file can be marked as a mistake, and a hunk heading that starts with a no-break space, or ends in a carriage return and a vertical tab, can be colored a little differently.
- `gc` says what it packed.
- What a push says while it packs: which deltas are chosen differs, so `Compressing objects`, the sizes and `Total` can have other numbers. `Updating files` is not drawn during a `clone`.
- When a server will not answer, or the network fails, `curl`'s own words come before bgit's, and they are not always the ones Git's library gives.
- `GIT_TRACE_CURL`, `GIT_CURL_VERBOSE` and the `trace2` traces print nothing. `GIT_TRACE_PACKET` and `GIT_TRACE_PACKFILE` work.
- On a Mac, on a branch that holds two names the disk takes for one, `switch` can list the changed files differently.
- `merge.stat=compact` is ignored, and `color.advice` outside `fetch`, `pull` and `push`.

**What is done**

- `init`, `snapshot --to` and `serve --root` refuse a folder that is itself a link and say it is "not a folder". Git follows the link. The real path works, and so does `link/.` ([#13](https://github.com/wlkr-si/bgit/issues/13)).
- When the other branch holds a file name too long for the disk, `switch -f` fails in both programs after some files are rewritten. Git ends on the other branch and bgit stays on yours.
- `receive` and `recover` stop at an ignored file they would have to replace. `pull` and `restore` replace it, as Git does.
- A `fetch` that would move a branch through a symbolic tracking name is refused, and a `push` that deletes a branch on the server does not delete one here through such a name. Git does both.
- When the branch you are on cannot be moved because its lock is there, `pull` leaves the files as they were. Git has already changed them, or has moved the branch and left the files behind.
- When a disk fills while files are being written, `pull` and `switch` name the files that were already written. The branch and the index stay as they were.
- `upload-pack` does not speak for a repository with SHA-256 names or in the `reftable` format, and a name longer than a file path can be is not read.
- Which commits a fetch names to the server can differ in number or order, so `warning: no common commits` can be missing with versions 0 and 1 of the protocol.
- `fetch` goes into the submodules the index holds. Git also goes into one that only the new commits hold, if its repository is under `.git/modules`.
- Over plain `http`, `-v` does not print the number of bytes of each request, and Git's line about an unexpected status with a refspec that leaves names out is not printed.
- A shallow push sends only what is new. Git can send pieces the other side has.
- `fetch`, `pull` and `clone` do not write a commit-graph and do not start Git's tidying, whatever `fetch.writeCommitGraph` and `maintenance.auto` say.
- A repository that Git's client reads from plain files on a web server is refused.
- A push by pattern, `--all`, `--tags` or `--mirror` stops when a name it covers is broken here. Git deletes that name on the server.
- `pull` stops before it begins when its fetch would delete the branch you are on. Git does the fetch first. When the merge or the rebase after the fetch is one bgit does not do, what was fetched stays fetched, and your files, your index and your branch are as they were.
- Pulling a tag into a repository without a commit is refused. Git writes the files and then fails to move the branch.
- `clone -c remote.NAME.fetch=...` with one name and not a pattern is refused together with `--single-branch`, `--depth` or `--revision`, and with a short name.
- `clone --shared` of a folder that borrows from another through more than five more is refused. Git makes a copy that it cannot read.
- A `reference-transaction` hook here is refused before a name moves.
- `gc` never removes anything, and packs what nothing points to as well.
- When an ignore or attributes list is there but cannot be read, commands that would store or write by it refuse. Git often warns and goes on. `log` and `show` go on and say nothing.
- Where `/bin/sh` is dash, as on Debian and Ubuntu, Ctrl-C while an editor that ignores it is open makes `commit` stop and say that nothing was committed. Git goes on when the editor closes. In `vim` Ctrl-C works as it does with Git.
- The list of untracked files and the table of offsets that Git can keep in the index only save time. bgit leaves them out when it writes the index, and Git makes them again.
- `core.compression` and `core.fsync` change nothing: bgit compresses in one way and always waits for the disk.
- Git warns about line endings also for a file written in the same second as the index. bgit does so only when the file is newer.
- On a Mac, `restore` keeps the folder's spelling of a name, `Foo` for a saved `foo`. Git also changes the spelling.
- Where a link stands in a submodule's place, `status` answers and Git stops.
- With a failing disk or an unreadable `HEAD`, a command can say that nothing was changed after its work was done. Nothing was broken in 7,056 such runs, and none said it had worked when it had not.
- `branch -m` keeps the branch at every step when it is killed. Git, killed at 7 to 10 of its 25 to 29 steps, leaves it without the branch under either name.
- `commit` does not start `git maintenance` in the background.
- `mv -k` of a folder into something that is not a folder leaves it where it is. Git 2.56.1 loses the files and says all is well.
- `remote rename` that fails because a branch is in the way changes nothing. Git leaves the settings renamed.
- `worktree add` that fails leaves nothing behind. Git can leave the new branch, a setting or an empty folder. `worktree move` works from inside the folder that moves, where Git breaks the link to it. `worktree repair` leaves a `.git` file that leads to the main repository alone, and Git writes into it.
- `worktree remove` counts files Git does not know also when `status.showUntrackedFiles` is `no`.
- `notes` drops a second file of the same name from a notes tree. Git writes the damaged tree again.
- A patch whose binary part is damaged stops `apply` before anything is written. Git writes the files before the damage and ends with 0.
- `format-patch` signs with `2.56.1`, the Git it follows, and when two mails get the same file name the later one stays.
- `format-patch` with a `--commit-list-format` that is none stops before it prints. Git has printed the first lines by then.

**Other versions of Git**

- Git 2.55 and earlier print one more digit of each id in `blame` than 2.56 and bgit do, unless a line shown comes from the first commit. On flask and requests 2 of the 59 commands in `tools/compare` differ for this, and more with Git 2.43 and earlier.
- Apple's Git 2.54 reads `today` in `--since` as this moment, not midnight, and in the morning takes `noon` after a date for the day before. It has fewer and older rules for hunk headings.
- Git 2.43 and earlier (2.34, 2.39 and 2.43 were tried) write `+00:00` where newer ones write `Z` for a time in UTC, in `%aI` and `%cI`, and can give a renamed file one percent more or less. On one public project 5 of the 59 commands in `tools/compare` differed for this. With Git 2.47, 2.53 and 2.55 none of those five did.
- Git 2.53 and earlier can show more changed lines with `histogram`.
- Git 2.98 has another hint in `status` during a merge, and leaves out some tags in a `clone` of a folder with `--single-branch` or `--depth`.

## Speed

The Linux kernel, 1,531,069 commits, already in memory. git and bgit took turns and each number is the middle of five runs. The six-core numbers are from an Intel i5-9500T (2019) with Git 2.56.0 and bgit 0.3.0 built from `dab1032`, taken on 2026-12-25 while nothing else was working on the machine. `tools/bench` prints the first table. The times on [bgit.wlkr.si](https://bgit.wlkr.si) differ a little because that page replays a separate recording, in which each program writes to a file that is read as it grows.

**Six cores:**

| | git | bgit | | git with a commit-graph | bgit with a commit-graph | |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `log` | 18,095 ms | 3,841 ms | 4.7x | 17,357 ms | 2,434 ms | 7.1x |
| `log --oneline` | 13,341 ms | 3,782 ms | 3.5x | 12,544 ms | 2,361 ms | 5.3x |
| `rev-list --count HEAD` | 11,247 ms | 1,914 ms | 5.9x | 953 ms | 313 ms | 3.0x |
| `log --author=torvalds` | 16,248 ms | 3,673 ms | 4.4x | 15,337 ms | 2,248 ms | 6.8x |
| `log -S mutex_lock v6.0..v6.1` | 5,673 ms | 2,100 ms | 2.7x | 4,688 ms | 1,313 ms | 3.6x |
| `log --stat -2000` | 1,075 ms | 283 ms | 3.8x | 1,073 ms | 249 ms | 4.3x |
| `log -p -2000` | 1,445 ms | 293 ms | 4.9x | 1,441 ms | 259 ms | 5.6x |
| `log -- MAINTAINERS` | 6,913 ms | 2,290 ms | 3.0x | 3,234 ms | 679 ms | 4.8x |
| `log -- kernel/sched` | 1,922 ms | 1,983 ms | 1.0x | 1,172 ms | 298 ms | 3.9x |
| `diff --stat v6.0 v6.1` | 2,595 ms | 613 ms | 4.2x | 2,612 ms | 613 ms | 4.3x |
| `diff v6.0 v6.1` | 4,404 ms | 657 ms | 6.7x | 4,413 ms | 657 ms | 6.7x |
| `blame MAINTAINERS` | 44,920 ms | 16,763 ms | 2.7x | 42,627 ms | 15,083 ms | 2.8x |
| `status` | 150 ms | 69 ms | 2.2x | 152 ms | 68 ms | 2.2x |
| `show HEAD` | 161 ms | 141 ms | 1.1x | 162 ms | 141 ms | 1.2x |
| `log -20` | 5.8 ms | 9.8 ms | 0.6x | 6.0 ms | 7.9 ms | 0.8x |

**What making it safe cost.** 0.2.3 and 0.3.0 took turns on the same machine, without a commit-graph, and printed the same bytes. 0.3.0 is slower at reading:

| | 0.2.3 | 0.3.0 | |
| --- | ---: | ---: | ---: |
| `log` | 3,823 ms | 3,928 ms | 3% slower |
| `log --oneline` | 3,644 ms | 3,769 ms | 3% slower |
| `log -p -2000` | 282 ms | 292 ms | 3% slower |
| `log --oneline -5 -- MAINTAINERS` | 44 ms | 48 ms | 8% slower |
| `diff v6.0 v6.1` | 608 ms | 663 ms | 9% slower |
| `blame MAINTAINERS` | 16,474 ms | 16,832 ms | 2% slower |
| `status` | 62 ms | 67 ms | 9% slower |
| `log -20` | 7.9 ms | 9.5 ms | 20% slower |

The table published for 0.2.3 had lower times for it than it gave here, `log` in 3,440 ms for one, so compare only numbers taken side by side.

**Sixteen threads, an earlier version.** These are 0.2.3 on an Intel Xeon X5570 (2009) with Git 2.43.0, 5 runs. It has not been measured again:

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

A command that stops after a few results can take many times as long as Git. Six cores, the same kernel without a commit-graph, 0.3.0, 5 runs, output to a file:

| | git | bgit |
| --- | ---: | ---: |
| `log -20` | 5 ms | 10 ms |
| `log -p \| head -100` | 4 ms | 16 ms |
| `log --oneline \| head -5` | 5 ms | 37 ms |
| `log --author=torvalds --oneline -20` | 5 ms | 13 ms |
| `log --author=Greg -5` | 145 ms | 1,818 ms |
| `log -S mutex_lock --oneline -5` | 124 ms | 184 ms |
| `log --oneline -5 -- MAINTAINERS` | 4 ms | 48 ms |
| `log --oneline -5 -- drivers/net` | 16 ms | 66 ms |
| `log --oneline -5 -- kernel/sched/core.c` | 22 ms | 44 ms |
| `log --oneline --no-merges -10 -- mm` | 24 ms | 65 ms |
| `log --oneline -20 -- '*.rst'` | 47 ms | 700 ms |
| `log --oneline -5 -- '*/Kconfig'` | 43 ms | 308 ms |
| `log --oneline -3 -- arch/alpha/kernel/time.c` | 495 ms | 1,943 ms |
| `blame -L 1,10 README` | 601 ms | 1,926 ms |
| `blame -L 100,120 kernel/sched/core.c` | 780 ms | 2,377 ms |

A later check went looking for worse, with the released 0.3.0 on the same kind of machine and a clone with as many commits. Of 166 such commands, 16 took more than 15 times as long as with Git. These are the worst it timed again, 7 runs each. The machine was not quiet, with a load of 3 to 4, mostly from the check itself, so they are less exact than the numbers above:

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `log --oneline -100 -- tools` | 41 ms | 1,826 ms | 45 times slower |
| `log --oneline -100 -- MAINTAINERS` | 47 ms | 1,914 ms | 41 times slower |
| `log --oneline -500 --grep=Fixes:` | 54 ms | 1,912 ms | 35 times slower |
| `log --oneline -5 -- 'Documentation/*.rst'` | 12 ms | 292 ms | 25 times slower |
| `log --oneline -5 --author=Andrew` | 84 ms | 1,910 ms | 23 times slower |
| `log --oneline -1 -- '*.yaml'` | 7 ms | 150 ms | 22 times slower |

### Writing

Six cores, 0.3.0, the whole kernel source in a new repository, 5 runs:

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `add -A`, about 98,000 files | 24,111 ms | 3,788 ms | 6.4x |
| `commit` of all of it, with Git's automatic tidying off | 675 ms | 343 ms | 2.0x |
| Size of `.git` afterwards, before Git has tidied | 726 MB | 345 MB | |
| `commit` of one changed file after `add` | 105 ms | 98 ms | 1.1x |
| `commit -a` of one changed file | 115 ms | 143 ms | 0.8x |

Git's automatic tidying, which runs after a commit like this one, later packed its copy to 309 MB.

`gc` was last measured with 0.2.3, on the same machine, 3 runs: on git/git from six packs, 414,729 pieces, 12,692 ms with Git and 8,077 ms with bgit, leaving 230 MB and 208 MB of packs.
