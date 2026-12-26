# How bgit works

bgit is a library in `core/`, the reading commands in `view/` and the full command in `cli/`. Six of those show history and changes: `log`, `show`, `diff`, `status`, `blame` and `rev-list`. The others are [the ones that scripts and editors ask](#asking). `reader/` is a second, smaller command. Everything is Blood. It never runs `git`. It starts other programs only where Git does too: `ssh`, `curl`, your editor, your pager and your hooks.

## Reading

**The pack is memory.** `vault` maps each pack and its index read-only and never copies them. A lookup guesses where an id sits from its first bytes, since ids are spread evenly, and usually lands in two or three tries instead of twenty. Each worker has its own small cache of unpacked pieces, because the next version of a file is nearly always stored as a change to this one.

**History is one flat table.** A long walk through history is a chain of small dependent reads, which one core does slowly. When a command is going to need most of the history, `history` reads every commit at once instead: Git keeps commits together at the front of a pack, so workers take slices of that stretch, unpack only the first few lines of each commit and fill one table. The walk then happens in memory. The table is a guess about what will be needed, never about what is true: a commit that is not in it is read the ordinary way. If Git's commit-graph file is there, it fills the table instead.

**Work is split, output is not.** Patches, statistics, searches and formatting are done by many workers a few commits at a time. `crew` puts the pieces back in order and writes each one as soon as everything before it is out, so `bgit log -p | head` still answers at once.

**Paths follow only the branches that matter.** `log -- path` works out the file's id at every commit along a whole branch in parallel, then steps into a merged branch only where the merge changed the path. That gives the simplification Git does, in the same order.

**Blame compares ahead of time.** The versions of a file that differ from their parents are known once its path has been followed, so `blame` makes all of those comparisons in parallel and then hands lines back through history in one pass.

**Status visits each folder once.** Folders are shared between workers. Each one lists the folder, checks the files Git tracks there and looks for new ones, and reads ignore files only when it meets a name Git does not know.

**A reading command takes only what a table says.** `view/words` lists every flag of `log`, `show`, `diff`, `blame`, `status` and `rev-list`: the values it takes, whether the value may be the next word, whether it may come twice, and which flags exclude each other. The rest is refused before a repository is opened, and so is an empty value. A flag or a pair goes into the table once it has been compared with Git. A name that is neither a version nor clearly a file is refused too, since it may be a way of naming a version that bgit does not know.

**Settings are checked first, against one table.** `settings` lists every setting of Git 2.56 and every `GIT_` variable in its program, and says for each whether it is followed, has no effect on these commands or is refused, for which output, and what it may hold. A setting of one of Git's own sections that is not listed is refused. Git stops at a value it does not accept, such as `push.default=bad`, and so do these commands and `branch`, before they print anything. A setting that belongs to another program is left alone. The lists were made by running Git with and without each one. Any command can ask with `settings.checked(text, scopes)`: `text` is what `config.all` gives, and `scopes` are the words in the third column that apply to this run, with `always` among them. **"nothing" was proved for the reading commands only.** The asking commands were swept the same way: every setting `git help --config` lists, with several values, and every `GIT_` variable, over fifty command lines. A command that writes adds a row for each setting that matters to it, with its own scope, before it relies on the table.

## Asking

`grep`, `rev-parse`, `symbolic-ref`, `for-each-ref`, `show-ref`, `tag` as a list, `ls-files`, `ls-tree`, `cat-file`, `describe`, `name-rev`, `shortlog`, `reflog`, `whatchanged`, `diff-tree`, `diff-index`, `diff-files`, `count-objects`, `check-ignore`, `check-attr`, `check-ref-format`, `check-mailmap`, `var`, `config` when it only reads, `remote` when it only lists, and `ls-remote` for a repository on this disk. Scripts run these many times and read what they print, so a wrong byte does harm and a slow start is felt.

- **`view/ask` has the list and hands each name to its file.** `desk` checks the folder, its owner, the settings and the variables once for all of them. `home` finds the repository as Git does, with the same words when there is none.
- **Names have one reader.** `revs` turns every way of naming a version into an id, with Git's warnings and errors, and `tips` reads branches and tags without listing them all. `paths` reads path patterns with their magic.
- **Two kinds of ending.** Where Git itself says no, these print Git's own words and end with Git's code. Inside the program that is the code `git N`, which `view/run` prints as it stands. Where bgit does not know, it refuses with its own words and 2 or 3, as everywhere, before it reads standard input or prints anything.
- **`config`, `remote`, `tag`, `reflog` and `symbolic-ref` have a half that writes.** `setting.reads`, `far.reads`, `refs.lists` and `flog.reads` say which half a command line belongs to. The half that writes is refused here.
- **`grep` runs on every core.** Files, or the pieces of a version, go out to workers and `crew` puts the answers back in order. `pattern` turns Git's three pattern languages into the ones Blood's engine reads, finds the letters a match must hold, and looks only at files that have them. What it cannot translate exactly it refuses. Git drops the first line of its output when it uses threads and shows context, and so does this.
- **`plumb` compares without tidying.** `diff-files` and `diff-index` go by the times and sizes in the index, as Git does, and list a file whose time has moved even if it holds the same text.
- **The pager comes only where Git starts one**: for `grep`, `shortlog`, `reflog`, `whatchanged`, a list of tags and a list of settings, and for the rest when `pager.NAME` asks for it.

## What every reading command keeps to

**A warning is output too.** Where Git warns, bgit prints the same words or refuses. Lines in `.gitattributes` that Git complains about are looked for before anything is printed, which means reading the index and every folder's attributes for commands that show changes. Where Git would write in another language, bgit refuses what is translated.

**Every byte leaves one way.** `out` writes to standard output and turns the first failure into an ending: 128 and a message for a full disk (255 for a single file from `show`, as in Git), and the same signal as Git for a closed pipe. The commands that write ignore a closed pipe, so it never stops one between two changes. In a reading command a failure is never 1, because 1 means that `diff` found a difference.

**Helper files are looked at first.** `shape` checks a commit-graph and a multi-pack-index before a reading command uses the pack. Git complains about a damaged one, so bgit refuses it. A piece that a partial clone does not hold is a refusal too, since Git would fetch it.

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
- Every change happens under one lock with a journal, so a command that was killed is tidied up by the next one.
- A lock bgit finds is removed only when it can be nothing but bgit's own: a hard link of a draft the journal names for this machine, or a file that still holds the mark bgit wrote into it, which no other program writes. The run that made a lock also knows it by the bytes it has itself put there, but no later run takes a number, a size or any bytes as proof, so on a disk without hard links, such as FAT32 or ExFAT, a lock killed after it was filled stays and bgit names the file to delete. Version 0.1.0 left only a number, so its locks are also cleared by number, in a bare repository on a disk with hard links.
- bgit removes or replaces only what this run made, or what a list left by an earlier run shows that bgit made. A name proves nothing. A draft is created so that it must not exist yet, and `ledger` writes down its path and inode before anything goes in. The next run clears what is on such a list and still the same file, and leaves everything else. The lists are `made` in the run's own folder `.git/bgit-desk-*`, which the journal names, and `objects/bgit-scratch` for drafts among the pieces. A clone keeps its list in the folder for temporary files.
- Of what is stored, bgit removes only what it has just read through in another place. `gc` unpacks every pack whole, checks it against its list and finds each of its pieces in the new pack before the old one goes. `snapshot` replaces its last copy only if a checksum over the contents of every file in it still agrees, and publishes a new one only if it holds exactly the files this run made.
- Every setting a command needs is read, and what a new branch will follow is worked out, before the first change. "Nothing was changed" is said only when that is so.
- A piece found on the disk counts as saved only once it has been unpacked and agrees with its name. That is checked before a branch moves to it.
- More than 100 new files go into one pack instead of 100 small files.
- `switch`, `restore` and `pull` look at every file first and touch nothing if your changes would be lost. Every incoming file is unpacked and compared with its name before the first old one goes.
- A rename takes the locks of both names, `HEAD`, `packed-refs` and the settings before it writes any of them, and puts everything back if the disk fails partway.
- The whole command line is checked against one table (`view/words`) before the repository is opened: each flag, whether it takes a value, which exclude each other and how many names. An empty value or name is refused and never taken for none. Only what is typed is read as a pattern, never the folder it is typed in.
- `receive` and `recover` change only the index entries of files that differ between the two versions, and refuse if one of those holds a version that is only staged.
- A dry run takes no lock and writes nothing under `.git`. `receive --dry-run` looks at what the server sends in a folder of its own that it takes away again.
- Which local name follows which remote branch comes from the fetch settings, read in one place, `names`. A setting bgit cannot follow is refused before anything is fetched, pruned or deleted.
- A clone that fails takes away only the files on its list, and stops at a file it needs that something else has put there.
- A version that holds a file name such as `../x` or `.git/config`, or two names your disk cannot tell apart, is refused before anything is written.

## Files

| | |
| --- | --- |
| `vault` `history` `choose` `same` `names` | Packs, commits, which commits, which paths, what a name means |
| `compare` `renames` `lines` `patch` `combine` `attrs` `blame` `pretty` | Trees, renamed files, text, patches, merges and what they look like |
| `index` `state` `spec` `dress` | The index, the working folder, path patterns, line endings |
| `stow` `stage` `tree` `plant` `ledger` | Writing pieces, staging, trees, checking files out, what a run made |
| `fetch` `unpack` `bundle` | The wire, indexing what arrives, packing what leaves |
| `delta` `tidy` `chart` | Delta compression, `gc`, the commit-graph |
| `upload` `receive` `refs` `shelf` `house` `snapshot` | The server, branches, the lock and its journal |
| `folder` `lay` `work` `graph` `ask` | `save`, `send`, `receive` and `recover` |
| `settings` `config` `tongue` | What the settings say, which values Git accepts, and whether Git would speak another language |
| `shape` | Whether the commit-graph and the multi-pack-index are whole |
| `out` `crew` | Standard output, and many workers writing to it in order |
| `view/pager` `view/words` `view/guard` | The pager, the options, and what kind of repository this is |
| `view/ask` `view/home` `view/revs` `view/tips` `view/paths` `view/opts` | The asking commands: which there are, where the repository is, names of versions, branches, path patterns, options |
| `view/grep` `view/pattern` | Searching files |
| `view/parse` `view/shell` `view/refs` `view/format` `view/trail` `view/files` `view/cat` | `rev-parse` and its `--parseopt`, branches and tags and their formats, trailers, listing and showing pieces |
| `view/setting` `view/urls` `view/far` `view/small` `view/shun` `view/traits` | Settings, addresses, remotes, and the small ones |
| `view/describe` `view/short` `view/flog` `view/plumb` | `describe`, `shortlog`, `reflog`, and the diffs for scripts |
