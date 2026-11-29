# Secrets

Secrets live in `~/.secrets/<project>.env`, encrypted with [sops](https://github.com/getsops/sops) and
[age](https://github.com/FiloSottile/age). Variable names stay readable, so a diff still shows what changed,
and only the values are encrypted. The store stays on this machine.

## Commands

| Command | What it does |
|---|---|
| `secrets init` | Creates the keys and `~/.sops.yaml`, and prints the paper recovery key |
| `secrets unlock` | Asks for your passphrase and keeps the key in memory until the next boot |
| `secrets lock` | Forgets the key now |
| `secrets status` | Shows what is set up and whether the store is unlocked |
| `secrets list` | Lists the projects in the store |
| `secrets import <project> <envfile>` | Encrypts an existing `.env` file into the store |
| `secrets edit <project>` | Opens the decrypted file in `$EDITOR` |
| `secrets names <project>` | Lists the variable names |
| `secrets cat <project>` | Prints the decrypted contents |
| `secrets add-fido2` | Adds a hardware security key |
| `secrets <project> -- <command>` | Runs the command with the project's secrets in its environment |

The last form uses `sops exec-env`: the values go to that one process. No decrypted file is written and
nothing is left exported in your shell.

## Three keys, any one of which unlocks

age can encrypt a file to several recipients, and any single one of them decrypts it. `secrets init` and
`secrets add-fido2` set up three:

1. **A daily key.** Its file is protected by a passphrase, and `secrets unlock` keeps it in memory for the
   session.
2. **A hardware security key.** Optional, added with `secrets add-fido2`.
3. **A paper recovery key.** Printed once by `secrets init` and never written to disk.

If you lose the passphrase and the security key, the paper key is the only way back to your secrets. Store it
somewhere other than this machine.

## Security keys under WSL

WSL 2 is a virtual machine with no USB access, so Linux cannot see a key plugged into the computer until
Windows hands it over:

```powershell
winget install usbipd
usbipd list
usbipd bind   --busid <id>          # once, as administrator
usbipd attach --wsl --busid <id>    # each session
```

While the key is attached to WSL, Windows cannot use it, so Windows Hello and browser sign-ins that rely on it
wait until you detach it. The passphrase is set up first for that reason.
