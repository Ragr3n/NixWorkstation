# NixWorkstation2

A minimal NixOS laptop (`T480`) with disk encryption and Secure Boot. It hosts two NixOS VMs (`T480-nixos-01`, and
`T480-nixos-02` for remote play) and a Windows VM. VMs on a separate Proxmox VE cluster, such as `pve-nixos-01`, and `pve-nixos-05` for games, are made from the same repo.

| Host | Channel | Runs |
|---|---|---|
| `T480` | NixOS 26.11 (stable) | libvirt, virt-manager, sway |
| `T480-nixos-01` | unstable | Hyprland, Quickshell |
| `T480-nixos-02` | NixOS 26.11 (stable) | Moonlight, full screen |
| `pve-nixos-01` | NixOS 26.11 (stable) | headless server, a VM on the Proxmox cluster |
| `pve-nixos-05` | NixOS 26.11 (stable) | Steam in gamescope, streamed by Sunshine; NVIDIA GPU passed through |

```
flake.nix               inputs and channels; turns every folder in hosts/ into a host
hosts/<name>/           one machine; the folder name is its hostname
  host.nix                channel: "stable" or "unstable"
  default.nix             hardware, users and enabled modules
  disko.nix               disk layout
modules/<name>/         one module, enabled with workstation.<name>.enable; every folder is imported
  default.nix             its option and system settings
  home.nix                its Home Manager side, if any, loaded by default.nix for every user
dotfiles/               linked into ~/.config on the VM; edits apply without a rebuild
scripts/install.sh      installs a host from the NixOS ISO
scripts/new-module.py   makes a module; run with n-new-module <name>
```

To add a host, create a folder in `hosts/` with those three files. `flake.nix` doesn't change.

To add a module, run `n-new-module <name>`, with `--home-manager` for user programs and dotfiles and
`--host <name>` to enable it on a host. It writes the files, adds them to git and checks that every host still
evaluates; then fill in the `config` blocks. Every folder in `modules/` is imported, and its `default.nix` loads its
`home.nix`, so nothing else needs editing.

To add a user, add `workstation.users.<name> = { };` to the host, with `admin = true` for sudo and
`git = { name = "..."; email = "..."; }` for their commits, then set their password with `sudo passwd <name>`. Every
user gets the user side of each module the host enables; to leave one out for someone, set it to `false` in
`home-manager.users.<name>`, for example `home-manager.users.alice.workstation.tmux.enable = false;`. With more than
one user, set `workstation.repoOwner` to the one whose home holds the repo. Their dotfiles link into it, so edits
apply without a rebuild; the others get a copy in `~/.local/share/workstation/dotfiles`, refreshed by each rebuild.

The commands use `path:` so that Nix also sees files that git doesn't track yet.

## 1. Install the T480

**This wipes the disk named in `hosts/T480/disko.nix`.**

1. In the firmware (F1): UEFI only, Secure Boot **off**, TPM and virtualization (VT-x, VT-d) on.
2. Boot the NixOS 26.11 minimal ISO, connect to the internet, and copy this repo to the machine.
3. Check that the disk is the right one: `ls -l /dev/disk/by-id/`
4. Run the installer. It asks for a disk passphrase and a login password.

   ```sh
   sudo ./scripts/install.sh T480
   reboot
   ```

If it stops after the disk was wiped, reboot the ISO and run it again.

## 2. Turn on Secure Boot

1. Boot the installed system once. It creates the keys and re-signs the boot files. Check both:

   ```sh
   systemctl status generate-sb-keys prepare-sb-auto-enroll
   sudo sbctl verify
   ```

   `sbctl` lists the separate `kernel-*` files as unsigned. That's expected: their hashes are in the signed files.
2. In the firmware, under Security > Secure Boot, choose **Reset to Setup Mode**. Don't choose "Clear All Secure
   Boot Keys".
3. Boot again. The boot loader enrolls the keys and restarts.
4. In the firmware, turn Secure Boot **on** if it isn't already.
5. `bootctl status` should say `Secure Boot: enabled (user)`.
6. Set a supervisor password in the firmware, or anyone can turn Secure Boot off again.

### Optional: unlock the disk with the TPM and a PIN

Do this after Secure Boot works. The passphrase still works as a fallback.

```sh
sudo systemd-cryptenroll /dev/disk/by-partlabel/disk-main-luks \
  --tpm2-device=auto --tpm2-pcrs=7 --tpm2-with-pin=yes
```

### Hardening

The T480 enables `modules/hardening`. Things you may notice:

- Thunderbolt is off, so Thunderbolt docks don't work. USB-C charging, USB and DisplayPort still do.
  To use a dock, remove `"thunderbolt"` from the module.
