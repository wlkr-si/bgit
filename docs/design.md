# How bgit works

bgit is a library in `core/`, the reading commands in `view/` and the full command in `cli/`. Six of those show history and changes: `log`, `show`, `diff`, `status`, `blame` and `rev-list`. The others are [the ones that scripts and editors ask](#asking). `reader/` is a second, smaller command. Everything is Blood. It never runs `git`. It starts other programs only where Git does too: `ssh`, `curl`, your editor, your pager and your hooks.

## Reading

**The pack is memory.** `vault` maps each pack and its index read-only and never copies them. A lookup guesses where an id sits from its first bytes, since ids are spread evenly, and usually lands in two or three tries instead of twenty. Each worker has its own small cache of unpacked pieces, because the next version of a file is nearly always stored as a change to this one.

**History is one flat table.** A long walk through history is a chain of small dependent reads, which one core does slowly. When a command is going to need most of the history, `history` reads every commit at once instead: Git keeps commits together at the front of a pack, so workers take slices of that stretch, unpack only the first few lines of each commit and fill one table. The walk then happens in memory. The table is a guess about what will be needed, never about what is true: a commit that is not in it is read the ordinary way. If Git's commit-graph file is there, it fills the table instead.

**Work is split, output is not.** Patches, statistics, searches and formatting are done by many workers a few commits at a time. `crew` puts the pieces back in order and writes each one as soon as everything before it is out, so `bgit log -p | head` still answers at once.

**Paths follow only the branches that matter.** `log -- path` works out the file's id at every commit along a whole branch in parallel, then steps into a merged branch only where the merge changed the path. That gives the simplification Git does, in the same order.

**An order that needs the whole range is woven first.** `choose` hands commits out as they are met, which is enough for the plain order. `--topo-order`, `--graph`, `--boundary`, `--left-right`, `--cherry-pick`, `--ancestry-path` and the fuller histories go through `weave`: it walks the range, paints each commit with the side it came from and whether it is hidden, simplifies the parents by path, and gives the list in the order asked for. `lanes` draws the graph beside whatever a commit prints, and knows nothing of what that is.

**Blame compares ahead of time.** The versions of a file that differ from their parents are known once its path has been followed, so `blame` makes all of those comparisons in parallel and then hands lines back through history in one pass. With `-M` and `-C` a line can come from another place, so there `hunt` goes commit by commit over all files at once. `log -L` follows its lines the same way back, in `spans`.

**Objects are listed as one walk would meet them.** `rev-list --objects` gives stretches of commits to many workers. Each lists what is new to it, tree before content, and leaves out what an earlier round has shown. The lists are put together in order, and the first mention of a piece wins, so the names and the order are those of a single walk. A folder is set beside the one last seen at the same path, and only the entries that differ are read.

**Two parts and folded folders are one index.** `index.read` puts a split index together from both files, and opens the folders a sparse index keeps whole from their trees, so nothing else has to know. `status` and `diff` ask `state.opened` instead, which leaves those folders shut until something staged lies in one or one is on the disk. bgit writes an index whole, and Git splits or folds it again.

**What a submodule holds is asked once.** `state.messes` says of each whether tracked files changed and whether new ones are there, as deep as they are nested, and heeds `submodule.X.ignore`, `.gitmodules`, `diff.ignoreSubmodules` and `--ignore-submodules` in that order. Leaving new files out, as `-uno` and the plumbing do, does not outweigh a submodule's own `ignore`, and a submodule's own `status.showUntrackedFiles` counts inside it. What cannot be told is a refusal.

**Status visits each folder once.** Folders are shared between workers. Each one lists the folder, checks the files Git tracks there and looks for new ones, and reads ignore files only when it meets a name Git does not know.

**A reading command takes only what a table says.** `view/words` lists every flag of `log`, `show`, `diff`, `blame`, `status` and `rev-list`: the values it takes, whether the value may be the next word, whether it may come twice, and which flags exclude each other. The rest is refused before a repository is opened, and so is an empty value. A flag or a pair goes into the table once it has been compared with Git. A name that is neither a version nor clearly a file is refused too, since it may be a way of naming a version that bgit does not know.

**Settings are checked first, against one table.** `settings` lists every setting of Git 2.56 and every `GIT_` variable in its program, and says for each whether it is followed, has no effect on these commands or is refused, for which output, and what it may hold. A setting of one of Git's own sections that is not listed is refused. Git stops at a value it does not accept, such as `push.default=bad`, and so do these commands and `branch`, before they print anything. A setting that belongs to another program is left alone. The lists were made by running Git with and without each one. A command asks with `settings.checked(text, scopes)`: `text` is what `config.all` gives, and `scopes` are the words in the third column that apply to this run, with `always` among them. The asking commands were swept the same way: every setting `git help --config` lists, with several values, and every `GIT_` variable, over fifty command lines.

**A command that writes has rows of its own.** What a setting does to the six reading commands says little about `commit`. `WRITING` holds the rows for commands that write, and `settings.writing(verb)` says which scopes a command has. `view/guard.ready` asks for all of them before anything is read or changed, and an option can bring in one more scope, as `--amend` does. These rows were made the same way: every setting and variable with about twelve values each, through both programs, comparing the files, the index, the names, the reflogs, the rest of `.git`, the output and the exit code. A new command that writes gets its rows before it relies on the table.

## Asking

`grep`, `rev-parse`, `symbolic-ref`, `for-each-ref`, `show-ref`, `tag` as a list, `ls-files`, `ls-tree`, `cat-file`, `describe`, `name-rev`, `shortlog`, `reflog`, `whatchanged`, `diff-tree`, `diff-index`, `diff-files`, `count-objects`, `check-ignore`, `check-attr`, `check-ref-format`, `check-mailmap`, `var`, `config` when it only reads, `remote` when it only lists, and `ls-remote` for a repository on this disk. Scripts run these many times and read what they print, so a wrong byte does harm and a slow start is felt.

- **`view/ask` has the list and hands each name to its file.** `desk` checks the folder, its owner, the settings and the variables once for all of them. `home` finds the repository as Git does, with the same words when there is none.
- **Names have one reader.** `revs` turns every way of naming a version into an id, with Git's warnings and errors, and `tips` reads branches and tags without listing them all. `paths` reads path patterns with their magic.
- **Two kinds of ending.** Where Git itself says no, these print Git's own words and end with Git's code. Inside the program that is the code `git N`, which `view/run` prints as it stands. Where bgit does not know, it refuses with its own words and 2 or 3, as everywhere, before it reads standard input or prints anything. `grep` holds 8 MiB before its first byte and the others 64 KiB, so a refusal that comes to light later finds nothing printed yet when the answer is short. Two things come to light only on the way: a line of a batch that bgit does not know, and a damaged file. Both end with 3, so that a script can hand the case to Git.
- **`config`, `remote`, `tag`, `reflog` and `symbolic-ref` have a half that writes.** `setting.reads`, `far.reads`, `refs.lists` and `flog.reads` say which half a command line belongs to. The half that writes is refused here.
- **`grep` runs on every core.** Files, or the pieces of a version, go out to workers and `crew` puts the answers back in order. `pattern` turns Git's three pattern languages into the ones Blood's engine reads, finds the letters a match must hold, and looks only at files that have them. What it cannot translate exactly it refuses. Git drops the first line of its output when it uses threads and shows context, and so does this.
- **`plumb` compares without tidying.** `diff-files` and `diff-index` go by the times and sizes in the index, as Git does, and list a file whose time has moved even if it holds the same text. A count leaves out a file that holds again what the version holds.
- **What differs has one answer.** `drift.local` says which files differ from the index and `drift.since` which differ from a version. `diff-files`, `diff-index`, `describe --dirty` and `ls-files -m` all ask there, so attributes Git warns about, files that go through a filter and what a submodule holds are judged once.
- **`grep --untracked` does not look at the index,** as Git does not: a tracked file that is ignored is left out.
- **Inside `.git`, or in a bare repository,** `.mailmap` is read where Git reads it: from the folder the command runs in, or from `HEAD`.
- **The pager comes only where Git starts one**: for `grep`, `shortlog`, `reflog`, `whatchanged`, a list of tags and a list of settings, and for the rest when `pager.NAME` asks for it.

## What every reading command keeps to

**A warning is output too.** Where Git warns, bgit prints the same words or refuses. Lines in `.gitattributes` that Git complains about are looked for before anything is printed, which means reading the index and every folder's attributes for commands that show changes. Where Git would write in another language, bgit refuses what is translated.

**Every byte leaves one way.** `out` writes to standard output and turns the first failure into an ending: 128 and a message for a full disk (255 for a single file from `show`, as in Git), and the same signal as Git for a closed pipe. The commands that write ignore a closed pipe, so it never stops one between two changes. In a reading command a failure is never 1, because 1 means that `diff` found a difference.

**Everything under `.git` is checked as it is read.** Any of it may be cut short, overwritten or written by something else. A reader looks at a length before it takes the bytes, and has one way to fail: `damaged`, with the name of the file. It never fills in a value of its own, so a name that cannot be read is not the same as no name, and a command says which. A trap on a damaged file is a fault in bgit.

- What an answer rests on is checked before the answer is given: that a list of ids is in order where it was searched, that a pack is the one its index was made for, that the root folder of the last commit is there, that a tag leads to the kind of piece it promises.
- Where Git stops, bgit stops. Where Git warns and goes on, bgit says the same words or refuses. Where Git goes on with something no Git writes, such as a folder that lists a name twice, bgit refuses. A commit with no author, two authors or a zero byte in it comes out as Git prints it.
- A check that costs a few instructions is always made. One that would mean reading everything is not: the checksum over the whole index, an unpacked piece against its own name, and the ids inside a commit-graph are left to `git fsck`, as Git leaves them. A loose piece and what a branch or tag names are held against their names.
- If one copy of a piece is damaged and another is whole, bgit says so and refuses. Git uses the other.

**Helper files are looked at first.** `vault.open` has `shape` check a commit-graph and a multi-pack-index for every command. Git complains about a damaged one, so bgit refuses it. A piece that a partial clone does not hold is a refusal too, since Git would fetch it.

**The pager is started directly.** `pager` waits until there is something to show, then starts the program Git would start, with a shell only when its command needs one, and hands it standard output. An interrupt closes the pipe and waits for the pager before bgit ends. A pager that only the settings of a repository name is refused.

**What a branch follows has three answers.** `names.upstream` follows Git's rules for `branch.X.remote`, `branch.X.merge`, the fetch settings, their exclusions and a remote of `.`. It says that nothing is set, which name it is, or that it cannot be certain. In the last case `status` and `branch -v` stop, and `branch -d` keeps the branch.

## A program that only reads

`tools/check` also builds `build/bgit-read`: all the reading commands with help and version, from the same code, in its own package `reader/`. It is built from `core/` and `view/` alone, so it lists no network rights.

- Blood hands the file system to a program as a service. This one gets it through a layer in which every call that writes, makes, renames, links, locks, flushes, dates or removes fails, and a file can be opened only for reading.
- Seven calls go past that service, and each is declared by name: `lstat` for who owns a file, `ioctl` for how wide the terminal is, `chdir` for `-C`, and `pipe`, `dup2`, `close` and `fcntl` to connect the pager. It never starts itself again: `-c`, `--git-dir` and `--work-tree` are laid over the environment.
- What it cannot reach is not in the file. `nm -D` on Linux lists what it was linked with: no rename, unlink, mkdir, link, fsync, chmod, lock or socket. `ftruncate` is there, brought in by the standard library, and no file is ever open for writing.
- It starts one other program, the pager, on a terminal, as Git does. The pager is chosen by the person's own settings and can do anything. `--no-pager` leaves it out.
- Its name stands in one place, `NAME` in `reader/main.blood`: help, version and every refusal take it from there.
- `version` names the build: the first 12 digits of the SHA-256 of the program itself, which `sha256sum` shows too.

## Comparing text

`lines` finds what two files share at each end by comparing memory, and looks closely only at the part between. It is Myers' algorithm with the same shortcuts and the same tidying of moved hunks as Git, written from scratch for Blood, because a different but equally valid patch would still be a different patch.

`--minimal` turns one shortcut off. `patience` and `histogram` look over both files whole, pin down the lines that are unique or rarest, and go on either side of them, handing a part with nothing to pin to Myers. With `histogram`, Git 2.54 and later go over a run of changes once more with Myers when tidying has moved it up against lines taken from the other file, so bgit does the same. `log -G` always uses the default way, as Git does.

## Indexing a pack from many places at once

A pack is a run of compressed pieces with no list of where each one starts. You find the next piece by unpacking this one, so Git reads a new pack from front to back on one core before it can use the others.

`unpack` cuts the pack into sections. In each one a worker looks for a place that could be the start of a piece: a sensible header, then a valid zlib stream of exactly the promised size with a matching checksum. From there it carries on into the next section.

The guess is then proved. The first section starts at a known place, so its chain is certain. If it ends exactly where the next section's worker began, that section is certain too, and so on to the end. A section that does not line up is read again from the right place. The index that comes out is identical, byte for byte, to the one `git index-pack` writes.

## Writing

- A commit's pieces are on the disk before the branch moves to it.
- **A file of the repository changes the way Git changes it.** `lock` makes `X.lock` so that it must not exist yet, before X is read and also when there is no X. The new text goes in, is flushed, and is renamed over X. Git, an editor that runs Git and another bgit all see the same lock and stop. bgit stops at theirs too, names the file, and waits only where Git waits: a tenth of a second for a branch, a second for `packed-refs`, or what `core.filesRefLockTimeout` and `core.packedRefsTimeout` say.
- **Branches move in one step.** `refs.reserve` takes the lock of every name a command will move, in the order Git takes them, and compares each with the value it expects. `land` writes the history of each name and renames the locks. Until then nothing has moved, and dropping the reservation takes the locks away.
- **What a run made is on a list in memory.** `mark` writes down each lock and draft with its inode as it is made, and forgets it when it has been renamed into place. A command that fails, or that a signal stops, takes away what is on the list and is still the same file. Nothing on the disk says what bgit was doing, and no run looks for what an earlier one left. A run that is killed outright leaves what a killed Git leaves, such as a lock, and the next one names it and stops. `tools/kill` and `tools/faults` hold Git to the same rules beside bgit.
- **What 0.3.0 and earlier left is left alone.** `bgit.lock`, `bgit-switching` and `bgit-desk-*` in `.git`, and `objects/bgit-scratch`, are no longer read, changed or removed, and stop nothing. They can be deleted once no older bgit runs there.
- **One function changes the working folder.** `turn.between` takes the old tree, the new tree, the index and the sparse rules, and gives a plan, or Git's own list of the files in the way. Nothing is touched before the whole plan is known. `Plan.ready` reads every piece that is about to be written, `Plan.carry` removes files and writes the new ones in place, as Git does, and `Plan.entered` gives the index that goes with them. `switch`, `checkout`, `restore`, `pull`, `receive` and `recover` all use it. The index is locked first and lands after the files, then the branch, then its settings, then `HEAD`.
- A pack of new pieces has a `.keep` beside it until the command that wrote it ends, so a `git repack` at that moment leaves it alone. A killed command leaves the `.keep`, as a killed `git fetch` does; `bgit gc` works around it and names it.
- What a command changes is on the disk before it prints. `out.put` is the one place that writes a result: a pipe nobody reads ends with Git's 141, a full disk with 128, and a closed output is no error.
- Of what is stored, bgit removes only what it has just read through in another place. `gc` unpacks every pack whole, checks it against its list and finds each of its pieces in the new pack before the old one goes. `snapshot` replaces its last copy only if a checksum over the contents of every file in it still agrees, and publishes a new one only if it holds exactly the files this run made.
- Every setting a command needs is read, and what a new branch will follow is worked out, before the first change. "Nothing was changed" is said only when that is so.
- A piece found on the disk counts as saved only once it has been unpacked and agrees with its name. That is checked before a branch moves to it.
- **An index keeps its form.** `index` writes version 2, 3 or 4, whichever it found, and a new one as `index.version`, `GIT_INDEX_VERSION` and `feature.manyFiles` ask. The blocks Git may add to save time, such as its list of untracked files, are left out.
- A file whose date no longer fits its entry is compared, and its new date goes into the index. Where Git writes such a file anew, as in `restore` and `checkout -f`, bgit does too.
- More than 100 new files go into one pack instead of 100 small files.
- Every incoming file is unpacked and compared with its name before the first old one goes.
- A rename takes the locks of both names, `HEAD`, `packed-refs` and the settings before it writes any of them, and puts everything back if the disk fails partway.
- The whole command line is checked against one table (`view/words`) before the repository is opened: each flag, whether it takes a value, which exclude each other and how many names. An empty value or name is refused and never taken for none. Only what is typed is read as a pattern, never the folder it is typed in.
- `receive` and `recover` change only the index entries of files that differ between the two versions, and refuse if one of those holds a version that is only staged.
- `save`, `receive` and `recover` with `--dry-run` take no lock and write nothing under `.git`. `commit --dry-run` takes the lock of the index for a moment, as Git does. `receive --dry-run` looks at what the server sends in a folder of its own that it takes away again.
- Which local name follows which remote branch comes from the fetch settings, read in one place, `names`. A setting bgit cannot follow is refused before anything is fetched, pruned or deleted.
- A clone that fails takes away only the files on its list, and stops at a file it needs that something else has put there.
- A version that holds a file name such as `../x` or `.git/config`, or two names your disk cannot tell apart, is refused before anything is written.

## Files

| | |
| --- | --- |
| `vault` `history` `choose` `same` `names` | Packs, commits, which commits, which paths, what a name means |
| `weave` `lanes` `spans` `reach` | Orders and sides of a range, the graph, following lines, every piece of a range |
| `compare` `renames` `lines` `patch` `combine` `attrs` `blame` `pretty` | Trees, renamed files, text, patches, merges and what they look like |
| `index` `state` `spec` `dress` | The index, the working folder, path patterns, line endings |
| `nested` `columns` | What a submodule gained and lost, names laid out in columns |
| `lock` `mark` `refs` | Git's locks, what this run made, moving branches |
| `turn` `sparse` `plant` | The plan for a change of the working folder, which files a sparse checkout has, writing them |
| `stow` `stage` `tree` `guard` `ledger` | Writing pieces, staging, trees, holding a new pack, what a clone made |
| `fetch` `unpack` `bundle` | The wire, indexing what arrives, packing what leaves |
| `delta` `tidy` `chart` | Delta compression, `gc`, the commit-graph |
| `upload` `receive` `shelf` `house` `snapshot` | The server, making a repository, its backup |
| `folder` `work` `graph` `ask` | `save`, `send`, `receive` and `recover` |
| `settings` `config` `tongue` | What the settings say, which values Git accepts, and whether Git would speak another language |
| `ident` | Whose name goes on a commit |
| `shape` | What a commit-graph and a multi-pack-index hold, and whether they are whole |
| `base` `disk` | Ids, refusals and what a damaged file is called, and reading a file that may not be there |
| `out` `crew` | Standard output, and many workers writing to it in order |
| `view/pager` `view/words` `view/guard` | The pager, the options, and what kind of repository this is |
| `view/ask` `view/home` `view/revs` `view/tips` `view/paths` `view/opts` | The asking commands: which there are, where the repository is, names of versions, branches, path patterns, options |
| `view/grep` `view/pattern` | Searching files |
| `view/parse` `view/shell` `view/refs` `view/format` `view/trail` `view/files` `view/cat` | `rev-parse` and its `--parseopt`, branches and tags and their formats, trailers, listing and showing pieces |
| `view/setting` `view/urls` `view/far` `view/small` `view/shun` `view/traits` | Settings, addresses, remotes, and the small ones |
| `view/describe` `view/short` `view/flog` `view/plumb` | `describe`, `shortlog`, `reflog`, and the diffs for scripts |
