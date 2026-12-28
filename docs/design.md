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

**Two parts and folded folders are one index.** `index.read` puts a split index together from both files, and opens the folders a sparse index keeps whole from their trees, so nothing else has to know. `status` and `diff` ask `state.opened` instead, which leaves those folders shut until something staged lies in one or one is on the disk. bgit writes a split index whole, and Git splits it again. A command that would change a sparse index is refused by `add.take`, because Git names its folded folders in what it prints and folds them again itself.

**What a submodule holds is asked once.** `state.messes` says of each whether tracked files changed and whether new ones are there, as deep as they are nested, and heeds `submodule.X.ignore`, `.gitmodules`, `diff.ignoreSubmodules` and `--ignore-submodules` in that order. Leaving new files out, as `-uno` and the plumbing do, does not outweigh a submodule's own `ignore`, and a submodule's own `status.showUntrackedFiles` counts inside it. What cannot be told is a refusal.

**Status visits each folder once.** Folders are shared between workers. Each one lists the folder, checks the files Git tracks there and looks for new ones, and reads ignore files only when it meets a name Git does not know.

**A reading command takes only what a table says.** `view/words` lists every flag of `log`, `show`, `diff`, `blame`, `status`, `rev-list` and the three `merge-` commands: the values it takes, whether the value may be the next word, whether it may come twice, and which flags exclude each other. The rest is refused before a repository is opened, and so is an empty value. A flag or a pair goes into the table once it has been compared with Git. A name that is neither a version nor clearly a file is refused too, since it may be a way of naming a version that bgit does not know.

**A command that writes has rows of its own.** What a setting does to the six reading commands says little about `commit`. `WRITING` holds the rows for commands that write, and `settings.writing(verb)` says which scopes a command has. `view/guard.ready` asks for all of them before anything is read or changed, and an option can bring in one more scope, as `--amend` does. These rows were made the same way: every setting and variable with about twelve values each, through both programs, comparing the files, the index, the names, the reflogs, the rest of `.git`, the output and the exit code. A new command that writes gets its rows before it relies on the table.

**Settings are checked first, against one table.** `settings` lists every setting of Git 2.56 and every `GIT_` variable in its program, and says for each whether it is followed, has no effect on these commands or is refused, for which output, and what it may hold. A setting of one of Git's own sections that is not listed is refused. Git stops at a value it does not accept, such as `push.default=bad`, and so do these commands and `branch`, before they print anything. A setting that belongs to another program is left alone. The lists were made by running Git with and without each one. A command asks with `settings.checked(text, scopes)`: `text` is what `config.all` gives, and `scopes` are the words in the third column that apply to this run, with `always` among them. The asking commands were swept the same way: every setting `git help --config` lists, with several values, and every `GIT_` variable, over fifty command lines.

## Asking

`grep`, `rev-parse`, `symbolic-ref`, `for-each-ref`, `show-ref`, `tag` as a list, `ls-files`, `ls-tree`, `cat-file`, `describe`, `name-rev`, `shortlog`, `reflog`, `whatchanged`, `diff-tree`, `diff-index`, `diff-files`, `count-objects`, `check-ignore`, `check-attr`, `check-ref-format`, `check-mailmap`, `var`, `config` when it only reads, `remote` when it only lists, and `ls-remote` for a repository on this disk. Scripts run these many times and read what they print, so a wrong byte does harm and a slow start is felt.

