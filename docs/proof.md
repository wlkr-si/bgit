# Proof

This page is for deciding whether to trust bgit with your work: what was checked, how, what still differs from Git, what nobody has tried, and what was wrong before.

- **0.3.0 and everything before it can lose work.** They were announced as safe, and they were not. If you have one, replace it. [What was wrong](#what-was-wrong-before) is at the end.
- **0.4.0 can give a stored password to the wrong server,** and lose work in the rare cases [listed at the end](#what-was-wrong-in-040). Use 0.4.2.
- **0.4.1 can commit or unstage more than was named** when a list of names holds an empty line, and has [ten other faults](#what-was-wrong-in-041) that 0.4.2 repairs.
- 0.4.0 had more and harder checks than 0.3.0, and its last review found no way in which it loses work. Reading the whole program once more found some all the same, and a leak of passwords. The repairs in 0.4.1 went through five more reviews by a model of another company; three of them said no, and the last of each part found nothing that should hold it back. The changes in 0.4.2 that write, delete or decide what is sent were read by such a model too. It sent five of them back, and they were repaired or made smaller. A sixth went in against its word: it feared a wrong answer about two commits of the same second, and 38,496 questions beside Git showed none. Read this page before you believe that, and keep a copy of anything you cannot replace.
- No outside person has reviewed bgit. The author and the reviewers were AI models. The reviewers of 0.4.0 came from other companies than the author, and none had made the repairs it checked.
- Git's suite, the tools and the times are from Linux, taken on 2026-12-27 with the program of commit `0dda5eb`, unless a line says otherwise. The last review and what it tried were at `a3fad6b`, before its two findings were repaired and `diff` learned to answer while a conflict is open. Those changes went through the tools and the suite, and nobody has reviewed them.

## Git's own test suite

Git 2.56.1 comes with its own tests. We put bgit in front of Git and ran them: every command goes to bgit first, and when bgit refuses, Git does it.

| | |
| --- | ---: |
| Checks that pass with Git alone | 32,333 |
| Of those, pass with bgit in front | 32,191 |
| Differ | 142 |
| Calls bgit answered itself | 104,207 |
| Calls bgit refused and Git did | 13,625 |

Read the numbers together. A check also passes when bgit hands part of it to Git, so 32,191 is not the number bgit passes alone. The 142 are sorted by cause in the [known differences](#known-differences).

## How it was tested

**Is work kept?**

| What was tried | What happened |
| --- | --- |
| Four people for six weeks, some with bgit, some with Git and one changing at every step, through a folder, ssh, Git's web server and bgit's own: 960 steps | The same as with Git alone. `git fsck` clean after every step |
| A clone, a day of ordinary work and `gc` in git, curl, redis, neovim and vim | No errors, `git fsck` clean, 80 of 80 readings the same |
| The same changes through both programs in twin repositories, comparing files, index, branches, reflog and output (`tools/twins`) | 1,516 of 1,516 the same, or refused where a refusal is expected |
| Commands killed at random (`tools/kill`) | 298 kills, nothing lost |
| 2,427 pulls in 17 kinds of state, with 45 sets of options and 53 settings | None different, 74 refused |
| 1,000 pulls stopped at a random moment, 620 of them while still at work | Nothing lost |
| Pulls in long random rounds, 20,328 steps | No edit lost. 8 steps differed, in rare cases listed below |
| Every merge of two branches in the histories of Git, Kubernetes and Linux, done again with `merge-tree`: 201,662 merges, 10,849 of them with conflicts | None different |
| The server under constant use for 33 minutes, with force pushes, deleted branches, tidying and backups beside it: 36,396 confirmed pushes | Every version there, on the server and in the last backup |
| A hundred thousand damaged requests to the server | It never stopped, and nothing was left behind |

The pulls, the merges and the server were checked on the builds in which those parts were finished, before everything was joined.

**Is the output the same?**

- `tools/compare` runs 59 commands through both and compares every byte: 59 of 59 the same on a clone of Git's own repository.
- `diff`, `diff-files` and `diff-index` in 4,000 made-up conflicts, 96,000 command lines: 84,834 the same, 11,164 refused, 2 different, both Git's warning about line endings with `core.autocrlf`. Tried before everything was joined.
- The five large projects above were read with 16 commands each, all the same.

**On a Mac** with Apple's Git 2.54, the same build gave 57 of 59 in `tools/compare`, 1,513 of 1,514 in `tools/twins`, and nothing lost in 386 kills. The three that differ are `blame`, where [Git before 2.56 prints one more digit](#known-differences) of each id. Git's suite was not run there.

**0.4.1** was checked again with the program of commit `8673c89`. Git's suite gives the same as before, 32,191 of 32,333, and the 142 that differ are the same ones. On Linux `tools/compare` gives 59 of 59, `tools/twins` 1,547 of 1,547, `tools/kill` 338 kills with nothing lost, and `tools/faults` found nothing bad. On the Mac it is 57 of 59, 1,543 of 1,544, the `blame` of before, and 401 kills with nothing lost. A table of 1,082 addresses, settings and redirects over http and https watches which server gets which password, header and cookie: no server got one that was not its own.

**The checks themselves were faulty until 2026-12-28.** Many could not fail, or did not look at what they are named after. Every number for `tools/twins` above, 1,547 of 1,547 too, was made with them and is worth less than it says:

- A program called bgit that does nothing at all passed 113 of the 1,577 old steps and checks. It passes 6 of the repaired ones, all of which only prepare a repository for the steps after them.
- Messages, exit codes and the files in `.git` were compared in a small part of the checks. Now they are compared in every one that sets the two programs side by side. Where Git says `error:` or `fatal:`, bgit may refuse in its own words and with its own code.
- A check with a mistake in its own shell text counted as passed. Now it counts against bgit.
- `tools/compare` did not look at exit codes and also passed where Git had failed. `tools/kill` believed a commit that said it was made. `tools/faults` passed when it had broken no step at all.

We also broke bgit on purpose in 13 ways, such as a hook that is not run, a lock that stays or an edit that `switch` writes over. The old checks noticed 11 and the repaired ones notice 12. The last one takes out the second of two looks for a `.keep` file in `gc`, which matters only when that file appears while `gc` is at work.

**0.4.2** was checked with the program of commit `9c15bf99`, on Linux with Git 2.56.1. `tools/twins` gives 1,554 of 1,573 the same, or refused where a refusal is expected. The other 19 differ in ways that [Known differences](#known-differences) describes, and the tool counts them apart. `tools/compare` gives 59 of 59, `tools/kill` lost nothing in 358 and 383 kills, and `tools/faults` found nothing bad at any step, signal or power cut. Git's suite gives 32,191 of 32,333, and 32,192 in another run. One check there, `mergetool in subdir` in `t7610`, comes and goes: it changes a setting and then depends on whether a file and the index were written in the same tick of the clock, and Git stops there as well when they were. Beside Git also: 1,128 fetches and pushes over odd histories, 1,080 commands on named files and 38,496 questions about pairs of versions, none different.

On a Mac with Apple's Git 2.54 the repaired checks ran for the first time: 57 of 59 in `tools/compare`, the two being `blame` as before, nothing lost in 399 kills, and in `tools/twins` 1,558 of 1,564 the same or known. Four of the six are words that changed between Git 2.54 and 2.56. The other two are Git's own tidying in the background, which got into the setup of a check; with it switched off both pass.

The times on this page are from 0.4.0 and were not measured again.

You can run `tools/compare`, `tools/twins` and `tools/kill` yourself. [CONTRIBUTING.md](../CONTRIBUTING.md#prove-it) says how.

## What can still go wrong

- **A commit made by Git just before one by bgit** is only as safe against a power cut as Git left it.
- **A command killed outright leaves its lock,** on every kind of disk, as with Git. bgit names the file to delete. Ctrl-C and an ordinary `kill` leave none.
- **Huge files need memory.** Git streams large files and bgit holds them. Adding five new files of 1.1 GB took 2.1 GB of memory against Git's 11 MB, and cloning five such files took 1.2 GB against 16 MB, with 0.3.0. Over plain `http` the whole answer is held as well. Files over 2 GiB are refused.
- **Some things are slower than in Git.** [The table](#where-bgit-is-slower) has them.
- **`gc` beside other tidying.** When several Git tidyings overlap, Git can lose history to itself. With `bgit gc` beside them that happened in 1 of 160 hard runs, with `git gc` in 18 of 90, and with neither in 0 of 160. That was 0.3.0.
- **An edit in the very instant `switch` replaces that file** is lost, as with Git.
- **A server that lists branches without end** fills the memory of the machine asking, as it does with Git.

## Never tried

- A drive that really loses power. Recordings and disk images stood in for it, with earlier builds.
- Windows, and Linux on ARM.
- A real USB stick or outside drive, ExFAT and FAT on Linux, and disks reached over a network.
- Editors and other tools that call `git`, with bgit in its place.
- The server for days with `git gc` running beside it on its own schedule, or over a real slow line.
- Speed on any machine but the one below.

## Known differences

Refusals are bgit's own words and exit codes. What it refuses is in the [README](../README.md#what-it-leaves-out). Here is where it goes on and does something else than Git 2.56.

**One of them can mislead a script:** `status` does not write the dates of files it has checked back into the index. A file that was only touched is still named by `diff-files` after a `status`. Use `git status` where a script counts on that.

**The 142 checks of Git's suite that differ**

| Why | |
| --- | --- |
| bgit refuses it, and the check notices though Git is asked next | Serving from a partial copy, `remote-object-info`, a program that makes the packs, signed pushes, a server that hands out only files behind a password, the filter `sparse:oid`, `rev-list` in a partial copy with folders missing, `reftable` and SHA-256 at the other end, hooks named in the settings, `:!FILE` with `rev-list --stdin` |
| Another answer, listed below | The list of untracked files in the index, the dates in `status`, addresses for parts of a clone, tidying after a push or a fetch, what `gc` leaves behind, damaged or missing pieces, how tightly a pack is made, a sparse index, files behind a filter, submodules in a fetch |
| How the suite was run | Three checks: two stop the process they started, which is not bgit, and one runs `init` with bgit and then with Git, and each writes its own text into `info/exclude` |
| It comes and goes | One check of `mergetool`, where `reset --hard` follows a changed `core.autocrlf` within the same second. In other runs it passes |

**What is printed**

- Language: bgit speaks English, as Git does in the C locale. On Linux Git translates its words, relative dates and the names of months and days, and bgit does not, so `%a`, `%A`, `%b`, `%B`, `%h`, `%p` and `%r` in a date can differ too. Apple's Git is always English.
- With a path, an excluded version and commit dates that run backwards, `log` and `rev-list` can list a commit more or fewer: 4 of 12,800 random ranges.
- With both a split and a sparse index, Git can stop at an index it wrote itself. bgit reads it.
- Git says on standard error that a sparse index was opened because files lie outside the sparse checkout. bgit says nothing.
- C# hunk headings can differ on rare characters, such as superscript digits.
- Color can differ in three rare places: a blank line added at the end of a file can be marked as a mistake, and a hunk heading that starts with a no-break space, or ends in a carriage return and a vertical tab, can be colored a little differently.
- `gc` says what it packed, and prints its own progress.
- Git warns of a bad name in `.gitattributes` and of odd sparse patterns. bgit does not.
- `rebase -v` over a renamed file prints a second list in Git.
- What a push says while it packs: which deltas are chosen differs, so `Compressing objects`, the sizes and `Total` can have other numbers. `Updating files` is not drawn during a `clone`.
- When a server will not answer, or the network fails, `curl`'s own words come before bgit's, and they are not always the ones Git's library gives.
- `GIT_TRACE_CURL`, `GIT_CURL_VERBOSE` and the `trace2` traces print nothing. `GIT_TRACE_PACKET` and `GIT_TRACE_PACKFILE` work.
- On a Mac, on a branch that holds two names the disk takes for one, `switch` can list the changed files differently.
- When signing a commit fails, an empty line stands between the words of the signing program and `failed to write commit object`.
- Git warns when `.gitattributes` is a link and when a folder cannot be read. bgit says nothing, and does with the files what Git does.
- `fetch -p` past a broken or dangling name says a line more or fewer than Git, and a hook that is a broken link gets the hint Git gives for a hook that is not executable.
- `merge.stat=compact` is ignored, and `color.advice` outside `fetch`, `pull` and `push`.

**What is done**

- `init`, `snapshot --to` and `serve --root` refuse a folder that is itself a link and say it is "not a folder". Git follows the link. The real path works, and so does `link/.` ([#13](https://github.com/wlkr-si/bgit/issues/13)).
- When the other branch holds a file name too long for the disk, `switch -f` fails in both programs after some files are rewritten. Git ends on the other branch and bgit stays on yours.
- `receive` and `recover` stop at an ignored file they would have to replace. `pull` and `restore` replace it, as Git does.
- A `fetch` that would move a branch through a symbolic tracking name is refused, and a `push` that deletes a branch on the server does not delete one here through such a name. Git does both.
- When the branch you are on cannot be moved because its lock is there, `pull` leaves the files as they were. Git has already changed them, or has moved the branch and left the files behind. A `merge` that makes a commit leaves them as they were too, where Git leaves a merge to be committed. A fast-forward by `merge` leaves the files staged, as in Git.
- A fast-forward by `merge --autostash` that finds the branch locked puts the edits back over the new files and can leave a conflict in the folder. The edits are then kept in the list of stashes. Git leaves them put aside.
- `stash drop` and `stash pop` stop when another program changed the list meanwhile. Git drops what has that number by then.
- `stash drop` believes the list of stashes. If its newest line is damaged, it can take the wrong one.
- `merge --autostash` and `rebase --autostash` that cannot print put the edits back and stop. Git merges first, or leaves the edits in `.git/rebase-merge/autostash`. When a merge or a rebase stops and the edits can go neither back into the folder nor into the list of stashes, the note that names them stays. Git removes it.
- `merge --quit` while another program holds the list of stashes keeps the note of the edits, and `merge --abort` does not work after it. Another `merge --quit` puts them in the list.
- When a rebase ends while its edits do not fit and another program holds the list of stashes, only the id of the edits is printed, as in Git.
- An address on the web needs one plain reading: a name, a full number such as `192.0.2.1` or an address in brackets, then nothing or a colon and a port. Git also takes these, and bgit refuses them: `HOST:` without a number, a port with a `0` before it, `%2e` for a dot, a dot before or after the name, a number written short, as one number, in octal or with `0x`, and an address in brackets that is not written the shortest way, holds an old number or names a zone. A name with other letters than ASCII, `?` or `#` right after the server and `..` above the first folder are refused too. In a redirect that `curl` has read, some of these come out plain, and bgit goes on.
- After a redirect to another server bgit sends only what belongs there. Git goes on to send that server the headers `Authorization` and `Cookie` from `http.extraHeader`, headers set for the first server alone, and what `.netrc` holds for it before it has asked. The proxy and the certificates are those set for the server bgit is talking to, also when they come from `http_proxy` or `https_proxy`. A name and a password written into a redirect are ignored. The limit of 20 redirects holds for the whole question, also when a server asks for a password on the way.
- When a server on `https`, or behind a proxy, lets anyone list the branches and asks for a password only after that, bgit stops.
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
- `push` does not read `.git/info/grafts` and sends the whole history. Git leaves out what the grafts cut off, and the other side refuses it.
- `add` of a named pipe says that nothing matches and ends with 128. Git says nothing and ends with 0. Neither stores it.
- `COMMIT_EDITMSG`, the note Git keeps of the last message, can hold other text after `commit -s` with nothing but a sign-off, and the older message after a commit whose pieces could not be stored.
- When the reflog of a branch cannot be written, `branch -m` says so after the branch has its new name, where Git keeps the old one, and `commit --amend` leaves its line out of the reflog of `HEAD` too.
- `rerere gc` keeps everything when `gc.rerereResolved` and `gc.rerereUnresolved` reach back before 1970, about 20,800 days. Git removes everything then.
- `gc` never removes anything, and packs what nothing points to as well. It makes no cruft pack, leaves empty folders and writes no dates of the second kind into the commit-graph. `clone --dissociate` may leave two packs. Git reads all of it.
- A damaged piece that is about to be pushed is found before it is sent, and the push stops. Git sends it and the other side refuses.
- Where a damaged piece has a good copy at hand, the answer is right and Git's complaint can be missing, or `show` and `gc` stop and name the damage. Git goes on with the good copy.
- `add -N` of a link named `.gitmodules`, `mv` of a link to that name, and a merge conflict about one put it into the index, where Git refuses. No command writes such a link from somebody else's version into your folder.
- `checkout --ours` with `--pathspec-from-file` is refused. Git takes the two together.
- A piece the commit-graph names and the disk no longer has is always missed, as in Git with `GIT_COMMIT_GRAPH_PARANOIA`.
- `clone` writes files that go through a filter, such as large file storage, as they are stored, and says how many.
- When a server offers other addresses for parts of a clone, bgit takes everything from the server itself.
- When a merge fails after an autostash was noted, Git can leave the note behind and bgit does not. The edits stay in the folder. `merge --abort` that cannot reset keeps the waiting autostash, where Git drops it.
- After a merge that fails over staged changes Git brings back a file you had deleted, or takes away an empty folder. bgit leaves both as they were.
- When an ignore or attributes list is there but cannot be read, commands that would store or write by it refuse. Git often warns and goes on. `log` and `show` go on and say nothing.
- The list of untracked files and the table of offsets that Git can keep in the index only save time. bgit leaves them out when it writes the index, and Git makes them again.
- `core.compression` and `core.fsync` change nothing: bgit compresses in one way and always waits for the disk.
- Git warns about line endings also for a file written in the same second as the index. bgit does so only when the file is newer.
- On a Mac, `restore` keeps the folder's spelling of a name, `Foo` for a saved `foo`. Git also changes the spelling.
- Where a link stands in a submodule's place, `status` answers and Git stops.
- With a failing disk or an unreadable `HEAD`, a command can say that nothing was changed after its work was done. Nothing was broken in 7,056 such runs, and none said it had worked when it had not.
- `branch -m` keeps the branch at every step when it is killed. Git, killed at 7 to 10 of its 25 to 29 steps, leaves it without the branch under either name. Where one name is a folder of the other, as with `a` and `a/b`, both can leave it without the branch.
- `commit` does not start `git maintenance` in the background.
- `mv -k` of a folder into something that is not a folder leaves it where it is. Git 2.56.1 loses the files and says all is well.
- `remote rename` that fails because a branch is in the way changes nothing. Git leaves the settings renamed.
- `worktree add` that fails leaves nothing behind. Git can leave the new branch, a setting or an empty folder. `worktree move` works from inside the folder that moves, where Git breaks the link to it. `worktree repair` leaves a `.git` file that leads to the main repository alone, and Git writes into it.
- `worktree add -f` that is killed outright can leave the old record under a second name beside the new one, and `worktree repair` may then pick the old one.
- A name as `describe` prints it is refused when its tag has a part that ends in a dot or is longer than 989 bytes. Git takes it.
- `worktree remove` counts files Git does not know also when `status.showUntrackedFiles` is `no`.
- `notes` drops a second file of the same name from a notes tree. Git writes the damaged tree again.
- A patch whose binary part is damaged stops `apply` before anything is written. Git writes the files before the damage and ends with 0.
- `format-patch` signs with `2.56.1`, the Git it follows, and when two mails get the same file name the later one stays.
- `format-patch` with a `--commit-list-format` that is none stops before it prints. Git has printed the first lines by then.

**Other versions of Git**

- Git 2.55 and earlier print one more digit of each id in `blame` than 2.56 and bgit do, unless a line shown comes from the first commit. On flask and requests 2 of the 59 commands in `tools/compare` differ for this, and more with Git 2.43 and earlier.
- Apple's Git 2.54 reads `today` in `--since` as this moment, not midnight, and in the morning takes `noon` after a date for the day before. It has fewer and older rules for hunk headings. For an address with `..` in it, it gives the credential helper the path without them, where 2.56 and bgit give it as it was written.
- With curl 8.14, on Debian 13 and on the Mac, Git names the user of a redirect to the credential helper and reads a `.netrc` with Windows line endings in another way. With curl 8.23 it does as bgit does.
- A credential helper that came with a Git in an unusual folder is found when `GIT_EXEC_PATH` or `PATH` names its `git-core`. Without that bgit stops and sends nothing.
- Git 2.43 and earlier (2.34, 2.39 and 2.43 were tried) write `+00:00` where newer ones write `Z` for a time in UTC, in `%aI` and `%cI`, and can give a renamed file one percent more or less. On one public project 5 of the 59 commands in `tools/compare` differed for this. With Git 2.47, 2.53 and 2.55 none of those five did.
- Git 2.53 and earlier can show more changed lines with `histogram`.
- Git 2.98 has another hint in `status` during a merge, and leaves out some tags in a `clone` of a folder with `--single-branch` or `--depth`.

## Speed

The Linux kernel, 1,531,081 commits, already in memory, with no commit-graph file. The machine is an Intel i5-9500T (2019) with six cores and Git 2.56.0, with nothing else at work. git and bgit took turns and each number is the middle of five runs. `tools/bench` prints most of this table. Everything else on the machine used 0.03 of a core meanwhile.

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `log` | 19,907 ms | 4,217 ms | 4.7x |
| `log --oneline` | 14,902 ms | 2,466 ms | 6.0x |
| `log --graph --oneline -2000` | 14,661 ms | 5,107 ms | 2.9x |
| `log --stat -2000` | 1,080 ms | 290 ms | 3.7x |
| `log -p -2000` | 1,446 ms | 302 ms | 4.8x |
| `log --oneline -- MAINTAINERS` | 7,572 ms | 2,476 ms | 3.1x |
| `log --oneline -- kernel/sched` | 2,164 ms | 2,170 ms | 1.0x |
| `log --oneline --author=torvalds` | 17,989 ms | 4,123 ms | 4.4x |
| `log --oneline -S mutex_lock v6.0..v6.1` | 8,059 ms | 4,449 ms | 1.8x |
| `rev-list --count HEAD` | 12,901 ms | 2,135 ms | 6.0x |
| `diff --stat v6.0 v6.1` | 3,794 ms | 1,379 ms | 2.8x |
| `diff v6.0 v6.1` | 5,605 ms | 1,407 ms | 4.0x |
| `blame MAINTAINERS` | 45,318 ms | 18,739 ms | 2.4x |
| `merge-base v5.0 v6.1` | 3,195 ms | 841 ms | 3.8x |
| `status` | 150 ms | 74 ms | 2.0x |
| `grep mutex_lock` | 373 ms | 246 ms | 1.5x |
| `grep -w kfree` | 374 ms | 249 ms | 1.5x |
| `describe` | 483 ms | 383 ms | 1.3x |
| `add -A` of the kernel's source in a new repository, 98,370 files | 24,135 ms | 3,853 ms | 6.3x |
| `shortlog -sn v6.0..v6.1` | 1,050 ms | 900 ms | 1.2x |
| `show HEAD` | 115 ms | 105 ms | 1.1x |

`diff v6.0 v6.1` took 0.66 s with 0.3.0 and takes 1.4 s now, and `log -S` 2.1 s then and 4.3 s now. Git's own times were also higher this time, by about a quarter and two fifths, so not all of it is bgit.

The merges above, with four jobs at once and both programs writing to memory: 266 s against 119 s for Git's 21,588, 258 s against 151 s for the 67,373 of Kubernetes, and 714 s against 515 s for the 112,701 of Linux.

[bgit.wlkr.si](https://bgit.wlkr.si) replays a recording of the same program on the same machine, five runs each, written to a file in memory instead of thrown away. There `log` took 20.6 s with git and 4.4 s with bgit.

### Where bgit is slower

| | git | bgit | |
| --- | ---: | ---: | ---: |
| `log -20` | 5.7 ms | 7.5 ms | 0.8x |
| `log --oneline -100 -- tools` | 42.5 ms | 84.7 ms | 0.5x |
| `merge-tree` of a small merge, on a disk | 3.7 ms | 11.8 ms | 0.3x |
| 150 merges of Linux commits picked at random, in one run, with a commit-graph, middle of three | 10.0 s | 17.5 s | 0.6x |

A small merge is slower because bgit waits until what it wrote is on the disk, and Git does not. Small commits can be slower for the same reason: with 0.3.0 `commit -a` of one file in the kernel took 143 ms against 115. Other commands that stop after a few results were up to 45 times slower than Git in 0.3.0. The worst of them is the second line here, twice as slow now. The rest have not been timed again.

The tables for 0.2.3 and 0.3.0, with a commit-graph and on sixteen threads, are in [this page as it was](https://github.com/wlkr-si/bgit/blob/9f380f1/docs/proof.md#speed).

## What was wrong in 0.4.1

Found on 2026-12-28, by reading the program again and by checks that can fail, and repaired in 0.4.2.

1. **`commit`, `reset`, `checkout` and `add` with `--pathspec-from-file`** took a list that holds only an empty line for "everything". `commit` committed all that was staged and `reset` unstaged all of it. Git refuses.
2. **`pull`, `merge`, `rebase`, `cherry-pick`, `revert`, `stash apply` and `apply`** took a version in which `.gitmodules` is a link, in any of its spellings. Git refuses it, and so did bgit's `switch`, `reset` and `clone`.
3. **A forced push of several branches to `bgit serve`** could replace a branch though the disk had refused to store the name that keeps the old version, and said that all was well.
4. **`fetch` by Git from bgit** with `fetch.fsckObjects` could end with "appears twice in the pack": 15 of 1,200 fetches over odd histories. Nothing was stored.
5. **Hooks that were turned off** with an empty `core.hooksPath` ran.
6. **`recover VERSION a/b`** where `a` is a file now stored a damaged folder before it refused. The branch and the files stayed as they were.
7. **`deploy/keep-out`** let a machine in again that was shut out before, each time another one was shut out. If you ran it more than once, run it again: without an address it prints who is shut out.
8. **A healthy repository was called damaged** after Git had written its commit-graph in several parts with changed paths.
9. **A stopped command** could make its lock again after taking it away, so that the next one was refused.
10. **Twelve crashes** on odd dates, numbers and files. One, `commit --date` with a letter that does not belong there, left `index.lock` behind.
11. **Another answer than Git:** `describe --tags` with merges between, `--stat` of a file that became a link, the first and not the last of a repeated flag, and `rebase --autosquash` with the name of a tag or a branch.

## What was wrong in 0.4.0

Found on 2026-12-27 by reading the whole program once more, and repaired in 0.4.1.

**A stored password could go to the wrong server.** An address made for the purpose, or a server that sends bgit on to another, could get bgit to hand over a password from your credential helper, from `.netrc` or from the address, or a header or a cookie from your settings. What `.netrc` holds for a server was also sent without being asked for. It concerns you if you used `clone`, `fetch`, `pull` or `push` over `http` or `https` with an address from someone you do not trust, and submodules count. Update. If you did use such an address, change the passwords and tokens that were set up on that machine.

Work could be lost or a command went ahead where Git refuses:

1. **`reset --hard typo-g1234567`** and every other command that reads a name took any word before `-g` and an id for that commit.
2. **`fetch`** without force could move a name outside `refs/tags` backwards when an annotated tag was involved.
3. **`merge`** with the branch locked by another program left the merged files behind without a sign of the merge, so the next commit forgot it.
4. **`stash drop` and `stash pop`** could lose a stash another program stored at the same moment.
5. **`merge --autostash` and `rebase --autostash`** whose output was closed or could not be written lost the note of the edits. They were still in the repository, without a name.
6. **`notes edit`** lost the typed text when the notes were locked.
7. **`worktree add`** that refused had already moved the branch with `-B`, and with `-f` removed the record of a worktree that is gone.
8. **A push** into a branch that was being rebased or bisected went through.
9. **`rm`** of a submodule with `..` in its name moved its repository out of the project.
10. **`tag -v`** accepted an ssh signature it had to reject when `gpg.minTrustLevel` was not written in small letters.
11. **`config --file=`** without a name wrote into the settings of the repository, and `--global` with an empty `GIT_CONFIG_GLOBAL` into `~/.gitconfig`.

## What was wrong before

0.3.0 came out on 2026-12-25 after sixteen reviews in two days, the last of which knew of nothing left that loses work. The same day a model from another company than the author showed 13 ways in which it did harm where Git does not, and it was withdrawn. In each case Git refused, or kept what bgit lost.

1. **`gc`** could delete a pack whose index was wrong, though its contents were whole and Git leaves it for repair.
2. **`snapshot --to OUT`** deleted repositories it found in `OUT.old` and `OUT.new`.
3. **`serve`** deleted a repository named `.new-…` in its folder when it started, and a file named `.bgit-answer-…`.
4. **`snapshot`** could replace a good copy with an incomplete one and say it worked.
5. **`restore`** run inside a folder with brackets in its name, such as `[x]`, also overwrote the same file in `x`. `GIT_LITERAL_PATHSPECS` was not followed.
6. **`branch -M`** that failed because the source was locked had already replaced the destination and its reflog.
7. **Commands Git refuses went ahead:** `checkout HEAD typo -- FILE` overwrote FILE, `switch -B NAME`, a flag Git's `switch` does not have, reset NAME, and `branch -M -d NAME` deleted an unmerged branch.
8. **`receive` and `recover`** dropped contents that were only staged, in files they had no reason to touch.
9. **`receive --dry-run`** moved the name that remembers the server's branch, so a later `git push --force-with-lease` could replace work it should have protected.
10. **A remote with its own fetch mapping** gave the wrong `@{u}`: wrong history, wrong contents from `restore`, and a branch deleted that Git keeps.
11. **`fetch --prune`** deleted the names of branches that still existed, when the mapping had a `*` in the middle.
12. **`switch -C`** in a new linked worktree with no commits could take a branch another worktree was using.
13. **`add`** with `core.filemode=false` recorded a file that replaced a link as a link.

All 13 are fixed. Reviews of the repairs then found more of the same kind, so most of bgit was rebuilt from rules that hold for every command, and Git's own suite became the measure. The review of the server said yes on 2026-12-26 and the review of the whole on 2026-12-27.

Versions 0.2.0 to 0.2.3 had [15 more](https://github.com/wlkr-si/bgit/blob/9f380f1/docs/proof.md#what-was-wrong-before-030-and-is-fixed), the worst of them a `gc` that deleted commits.
