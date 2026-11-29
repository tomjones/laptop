# WSL

The `wsl` profile does nothing on a machine that is not running under WSL.

## systemd

Docker, PostgreSQL, Redis and the snapshot timers all need systemd. The profile writes this to `/etc/wsl.conf`:

```ini
[boot]
systemd=true
```

Run `wsl --shutdown` from Windows and reopen the distribution for it to take effect.

## Terminal tabs that fail to open under load

Under sustained load, new terminal tabs and other connections from Windows into WSL can fail
([microsoft/WSL#40795](https://github.com/microsoft/WSL/issues/40795)). Each connection allocates its send and
receive buffers as one contiguous block of memory. The size comes from the kernel's default socket buffer
size, which works out to a 512 KB block, and a kernel whose memory is fragmented cannot always find one.

The profile installs `files/sysctl/91-wsl-hvsock-buffers.conf`, which lowers the two defaults so the block is
64 KB:

```
net.core.wmem_default = 28672
net.core.rmem_default = 28672
```

These are the defaults for sockets that do not set their own size. TCP sizes its buffers separately.
`WSL_HVSOCK_FIX=0 ./setup.sh wsl` leaves the file out. Remove it once WSL sizes those buffers itself.

## .wslconfig

`C:\Users\<you>\.wslconfig` configures the virtual machine. Windows reads it, so it cannot be written from
inside the distribution. The profile reports what yours contains, and
[files/wslconfig.example](../files/wslconfig.example) is a starting point:

| Setting | Why |
|---|---|
| `memory`, `processors`, `swap` | Leave Windows about two thirds of the memory and half the threads |
| `maxCrashDumpCount=-1` | A process that runs out of memory otherwise writes a multi-gigabyte crash dump each time |
| `kernelCommandLine=sysctl...` | Applies the socket buffer sizes above from the first moment of boot |
| `autoMemoryReclaim=gradual` | Returns memory the distribution has freed to Windows |

Run `wsl --shutdown` after changing it.

## Running out of memory

The `system` profile installs earlyoom. When free memory falls to 10% and free swap to 20%, it ends the
largest process, before the machine stalls. Under WSL the limit is the `memory` value above, so a large build
reaches it sooner than on the same computer running Linux directly.

## Windows credentials

`LINK_WINDOWS_CREDS=1 ./setup.sh wsl` links `~/.aws` to the copy in your Windows profile, so one
`aws sso login` serves both sides.

## What Windows holds

`./capture.sh` records the Windows side in `manifests/windows.txt`: the apps winget knows about, your
`.wslconfig`, and the power plan's screen and sleep timeouts. None of it can be restored from inside the
distribution, so that file is the list to rebuild from.

## Files WSL rewrites

WSL regenerates `/etc/hosts`, `/etc/hostname` and `/etc/resolv.conf` on each boot. Leave them out of any
restore.

## Backing up the whole distribution

From Windows, with WSL stopped:

```powershell
wsl --shutdown
wsl --export Debian D:\backups\debian.tar
```

## Security keys

See [secrets.md](secrets.md#security-keys-under-wsl).