- **`view/ask` has the list and hands each name to its file.** `desk` checks the folder, its owner, the settings and the variables once for all of them. `home` finds the repository as Git does, with the same words when there is none.
- **Names have one reader.** `revs` turns every way of naming a version into an id, with Git's warnings and errors, and `tips` reads branches and tags without listing them all. One name is looked up in `packed-refs` by halving it, where the file says that it is sorted, and each line that is looked at is checked. A name that is not met that way is looked for from end to end before it is said not to be there, so a file that is wrongly called sorted hides nothing. `paths` reads path patterns with their magic.
- **Two kinds of ending.** Where Git itself says no, these print Git's own words and end with Git's code. Inside the program that is the code `git N`, which `view/run` prints as it stands. Where bgit does not know, it refuses with its own words and 2 or 3, as everywhere, before it reads standard input or prints anything. `grep` holds 8 MiB before its first byte and the others 64 KiB, so a refusal that comes to light later finds nothing printed yet when the answer is short. Two things come to light only on the way: a line of a batch that bgit does not know, and a damaged file. Both end with 3, so that a script can hand the case to Git.
- **`config`, `remote`, `tag`, `reflog` and `symbolic-ref` have a half that writes.** `setting.reads`, `far.reads`, `refs.lists` and `flog.reads` say which half a command line belongs to. `cli/stand` takes the half that writes, and that of `symbolic-ref` is refused.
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
- A check that costs a few instructions is always made. One that would mean reading everything is not: the checksum over the whole index, an unpacked piece against its own name, and the ids inside a commit-graph are left to `git fsck`, as Git leaves them. A loose piece and what a branch or tag names are held against their names when they are read. The kind and the size alone of a loose piece come from its first bytes, as in Git.
- If one copy of a piece is damaged and another is whole, bgit says so and refuses. Git uses the other.

**Helper files are looked at first.** `vault.open` has `shape` check a commit-graph and a multi-pack-index for every command. Git complains about a damaged one, so bgit refuses it. A piece that a partial clone does not hold is a refusal too, since Git would fetch it.

**The pager is started directly.** `pager` waits until there is something to show, then starts the program Git would start, with a shell only when its command needs one, and hands it standard output. An interrupt closes the pipe and waits for the pager before bgit ends. A pager that only the settings of a repository name is refused.

**Every command runs with one set of services.** Blood compiles a function again for each set of layers it is reached with, so a second layer over the output or the environment is a second copy of every command below it. Standard output and the environment therefore have one layer each, `voice.Voice` and `voice.Around`, and what differs (a pager, output that is kept, a run that listens for signals, another variable) is a value in them. Give those layers another value; never lay a new one over them.

**What a branch follows has three answers.** `names.upstream` follows Git's rules for `branch.X.remote`, `branch.X.merge`, the fetch settings, their exclusions and a remote of `.`. It says that nothing is set, which name it is, or that it cannot be certain. In the last case `status` and `branch -v` stop, and `branch -d` keeps the branch.

## A program that only reads

`tools/check` also builds `build/bgit-read`: all the reading commands with help and version, from the same code, in its own package `reader/`. It is built from `core/` and `view/` alone, so it lists no network rights.

- Blood hands the file system to a program as a service. This one gets it through a layer in which every call that writes, makes, renames, links, locks, flushes, dates or removes fails, and a file can be opened only for reading.
- Seven calls go past that service, and each is declared by name: `lstat` for who owns a file, `ioctl` for how wide the terminal is, `chdir` for `-C`, and `pipe`, `dup2`, `close` and `fcntl` to connect the pager. It never starts itself again: `-c`, `--git-dir` and `--work-tree` are laid over the environment.
- What it cannot reach is not in the file. `nm -D` on Linux lists what it was linked with: no rename, unlink, mkdir, link, fsync, chmod, lock or socket. `ftruncate` is there, brought in by the standard library, and no file is ever open for writing.
- It starts one other program, the pager, on a terminal, as Git does. The pager is chosen by the person's own settings and can do anything. `--no-pager` leaves it out.
- Its name stands in one place, `NAME` in `reader/main.blood`: help, version and every refusal take it from there.
- `version` names the commit it was built from. `tools/stamped` takes it from Git, or from `tools/commit`, which `git archive` fills in, so a build from an archive knows it too.

## Comparing text

`lines` finds what two files share at each end by comparing memory, and looks closely only at the part between. It is Myers' algorithm with the same shortcuts and the same tidying of moved hunks as Git, written from scratch for Blood, because a different but equally valid patch would still be a different patch.

`--minimal` turns one shortcut off. `patience` and `histogram` look over both files whole, pin down the lines that are unique or rarest, and go on either side of them, handing a part with nothing to pin to Myers. With `histogram`, Git 2.54 and later go over a run of changes once more with Myers when tidying has moved it up against lines taken from the other file, so bgit does the same. `log -G` always uses the default way, as Git does.

