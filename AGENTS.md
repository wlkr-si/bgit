# bgit

Many of Git's commands in Blood, with the big reading jobs split between the cores, and with Git's own flags and output. Read [docs/design.md](docs/design.md) before changing how anything works and [docs/proof.md](docs/proof.md) before claiming anything.

- **The same bytes as Git, or a clear refusal.** Output that is nearly right is a bug. A flag or command bgit does not know exits 2, and a kind of repository, setting or file it does not handle exits 3. Both say so and change nothing.
- **Pure Blood.** Never run `git` from the program. Use it beside the program to check the work.
- **Repositories stay ordinary Git,** on disk and on the wire, so anyone can go back to `git` at any moment.
- **Never lose a version.** Say a commit is made only when it is safely on the disk. `gc` keeps everything it finds. On the server, a forced change or a deleted branch keeps what it replaced.
- Change a file of the repository only through `bgit.lock`, a branch only through `bgit.refs.reserve` and `land`, and the working folder only through `bgit.turn`. Make every lock and draft through `bgit.mark`, which takes it away when a command fails or is stopped. Never remove what another run may have left.
- Every change to what is sent must survive histories where a folder goes back to an earlier state. A copy that skips a piece it wrongly thinks the other side has is the worst bug this can have, and it has happened once.
- The server has no sign-in, issues, pull requests, website or builds, and gains none. Tailscale is its lock and its encryption. Do not use Blood's TLS.
- Every command works without a person: no prompts, and a refusal code with its own exit code.
- No comments in code and no automated test suites. Prove a change with real commands on real repositories.
- Say only what is measured. A speed claim comes from `tools/bench`, on a quiet machine, next to the numbers for `git`.
- Try anything that writes, `gc` and `fetch` too, on a made-up repository first, where no repository lies above it: `git rev-parse --git-dir` has to fail there. Then try it inside a second made-up repository, which has to stay as it was: a faulty bgit has gone up and changed the one above.
- Repair the mistake, not the example. Look for it in the other commands and the other ways to ask for the same thing, repair those too, and say where you looked.
- Never commit addresses, machine names or anyone's data.

Blood is pinned to 0.0.21. `core/` is the library, `view/` the reading commands, `cli/` the full command and the server, and `reader/` the program that only reads.

```sh
tools/check                  # check, lint and build into build/bgit; run before a commit
tools/compare REPOSITORY     # 59 commands through git and bgit, every byte compared
tools/bench REPOSITORY       # times both and prints the table in the README
tools/twins                  # the same writes through git and bgit in twin repositories
tools/kill                   # kills bgit partway and checks nothing is lost
tools/faults                 # Linux: breaks every step, sends signals, cuts the power
tools/round REPOSITORY       # all of these on the last commit, from a fresh clone, side by side
```
