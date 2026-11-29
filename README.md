# laptop

Scripts that rebuild a Linux development machine, back it up, and keep its secrets encrypted. Built and
tested on Debian under WSL 2.

## Quick start

```bash
git clone https://github.com/tomjones/laptop.git ~/laptop
cd ~/laptop
./setup.sh --list           # the profiles
./setup.sh --all --dry-run  # every action it would take
./setup.sh --all            # run them
```

Each step checks before it acts, so running the script again is how you retry a failure. A failed step does
not stop the run. The summary at the end lists what failed, what was skipped, and what you have to do by
hand, such as signing in to each service. The script never writes a secret.

## What is here

| Tool | What it does |
|---|---|
| `setup.sh` | Installs and configures the machine, one profile at a time |
| `capture.sh` | Records what is installed on this machine, so the next rebuild is complete |
| `backup.sh` | Makes encrypted backups of files and databases |
| `db-snapshot.sh` | Takes frequent local PostgreSQL snapshots |
| `secrets` | Runs a command with a project's secrets decrypted for that process only |
| `share` | Publishes a local port through a tunnel and refuses unsafe ports |

## Profiles

| Profile | Installs |
|---|---|
| `core` | Build toolchain, headers for native extensions, FIDO2, ripgrep, fd, tmux, direnv, fzf, bat, delta, yq, shellcheck, yamllint |
| `shell` | A managed block in `.bashrc`, readline settings, git defaults, the `secrets` command |
| `languages` | Node with nvm, Python with uv and pyenv, Ruby with rvm, Rust with rustup, Bun |
| `docker` | Docker Engine and the compose plugin |
| `infra` | terraform, packer, ansible, tflint, kubectl, crane, the AWS Session Manager plugin |
| `databases` | PostgreSQL and Redis with hardened settings, pgcli, duckdb |
| `system` | earlyoom, sysstat, 7-Zip, speedtest, the fastfetch terminal banner |
| `monitoring` | Cockpit web console and PCP performance history (opt-in) |
| `cloud` | aws, gh, sf, stripe, heroku, abctl |
| `salesforce` | A JDK for the Apex language server, `sf` plugins |
| `tunnels` | cloudflared, ngrok, tailscale, the `share` command |
| `claude` | Claude Code, its saved configuration, claude-swap, clauth, multica |
| `secrets` | age, sops, gitleaks, global git ignore rules, the encrypted store |
| `wsl` | systemd, a socket buffer workaround, Windows credential links, `.wslconfig` checks |
| `optional` | mkcert, d2, visidata, csvkit, irssi, an SSH server, Playwright libraries, Adminer (opt-in) |

```bash
./setup.sh core shell languages      # only these
./setup.sh --all monitoring          # every default profile plus an opt-in one
./setup.sh --verify --all            # report what is missing and install nothing
```

`--all` leaves out the two opt-in profiles, because they start network services.

[docs/setup.md](docs/setup.md) covers the options, supported distributions and how to add a profile.

## Secrets

Secrets live in `~/.secrets/<project>.env`, encrypted with [sops](https://github.com/getsops/sops) and
[age](https://github.com/FiloSottile/age). Variable names stay readable and only the values are encrypted.

```bash
secrets init                          # create the keys and print a paper recovery key
secrets import myapp ~/myapp/.env     # encrypt an existing .env into the store
secrets myapp -- npm run dev          # run a command with those values in its environment
```

[docs/secrets.md](docs/secrets.md) explains the three keys and how to use a hardware security key under WSL.

## Sharing a local port

```bash
share                    # list local listeners and flag the ones that must stay private
share 5173               # a temporary Cloudflare tunnel
share 5173 --ngrok       # ngrok
share 5173 --funnel      # Tailscale Funnel
```

`share` refuses SSH, mail, plain HTTP, database and metrics ports, and gives the reason for each. `--force`
overrides the refusal.

## Backups

```bash
./backup.sh --dry-run     # what it would back up
./backup.sh               # files, databases, then a copy off the machine
./db-snapshot.sh          # snapshot every PostgreSQL database
./db-snapshot.sh --restore mydb
```

`backup.sh` encrypts everything before it leaves the machine. `db-snapshot.sh` restores into a scratch
database unless you ask for the live one. [docs/backups.md](docs/backups.md) has the configuration,
retention and scheduling.

## WSL

The `wsl` profile turns on systemd, installs a workaround for terminal tabs that fail to open under load, and
checks your `.wslconfig`. [docs/wsl.md](docs/wsl.md) covers those, security keys, and backing up the whole
distribution from Windows.

## Keeping it current

```bash
./capture.sh             # write the inventory of this machine to manifests/
./capture.sh --payload   # also copy your Claude Code configuration into files/claude/
```

Run it after installing something you would miss. The inventory lists packages, hand-installed binaries,
language toolchains, services, open ports, databases, git repositories and, under WSL, the Windows apps and
power settings. [manifests/README.md](manifests/README.md) describes each file.

`manifests/` and `files/claude/` are ignored by git because they name your hosts, repositories, databases and
commands. This repository is public; keep them in a private fork if you want them versioned.

## Layout

```
setup.sh              installs the profiles you name
capture.sh            records this machine's inventory
backup.sh             encrypted backups
db-snapshot.sh        local PostgreSQL snapshots
lib/                  logging, dry-run, step accounting, the package name map
profiles/             one file per profile, run in numeric order
files/                what the profiles install: commands, dotfiles, systemd units, sysctl settings
manifests/            the generated inventory (ignored by git)
tests/                the test suite
docs/                 the longer explanations
```

## Tests

```bash
tests/run.sh
shellcheck --severity=warning --exclude=SC2088 *.sh lib/*.sh profiles/*.sh tests/*.sh files/bin/*
```

The tests run every profile in dry-run and verify mode against an empty home directory and check that nothing
is written. On GitHub they run in Debian 12, Debian 13 and Ubuntu 24.04 containers, and one job installs the
`core`, `shell` and `system` profiles for real on a clean Debian 12.

## License

Released under the [MIT License](LICENSE).
