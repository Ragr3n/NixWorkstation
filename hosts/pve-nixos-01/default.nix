# Headless NixOS server, a VM on the Proxmox cluster, running stable. Made with
# `nix run .#nixmoxer -- pve-nixos-01`, updated with
# `nix run .#deploy -- pve-nixos-01`.
{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disko.nix
  ];

  workstation = {
    users.robin = {
      admin = true;
      sshKeys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGGkAZg03spPiqxNGcsWlg/Q/Vc2TUHacRKLzIQnrCig robin@T480-nixos-01" ];
    };

    # A VM on the cluster: 32 GiB on local-lvm, on vmbr0. Its settings, here
    # and in virtualisation.proxmox, are only read when nixmoxer makes it.
    proxmox-guest.enable = true;

    ssh.enable = true;
    tmux.enable = true;
    starship.enable = true;
    secrets.enable = true;
  };

  virtualisation.proxmox = {
    node = "pve"; # or pick one: nix run .#nixmoxer -- --node <node> pve-nixos-01
    cores = 2;
    memory = 4096; # MiB
  };

  # `nix run .#deploy` switches it over SSH as robin, who has no password (the
  # installer sets none), so sudo can't ask for one. Wheel can already become
  # root, so trusting it to add to the Nix store gives it nothing new.
  security.sudo.wheelNeedsPassword = false;
  nix.settings.trusted-users = [ "@wheel" ];

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  # The release this host was installed with. Never change it.
  system.stateVersion = "26.11";
}