## Merging

The library in `core/merge*` works out a merge and changes nothing. It takes two versions and gives back the merged folder's id, the files that clash with their three versions, what there is to say about it, and every new piece still in memory. `merge-base`, `merge-file` and `merge-tree` are thin commands on top, and whatever moves a branch or a file later stands on the same answer. `Store.reached` hands over only the pieces the answer needs, so a merge that is thrown away leaves nothing behind.

**Where two branches meet** is `merge_base`. It walks back from both tips, newest first, and stops as soon as nothing one-sided is left. With a commit-graph the walk goes by its generations, which is also what decides the one base Git names when there are several. Without one, reading the commits is what takes the time: once a walk has had to read a thousand of them, all cores read ahead of it, to the walk's own horizon and the same distance again, at least an hour of history. Reading ahead decides nothing. The walk still visits every commit itself, in its own order.

**A folder is opened only if its content can matter.** `merge_walk` lines up the three versions of a folder and copies what is the same in all of them without looking further. A folder only one side changed is taken as it is, unless a file that went missing in it could have been renamed. Such folders wait, and are opened if a rename could end in them. When enough of them were opened and Git would start again with the renames it has learned, bgit starts again too, because the second walk can come to another answer.

**Renames are found the way Git finds them,** in its order, because the order decides which of two equal candidates wins: the same content first, then the same name in the folder most of its neighbours went to, then likeness. Only a missing file that matters is a candidate: one that the other side changed, or whose folder seems to have been renamed while the other side added files to it. Then whole renamed folders are worked out, and files added on the other side follow them.

**Every path is settled on its own,** by one rule for each combination of what the three versions hold, from the last path to the first. The texts are merged ahead of that on all cores and picked up in order. `merge_text` compares the base with each side and joins the two lists of changes. The base's lines are hashed once for both, and lines both texts share at their ends are not hashed again.

**Several bases are merged into one first,** the oldest two, then that with the next, each time as a merge of its own whose clashes stay in the files. That is why everything above takes a depth.

**Attributes have a memory in Git, so they have one here.** `merge`, `conflict-marker-size` and, while renormalizing, the line endings come from the `.gitattributes` that were in force when a merge first needed them, and they stay for the merges of bases that follow.

What Git would lose, bgit refuses. When one side renames a folder into one that neither side changed, Git 2.56 leaves out what that folder held, and it does the same where a folder was replaced by a file on one side and renamed on the other. bgit notices that a folder it has filled would be hidden, and stops with the way around it.

A driver that runs a program is refused, and so is `-X subtree` without a folder, which asks Git to guess.

## Merging, replaying and putting aside

`merge`, `cherry-pick`, `revert`, `rebase`, `stash` and `reset` each work out a tree, and then one function, `turn`, brings the folder to it. `weave` holds what they share. What they write while they wait for a person (`MERGE_MSG`, `sequencer`, `rebase-merge`) has Git's names and Git's form, so either program can finish what the other began.

- **The whole way is looked at before the first step.** `weave.passable` takes the versions a rebase or a row of picks goes through and asks for every file on the way there, and on the way back, whether bgit can write it. A filter in the middle is refused at the start and not halfway, where `--abort` would meet it too.
- **What was set aside comes back on every way out.** Until the branch has moved, any failure of a merge or a rebase brings the autostash back and takes away what the command had written about itself. Edits that do not fit go into the list of stashes. If that list cannot be written, the id of the stash is printed, and never before that is the note of it taken away.
- **A stash is looked over whole first.** That its files which Git does not track have a place, that nothing stands where a folder has to go, and that every piece can be written is known before a file, the index or a branch changes. `stash branch` asks this before it makes the branch.
- **Nothing that is saved nowhere is overwritten.** Git loses files here in a few cases: `stash` where a folder stands in place of a tracked file, also with `-k`, and `stash pop --index` for edits outside a sparse checkout. bgit refuses these. Without `--index` it writes such edits into the folder, as Git does.
- **A group of fixups ends with its last line,** whether that line made a commit or was dropped because it changed nothing. What was remembered about the group is told to the `post-rewrite` hook and forgotten there, so it cannot reach the next one.
- **The folder you stand in stays,** also when `stash -u` empties it.
- **A conflict is read in one place.** `rift` in `view/diff` goes through the versions the index holds of a file in conflict and gives either both sides for `combine` or a change marked `clash`, which every output knows as unmerged. `diff`, `diff-files` and `diff-index` ask it.
- **A conflict that is settled is still known.** The index keeps the three versions of a file after `add`, and `rerere forget` works from those.
- **Many picks are one step on the disk where they can be.** `forge` works out a row of commits in memory and lands them together. It stops before the first one that needs a person or a hook.

