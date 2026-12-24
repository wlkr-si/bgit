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
- One send may be up to 512 MB and one file up to 64 MiB.

## Run it

`bgit serve --root FOLDER --listen 100.x.y.z:8850` is the whole server. `deploy/` has a systemd service that keeps it running with little else allowed to it.

`tools/deploy HOST` builds bgit in Docker for older processors too, copies it to `/srv/bgit` on a Linux machine you can reach with `ssh` and starts it. The address goes in `/srv/bgit/.env` on the server and is never committed.

If a machine inside Tailscale should not reach bgit, such as one that faces the internet, run `/srv/bgit/keep-out ADDRESS` on the server. It stays in force through later deploys.

## Back it up

`bgit snapshot --root FOLDER --to COPY` makes a copy that is safe to back up while people are sending. To bring everything back, stop the service, copy the `.git` folders into the root and start it again. Each one is an ordinary Git repository.
