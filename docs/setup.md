# setup.sh

## How it behaves

- **Idempotent.** Every step checks the machine before it acts. Running the script again retries whatever
  failed and skips the rest.
- **Keeps going.** A failed step is recorded and the run continues. The summary lists every failure, so one
  broken package does not cost you the other profiles.
- **Dry run.** `--dry-run` prints every command, file write and configuration change and performs none.
- **Verify.** `--verify` reports which commands are missing and installs nothing.
- **No secrets.** The script installs tools and then prints the sign-in steps you have to do yourself.
- **Logged.** Each run writes `~/.local/state/laptop/setup-<time>.log` and keeps the ten most recent.
  `--no-log` turns that off.

## Options

Set these in the environment for one run, for example `NODE_VERSION=20 ./setup.sh languages`.

| Variable | Default | What it sets |
|---|---|---|
| `NODE_VERSION` | `22` | The Node version nvm installs and makes default |
| `PYTHON_VERSION` | `3.12` | The Python version uv installs |
| `RUBY_VERSION` | `3.2.7` | The Ruby version rvm installs |
| `JDK_VERSION` | `17` | The JDK for the Apex language server |
| `PG_BIND` | `localhost` | The address PostgreSQL listens on |
| `REDIS_MAXMEMORY` | `2gb` | Redis's memory limit |
| `EARLYOOM_ARGS` | `-m 10 -s 20 -r 3600` | When earlyoom steps in, as free memory and swap percentages |
| `WSL_HVSOCK_FIX` | `1` | `0` leaves out the WSL socket buffer workaround |
| `LINK_WINDOWS_CREDS` | `0` | `1` links `~/.aws` to the Windows profile's copy |
| `ENABLE_SSHD` | `0` | `1` installs an SSH server (`optional` profile) |
| `ENABLE_ADMINER` | `0` | `1` installs Apache and Adminer (`optional` profile) |
| `PLAYWRIGHT_BROWSERS` | `0` | `1` downloads Chromium for Playwright now |

## Two installs that are easy to miss

**The Session Manager plugin** (`infra`). If you reach AWS hosts through SSM Session Manager, the AWS CLI
accepts `aws ssm start-session` without this plugin and then fails when it connects. The error does not name
a missing local program.

**A JDK** (`salesforce`). The Apex language server is a Java process. Without a JDK the Salesforce VS Code
extensions load and highlight syntax, but completion, go-to-definition and test runs do nothing and report no
error.

## The opt-in profiles

`monitoring` and `optional` are left out of `--all` because they start network services.

- **Cockpit** is a web console at `https://localhost:9090`. It signs in with your Linux account and can run
  commands as root.
- **pmproxy** serves this machine's performance metrics at `http://localhost:44322`.
- **An SSH server** accepts password logins until you turn that off.
- **Adminer** is a database console with no sign-in of its own.

`share` refuses to tunnel any of their ports.

## Supported distributions

| Distribution | Support |
|---|---|
| Debian 12 and 13 | Built on Debian 12. Both are tested in dry-run, and Debian 12 with a real install |
| Ubuntu 22.04 and 24.04 | Same package manager and names. 24.04 is tested in dry-run |
| Fedora and the RHEL family | Best effort through a `dnf` name map |
| Arch | Best effort through a `pacman` name map |
| Anything else | Detected and refused |

Package names differ between families, so `lib/distro.sh` maps each Debian name to its equivalent, for example
`libpq-dev` to `libpq-devel` and `postgresql-libs`. A package with no equivalent is skipped and listed in the
summary.

## Adding a profile

Add one file to `profiles/`, named `NN-name.sh`. The number sets the run order and the rest is the name you
type. Two optional header lines describe it:

```bash
#!/usr/bin/env bash
# desc: one line, shown by --list
# default: no        # leave this out to include the profile in --all
```

`setup.sh` finds the file on its next run. Inside it, use the helpers from `lib/`:

| Helper | Use |
|---|---|
| `step "name"` | Names the step that follows |
| `want cmd` | True when the command exists; in verify mode it records a missing one |
| `pkg_install a b` | Installs packages by their Debian names on any supported family |
| `run cmd ...` | Runs a command, or prints it in a dry run |
| `as_root cmd ...` | The same, with sudo when needed |
| `ensure_block file marker` | Owns a marked region of a file and leaves the rest alone |
| `svc_enable unit` | Enables and starts a service when systemd is running |
| `mark_ok`, `mark_skip`, `mark_fail` | Record the step's result for the summary |
| `note`, `manual` | Add a line to the summary's notes or to its list of things to do by hand |