## Indexing a pack from many places at once

A pack is a run of compressed pieces with no list of where each one starts. You find the next piece by unpacking this one, so Git reads a new pack from front to back on one core before it can use the others.

`unpack` cuts the pack into sections. In each one a worker looks for a place that could be the start of a piece: a sensible header, then a valid zlib stream of exactly the promised size with a matching checksum. From there it carries on into the next section.

The guess is then proved. The first section starts at a known place, so its chain is certain. If it ends exactly where the next section's worker began, that section is certain too, and so on to the end. A section that does not line up is read again from the right place. The index that comes out is identical, byte for byte, to the one `git index-pack` writes.

## Writing

- A commit's pieces are on the disk before the branch moves to it.
- **A file of the repository changes the way Git changes it.** `lock` makes `X.lock` so that it must not exist yet, before X is read and also when there is no X. The new text goes in, is flushed, and is renamed over X. Git, an editor that runs Git and another bgit all see the same lock and stop. bgit stops at theirs too, names the file, and waits only where Git waits: a tenth of a second for a branch, a second for `packed-refs`, or what `core.filesRefLockTimeout` and `core.packedRefsTimeout` say.
- **Branches move in one step.** `refs.reserve` takes the lock of every name a command will move, in the order Git takes them, and compares each with the value it expects. `land` writes the history of each name and renames the locks. Until then nothing has moved, and dropping the reservation takes the locks away. With sixteen names or more, the locks are written and flushed on many threads at once, all before the first rename. The folders are then flushed once each, and so are the histories of names that are new; the history of a name that moves is flushed before it moves, as always.
- **What a run made is on a list in memory.** `mark` writes down each lock and draft with its inode as it is made, and forgets it when it has been renamed into place. A command that fails, or that a signal stops, takes away what is on the list and is still the same file. Nothing on the disk says what bgit was doing, and no run looks for what an earlier one left. A run that is killed outright leaves what a killed Git leaves, such as a lock, and the next one names it and stops. `tools/kill` and `tools/faults` hold Git to the same rules beside bgit.
- **What 0.3.0 and earlier left is left alone.** `bgit.lock`, `bgit-switching` and `bgit-desk-*` in `.git`, and `objects/bgit-scratch`, are no longer read, changed or removed, and stop nothing. They can be deleted once no older bgit runs there.
- **One function changes the working folder.** `turn.between` takes the old tree, the new tree, the index and the sparse rules, and gives a plan, or Git's own list of the files in the way. Nothing is touched before the whole plan is known. `Plan.ready` reads every piece that is about to be written, `Plan.carry` removes files and writes the new ones in place, as Git does, and `Plan.entered` gives the index that goes with them. `switch`, `checkout`, `restore`, `pull`, `receive` and `recover` all use it. The index is locked first and lands after the files, then the branch, then its settings, then `HEAD`.
- **What stands where a tracked file was is yours.** A command that goes back, such as `rebase --abort`, `rebase --skip` or the first step of an autostash, stops before a folder that took a file's place and holds what is not saved. Only the commands that are asked to throw away, `reset --hard`, `checkout -f` and `switch --discard-changes`, take it. A file marked assume-unchanged or skip-worktree is compared before it is written over, whatever its mark says.
- **Branches are compared by their whole name,** `refs/heads/NAME`, in every question whether another folder uses one.
- A pack of new pieces has a `.keep` beside it until the command that wrote it ends, so a `git repack` at that moment leaves it alone. A killed command leaves the `.keep`, as a killed `git fetch` does; `bgit gc` works around it and names it.
- What a command changes is on the disk before it prints. `out.put` is the one place that writes a result: a pipe nobody reads ends with Git's 141, a full disk with 128, and a closed output is no error.
- Of what is stored, bgit removes only what it has just read through in another place. `gc` unpacks every pack whole, checks it against its list and finds each of its pieces in the new pack before the old one goes. `snapshot` removes its oldest copy only if that copy still holds exactly what its list says, enough newer ones have passed the whole check again in the same run, and the newest has been opened again under its own name.
- Every setting a command needs is read, and what a new branch will follow is worked out, before the first change. "Nothing was changed" is said only when that is so.
- A piece found on the disk counts as saved only once it has been unpacked and agrees with its name. That is checked before a branch moves to it.
- **An index keeps its form.** `index` writes version 2, 3 or 4, whichever it found, and a new one as `index.version`, `GIT_INDEX_VERSION` and `feature.manyFiles` ask. The blocks Git may add to save time, such as its list of untracked files, are left out.
- A file whose date no longer fits its entry is compared, and its new date goes into the index. Where Git writes such a file anew, as in `restore` and `checkout -f`, bgit does too.
- More than 100 new files go into one pack instead of 100 small files.
- Every incoming file is unpacked and compared with its name before the first old one goes.
- A rename takes the locks of both names, `HEAD`, `packed-refs` and the settings before it writes any of them, and puts everything back if the disk fails partway.
- The whole command line is checked against one table (`view/words`) before the repository is opened: each flag, whether it takes a value, which exclude each other and how many names. An empty value or name is refused and never taken for none. Only what is typed is read as a pattern, never the folder it is typed in.
- `receive` and `recover` change only the index entries of files that differ between the two versions, and refuse if one of those holds a version that is only staged.
- `save`, `receive` and `recover` with `--dry-run` take no lock and write nothing under `.git`. `commit --dry-run` takes the lock of the index for a moment, as Git does. `receive --dry-run` looks at what the server sends in a draft of its own that it takes away again, and moves no name.
- Which local name follows which remote branch comes from the fetch settings, read in one place, `names`. A setting bgit cannot follow is refused before anything is fetched, pruned or deleted.
- A clone that fails or is stopped takes away the `.git` it made with all that is in it, and the folders it made around it if nothing else is in them. A `.git` that was there and empty is emptied again. Making a folder and writing down that it was made is one step, and after a stop nothing more is made. The clone stops at a file it needs that something else has put there. What it made is flushed before it says it is done.
- A version that holds a file name such as `../x` or `.git/config`, or two names your disk cannot tell apart, is refused before anything is written.

