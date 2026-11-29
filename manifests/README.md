# manifests

The inventory of the machine `capture.sh` last ran on. Git ignores every file here except this one.

```bash
./capture.sh             # write or refresh the inventory
./capture.sh --payload   # also copy your Claude Code configuration into ../files/claude/
```

Set `MANIFEST_DIR` to write it somewhere else.

## The files

| File | Contents | Use it to |
|---|---|---|
| `apt-manual.txt` | Every package you installed by name | Reinstall: `xargs -a apt-manual.txt sudo apt-get install -y` |
| `rpm-manual.txt`, `pacman-manual.txt` | The same on Fedora and Arch | Reinstall on those families |
| `apt-sources.txt` | Third-party package sources and their signing keys | Add the sources back before installing |
| `node.txt` | Node versions, the default, global packages | Restore Node |
| `python.txt` | Interpreters, uv tools, pipx packages, `--user` installs | Restore Python tools |
| `ruby.txt` | Rubies and gems | Restore Ruby |
| `rust.txt` | Rust toolchains and programs installed with cargo | Rebuild those programs |
| `local-binaries.txt` | Programs in `/usr/local/bin`, `~/.local/bin` and `/opt` | Find what no package manager will bring back |
| `services.txt` | Enabled services, custom units, timers | Know what should be running |
| `ports.txt` | Listening ports and what owns them | See what is exposed and on which address |
| `system-tuning.txt` | `/etc/wsl.conf`, added sysctl settings, earlyoom's settings | Reapply kernel and service tuning |
| `windows.txt` | Under WSL: winget apps, `.wslconfig`, power plan timeouts | Rebuild the Windows side |
| `postgres-databases.txt` | Database names and owners | Know what to restore |
| `repos.txt` | Every git repository with its branch, remote and risk | Clone them again and find unpushed work |

## repos.txt

Its last column flags work that exists only on this machine:

| Flag | Meaning |
|---|---|
| `NO-COMMITS` | A repository with no commits, so its files are untracked |
| `NO-REMOTE` | Commits that exist only on this disk |
| `UNPUSHED:n` | `n` commits that no remote has |
| `DIRTY:n` | `n` uncommitted changes |
| `ok` | Clean and pushed |

A backup of the machine does not replace a remote. Anything flagged `NO-COMMITS` or `NO-REMOTE` is lost with
the machine unless a backup happens to hold it.

## Why git ignores them

Together the files list your installed software, open ports, database names and every repository path and
remote. None of that is a credential, but it maps one person's machine, and repository and database names
often carry project and client names.

This repository is public. In a private fork for one machine, removing the `manifests/*` lines from
`.gitignore` gives you a history of how the machine changed, and `git diff manifests/` after each capture
shows what was installed since the last one.
