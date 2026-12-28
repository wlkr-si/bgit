# Your own server

bgit can keep folders in step between your machines through a small server of your own. Repositories are ordinary Git, on disk and on the wire, so `git clone` always works and nobody is locked in.

**The private network is the lock.** There is no sign-in. The server listens only on a [Tailscale](https://tailscale.com) address or on this machine, and anything Tailscale lets in can read and write. Do not run it anywhere else. Tailscale encrypts the traffic, so the server speaks plain http.

```sh
bgit init --server http://HOST:PORT/notes    # start keeping this folder
bgit clone http://HOST:PORT/notes            # copy it to another machine
bgit save -m "What changed"                  # keep a version here
bgit send                                    # put it on the server
bgit receive                                 # bring newer versions here
bgit recover 1a2b3c4d notes.md               # bring an old version back as a new one
bgit kept                                    # versions replaced by force
```

The first send makes the repository on the server. Plain `git` can use the same address, with nothing to set up.

- **Nothing is lost.** A forced change or a deleted branch keeps the version it replaced under `refs/kept/`, where `bgit kept` lists it and `bgit recover` brings it back.
- **It never merges.** If two machines changed the same folder, one goes first and the other is told. `send --force` or `receive --force` picks a side, and the other side is kept.
- **It never replaces work you have not saved.**
- **`save` is `add -A` and `commit`.** It leaves out what Git ignores, converts line endings as Git would, runs your commit hooks and stops where `bgit commit` would, such as when commits are signed. Saves in one folder take turns, and a save that finds Git busy there tries again for up to 30 seconds. It differs from Git in three ways: with no name set it records your login, it leaves out a repository inside the folder and says so, and a renamed capital letter is recorded on a Mac.
- One send may be up to 512 MB.

## What it obeys

The server reads the settings of a repository and those of the user it runs as again for every request. A settings file of the user that it may not read counts as absent, as in Git, so nothing under `/home` matters behind the walls of the service file.

- **Every `receive` and `transfer` setting is followed, or the repository is not served.** With `receive.denyDeletes`, `denyNonFastForwards`, `denyDeleteCurrent`, `denyCurrentBranch`, `hideRefs`, `fsckObjects`, `receive.fsck.*`, `maxInputSize`, `unpackLimit`, `shallowUpdate`, `advertiseAtomic`, `advertisePushOptions` and `updateServerInfo` it does what `git receive-pack` does and says it in the same words. `uploadpack.hideRefs`, `allowFilter`, the `allow…SHA1InWant` settings, `lsrefs.unborn`, `http.receivepack`, `http.uploadpack` and `core.logAllRefUpdates` are followed too.
- **It refuses a repository** with `receive.procReceiveRefs` (which `bgit receive-pack` follows), `receive.certNonceSeed`, `uploadpack.packObjectsHook` or `blobPackfileUri`, with `include` in its own settings, with a working folder, with a setting Git does not accept or a `receive` or `transfer` setting it does not know. The person asking is told why, and so is the log, also when the server starts. The other repositories are served. One with `core.sharedRepository` can be read and not written.
- **Hooks run as Git runs them:** `pre-receive`, `update`, `post-receive`, `post-update` and `reference-transaction`, from the folder `hooks`, from `core.hooksPath` and from `hook.NAME.command`. A `pre-receive` hook sees what was sent before it is taken in, and what it refuses leaves nothing behind. A hook may run for 10 minutes, and is then stopped and counts as a no.
- **`HEAD` is told as it is,** attached, on one version, or naming a branch that does not exist yet. Only the send that makes a repository chooses it: `main` if that is sent, else the first branch.
- **What is sent is checked** as with `receive.fsckObjects=true`, unless the repository says otherwise. An old history with a fault Git would name today is turned away. `git config receive.fsck.NAME ignore` in the repository on the server lets it in. The backup is not that strict: it copies what is odd and says so.
- Both versions of Git's protocol work, with `--depth`, `--shallow-since`, `--shallow-exclude`, `--deepen` and, where `uploadpack.allowFilter` is on, `--filter` with `blob:none`, `blob:limit`, `tree:N`, `object:type` and several of them together. `uploadpackfilter` says which of them a client may ask for. `sparse:oid` is refused.

It differs from `git http-backend` in five ways. What a forced change or a deleted branch replaced is kept, and names under `refs/kept/` cannot be changed. A branch that stands for `HEAD` cannot be deleted, where Git deletes `HEAD` itself and with it the repository. A version can be asked for by its id even where no branch leads to it, unless the settings say no. A `reference-transaction` hook that says no is reported, where Git breaks the connection. `receive.autogc` and `receive.keepAlive` have no effect: nothing is tidied unless you run `bgit gc`.

## What it takes at once

Every clone, fetch and push is worked on by a process of its own, which is bgit again. The process that listens only reads the head of a request, checks and counts it and passes the bytes on. It opens no repository. If a process crashes, is killed or takes too long, one request fails, its unfinished files are cleared away, the log says which request it was, and everybody else goes on. Four processes wait ready, so nobody waits for one to start.

- Up to 32 pushes over 1 MiB can arrive at once. They go to disk while they arrive, so they cost disk space and no memory. Those being worked on together add up to at most 2 GB, or it is a single larger one.
- Reading is never counted against that and never refused: clone, fetch and receive wait their turn.
- 24 pushes are worked on at once and 8 for one repository, so a hook that hangs holds up its own repository and nobody who reads. Others wait their turn: a minute, and a second more for each MiB they sent. After that the server answers 503.
- A process may take an hour over a push, and 15 minutes in which it says nothing over a clone or fetch. Then it is stopped.
- A push over 8 MB is kept as one pack, also where `receive.unpackLimit` would have it taken apart.
- Making an answer takes two to three times the size of what is sent in memory. The server makes as many at once as fit in 2 GB, and a larger repository alone.
- An answer over 256 KB is put on disk in the root folder, without a name, and sent from there. A reader that stops reading costs disk space and no memory, and is dropped after 15 minutes. If the disk is full the answer is sent from memory instead, so that reading still works.
- There are 512 connections. A request that has started may take as long as 6 hours, so long as it does not stop for more than 1 minute, so a slow line can still send 512 MB. A connection that says nothing is closed after 1 minute. When all 512 are taken, a new caller gets the place of the one that has been silent longest.
- The service file allows 8 GB for all of it. If that is ever reached, Linux ends the largest process. That is one request, and the server goes on.

## Run it

`bgit serve --root FOLDER --listen 100.x.y.z:8850` is the whole server. `deploy/` has a systemd service that keeps it running with little else allowed to it.

`tools/deploy HOST` builds bgit in Docker for older processors too, copies it to `/srv/bgit` on a Linux machine you can reach with `ssh` and starts it. The address goes in `/srv/bgit/.env` on the server and is never committed.

If a machine inside Tailscale should not reach bgit, such as one that faces the internet, run `/srv/bgit/keep-out ADDRESS` on the server. The address is added to those before, and each run prints the whole list. `keep-out --let-in ADDRESS` takes one back, and `keep-out` alone only prints. The list stays in force through later deploys.

## Tidy it

`bgit gc` run inside a repository on the server packs it into less space. While it runs:

- Pushes to that repository wait 30 seconds and are then refused. Other repositories take pushes.
- Clone, fetch and receive go on working, and the server can be restarted.

Do not run `git repack -a -d` or `git gc --prune=now` in a repository people are sending to. Both can take away pieces of a version that is just arriving, with Git's own server too. `bgit gc` and a plain `git gc` do not.

Before `gc` removes a pack it unpacks all of it and checks it against its list. If a pack, a list or a single file does not hold what it should, `gc` names it, stops and changes nothing.

It can take minutes. 400 MB of files that do not compress took 2 minutes to tidy the first time and 2 seconds the next, on a busy machine with 16 threads. Run it by hand when nothing is syncing and no backup is due. Nothing runs it for you.

## Back it up

`bgit snapshot --root FOLDER --to COPIES` makes a copy of every repository while people are sending. Each run adds a folder to `COPIES`, named after the time:

```
COPIES/2026-12-25T03-42-10Z/notes.git
COPIES/2026-12-25T03-42-10Z/taken
COPIES/2026-12-26T03-42-11Z/notes.git
```

- **A copy gets its name only once it is whole.** It is made as `.new-…`, written to the disk, read back and checked, and then renamed. No other copy is touched by that, so a kill, a power cut or a full disk leaves every earlier one as it was.
- **Whole means that Git opens it.** The settings and the shallow list are ones Git accepts. Every piece is unpacked and compared with its name. Every branch, tag and `HEAD` opens with all its history, folders and files.
- **Odd is not damaged.** What `git fsck` finds fault with in a piece that opens is printed after `odd:`, once for each kind with an example and a count. The copy is made and the command ends with 0. `git config fsck.NAME ignore` in the repository silences a line, as in Git.
- **Every earlier copy is read again on every run,** each file against the list in it, so damage is told the next night and not when the copy is needed. The command says how many it checked. A repository that has not changed is opened only once in a run, however many copies have it.
- **Seven copies stay,** or as many as `--keep` says. The oldest goes only after that many newer ones have passed the check in this run. Before the first one goes, the new copy is opened once more under its own name and every file and folder in it is compared with its list.
- **A version without a name is told until it is gone.** If you delete a branch, or move it back, the copies made before still have what it led to. Each run says so after `gone:`, with the name, the id and the night on which the last copy with it goes. It ends with 0. Nothing on the server is lost that way if the change was sent through bgit, which keeps what it replaced under `refs/kept/`.
- **What nobody can have meant stops the cleaning up.** If a repository is missing, or has no branch, tag or `HEAD` left, or its history is cut off where an earlier copy has it all, the new copy is still made, the command says `LOST:`, names the copies that still have it, ends with 3 and removes nothing. If it was meant to go, remove those copies by hand.
- **A damaged copy is named** as well, after `DAMAGED:`, and ends with 3. A copy with anything added, changed or missing counts as damaged.
- **A damaged server makes no copy.** The command names the repository and the fault and ends with 1 or 3. Nothing else changes.
- **The copies share no files with the server.** A piece that has not changed is shared between the copies, so each night costs only what is new. If a file of an earlier copy is also a file of the server, the new copy gets one of its own. `COPIES` may be on another disk. A disk that fails takes all of them, so back up `COPIES` somewhere else too.

### Every night, and when a person is needed

`tools/deploy` puts two units beside the server. `deploy/backup-pre.sh` is for whatever runs your nightly backup: call it first, and then copy `COPIES` to another place. It ends with 0 when there is a whole new copy, also if an earlier copy is damaged or a repository has gone, so that the rest of your backup goes on. It fails when there is no whole new copy.

It also packs the newest copy into one file, `/srv/bgit/backup/latest.tar`, for a backup that takes single files. Unpack it and use the folder inside as below.

What needs a person is then in `/srv/bgit/backup/needs-a-person`, one line for each `LOST:` or `DAMAGED:`. As long as that file has a line in it, `bgit-backup.service` fails, and `systemctl --failed` lists it. A timer looks every hour and after every start of the machine.

```sh
cat /srv/bgit/backup/needs-a-person          # what is wrong, and in which copy
```

- **`LOST:`** and it was not meant: bring the repository back from the copy the line names, with `cp -R`. If it was meant to go: remove the copies that still have it.
- **`DAMAGED:`** remove the copy the line names, once a newer one is whole. If more than one copy is damaged, look at the disk first.

Then run `sudo /srv/bgit/backup-pre.sh` again. It writes the file anew, and with nothing left to say the unit is quiet. No copy is removed for age while the file has something to say.

### Bring it back

To bring everything back, put the newest copy into an empty root:

```sh
sudo systemctl stop bgit
mv /srv/bgit/data /srv/bgit/data-before
install -d -m 700 /srv/bgit/data
cp -R /srv/bgit/backup/2026-12-26T03-42-11Z/. /srv/bgit/data
rm /srv/bgit/data/taken
sudo systemctl start bgit
```

`cp` makes files of its own. `git clone` from a copy on the same disk and `cp -l` do not: they give the server the very files of the copy, and damage to one is then damage to both. Each folder in a copy is an ordinary Git repository, and `sha1sum -c taken` in a copy checks its files without bgit.

- **It holds** every folder of the root whose name ends in `.git`, hidden ones too: the branches, tags and kept versions, every piece, `HEAD`, the settings, the shallow list, the hooks, the description and what is under `info`. Hooks in a folder that `core.hooksPath` names are copied if it is inside the repository, and named as not copied if it is not. A program that `hook.NAME.command` starts is not looked for. Reflogs and what Git can make again, such as the commit-graph, are left out. Anything else in the root is named as not copied, and so is a link among the hooks.
- **It refuses** repositories with SHA-256 names, reftable, borrowed or missing pieces, grafts, a partial history from `--filter` or `include` in the settings. It also stops at anything called `NAME.git` that is not a folder.
- **It writes nothing in the root** and waits for nobody. Pushes and `git gc` can go on.
- **`.new-…` and `.old-…`** in `COPIES` are left by a run that was killed. bgit names them each time and never removes them. You can. A run that is told to stop takes its own away.

**Coming from 0.3.0:** give the folder *around* the old copy. `deploy/backup-pre.sh` does. The copy made by 0.3.0, such as `backup/repositories`, is then compared with like any earlier copy and never changed or removed. 0.3.0 can go on using it, so going back needs no change to the disk. Remove it by hand once you have seven new ones.

A process that is killed is cleaned up after by the server. If the server and all its processes are killed at once, as in a power cut while someone sends, there can be left an empty repository called `.new-NUMBER-NUMBER` or an empty file called `.bgit-answer-NUMBER_NUMBER` in the root folder, a folder called `tmp_objdir-incoming-…` under `objects` or a `.keep` beside a pack, as Git does. Nothing removes them but `git gc`, which clears the third. They can go when the server is stopped.
