# Backups

Two tools cover two different losses: `backup.sh` for a machine that is gone, and `db-snapshot.sh` for a
database change you want to undo.

## backup.sh

```bash
./backup.sh --list       # the configuration and what is included and excluded
./backup.sh --dry-run    # what it would do
./backup.sh              # files, databases, then the copy off the machine
./backup.sh files        # one stage: files, databases or push
```

Every archive is encrypted with your age recipients before it leaves the machine, so the destination holds
only encrypted files. The recipients come from `secrets init`.

Configure it in `~/.config/laptop-backup.conf`:

```bash
BACKUP_DEST="/mnt/c/Users/you/OneDrive/backups/wsl"
BACKUP_METHOD="copy"                # or "restic" for a deduplicated remote repository
KEEP_LOCAL=14                       # staged archives to keep; the default is 7
BACKUP_EXTRA=(".my-app-secrets")    # more paths under your home directory
```

It reports two things that other backup scripts pass over:

- **Locked databases.** `pg_dumpall` skips a database that has `datallowconn = false` and says nothing.
  `backup.sh` names each one. With `INCLUDE_LOCKED_DBS=1` it unlocks, dumps and locks each again.
- **No destination.** With `BACKUP_DEST` unset, it says the backup stayed on this disk.

## db-snapshot.sh

```bash
./db-snapshot.sh                     # snapshot every database it can connect to
./db-snapshot.sh --list
./db-snapshot.sh --restore mydb      # into mydb_restore_<time>
./db-snapshot.sh --restore mydb --at 2026-08-12T09
```

A restore goes to a new scratch database. After checking it, `--in-place` overwrites the live database and
asks you to type its name first.

**Retention.** It keeps every snapshot from the last 24 hours, one per day for 14 days, and one per week for
8 weeks. `KEEP_HOURLY`, `KEEP_DAILY` and `KEEP_WEEKLY` change those.

**Encryption.** Snapshots are stored unencrypted with mode 0600 in `~/.local/state/db-snapshots`. They sit on
the same disk as the live database, which the same user can already read. Set `DB_SNAPSHOT_MIRROR` to a path
outside the WSL file system and each run also writes an age-encrypted copy there, which survives a corrupted
WSL image. That works unattended because age encrypts with public keys.

### Schedule it

```bash
mkdir -p ~/.config/systemd/user
cp files/systemd/db-snapshot*.{service,timer} ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now db-snapshot.timer db-snapshot-weekly.timer
sudo loginctl enable-linger "$USER"
```

### One grant

`pg_dump` run as an ordinary user cannot read schemas owned by other roles, and some databases fail with
`permission denied for schema`. Grant read access once:

```bash
sudo -u postgres psql -c "GRANT pg_read_all_data TO $USER"
```

Until then, each run deletes the partial dump a failed `pg_dump` leaves behind and records the omission in the
snapshot's `MANIFEST` file.

## What these scripts cannot do

**Push your git work.** `./capture.sh` writes `manifests/repos.txt`, which flags every repository with no
remote, no commits, unpushed commits or uncommitted changes. Pushing those removes more risk than any backup.

**Snapshot the whole distribution.** Run this from Windows with WSL stopped:

```powershell
wsl --shutdown
wsl --export Debian D:\backups\debian-2026-08-12.tar
```