## Names, settings, folders and patches

`rm`, `mv`, `clean`, `worktree`, `notes`, `apply`, `format-patch`, and the halves of `tag`, `config`, `remote` and `reflog` that write.

- **`cli/stand` hands each name to its file** and holds what they share: opening the repository, taking the index, pathspecs from a file, storing pieces before anything points to them, and ending with Git's own words and code.
- **What takes away knows everything it will take before it takes the first.** `rm`, `clean`, `tag -d`, `worktree remove`, `reflog expire` and `remote remove` make the whole list first and refuse what Git refuses. None goes through a link out of the folder, nor to the `.git` of a submodule that has become a link. A name that points to a folder is taken away as the link it is. What the index names stays under `clean`, whatever stands there now, and with `core.ignorecase` however it is spelled.
- **Every lock is held before the first file moves.** `rm` and `mv` take `.gitmodules` and try the files of a submodule they will rewrite, so one that is busy is a refusal that changed nothing, where Git goes on and warns. `reflog` cuts a log and moves its branch under one lock of the branch. Two sources for one name are settled before too: `tag -d t t` takes nothing away, and `mv -f` writes the last one once.
- **A file under `.git` is made as a draft and moved,** `TAG_EDITMSG` and every file of a new working folder too. `lock.remake` keeps the mode a file had and does not write over one that is read-only. A new working folder is taken away when `worktree add` fails or is stopped. A lock on one that cannot be read is an error, never an open door.
- **The folder a command was started in stays,** also when `-C` then went elsewhere. `place.stood` is the one answer to where that is, for `clean`, `rm`, `mv` and `turn`.
- **One writer for the text of a settings file.** `pen` finds the place Git would write to and keeps every other byte, comments and carriage returns included. `config` gives it one change, `remote` and `branch` a list that lands at once, all under the lock of the file.
- **`grove` is the one reader of the other folders of a repository.** Which there are, which is locked or gone, who holds a branch, and what joins a folder to its place under `.git/worktrees`. `sprout` makes one and fills it through `turn`; `plot` does the rest.
- **Notes are kept in the tree Git would write.** `notes` holds the folders of a notes tree in memory, sixteen ways at each step, opens only the ones it needs, and splits or joins folders where Git does, so the same notes give the same tree. `marry` merges two such trees.
- **A patch is read whole, tried whole and only then written.** `sheet` reads it, with Git's words and line numbers for a damaged one, and places each piece in the text as Git searches for it. `mend` works out every file in memory against the folder or the index, refuses a path that leads through a link, compares a file with the index also when the index says to believe it, and only then writes: one file at a time, each made whole as a draft and moved into place, and the old ones go last. With `--reject` or a conflict it writes what Git writes. A binary part that is damaged stops the whole patch, where Git writes the files before it and says all is well.
- **`post` makes every mail before it writes the first file.** `mail` has the rules of the headers: which words are encoded, where a line breaks, and the patch id. The signature is the number of the Git whose output bgit follows.