- Only root can attach a debugger to a running process, so `strace -p` and `gdb -p` need `sudo`.
- Hibernation is off.

In the firmware (F1), also:

- Set Thunderbolt security to "User Authorization", or disable Thunderbolt.
- Turn off booting from USB and the network, and lock the boot order.
- Keep the BIOS up to date with `fwupdmgr update`.

## 3. Create the VMs

The T480's VMs are listed in `hosts/T480/default.nix`, under `workstation.virtualisation.vms`. Make one on the
T480 with:

```sh
n-bootstrap-vm T480-nixos-01
```

A VM without an `iso` is the NixOS host of the same name. `n-bootstrap-vm` builds an installer from the host's config
and makes the VM with `virt-install`. The installer wipes the disk with the host's `disko.nix` (which must use
`/dev/vda`), installs the host, asks on the VM's screen for each user's password and reboots into the system. In sway
the VM's screen opens by itself; on a TTY, watch it with `vm <name>` on another TTY. Then log in and run
`start-hyprland`.

A VM with an `iso` boots it, to install by hand. For Windows, put its ISO and the
[virtio-win ISO](https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/) in
`/var/lib/libvirt/images`:

```nix
vms.windows = {
  iso = "/var/lib/libvirt/images/Win11.iso";
  extraIsos = [ "/var/lib/libvirt/images/virtio-win.iso" ];
  osVariant = "win11";
  secureBoot = true;
  memory = 8192;
  cores = 4;
  diskSize = 80;
};
```

Windows setup shows no disk until you choose **Load driver** and pick `viostor` from the virtio-win CD. Once
Windows runs, install `virtio-win-guest-tools.exe` from the same CD.

The settings only apply when a VM is made; change it in virt-manager (`Super+V` in sway) afterwards. `n-bootstrap-vm`
asks before replacing a VM of the same name, which deletes its disk. `gl = true` gives the VM 3D acceleration through
the laptop's GPU driver, which Hyprland needs; it's a little less isolated.

### Remote play

