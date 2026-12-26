# How bgit works

bgit is a library in `core/` and a command in `cli/`. `reader/` is a second, smaller command. Everything is Blood. It never runs `git`. It starts other programs only where Git does too: `ssh`, `curl`, your editor, your pager and your hooks.

## Reading

**The pack is memory.** `vault` maps each pack and its index read-only and never copies them. A lookup guesses where an id sits from its first bytes, since ids are spread evenly, and usually lands in two or three tries instead of twenty. Each worker has its own small cache of unpacked pieces, because the next version of a file is nearly always stored as a change to this one.

**History is one flat table.** A long walk through history is a chain of small dependent reads, which one core does slowly. When a command is going to need most of the history, `history` reads every commit at once instead: Git keeps commits together at the front of a pack, so workers take slices of that stretch, unpack only the first few lines of each commit and fill one table. The walk then happens in memory. The table is a guess about what will be needed, never about what is true: a commit that is not in it is read the ordinary way. If Git's commit-graph file is there, it fills the table instead.

**Work is split, output is not.** Patches, statistics, searches and formatting are done by many workers a few commits at a time. `crew` puts the pieces back in order and writes each one as soon as everything before it is out, so `bgit log -p | head` still answers at once.

**Paths follow only the branches that matter.** `log -- path` works out the file's id at every commit along a whole branch in parallel, then steps into a merged branch only where the merge changed the path. That gives the simplification Git does, in the same order.

**Blame compares ahead of time.** The versions of a file that differ from their parents are known once its path has been followed, so `blame` makes all of those comparisons in parallel and then hands lines back through history in one pass.

**Status visits each folder once.** Folders are shared between workers. Each one lists the folder, checks the files Git tracks there and looks for new ones, and reads ignore files only when it meets a name Git does not know.

**A reading command takes only what a table says.** `cli/words` lists every flag of `log`, `show`, `diff`, `blame`, `status` and `rev-list`: the values it takes, whether the value may be the next word, whether it may come twice, and which flags exclude each other. The rest is refused before a repository is opened, and so is an empty value. A flag or a pair goes into the table once it has been compared with Git. A name that is neither a version nor clearly a file is refused too, since it may be a way of naming a version that bgit does not know.

**Settings are checked first.** Git stops at a setting it does not accept, such as `push.default=bad`. `settings` lists what each may hold, and these commands and `branch` refuse the same ones before they print anything.

**What a branch follows has three answers.** `names.upstream` follows Git's rules for `branch.X.remote`, `branch.X.merge`, the fetch settings, their exclusions and a remote of `.`. It says that nothing is set, which name it is, or that it cannot be certain. In the last case `status` and `branch -v` stop, and `branch -d` keeps the branch.

## A program that only reads

`tools/check` also builds `build/bgit-read`: the six reading commands with help and version, from the same code, in its own package `reader/`.

- Blood hands the file system to a program as a service. This one gets it through a layer in which every call that writes, makes, renames, links, locks, flushes, dates or removes fails, and a file can be opened only for reading.
- Four calls go past that service, and each is declared by name: `lstat` for who owns a file, `ioctl` for how wide the terminal is, `chdir` for `-C`, and `execve`, with which it starts itself again for `-c`, `--git-dir` and `--work-tree`.
- What it cannot reach is not in the file. `nm -D` on Linux lists what it was linked with: no rename, unlink, mkdir, link, fsync, chmod, lock or socket. `ftruncate` is there, brought in by the standard library, and no file is ever open for writing.
- It starts one other program, the pager, on a terminal, as Git does. The pager is chosen by the person's own settings and can do anything. `--no-pager` leaves it out.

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
- Of what is stored, bgit removes only what it has just read through in another place. `gc` unpacks every pack whole, checks it against its list and finds each of its pieces in the new pack before the old one goes. `snapshot` removes its oldest copy only if that copy still holds exactly what its list says, the newest holds all its branches lead to, and enough newer ones have passed the whole check again in the same run.
- Every setting a command needs is read, and what a new branch will follow is worked out, before the first change. "Nothing was changed" is said only when that is so.
- A piece found on the disk counts as saved only once it has been unpacked and agrees with its name. That is checked before a branch moves to it.
- More than 100 new files go into one pack instead of 100 small files.
- `switch`, `restore` and `pull` look at every file first and touch nothing if your changes would be lost. Every incoming file is unpacked and compared with its name before the first old one goes.
- A rename takes the locks of both names, `HEAD`, `packed-refs` and the settings before it writes any of them, and puts everything back if the disk fails partway.
- The whole command line is checked against one table (`cli/words`) before the repository is opened: each flag, whether it takes a value, which exclude each other and how many names. An empty value or name is refused and never taken for none. Only what is typed is read as a pattern, never the folder it is typed in.
- `receive` and `recover` change only the index entries of files that differ between the two versions, and refuse if one of those holds a version that is only staged.
- A dry run takes no lock and writes nothing under `.git`. `receive --dry-run` looks at what the server sends in a folder of its own that it takes away again.
- Which local name follows which remote branch comes from the fetch settings, read in one place, `names`. A setting bgit cannot follow is refused before anything is fetched, pruned or deleted.
- A clone that fails takes away only the files on its list, and stops at a file it needs that something else has put there.
- A version that holds a file name such as `../x` or `.git/config`, or two names your disk cannot tell apart, is refused before anything is written.

## The server and the backup

- **A push waits outside.** What arrives is stored in `objects/tmp_objdir-incoming-…`, checked there and shown there to a `pre-receive` hook. It moves in only once it is wanted, so what is refused leaves nothing behind. All of this is Git's own way.
- **The rules are read in one place.** `rules` holds every setting of `receive` and `transfer`, what it may be, and whether bgit follows it. A name that is not in the tables stops the repository from being served.
- **`fsck` knows the faults Git knows,** by Git's names and with Git's words. A push and a backup ask it the same.
- **A folder counts as sent only when all of it was.** A history in which a folder goes back to an earlier state can lead round in a circle: this version leaves a folder out because its parent has it, the parent because its own parent has it, and the first because the folder on top was seen before. So `bundle` and `fetch.whole` remember a folder only if nothing under it was left out.
- **A backup is a new folder and one rename.** Nothing is swapped, so there is no moment without a good copy. The list in a copy is in the form `sha1sum -c` reads.
- **`snapshot` takes no lock on the server.** It reads the branches until two readings agree and only then the pieces, since a push writes them the other way round. The check afterwards shows that nothing was missed.

## Files

| | |
| --- | --- |
| `vault` `history` `choose` `same` `names` | Packs, commits, which commits, which paths, what a name means |
| `compare` `renames` `lines` `patch` `combine` `attrs` `blame` `pretty` | Trees, renamed files, text, patches, merges and what they look like |
| `index` `state` `spec` `dress` | The index, the working folder, path patterns, line endings |
| `stow` `stage` `tree` `plant` `ledger` | Writing pieces, staging, trees, checking files out, what a run made |
| `fetch` `unpack` `bundle` | The wire, indexing what arrives, packing what leaves |
| `delta` `tidy` `chart` | Delta compression, `gc`, the commit-graph |
| `upload` `receive` `rules` `house` `snapshot` `fsck` | The server, what a repository allows, the backup, what is wrong with a piece |
| `refs` `shelf` | Branches and what is flushed |
| `folder` `lay` `work` `graph` `ask` | `save`, `send`, `receive` and `recover` |
| `settings` `config` | What the settings say, and which values Git accepts |