## Another repository

`clone`, `fetch`, `pull`, `push`, `send` and `receive` are one road with different ends. `send` is `push` and `receive` is `pull --ff-only`, from the first setting to the last name. They decide nothing of their own: they only say in their own words what the table of the push or the fetch says really happened. Where they promise more than Git, the road itself is asked to be careful: before `receive` moves anything it looks at every path it would replace, ignored files too, and `recover` does the same.

- **One place says what an address means.** `remote` reads the settings of a remote, `url.X.insteadOf` and the old forms, and `pipe` turns the result into ssh, http, https, a folder, a bundle file or a refusal, by the rules of `protocol.allow`. An address that would be taken for an option is refused. An address several remotes push to belongs to none of them.
- **One place says what a refspec means.** `refspec` reads, matches, turns round and shortens them. What to fetch, what to push, what to prune, what `@{u}` is and what a clone writes all come from it.
- **The settings come first.** What `clone -c` says is read before the address, the name of the remote or the folder is chosen. Every `http.*` setting and variable is in one table in `settings`, as followed, without effect here, or refused, and a value Git does not accept is refused before anything is asked.
- **A folder is asked by bgit itself.** `pipe` starts `bgit upload-pack` or `bgit receive-pack` there, two commands with Git's names, options and bytes. They are the parts of the server without its keeping: `upload`, `receive` and `rules`, with `cli/host` for what only a folder has, such as a checked-out branch that a push updates, hooks that speak as they run, and `proc-receive`.
- **`pipe` is the road.** It starts the program or makes the request, asks a credential helper or `GIT_ASKPASS` when the other side wants a name, and never asks at the terminal. Passwords and headers from the settings go to `curl` on its standard input, not on its command line. `keys.described` writes every question to a helper and refuses a value that could end its line, wherever it came from. 
- **What is sent belongs to one address.** `belong` is the one place that reads an address on the web, with the rules Git documents for `http.<url>.*`. What matches settings, what picks a helper and what connects all use its answer, and an address goes on only when it has one plain reading: `belong.plain` says what a server may look like. Neither `curl` nor the client of Blood follows a redirect. `pipe` takes one hop at a time, and before each it decides afresh whether it may go there and what belongs to that server: which password, headers, cookies, proxy and certificates. Nothing from `.netrc` goes out before that server has asked. A server gets what Git would send it, less what is not its own. https goes through `curl`, plain http through Blood's own client. What arrives over http is read as it comes and never held whole.
- **`deal` speaks the protocol,** versions 0, 1 and 2. `haggle` picks which commits to name, in Git's order for `consecutive`, `skipping` and `noop`, and stops where Git stops, so a fetch of a few commits takes one or two questions however long the history is.
- **What arrives goes to a draft on the disk** and is indexed there. Nothing moves until every new name leads to a whole history, checked as far back as what was here before. A fetch that is stopped leaves the names as they were. An answer that ends before its last mark is a failure, also when everything seems to be there.
- **`settle` moves the names,** each with the value it had when it was read, through `refs.reserve`. One name that cannot move does not hold up the others unless `--atomic` says so, as in Git. With `--atomic` deletions, tags and updates are one reservation, and a failure of any is in the exit code and leaves all as they were.
- **A name is what it leads to.** Whether a tracking name is symbolic, loose or packed, and what it leads to, is known before it is written. A refspec with a `*` passes over a symbolic name, one without writes through it, and a fetch that would move a branch that way is refused.
- **`pull` is a fetch and then `merge` or `rebase`,** run in the same program with the arguments Git hands them and `GIT_REFLOG_ACTION` set. It decides only which of the two, and looks at their settings before it fetches. If the fetch itself maps the branch you are on, its name waits until the files can follow. `receive` never gets that far: it only brings a branch forward.
- **`bundle` makes the pack,** for a push and for the server. It reuses the stored form of a piece and its delta where the other side has the base or will get it. A piece stored as a delta of something that is not sent gets a new delta, against the version of the same path the other side has. A base goes before what is built on it, for Git takes a base it already has from its own store and then stops when the same piece arrives. It keeps chains of deltas from closing in a ring, and hands the pack out in batches, so a push holds a few megabytes of it and not all. What was seen is one bit a piece, by its place in the packs, shared by all workers.
- **What may be left out is decided once.** The other side has a piece only if a commit it named leads to it, and a folder counts as sent only when all of it was. The section below says why.
- **A shallow edge belongs to both sides.** The commits a server closes or opens are taken from its answer and written through the lock of `shallow` with the pack that goes with them. A server that opens a commit which is not here is an error, as in Git. When the other side is itself only part of a history, the names that need its edge are left out and told, or its edge is taken over with `--update-shallow`.
- **Submodules** are `cli/nested`. A clone puts each into `.git/modules` by starting bgit again, and a fetch looks at which of the new commits move a submodule and fetches there only what is lacking. Names, addresses and paths that could lead outside are refused.
- **When nothing reads what bgit says,** a closed standard error ends `clone`, `push`, `switch` and the other writing commands at that word, as the signal ends Git. `fetch` and `pull` go on, as in Git.
- `GIT_TRACE_PACKET` and `GIT_TRACE_PACKFILE` show the talk in Git's own form.

