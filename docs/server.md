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
- One send may be up to 512 MB and one file up to 64 MiB.

## What it takes at once

- Pushes that are arriving may add up to 2 GB. Git does not say how big a push over 1 MiB is, so each of those counts as 128 MB, and 16 can arrive together. Past that the server answers 503 and the push has to be run again. A push that says it is 1 MiB or less is not counted.
- Reading is never counted against that and never refused: clone, fetch and receive wait their turn.
- Making an answer takes about twice the size of the repository in memory. The server makes as many at once as fit in 2 GB, and a larger repository alone.
- An answer over 256 KB is put on disk in the root folder, without a name, and sent from there. A reader that stops reading costs disk space and no memory, and is dropped after 15 minutes. If the disk is full the answer is sent from memory instead, so that reading still works.
- There are 512 connections. A request that has started may take as long as 6 hours, so long as it does not stop for more than 1 minute, so a slow line can still send 512 MB. A connection that says nothing at all is also held for 6 hours.
- The count is a guess for a push that does not say its size. Sixteen of them that each grew to 512 MB would reach the 8 GB the service file allows, and systemd would restart the server.

## Run it

`bgit serve --root FOLDER --listen 100.x.y.z:8850` is the whole server. `deploy/` has a systemd service that keeps it running with little else allowed to it.

`tools/deploy HOST` builds bgit in Docker for older processors too, copies it to `/srv/bgit` on a Linux machine you can reach with `ssh` and starts it. The address goes in `/srv/bgit/.env` on the server and is never committed.

If a machine inside Tailscale should not reach bgit, such as one that faces the internet, run `/srv/bgit/keep-out ADDRESS` on the server. It stays in force through later deploys.

## Tidy it

`bgit gc` run inside a repository on the server packs it into less space. While it runs:

- Pushes to that repository wait 30 seconds and are then refused. Other repositories take pushes.
- `bgit snapshot` waits 30 seconds as well and then fails, since it cannot copy that repository.
- Clone, fetch and receive go on working, and the server can be restarted.

Before `gc` removes a pack it unpacks all of it and checks it against its list. If a pack, a list or a single file does not hold what it should, `gc` names it, stops and changes nothing.

It can take minutes. 400 MB of files that do not compress took 2 minutes to tidy the first time and 2 seconds the next, on a busy machine with 16 threads. Run it by hand when nothing is syncing and no backup is due. Nothing runs it for you.

## Back it up

`bgit snapshot --root FOLDER --to COPY` makes a copy that is safe to back up while people are sending. To bring everything back, stop the service, copy the `.git` folders into the root and start it again. Each one is an ordinary Git repository.

- **The last copy is replaced only by one that was read through.** Every piece of the new copy is unpacked and compared with its name, and everything the branches and tags lead to has to be there. If one repository fails, nothing is replaced and the command fails and names it.
- **It holds** every folder of the root whose name ends in `.git`, hidden ones too: the branches, tags and kept versions, every piece, `HEAD`, the settings and the shallow list. Hooks, reflogs, the description, what is under `info` and the marks beside packs, such as `.keep`, are left out. Anything else in the root is named as not copied.
- **It refuses** repositories with SHA-256 names, reftable, borrowed or missing pieces, a pack that cannot be read whole, grafts, linked folders, or a branch that stands for another branch. It also stops at anything called `NAME.git` that is not a folder.
- **It stops when something is gone.** If a repository of the last copy is no longer in the root, or no longer holds a version the last copy has under a branch, tag or kept name, the last copy stays and nothing is replaced. Put the repository back, or move `COPY` away if it was meant to go, and run it again.
- **The copy is for bgit to replace.** If anything in `COPY` is added, removed or changed, even one file by another of the same length, the next snapshot stops and leaves it alone. Move it away to go on. The same happens when `COPY` was made for another place and moved there, and when something else writes into the new copy while it is being made.
- **`COPY.new-NUMBER` and `COPY.old-NUMBER`** beside it are left by a snapshot that was killed. bgit names them each time and never removes them. A `COPY` made by 0.3.0 or before is kept as `COPY.old-NUMBER` the first time. Remove them once you have looked.
- **It shares files with the server.** The copy is made of hard links, so it has to be on the same disk, and a disk that damages a file damages it in both. Only a backup somewhere else protects against that.

A server that is killed while someone sends a first version can leave an empty repository called `.new-NUMBER-NUMBER` or an empty file called `.bgit-answer-NUMBER_NUMBER` in the root folder. Nothing removes them. They can go when the server is stopped.
