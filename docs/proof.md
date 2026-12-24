# Proof

What was run, and what it showed. Standard `git` 2.56 worked beside bgit to check every result, with personal settings switched off. The repositories that were changed were made up. The numbers are what the commands printed on 2026-12-23 and 2026-12-24.

## The same output as Git

`tools/compare REPOSITORY` runs 59 commands through both programs and compares every byte. You can run it on any repository.

| Repository | Result |
| --- | --- |
| [git/git](https://github.com/git/git), 83,337 commits, including `log -p` over all of them | 59 of 59 the same |
| The same, with uncommitted, staged, renamed, binary and oddly named files | 59 of 59 the same |
| [anomalyco/blood](https://github.com/anomalyco/blood) | 59 of 59 the same |

- **Merges.** The combined patches of 3,000 merges in git/git match, in colour and with less context too, and so does `show` on 437 merges one at a time.
- **An older Git.** On a Mac with Apple's Git 2.54, 57 of 59 match on Blood. Both differences are `blame`, where older versions of Git print one more digit of each commit id.
- **The Linux kernel.** 20 commands match, including the whole `log` (30 million lines), `log -p` over 5,000 commits, `diff v6.0 v6.1` and `blame` on `MAINTAINERS`.

## The same changes as Git

Twin repositories take the same steps, one through each program. After each step the commit ids, index, branches, reflog, files and `status` are compared and `git fsck --full --strict` runs on both.

| | Steps | Result |
| --- | ---: | --- |
| `add` and `commit`: merges, renames, modes, links, odd names, ignore rules | 27 | The same, except the wording of one refusal |
| `switch`, `checkout`, `restore` and `branch` | 28 | The same, except the exit code of three refusals |
| `clone`, `fetch`, `push` and `pull` over ssh: tags, deletions, forced changes, a folder put back to an earlier state | 17 | The same |
| Hooks around `commit`, `switch` and `checkout` | 9 | The same |
| `clone` from GitHub over https, from folders, with `--depth 1` and with `-b TAG` | 7 | The same files, index, branches and settings |

- `.idx` and `.rev` files are identical, byte for byte, to the ones Git writes for Blood, git/git and the 6.7 GB Linux pack.
- Adding and committing the whole Linux source tree, 98,302 files, gives the same commit id.
- `git commit-graph verify` accepts the commit-graph file bgit writes.

## Nothing is lost

Every command below was killed at a random moment, then `git` checked what was left.

| What was tried | Result |
| --- | --- |
| `add` and `commit`, 150 rounds, 114 killed partway | All 187 confirmed versions still there. The files were never touched and the next run finished the job |
| `switch`, 150 rounds, 74 killed partway | Running it again finished the job every time |
| `gc`, 150 rounds, 150 killed partway | None of 16,740 pieces lost. A killed run can leave a small unused file behind |
| The server, 150 kills, 146 during a push | All 157 confirmed versions still there |
| `save` and `receive`, 150 rounds, 293 kills | All 157 confirmed versions still there, and both folders the same after the next run |

The same checks passed on macOS with 60 rounds of each.

These were run on the first version of the server, whose code has not changed since:

| What was tried | Result |
| --- | --- |
| 8 copies send at the same moment, 40 times | 40 winners, 280 told no, server always at the winner |
| The power is cut, simulated by copying the disk as the drive had it, 200 times | None of the confirmed pushes lost and nothing damaged. A file written without flushing was gone in all 200, so the test does see loss |
| Random histories with folders put back to earlier states, merges, deletions and wrong clocks | 300 histories and 6,441 partial fetches, no faults |
| 12 bad repository names, 12 bad branch names, 15 bad file lists and 22 broken or oversized messages | All refused |
| 6,000 messages damaged at random | The program did not stop and no repository was faulted. Memory peaked at 128 MB |

A second AI model reviewed that version for two things only: who can get in, and what could lose data. It found one serious bug, in which a folder that went back to an earlier state could be copied with files missing. That and the smaller faults it found were fixed, and it confirmed the fixes. Nobody has reviewed the newer Git commands in this way yet.

## Not proven

- Windows.
- A power cut during `add`, `commit`, `switch` or `gc`. Only kills were tried.
- Pushing to GitHub over ssh. The ssh checks used a stand-in on one machine.
- `gc` on a repository of more than about 100 MB.
- A folder synced through the server that is much larger than 10 MB.