## The server and the backup

- **One request, one process.** `cli/serve` is a single loop over sockets and pipes. It never opens a repository, so nothing in one can stop it. `cli/hand` is the other end: the same program, started with `--worker`, which gets one line saying what is asked, then the body, and answers on its standard output. Memory goes back to the machine when it ends. An answer under 256 KB is held until the process has ended well, so a crash is a plain 500 and not half an answer.
- **A worker says what it makes.** Every lock and draft goes to the server through `mark`, with its device and inode, before it is used. If the worker ends badly, the server removes those files if they are still the same ones, and nothing else.
- **The end of a push comes last.** A large push goes to its process while it arrives, but its last 32 bytes stay back until all of it is there and it is its turn. Without them no pack is whole, so nothing can move in early.
- **A push waits outside.** What arrives is stored in `objects/tmp_objdir-incoming-…`, checked there and shown there to a `pre-receive` hook. It moves in only once it is wanted, so what is refused leaves nothing behind. All of this is Git's own way.
- **The rules are read in one place.** `rules` holds every setting of `receive` and `transfer`, what it may be, and whether bgit follows it. A name that is not in the tables stops the repository from being served.
- **`fsck` knows the faults Git knows,** by Git's names and with Git's words. A push is refused for them. A backup only tells them, since a piece of an odd shape that opens is no reason to have no copy.
- **A folder counts as sent only when all of it was.** A history in which a folder goes back to an earlier state can lead round in a circle: this version leaves a folder out because its parent has it, the parent because its own parent has it, and the first because the folder on top was seen before. So `bundle` and `fetch.whole` remember a folder only if nothing under it was left out.
- **A backup is a new folder and one rename.** Nothing is swapped, so there is no moment without a good copy. The list in a copy is in the form `sha1sum -c` reads, with the folders behind `#`, because Git does not open a repository whose empty `refs` is gone.
- **Copies are compared by names.** What an earlier copy's names led to and no name leads to now is told, whether or not its pieces still lie around. A person may delete a branch, so that is no error.
- **A push takes the lock of every name it changes, in one reservation.** If that cannot be had and the push is not atomic, each name is tried alone.
- **`snapshot` takes no lock on the server.** It reads the branches until two readings agree and only then the pieces, since a push writes them the other way round. The check afterwards shows that nothing was missed.