`T480-nixos-02` only runs [Moonlight](https://moonlight-stream.org), full screen, for games streamed from a PC running
Sunshine. Make it with `n-bootstrap-vm T480-nixos-02`, then show it with `vm T480-nixos-02` from a TTY.
Running `moonlight` on the T480 itself streams more smoothly, since the laptop's GPU decodes the video there.

- The VM is behind libvirt's NAT, so Moonlight can't find the PC by itself: choose **Add PC manually**, give its IP
  address, and pair with the PIN in Sunshine's web page.
- Plug the gamepad into the T480 and pick it under **USB device selection** in virt-viewer's toolbar, at the top of
  the screen. A gamepad paired with the T480 over Bluetooth can't be passed through; use a cable or a USB dongle.
- The VM decodes the stream on the CPU, so 1080p at 60 fps or lower works best.
- For a login prompt in the VM, for updates and the like, send it Ctrl+Alt+F2 from virt-viewer's **Send key** menu.

### Keep the VMs apart

VMs on the `default` network can reach each other. To separate them, add a second NAT network in virt-manager
(Edit > Connection Details > Virtual Networks) and move one VM to it.

## Daily use

```sh
sway                 # desktop on the T480
vm T480-nixos-01     # or: one VM full screen, without a desktop
vm list              # every VM; vm stop <name> shuts one down, vm stop -f <name> pulls the plug
moonlight            # remote play on the T480 itself; full screen from a TTY, a window in sway
nmtui                # Wi-Fi
bluetui              # Bluetooth: pair controllers and headphones
wiremix              # sound: volume, and which output plays; HDMI is preferred when connected
```

In sway: `Super+Enter` terminal, `Super+V` virt-manager, `Super+L` lock, `Super+Shift+E` exit.

In Hyprland: `Super+Enter` terminal, `Super+Q` close, `Super+1`-`9` workspaces, `Super+Shift+E` exit. When a VM is
shown inside sway, sway takes the `Super` shortcuts unless the viewer has grabbed the keyboard.

Rebuild or update, on either machine:

```sh
cd ~/Code/NixWorkstation2
nix flake update --flake path:.                     # only to update
sudo nixos-rebuild switch --flake path:.
```

`n-rebuild` does the switch from any folder. The repo's other tools work from any folder too, as `n-<name>`:
`n-theme`, `n-secrets`, `n-new-module`, `n-bootstrap-vm` and `n-deploy`. Each runs `nix run .#<name>` in the checkout,
so a new app in `flake.nix` gets its `n-` command on the next rebuild.

The VMs' disks aren't in this repo: back up `/var/lib/libvirt/images` if you want to keep them.

### Colour themes

On a desktop host, every themed app takes its colours and the wallpaper from one theme:

```sh
theme                  # list the themes; * marks the current one
theme muted-orange     # apply one, and reload what can be reloaded
theme reload           # apply the current one again, e.g. after editing a template
```

A theme is `modules/colors/themes/<name>.json`: a wallpaper file name and its colours, lowercase `#rrggbb`. The
`colors` group uses Material colour names (`primary`, `surface`, `on_surface`...), `base16` the terminal palette, and
`variants` tuned shades VS Code uses. To add one, copy a theme and change its colours, or import a
[base16 scheme](https://github.com/tinted-theming/schemes), YAML or JSON:

```sh
theme import ~/Downloads/gruvbox-dark-hard.yaml   # writes themes/gruvbox-dark-hard.json
theme import scheme.yaml my-name                  # or under a name of your own
```

The import fills in the Material colours the way `muted-orange` uses its base16 palette
(`from_base16` in `modules/colors/theme.py`), leaves the wallpaper empty and never overwrites a theme. `git add` the new file to
keep it. The wallpaper is a file in `dotfiles/quickshell/wallpapers/`, which git ignores; without the file, the theme
applies without a wallpaper.

The host's `workstation.colors.theme` is the default, and `theme <name>` keeps its choice across rebuilds. Each
rebuild fills the templates in again, but only `theme` reloads apps. Hyprland, Quickshell, tmux, Ghostty, starship and
sway change straight away; foot, GTK apps, Firefox and VS Code take the colours when restarted or opened.

Each module keeps its template next to its code, e.g. `modules/foot/colors.ini`, and adds it with
`workstation.colors.templates` (see `modules/colors/home.nix` for the syntax). Edits to templates and themes in this
checkout apply with `theme reload`, without a rebuild.

## VMs on the Proxmox cluster

A host with `workstation.proxmox-guest.enable = true` is a VM on the Proxmox VE cluster, made by
`n-bootstrap-vm` with [nixmoxer](https://github.com/SaumonNet/proxmox-nixos) from its config:

```sh
n-bootstrap-vm pve-nixos-01           # make the VM; it installs itself and reboots
n-deploy pve-nixos-01                 # later: build here, switch the VM over SSH
n-deploy pve-nixos-01 robin@10.0.0.5  # the same, when its name doesn't resolve
```

nixmoxer builds an installer ISO from the host's config, uploads it to the node's `local` storage, and creates the VM
through the Proxmox API with the settings in `workstation.proxmox-guest` (node, cores, memory, storage, disk size,
bridge, VLAN, GPU); rarer ones, such as `vmid`, can be set in `virtualisation.proxmox`. The VM boots the ISO, which wipes the disk with the
host's `disko.nix`, installs and reboots into the system. Those settings only apply when the VM is made; change the VM
in Proxmox afterwards. nixmoxer picks the next free VM ID unless `virtualisation.proxmox.vmid` is set, and asks before
replacing a VM with the same ID or name.

It reads each cluster's Proxmox API settings from the `proxmox` section of `secrets/people.json`, which only the
people in `secrets/keys/` can open and no host decrypts. It decrypts the cluster's settings with your age key and passes
them to nixmoxer as `PROXMOX_<KEY>` variables, so they're never written out in the clear. Use an API token rather than
the root password, e.g. made on each cluster with:

```sh
pveum role add NixMoxer -privs "VM.Allocate VM.Audit VM.Config.CDROM VM.Config.CPU VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.PowerMgmt Datastore.AllocateSpace Datastore.AllocateTemplate Datastore.Audit Sys.Audit SDN.Use Mapping.Use"
pveum user add nixmoxer@pve
pveum aclmod / -user nixmoxer@pve -role NixMoxer
pveum user token add nixmoxer@pve deploy --privsep 0   # prints the token's value once
```

Then run `n-secrets people` and add one entry per cluster, under a name of your choosing:

```json
{
  "proxmox": {
    "home": {
      "host": "pve.home.lan:8006",
      "user": "nixmoxer@pve",
      "token_name": "deploy",
      "token_value": "<the value pveum printed>",
      "verify_ssl": "1"
    },
    "lab": { "host": "pve1.lab.lan:8006", "user": "nixmoxer@pve", "token_name": "deploy", "token_value": "…", "verify_ssl": "0" }
  }
}
```

Each value is a string; `verify_ssl` is `"0"` for Proxmox's self-signed certificate. The cluster names aren't
encrypted, only the settings. A host picks its cluster with `workstation.proxmox-guest.cluster = "home";`;
`n-bootstrap-vm --cluster lab <host>` overrides it, and with only one cluster in the file that one is used.
Without a `proxmox` section, nixmoxer falls back to `~/.config/nixmoxer.conf` (kept out of git).

The VM's users log in over SSH with the keys in `workstation.users.<name>.sshKeys`, and have no password, so sudo
doesn't ask for one on that host. To give one a console login too, run `sudo passwd <name>` on the VM.

For secrets, the VM makes its key on first boot. Copy it into the repo, then edit its secrets here:

```sh
ssh pve-nixos-01 cat /var/lib/sops-nix/key.pub > hosts/pve-nixos-01/age.pub
n-secrets pve-nixos-01
n-deploy pve-nixos-01
```

### Gaming VM

`pve-nixos-05` logs straight in to Steam's Big Picture in gamescope, on the monitor plugged into its NVIDIA GPU, and
streams it with [Sunshine](https://github.com/LizardByte/Sunshine) to Moonlight on the T480 or `T480-nixos-02`
(`modules/game-stream`). The GPU is passed through with `workstation.proxmox-guest.gpu`, the name of a PCI resource
mapping. Once, on the node with the GPU (`proxmox-02`):

1. Turn on the IOMMU (`intel_iommu=on` on Intel CPUs) and check the GPU is in its own IOMMU group.
2. In Datacenter → Resource Mappings, add a PCI mapping called `nvidia` with the GPU's functions (video and audio).
3. Let the API token use it: `pveum aclmod /mapping/pci/nvidia -user nixmoxer@pve -role PVEMappingUser`.

Then `n-bootstrap-vm pve-nixos-05`. The installer and Steam show on the GPU's monitor, which Sunshine also captures, so
leave it plugged in (or use a dummy plug). Pair Moonlight: open `https://pve-nixos-05:47990`, create Sunshine's login,
add the VM in Moonlight and type its PIN into Sunshine. Stream **Desktop**, which is Steam.

The VM is Proxmox's default machine type, i440fx. If NVIDIA's driver doesn't start (`journalctl -k | grep -i nvidia`),
set Machine to q35 in Proxmox, tick PCI-Express on the GPU, and restart the VM.

## Secrets

Secrets are kept in `secrets/<host>.json`, encrypted with [sops](https://github.com/getsops/sops), and decrypted at boot
into `/run/secrets/<name>` by [sops-nix](https://github.com/Mic92/sops-nix). Only post-quantum keys can open them: age's
hybrid ML-KEM-768 + X25519 keys (`age1pq1…`), safe as long as either holds. Every rebuild refuses a secrets file that a
classical key, PGP or a cloud key service could open (`modules/secrets`).

Once, make your own key, and back up `keys.txt` somewhere safe, such as your password manager. Without it you can't
edit secrets; the hosts can still read them.

```sh
mkdir -p ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt > secrets/keys/$USER.pub
```

On a host with `workstation.secrets.enable = true`:

```sh
n-rebuild                  # the first time only: makes the host's key
n-secrets                  # opens this host's secrets in $EDITOR
n-rebuild                  # each string in the file appears in /run/secrets/<name>
```

`n-secrets` first saves the host's public key to `hosts/<host>/age.pub`, writes `.sops.yaml`, and re-encrypts
the files for every host's and person's key, then stages them in git. `n-secrets <host>` edits another
host's file; `n-secrets people` edits `secrets/people.json`, which only the people in `secrets/keys/` can
open, for tools run from this repo; `n-secrets sync` only does the keys, e.g. after adding or removing
someone's `.pub`. A host's key is saved automatically only on that host: run it there once, or copy the host's
`/var/lib/sops-nix/key.pub` to `hosts/<host>/age.pub`.

Secrets are readable by root. For another owner, or a path a program expects, set it in the host:

```nix
sops.secrets.wifi-password.owner = "alice";
```

Nested objects become `a/b`. Only strings work: sops-nix can't hand out numbers, booleans or lists, and the rebuild warns
about any it skips.

### Checking commits for secrets

With `workstation.commit-checks.enable = true`, each rebuild points this checkout at a pre-commit hook
(`git config core.hooksPath`), and git refuses any commit that holds something sensitive in the clear:

- what [gitleaks](https://github.com/gitleaks/gitleaks) finds: tokens, passwords, API keys, SSH and other private keys
- age private keys, post-quantum ones included (gitleaks misses those)
- a value in `secrets/*.json` that sops didn't encrypt, a recipient that isn't post-quantum, or a PGP or cloud key
- anything in `secrets/` other than `<host>.json` and `keys/<name>.pub`, and public keys that aren't post-quantum

It checks what is staged, not the working tree. `nix flake check` runs the same checks on every file git tracks.
`git commit --no-verify` skips the hook. If gitleaks flags something that isn't a secret, put `gitleaks:allow` in a
comment on that line, or its fingerprint (printed with the finding) in `.gitleaksignore`.
