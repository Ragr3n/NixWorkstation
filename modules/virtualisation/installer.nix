# An installer ISO that wipes /dev/vda with the host's disko.nix, installs the host, asks on the
# screen for each user's password and reboots. Adapted from proxmox-nixos's declarative-vms/iso.nix.
{ config }:

let
  host = config.system.build;
  users = builtins.attrNames config.workstation.users;
in
{ lib, modulesPath, ... }:

{
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix" ];

  isoImage = {
    compressImage = false;
    squashfsCompression = null; # faster to build than to copy
    storeContents = [ host.toplevel ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  systemd.services.installer = {
    description = "Install ${config.networking.hostName}";
    wantedBy = [ "multi-user.target" ];
    after = [ "getty.target" "nscd.service" ];
    conflicts = [ "getty@tty1.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StandardInput = "tty-force";
      StandardOutput = "inherit";
      StandardError = "inherit";
      TTYReset = true;
      TTYVHangup = true;
    };
    path = [ "/run/current-system/sw" ];
    environment.HOME = "/root";
    script = ''
      set -euo pipefail
      echo "Installing ${config.networking.hostName}; this wipes /dev/vda."
      ${host.diskoScript}

      # nixos-install builds in /mnt's store, which can't see the ISO's, so copy the system over
      nix copy --no-check-sigs --to local?root=/mnt ${host.toplevel}
      ${host.nixos-install}/bin/nixos-install --no-channel-copy --no-root-passwd --system ${host.toplevel}

      ${lib.concatMapStrings (user: ''
        echo "Login password for ${user}"
        until nixos-enter --root /mnt -c ${lib.escapeShellArg "passwd ${user}"}; do
          echo "Try again."
        done
      '') users}
      reboot
    '';
  };
}
