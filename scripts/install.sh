#!/usr/bin/env bash
# Install a host from the NixOS installer ISO. WIPES THAT HOST'S DISK.
#   sudo ./scripts/install.sh <host>
# Nothing on the disk changes until you confirm by typing the host's name.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }

[ $# -eq 1 ] || die "usage: $0 <host>"
host=$1
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# path: reads the directory as it is, whether or not it's a git repo.
flake="path:$repo"
export NIX_CONFIG="extra-experimental-features = nix-command flakes"

[ "$(id -u)" -eq 0 ] || die "run this as root"
[ -f "$repo/hosts/$host/default.nix" ] || die "no such host: $host"
[ "$(findmnt -no FSTYPE /)" = tmpfs ] || die "this isn't the installer ISO"
[ -d /sys/firmware/efi ] || die "not booted in UEFI mode"
! mountpoint -q /mnt || die "/mnt is in use, probably by an earlier attempt; reboot the ISO and try again"

step "Evaluating $host"
config() { nix eval --raw "$flake#nixosConfigurations.$host.config.$1"; }
disk=$(config disko.devices.disk.main.device)
owner=$(config workstation.repoOwner)
users=$(nix eval --raw "$flake#nixosConfigurations.$host.config.workstation.users" \
  --apply 'u: builtins.concatStringsSep " " (builtins.attrNames u)')
repo_path=$(config workstation.repoPath)
# Catches configuration errors before the disk is touched.
config system.build.toplevel.drvPath > /dev/null
[ -b "$disk" ] || die "$disk isn't in this machine; fix 'device' in hosts/$host/disko.nix (ls -l /dev/disk/by-id/)"
# Built from this host's disko.nix, with the disko version in flake.lock.
partition=$(nix build --no-link --print-out-paths \
  "$flake#nixosConfigurations.$host.config.system.build.destroyFormatMount")

step "EVERYTHING on this disk will be erased: $disk"
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL,MOUNTPOINTS "$disk"
read -rp "Type the host name ($host) to erase it and install: " answer
[ "$answer" = "$host" ] || die "cancelled, the disk wasn't touched"

step "Partitioning (an encrypted host asks for a new disk passphrase)"
"$partition/bin/disko-destroy-format-mount" --yes-wipe-all-disks
mountpoint -q /mnt || die "disko finished but nothing is mounted on /mnt"

step "Installing NixOS"
nixos-install --flake "$flake#$host" --no-root-passwd

step "Copying this repo to $repo_path"
nixos-enter --root /mnt -c "install -d -o '$owner' -g users '$(dirname "$repo_path")' '$repo_path'"
cp -r "$repo/." "/mnt$repo_path/"
nixos-enter --root /mnt -c "chown -R '$owner':users '$repo_path'"

for user in $users; do
  step "Login password for $user"
  until nixos-enter --root /mnt -c "passwd '$user'"; do echo "Try again."; done
done

step "Done. Remove the installer media and run: reboot"