## Files

| | |
| --- | --- |
| `vault` `history` `choose` `same` `names` | Packs, commits, which commits, which paths, what a name means |
| `weave` `lanes` `spans` `reach` | Orders and sides of a range, the graph, following lines, every piece of a range |
| `compare` `renames` `lines` `patch` `combine` `attrs` `blame` `pretty` | Trees, renamed files, text, patches, merges and what they look like |
| `merge` `merge_base` `merge_walk` `merge_renames` `merge_mix` `merge_text` `merge_sub` `merge_shift` | Merging: the whole, bases, folders, renames, contents, lines, submodules, subtrees |
| `weave` `forge` `steps` `replay` | What merging commands share, a row of commits at once, a rebase's list and its steps |
| `index` `state` `spec` `dress` | The index, the working folder, path patterns, line endings |
| `nested` `columns` | What a submodule gained and lost, names laid out in columns |
| `lock` `mark` `refs` | Git's locks, what this run made, moving branches |
| `turn` `sparse` `plant` | The plan for a change of the working folder, which files a sparse checkout has, writing them |
| `stow` `stage` `tree` `guard` `ledger` | Writing pieces, staging, trees, holding a new pack, what a clone made |
| `remote` `refspec` `haggle` | What an address and a refspec mean, which commits to name |
| `wire` `fetch` `unpack` `bundle` | The wire, asking, indexing what arrives, packing what leaves |
| `delta` `tidy` `chart` | Delta compression, `gc`, the commit-graph |
| `upload` `receive` `rules` `house` `snapshot` `fsck` | The server, what a repository allows, the backup, what is wrong with a piece |
| `shelf` | What is flushed, and storing what `receive` brings |
| `folder` `work` `graph` | `save`, `send`, `receive` and `recover` |
| `cli/belong` `cli/keys` | What an address on the web says and what belongs to it, passwords and the helpers that hold them |
| `cli/pipe` `cli/deal` `cli/settle` `cli/meter` `cli/trace` | The road to another repository, the talk on it, moving names, progress, traces |
| `cli/host` `cli/pour` `cli/nested` | `upload-pack` and `receive-pack`, sending a pack, submodules |
| `pen` `notes` `sheet` `mail` | The text of a settings file, the tree of notes, a patch and where it fits, the headers of a mail |
| `cli/stand` `cli/tag` `cli/proof` `cli/drop` `cli/nest` `cli/shift` `cli/sweep` `cli/menu` | Which commands are here, `tag`, its signature, `rm`, submodules in the way, `mv`, `clean` and its menu |
| `cli/setting` `cli/far` `cli/past` `cli/grove` `cli/plot` `cli/sprout` | `config`, `remote`, `reflog`, the folders of a repository, `worktree` and `worktree add` |
| `cli/margin` `cli/marry` `cli/mend` `cli/post` | `notes` and its merge, `apply`, `format-patch` |
| `cli/serve` `cli/hand` `cli/kid` | The loop that listens, the process that works on one request, starting and hearing one |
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
